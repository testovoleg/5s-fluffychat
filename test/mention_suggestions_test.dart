// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/pages/chat/input_bar.dart';
import 'package:fluffychat/pages/chat/mention_suggestions.dart';
import 'package:fluffychat/utils/personal_mentions.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Matrix extends MatrixState {
  @override
  final Client client;
  _Matrix(this.client);
}

class _Client extends Fake implements Client {
  @override
  String get userID => '@me:local';
}

class _Group extends Fake implements Room {
  @override
  final client = _Client();
  @override
  bool isDirectChat = false;
  @override
  bool get isSpace => false;
  @override
  bool get participantListComplete => true;
  late final members = [
    User(client.userID!, room: this, membership: 'join', displayName: 'Я'),
    User(
      '@demo:local',
      room: this,
      membership: 'join',
      displayName: 'Анна Соколова',
    ),
    User(
      '@demo2:local',
      room: this,
      membership: 'join',
      displayName: 'Артём Иванов',
    ),
    User(
      '@left:local',
      room: this,
      membership: 'leave',
      displayName: 'Иван Петров',
    ),
  ];

  @override
  List<User> getParticipants([
    List<Membership> membershipFilter = const [Membership.join],
  ]) => members.where((u) => membershipFilter.contains(u.membership)).toList();

  @override
  User unsafeGetUserFromMemoryOrFallback(String mxID) =>
      members.firstWhere((u) => u.id == mxID);
}

void main() {
  late _Group room;
  late InputBar input;
  late TextEditingController controller;

  setUp(() {
    room = _Group();
    controller = TextEditingController();
    input = InputBar(
      room: room,
      controller: controller,
      mentions: MentionSuggestions(),
      decoration: const InputDecoration(),
      suggestionEmojis: const [],
    );
  });
  tearDown(() => controller.dispose());

  Future<Iterable<Map<String, String?>>> options(
    String message, {
    int? cursor,
  }) async {
    controller.value = TextEditingValue(
      text: message,
      selection: TextSelection.collapsed(offset: cursor ?? message.length),
    );
    return input.getSuggestions(controller.value);
  }

  group('Enter with an open mention list', () {
    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      await AppSettings.init(loadWebConfigFile: false);
    });

    Future<void> showComposer(WidgetTester tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        Provider<MatrixState>.value(
          value: _Matrix(room.client),
          child: MaterialApp(
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: InputBar(
                  room: room,
                  mentions: input.mentions,
                  controller: controller,
                  focusNode: focus,
                  autofocus: true,
                  onChanged: (_) {},
                  decoration: const InputDecoration(),
                  suggestionEmojis: const [],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('first Enter completes a surname, second allows send', (
      tester,
    ) async {
      await showComposer(tester);
      await tester.enterText(find.byType(TextField), 'Для @сок');
      await tester.pumpAndSettle();
      expect(find.text('Анна Соколова'), findsOneWidget);
      expect(input.mentions.completeOnEnter(controller), isTrue);
      expect(controller.text, 'Для @[Анна Соколова] ');
      await tester.pumpAndSettle();
      expect(input.mentions.completeOnEnter(controller), isFalse);
    });

    testWidgets('arrow keys select a person and preserve the suffix', (
      tester,
    ) async {
      await showComposer(tester);
      controller.value = const TextEditingValue(
        text: '@а ответ',
        selection: TextSelection.collapsed(offset: 2),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(input.mentions.completeOnEnter(controller), isTrue);
      expect(controller.text, '@[Артём Иванов] ответ');
      expect(controller.selection.start, controller.text.indexOf('ответ'));
      await tester.pumpAndSettle();
    });

    testWidgets('no match and ordinary text still allow send', (tester) async {
      await showComposer(tester);
      for (final text in ['Привет', 'name@example.com', '@нетсовпадений']) {
        await tester.enterText(find.byType(TextField), text);
        await tester.pumpAndSettle();
        expect(input.mentions.completeOnEnter(controller), isFalse);
        expect(controller.text, text);
      }
    });
  });

  test('@ lists only individual joined members', () async {
    final results = await options('@');
    expect(results.map((s) => s['displayname']), [
      'Анна Соколова',
      'Артём Иванов',
    ]);
    expect(await options('Привет @все'), isEmpty);
    expect(await options('@room'), isEmpty);
  });

  test('Matches Cyrillic first and last names but not account IDs', () async {
    for (final query in ['@аНН', '@сок', '@Анна Сок', '@соко ан']) {
      final result = (await options(query)).single;
      expect(result['displayname'], 'Анна Соколова');
      expect(input.insertSuggestion(result), '@[Анна Соколова] ');
    }
    expect((await options('@артем')).single['displayname'], 'Артём Иванов');
    expect(await options('@demo'), isEmpty);
    expect(await options('name@example'), isEmpty);
    expect(await options('@room '), isEmpty);
  });

  test('Replacing a partial mention preserves the rest of the draft', () async {
    final result = (await options('Для @ан ответ', cursor: 7)).single;
    expect(input.insertSuggestion(result), 'Для @[Анна Соколова] ответ');
    input.selectMention(result);
    expect(controller.text, 'Для @[Анна Соколова] ответ');
    expect(controller.selection.start, controller.text.indexOf('ответ'));
    expect(await input.getSuggestions(controller.value), isEmpty);
    controller.text = 'Other text';
    expect(input.insertSuggestion(result), 'Для @[Анна Соколова] ответ');
  });

  test('Typed room mentions cannot trigger a broadcast', () {
    expect(
      escapeRoomMention('@room Привет @[Анна Соколова] @room'),
      '@\u200broom Привет @[Анна Соколова] @\u200broom',
    );
    expect(escapeRoomMention('@room, привет!'), '@\u200broom, привет!');
    expect(escapeRoomMention('@room:local @roommate'), '@room:local @roommate');
  });

  test('Forwarding preserves individual mentions and the original event', () {
    const original = {
      'body': '@room',
      'm.mentions': {
        'room': true,
        'user_ids': ['@demo:local'],
      },
      'm.new_content': {
        'm.mentions': {'room': true},
      },
    };
    final result = personalMentionsOnly(original);
    expect(result['body'], '@\u200broom');
    expect(result['m.mentions'], {
      'user_ids': ['@demo:local'],
    });
    expect(result['m.new_content'], {'m.mentions': {}});
    expect(original['body'], '@room');
    expect((original['m.mentions'] as Map)['room'], isTrue);
  });
}
