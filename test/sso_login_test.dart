// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/utils/sign_in_flows/sso_login.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.fromMillisecondsSinceEpoch(1000);
  const key = '5s.chat.sso.pending';
  final callback = Uri.https('chat.example', '/', {
    'chatSso': 'nonce',
    'loginToken': 'one-time',
  });

  test('SSO callback can be consumed only once', () {
    final storage = {key: 'nonce:1100'};
    expect(consumeSsoToken(callback, storage, now), 'one-time');
    expect(consumeSsoToken(callback, storage, now), isNull);
  });

  test('Reject an unsolicited, malformed, mismatched or expired callback', () {
    expect(consumeSsoToken(callback, {}, now), isNull);
    for (final state in [
      'nonce',
      'nonce:invalid',
      'other:1100',
      'nonce:1000',
      'nonce:900',
    ]) {
      expect(consumeSsoToken(callback, {key: state}, now), isNull);
    }
  });

  test('Require both the state and a non-empty token', () {
    for (final query in [
      'chatSso=nonce',
      'chatSso=nonce&loginToken=',
      'loginToken=test',
    ]) {
      expect(
        consumeSsoToken(callback.replace(query: query), {
          key: 'nonce:1100',
        }, now),
        isNull,
      );
    }
  });
}
