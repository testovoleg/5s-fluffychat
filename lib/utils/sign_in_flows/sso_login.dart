// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';
import 'dart:math';

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:fluffychat/utils/pwa_installer.dart';
import 'package:fluffychat/utils/sign_in_flows/calc_redirect_url.dart';
import 'package:fluffychat/widgets/adaptive_dialogs/show_modal_action_popup.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:matrix/matrix.dart';
import 'package:universal_html/html.dart' as html;

const _stateKey = '5s.chat.sso.pending';
const _callbackKey = 'chatSso';

bool get _useSameWindow =>
    kIsWeb &&
    defaultTargetPlatform == TargetPlatform.iOS &&
    PwaInstaller.isInstalled &&
    AppSettings.presetHomeserver.value.isNotEmpty;

String _startSession() {
  final random = Random.secure();
  final state = base64Url.encode(List.generate(24, (_) => random.nextInt(256)));
  final expiry = DateTime.now().add(const Duration(minutes: 15));
  html.window.sessionStorage[_stateKey] =
      '$state:${expiry.millisecondsSinceEpoch}';
  return state;
}

String? consumeSsoToken(Uri uri, Map<String, String> storage, DateTime now) {
  final pending = storage.remove(_stateKey)?.split(':');
  final token = uri.queryParameters['loginToken'];
  if (pending == null ||
      pending.length != 2 ||
      pending.first.isEmpty ||
      pending.first != uri.queryParameters[_callbackKey] ||
      (int.tryParse(pending.last) ?? 0) <= now.millisecondsSinceEpoch ||
      token == null ||
      token.isEmpty) {
    return null;
  }
  return token;
}

bool get hasSsoCallback => Uri.base.queryParameters.containsKey(_callbackKey);

Future<void> finishSsoCallback(Client client) async {
  final callback = Uri.base;
  html.window.history.replaceState(null, '', '${callback.path}#/home');
  final token = consumeSsoToken(
    callback,
    html.window.sessionStorage,
    DateTime.now(),
  );
  final preset = AppSettings.presetHomeserver.value;
  if (token == null || preset.isEmpty) throw StateError('Invalid SSO session');
  final server = Uri.parse(preset);
  await client.checkHomeserver(
    server.hasScheme ? server : Uri.https(preset, ''),
  );
  await _loginWithToken(client, token);
  await AppSettings.defaultHomeserver.setItem(preset);
}

/// Returns false when sign-in continues after a full page navigation.
Future<bool> ssoLoginFlow(
  Client client,
  BuildContext context,
  bool signUp,
  List<LoginFlow> loginFlows,
) async {
  final sameWindow = _useSameWindow && !signUp;
  final (redirectUrl, urlScheme) = calcRedirectUrl(
    withAuthHtmlPath: !sameWindow,
  );

  final ssoProviders =
      (loginFlows
                  .firstWhere((flow) => flow.type == 'm.login.sso')
                  .additionalProperties['identity_providers']
              as List?)
          ?.map(
            (json) => (
              name: json['name'] as String,
              id: json['id'] as String,
              brand: json['brand'] as String?,
              icon: json['icon'] as String?,
            ),
          )
          .toList();

  final provider = ssoProviders == null
      ? null
      : ssoProviders.length == 1
      ? ssoProviders.single
      : await showModalActionPopup(
          context: context,
          title: L10n.of(context).logInTo(client.homeserver!.host),
          actions: ssoProviders
              .map(
                (provider) =>
                    AdaptiveModalAction(label: provider.name, value: provider),
              )
              .toList(),
        );

  final callback = sameWindow
      ? redirectUrl.replace(queryParameters: {_callbackKey: _startSession()})
      : redirectUrl;
  final url = client.homeserver!.replace(
    path:
        '/_matrix/client/v3/login/sso/redirect${provider == null ? '' : '/${provider.id}'}',
    queryParameters: {
      'redirectUrl': callback.toString(),
      'action': signUp ? 'register' : 'login',
    },
  );

  if (sameWindow) {
    html.window.location.assign(url.toString());
    return false;
  }
  final result = await FlutterWebAuth2.authenticate(
    url: url.toString(),
    callbackUrlScheme: urlScheme,
    options: FlutterWebAuth2Options(useWebview: PlatformInfos.isMobile),
  );
  final token = Uri.parse(result).queryParameters['loginToken'];
  if (token == null || token.isEmpty) return false;
  await _loginWithToken(client, token);
  return true;
}

Future<void> _loginWithToken(Client client, String token) async {
  await client.login(
    LoginType.mLoginToken,
    token: token,
    initialDeviceDisplayName: PlatformInfos.appDisplayName,
  );
}
