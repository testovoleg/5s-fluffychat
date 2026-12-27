// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/routes.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/utils/chat_invite.dart';
import 'package:fluffychat/widgets/adaptive_dialogs/user_dialog.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:fluffychat/widgets/qr_code_viewer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:matrix/matrix.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Database extends Fake implements DatabaseApi {}

class _Client extends Client {
  _Client() : super('QR test', database: _Database());

  bool authenticated = true;
  final started = <String>[];

  @override
  bool isLogged() => authenticated;

  @override
  String get userID => '@me:m.5systems.ru';

  @override
  Future<Profile> getProfileFromUserId(
    String userId, {
    bool? getFromRooms,
    bool? cache,
    Duration timeout = const Duration(seconds: 30),
    Duration maxCacheAge = const Duration(days: 1),
  }) async => Profile(userId: userId);

  @override
  Future<CachedPresence> fetchCurrentPresence(
    String userId, {
    bool fetchOnlyFromCached = false,
  }) async => CachedPresence(PresenceType.offline, null, null, false, userId);

  @override
  Future<String> startDirectChat(
    String mxid, {
    bool? enableEncryption,
    List<StateEvent>? initialState,
    bool waitForSync = true,
    Map<String, dynamic>? powerLevelContentOverride,
    CreateRoomPreset? preset = CreateRoomPreset.trustedPrivateChat,
    bool skipExistingChat = false,
  }) async {
    expect(enableEncryption, isFalse);
    started.add(mxid);
    return '!direct:m.5systems.ru';
  }
}

class _Matrix extends Fake with Diagnosticable implements MatrixState {
  _Matrix(this.client, this.widget);

  @override
  final Client client;
  @override
  final Matrix widget;
}

void main() {
  Future<GoRouter> openInvite(
    WidgetTester tester,
    _Client client,
    String id,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = await SharedPreferences.getInstance();
    final matrix = _Matrix(client, Matrix(clients: [client], store: store));
    final rooms = AppRoutes.routes
        .whereType<ShellRoute>()
        .single
        .routes
        .whereType<GoRoute>()
        .singleWhere((r) => r.path == '/rooms');
    final router = GoRouter(
      overridePlatformDefaultLocation: true,
      initialLocation: Uri.parse(ChatInvite.url(id)).fragment,
      routes: [
        GoRoute(path: '/home', builder: (_, _) => const Text('Sign in')),
        GoRoute(
          path: '/rooms',
          redirect: AppRoutes.loggedOutRedirect,
          builder: (_, _) => const SizedBox(),
          routes: [
            rooms.routes.whereType<GoRoute>().singleWhere(
              (r) => r.path == 'newprivatechat',
            ),
            GoRoute(
              path: ':id',
              builder: (_, state) => Text(state.pathParameters['id']!),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      Provider<MatrixState>.value(
        value: matrix,
        child: MaterialApp.router(
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('a guest can sign in, preview the invite and confirm the chat', (
    tester,
  ) async {
    const id = '@alice=40mail.ru:m.5systems.ru';
    final client = _Client()..authenticated = false;
    final router = await openInvite(tester, client, id);
    expect(find.text('Sign in'), findsOneWidget);
    expect(client.started, isEmpty);

    client.authenticated = true;
    router.go('/rooms');
    await tester.pumpAndSettle();
    ChatInvite.resumeAfterSync(router);
    await tester.pumpAndSettle();
    final dialog = find.byType(UserDialog);
    expect(tester.widget<UserDialog>(dialog).profile.userId, id);
    expect(client.started, isEmpty);
    final l10n = L10n.of(tester.element(dialog));
    await tester.tap(find.text(l10n.createNewChat));
    await tester.pumpAndSettle();
    expect(client.started, [id]);
    expect(find.text('!direct:m.5systems.ru'), findsOneWidget);
    expect(ChatInvite.takePendingLocation(), isNull);
  });

  testWidgets('a signed-in user can preview and dismiss an invite', (
    tester,
  ) async {
    const id = '@a+b/c:example.org:8448';
    final client = _Client();
    final router = await openInvite(tester, client, id);
    final dialog = find.byType(UserDialog);
    expect(tester.widget<UserDialog>(dialog).profile.userId, id);
    Navigator.of(tester.element(dialog)).pop();
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(client.started, isEmpty);
    expect(ChatInvite.takePendingLocation(), isNull);

    final code = find.byType(InviteQrCode);
    expect(
      tester.widget<InviteQrCode>(code).link,
      ChatInvite.url(client.userID),
    );
    await tester.ensureVisible(code);
    await tester.tap(code);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final expanded = find.descendant(
      of: find.byType(QrCodeViewer),
      matching: code,
    );
    expect(
      tester.widget<InviteQrCode>(expanded).link,
      ChatInvite.url(client.userID),
    );
    Navigator.of(tester.element(expanded)).pop();
    await tester.pumpAndSettle();

    // Previously shared links still open the profile in the existing route.
    router.go('/rooms/newprivatechat#https://matrix.to/#/@old:example.org');
    await tester.pumpAndSettle();
    expect(
      tester.widget<UserDialog>(dialog).profile.userId,
      '@old:example.org',
    );
    expect(client.started, isEmpty);
  });
}
