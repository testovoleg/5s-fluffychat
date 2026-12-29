// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/pages/settings/update_rooms_tile.dart';
import 'package:fluffychat/utils/five_s_room.dart';
import 'package:fluffychat/utils/matrix_sdk_extensions/filtered_timeline_extension.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';

const _bot = '@chat-api:example.org';
const _user = '@anna:example.org';

class _Client extends Fake implements Client {
  _Client(this.rooms) {
    for (final room in rooms.whereType<_Room>()) {
      room.client = this;
    }
  }

  @override
  final List<Room> rooms;

  @override
  String get userID => _user;

  final members = {_bot: RoomMember(), _user: RoomMember()};
  final lookups = <String>[];
  final stateLookups = <String>[];
  final state = <MatrixEvent>[];

  @override
  Future<List<MatrixEvent>> getRoomState(String roomId) async {
    stateLookups.add(roomId);
    return state;
  }

  @override
  Future<Map<String, RoomMember>?> getJoinedMembersByRoom(String roomId) async {
    lookups.add(roomId);
    return members;
  }
}

class _Room extends Fake implements Room {
  _Room({
    this.id = '!files:example.org',
    this.type = 'attachfiles',
    this.sender = _bot,
    this.membership = Membership.join,
    this.encrypted = false,
    this.canSendDefaultMessages = true,
    this.isSpace = false,
    this.tombstone = false,
  });

  @override
  final String id;
  @override
  late final Client client;

  final String? type;
  final String sender;
  @override
  final Membership membership;
  @override
  final bool encrypted;
  @override
  final bool isSpace;
  @override
  final bool canSendDefaultMessages;
  final bool tombstone;
  StrippedStateEvent? restored;

  @override
  void setState(StrippedStateEvent state) {
    expect(state.type, fiveSInternalEvent);
    restored = state;
  }

  final sent = <Map<String, dynamic>>[];
  final answer = Completer<String?>();

  @override
  String get name => 'Обмен файлами';

  @override
  StrippedStateEvent? getState(String typeKey, [String stateKey = '']) {
    if (stateKey.isNotEmpty) return null;
    if (typeKey == fiveSInternalEvent && restored != null) return restored;
    if (typeKey == '5s.internal' && type != null ||
        typeKey == EventTypes.RoomTombstone && tombstone) {
      return StrippedStateEvent(
        type: typeKey,
        senderId: sender,
        stateKey: '',
        content: {'room_type': type},
      );
    }
    return null;
  }

  @override
  Future<String?> sendEvent(
    Map<String, dynamic> content, {
    String type = EventTypes.Message,
    String? txid,
    Event? inReplyTo,
    String? editEventId,
    String? threadRootEventId,
    String? threadLastEventId,
    bool displayPendingEvent = true,
  }) {
    expect(type, 'm.room.message');
    expect(displayPendingEvent, isFalse);
    sent.add(content);
    return answer.future;
  }
}

