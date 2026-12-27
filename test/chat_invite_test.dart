// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/utils/chat_invite.dart';
import 'package:fluffychat/utils/sign_in_flows/calc_redirect_url.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:universal_html/html.dart' as html;

void main() {
  const host = 'https://chat.5systems.ru/';
  const id = '@anna=40mail.ru:m.5systems.ru';

  test('the QR embeds a 5S Chat route, with the ID only in its fragment', () {
    final url = ChatInvite.url(id);
    expect(
      url,
      '$host#/rooms/newprivatechat?invite=%40anna%3D40mail.ru%3Am.5systems.ru',
    );
    expect(Uri.parse(url).removeFragment().toString(), host);
    expect(ChatInvite.fromUrl(url), id);
  });

  test('the browser and the in-app scanner recover the same target', () {
    for (final target in [
      id,
      '@a+b/c:example.org:8448',
      '@a:example.org',
      '#support:m.5systems.ru',
      '@${'a' * 242}:example.org',
    ]) {
      final url = ChatInvite.url(target);
      final hash = normalizeOidcHash('#${Uri.parse(url).fragment}');
      final route = Uri.parse(hash.substring(1));
      expect(route.path, '/rooms/newprivatechat');
      expect(ChatInvite.fromRoute(route), target);
      expect(ChatInvite.fromUrl(url), target);
    }
  });

  test('rejects unrelated URLs and malformed or ambiguous invites', () {
    for (final url in [
      'https://chat.5systems.ru.example/#${ChatInvite.location(id)}',
      'https://matrix.to/#/$id',
      '$host#/rooms?invite=$id',
      '$host#/rooms/newprivatechat',
      '$host#/rooms/newprivatechat?invite=$id&invite=$id',
      '$host#/rooms/newprivatechat?invite=%FF',
      ChatInvite.url('@:example.org'),
      ChatInvite.url('@anna:bad host'),
      ChatInvite.url('@anna'),
      ChatInvite.url('https://example.org'),
      ChatInvite.url('@${'a' * 243}:example.org'),
    ]) {
      expect(ChatInvite.fromUrl(url), isNull, reason: url);
    }
  });

  test('an invite survives sign-in once, the latest scan wins', () {
    ChatInvite.remember(Uri.parse(ChatInvite.location('@other:example.org')));
    ChatInvite.remember(Uri.parse(ChatInvite.location(id)));
    ChatInvite.remember(Uri.parse('/rooms'));
    expect(ChatInvite.takePendingLocation(), ChatInvite.location(id));
    expect(ChatInvite.takePendingLocation(), isNull);
    ChatInvite.remember(Uri.parse(ChatInvite.location('https://example.org')));
    expect(ChatInvite.takePendingLocation(), isNull);
  });

  if (kIsWeb) {
    test('a fresh page restores only a valid invite from the current tab', () {
      const key = '5s.chat.pendingInvite';
      final storage = html.window.sessionStorage;
      ChatInvite.remember(Uri.parse(ChatInvite.location(id)));
      expect(storage[key], id);
      ChatInvite.takePendingLocation();
      expect(storage[key], isNull);

      // After the browser returns from OIDC, only sessionStorage remains.
      storage[key] = id;
      expect(ChatInvite.takePendingLocation(), ChatInvite.location(id));
      expect(storage[key], isNull);
      storage[key] = 'https://example.org';
      expect(ChatInvite.takePendingLocation(), isNull);
      expect(storage[key], isNull);
    });
  }

  test(
    'OIDC parameters are normalized once without breaking Flutter routes',
    () {
      expect(normalizeOidcHash('#state=a&code=b'), '#?state=a&code=b');
      for (final hash in [
        '',
        '#?state=a&code=b',
        '#/rooms',
        '#/rooms/!id:host',
      ]) {
        expect(normalizeOidcHash(hash), hash);
      }
    },
  );
}
