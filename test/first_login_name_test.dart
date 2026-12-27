// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:async';

import 'package:fluffychat/config/routes.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/widgets/first_login_name.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:matrix/matrix.dart';
import 'package:provider/provider.dart';

class _Database extends Fake implements DatabaseApi {
  String? invalidated;

  @override
  Future<void> markUserProfileAsOutdated(String userId) async {
    invalidated = userId;
  }
}

class _Client extends Fake implements Client {
  _Client([this.name, this.userID = '@anna:localhost']);

  String? name;
  String? readError;
  bool failSave = false;
  int reads = 0;
  int writes = 0;
  Completer<void>? pending;

  @override
  final String userID;
  @override
  final _Database database = _Database();
  @override
  String? get prevBatch => 'synced';
  @override
  Future<void>? get accountDataLoading => null;
  @override
  final accountData = <String, BasicEvent>{};

  @override
  Future<Map<String, Object?>> getProfileField(
    String userId,
    String keyName,
  ) async {
    expect(userId, userID);
    expect(keyName, 'displayname');
    reads++;
    if (readError != null) {
      throw MatrixException.fromJson({'errcode': readError});
    }
    return {'displayname': name};
  }

  @override
  Future<Map<String, Object?>> setProfileField(
    String userId,
    String keyName,
    Map<String, Object?> body,
  ) async {
    expect(userId, userID);
    expect(keyName, 'displayname');
    writes++;
    await pending?.future;
    if (failSave) throw StateError('write failed');
    name = body[keyName] as String;
    return {};
  }

  @override
  Future<void> setAccountData(
    String userId,
    String type,
    Map<String, Object?> body,
  ) async {
    expect(userId, userID);
    accountData[type] = BasicEvent(type: type, content: body);
  }
}

class _TestAccounts extends Fake with Diagnosticable implements MatrixState {
  _TestAccounts(this.clientOrNull);

  @override
  Client? clientOrNull;

  @override
  Client get client => clientOrNull!;

  final changes = StreamController<void>.broadcast();
  @override
  Stream<void> get activeClientChanges => changes.stream;
}

void main() {
  Future<void> show(WidgetTester tester, _Client client) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        supportedLocales: L10n.supportedLocales,
        localizationsDelegates: L10n.localizationsDelegates,
        home: FirstLoginName(client: client, child: const Text('chat')),
      ),
    );
    await tester.pumpAndSettle();
  }

  final field = find.byType(TextField);
  final save = find.text('Сохранить');

  testWidgets('switching accounts on /rooms rechecks the active name', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(500, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final named = _Client('Анна Соколова');
    final fresh = _Client('newuser', '@newuser:localhost');
    final accounts = _TestAccounts(named);
    addTearDown(accounts.changes.close);
    final router = GoRouter(
      initialLocation: '/rooms',
      routes: [
        ShellRoute(
          pageBuilder: AppRoutes.routes
              .whereType<ShellRoute>()
              .single
              .pageBuilder,
          routes: [
            GoRoute(path: '/rooms', builder: (_, _) => const Text('chat')),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      Provider<MatrixState>.value(
        value: accounts,
        child: MaterialApp.router(
          locale: const Locale('ru'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('chat'), findsOneWidget);
    accounts.clientOrNull = fresh;
    accounts.changes.add(null);
    await tester.pumpAndSettle();
    expect(field, findsOneWidget);
    expect(find.text('chat'), findsNothing);
    expect(fresh.reads, 1);
    expect(named.writes, 0);
    expect(fresh.writes, 0);

    // During the last logout, the old route may rebuild before it is removed.
    accounts.clientOrNull = null;
    accounts.changes.add(null);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(field, findsNothing);
    expect(find.text('chat'), findsNothing);
  });

  testWidgets('a named user goes directly to chat without writing anything', (
    tester,
  ) async {
    final client = _Client('Анна Соколова');
    await show(tester, client);
    expect(find.text('chat'), findsOneWidget);
    expect(field, findsNothing);
    expect(client.writes, 0);
    expect(client.accountData, isEmpty);
  });

  testWidgets('missing, blank and placeholder names require a name', (
    tester,
  ) async {
    for (final value in [null, '', '  ', 'anna', ' Anna ', '@anna:localhost']) {
      await show(tester, _Client(value));
      expect(field, findsOneWidget);
      expect(find.text('chat'), findsNothing);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
    }
  });

  testWidgets('a failed profile read requires retry, not a name overwrite', (
    tester,
  ) async {
    final client = _Client('Анна')..readError = 'M_FORBIDDEN';
    await show(tester, client);
    expect(field, findsNothing);
    client.readError = null;
    await tester.tap(find.text('Повторите попытку'));
    await tester.pumpAndSettle();
    expect(find.text('chat'), findsOneWidget);
    expect(client.writes, 0);
  });

  testWidgets(
    'blank submit and back cannot dismiss the form, failed save keeps input',
    (tester) async {
      final client = _Client()..readError = 'M_NOT_FOUND';
      await show(tester, client);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.enterText(field, '   ');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(client.writes, 0);
      client.failSave = true;
      await tester.enterText(field, '  Иван Иванов  ');
      await tester.pump();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(client.accountData, isEmpty);
      expect(find.textContaining('Не удалось сохранить'), findsOneWidget);
      expect(
        tester.widget<TextField>(field).controller!.text,
        '  Иван Иванов  ',
      );
      client.failSave = false;
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(client.name, 'Иван Иванов');
      expect(client.database.invalidated, client.userID);
      expect(find.text('chat'), findsOneWidget);
    },
  );

  testWidgets('a confirmed login-like name is remembered on another device', (
    tester,
  ) async {
    final client = _Client('anna')..pending = Completer<void>();
    await show(tester, client);
    await tester.enterText(field, 'anna');
    await tester.pump();
    await tester.tap(save);
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(client.accountData, isEmpty);
    expect(client.writes, 1);
    client.pending!.complete();
    await tester.pumpAndSettle();
    expect(find.text('chat'), findsOneWidget);
    final second = _Client('anna')..accountData.addAll(client.accountData);
    await show(tester, second);
    expect(second.reads, 0);
    expect(find.text('chat'), findsOneWidget);
    await show(tester, _Client());
    expect(field, findsOneWidget);
  });
}