void main() {
  test('hide only the own CRM command after sync, keeping the report', () {
    final files = _Room(type: 'attachFiles');
    final common = _Room(type: 'commonChat');
    final untrusted = _Room(sender: '@other:example.org');
    _Client([files, common, untrusted]);
    Event message(
      Room room, {
      String sender = '@anna:example.org',
      String body = '!update_my_rooms',
      String msgtype = MessageTypes.Text,
    }) => Event(
      room: room,
      type: EventTypes.Message,
      eventId: '\$$sender$body',
      originServerTs: DateTime.utc(2026),
      senderId: sender,
      content: {'msgtype': msgtype, 'body': body},
    );

    final request = message(files);
    final report = message(
      files,
      sender: '@chat-api:example.org',
      body: 'UpdateMyRooms\nОперация завершена.',
    );
    expect(request.isVisibleInGui, isFalse);
    expect([report, request].filterByVisibleInGui(), [report]);
    expect(
      [request].filterByVisibleInGui(exceptionEventId: request.eventId),
      isEmpty,
    );
    for (final event in [
      message(common),
      message(untrusted),
      message(files, sender: '@someone:example.org'),
      message(files, body: 'Напишите !update_my_rooms'),
      message(files, msgtype: MessageTypes.File),
      report,
    ]) {
      expect(event.isRoomUpdateCommand, isFalse);
    }
  });

  final button = find.text('Обновить комнаты');
  Future<void> show(WidgetTester tester, Client client) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: Scaffold(
          body: UpdateRoomsTile(key: ObjectKey(client), client: client),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'sends the command only once to the service room and offers to open the report',
    (tester) async {
      final files = _Room(type: 'attachFiles');
      final other = _Room(id: '!other:example.org', type: 'bridge_max');
      final client = _Client([other, files]);
      await show(tester, client);
      await tester.tap(button);
      await tester.pump();
      expect(tester.widget<ListTile>(find.byType(ListTile)).onTap, isNull);
      expect(client.stateLookups, isEmpty);
      expect(client.lookups, [files.id]);
      expect(other.sent, isEmpty);
      expect(files.sent, [
        {'msgtype': 'm.text', 'body': '!update_my_rooms'},
      ]);
      expect(find.text('Открыть'), findsNothing);
      files.answer.complete(r'$event');
      await tester.pumpAndSettle();
      expect(find.textContaining('Сводка придёт'), findsOneWidget);
      expect(find.text('Открыть'), findsOneWidget);
      expect(tester.widget<ListTile>(find.byType(ListTile)).onTap, isNotNull);
    },
  );

  testWidgets(
    'does not send a command to a namesake, untrusted or unavailable room',
    (tester) async {
      final rooms = [
        _Room(type: null),
        _Room(sender: '@eve:example.org'),
        _Room(type: 'commonchat'),
        _Room(isSpace: true),
        _Room(membership: Membership.invite),
        _Room(encrypted: true),
        _Room(canSendDefaultMessages: false),
        _Room(tombstone: true),
      ];
      await show(tester, _Client(rooms));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.textContaining('Не удалось определить'), findsOneWidget);
      expect(rooms.expand((r) => r.sent), isEmpty);
    },
  );

  MatrixEvent marker({
    String sender = _bot,
    String roomType = 'attachFiles',
    String type = fiveSInternalEvent,
    String roomId = '!files:example.org',
  }) => MatrixEvent(
    eventId: r'$marker',
    originServerTs: DateTime.utc(2025),
    type: type,
    senderId: sender,
    stateKey: '',
    roomId: roomId,
    content: {'room_type': roomType},
  );

  testWidgets('recovers missing state after upgrade and reuses it', (
    tester,
  ) async {
    final files = _Room(type: null);
    final client = _Client([files])..state.add(marker());
    files.answer.complete(r'$sent');
    await show(tester, client);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(files.isFileExchangeFor(_bot), isTrue);
    expect(files.sent.single['body'], updateMyRoomsCommand);
    expect(client.lookups, [files.id]);
    expect(find.textContaining('Сводка придёт'), findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(client.stateLookups, [files.id]);
    expect(client.lookups, [files.id, files.id]);
  });

  testWidgets('remote state cannot bypass verification', (tester) async {
    for (final state in [
      <MatrixEvent>[],
      [marker(sender: '@eve:example.org')],
      [marker(roomType: 'commonChat')],
      [marker(roomId: '!other:example.org')],
      [marker(), marker(type: EventTypes.Encryption)],
      [marker(), marker(type: EventTypes.RoomTombstone)],
    ]) {
      final files = _Room(type: null);
      final client = _Client([files])..state.addAll(state);
      await show(tester, client);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(client.stateLookups, [files.id]);
      expect(client.lookups, isEmpty);
      expect(files.sent, isEmpty);
    }
  });

  testWidgets('recovered rooms must still be personal', (tester) async {
    final files = _Room(type: null);
    final client = _Client([files])..state.add(marker());
    client.members['@other:example.org'] = RoomMember();
    await show(tester, client);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(client.lookups, [files.id]);
    expect(files.sent, isEmpty);
  });

  testWidgets('does not guess between two namesakes without state', (
    tester,
  ) async {
    final client = _Client([
      _Room(type: null),
      _Room(id: '!other:example.org', type: null),
    ]);
    await show(tester, client);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(client.stateLookups, isEmpty);
    expect(client.lookups, isEmpty);
  });

  testWidgets('ambiguous file exchanges are not selected', (tester) async {
    final client = _Client([_Room(), _Room(id: '!more:example.org')]);
    await show(tester, client);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(client.lookups, isEmpty);
    expect(find.textContaining('Не удалось определить'), findsOneWidget);
  });

  testWidgets('no personal report is requested in a shared room', (
    tester,
  ) async {
    final files = _Room();
    final client = _Client([files]);
    client.members['@other:example.org'] = RoomMember();
    await show(tester, client);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(files.sent, isEmpty);
    expect(find.textContaining('Не удалось определить'), findsOneWidget);
  });

  testWidgets(
    'no success is shown when the server did not return an event ID',
    (tester) async {
      final files = _Room();
      files.answer.complete(null);
      await show(tester, _Client([files]));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.textContaining('Не удалось отправить'), findsOneWidget);
      expect(find.text('Открыть'), findsNothing);
      expect(tester.widget<ListTile>(find.byType(ListTile)).onTap, isNotNull);
    },
  );
}
