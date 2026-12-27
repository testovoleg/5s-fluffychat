// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:matrix/matrix.dart';
import 'package:universal_html/html.dart' as html;

/// The entire route is in the fragment, so the web server never receives the ID.
abstract final class ChatInvite {
  static const _prefix = 'https://chat.5systems.ru/#';
  static const _path = '/rooms/newprivatechat';
  static const _pendingKey = '5s.chat.pendingInvite';

  static String location(String id) =>
      Uri(path: _path, queryParameters: {'invite': id}).toString();

  static String url(String id) => '$_prefix${location(id)}';

  static String? fromUrl(String url) {
    if (!url.startsWith(_prefix)) return null;
    final route = Uri.tryParse(url.substring(_prefix.length));
    return route == null ? null : fromRoute(route);
  }

  static String? fromRoute(Uri route) {
    if (route.path != _path || route.hasAuthority || route.hasScheme) {
      return null;
    }
    try {
      final id = route.queryParametersAll['invite']?.singleOrNull;
      return _valid(id) ? id : null;
    } on FormatException {
      return null;
    }
  }

  // The chat details viewer can also display a public room alias.
  static bool _valid(String? id) =>
      id != null &&
      (id.startsWith('@') || id.startsWith('#')) &&
      id.isValidMatrixIdStrict(
        allowHistoricalUserIds: false,
        strictDomainCheck: true,
      ) &&
      id.localpart!.isNotEmpty;

  // Keep only a Matrix ID, scoped to this tab across the OIDC round trip.
  static String? _pending;

  static void remember(Uri route) {
    final id = fromRoute(route);
    if (id == null) return;
    _pending = id;
    if (kIsWeb) {
      try {
        html.window.sessionStorage[_pendingKey] = id;
      } catch (_) {
        // Restricted browser storage still allows in-page sign-in.
      }
    }
  }

  static String? takePendingLocation() {
    var id = _pending;
    _pending = null;
    if (kIsWeb) {
      try {
        final stored = html.window.sessionStorage.remove(_pendingKey);
        id ??= stored;
      } catch (_) {
        // Browser storage can be disabled even on a normal visit to /rooms.
      }
    }
    return id != null && _valid(id) ? location(id) : null;
  }

  static void resumeAfterSync(GoRouter router) {
    if (router.routeInformationProvider.value.uri.path != '/rooms') return;
    final invite = takePendingLocation();
    if (invite != null) router.go(invite);
  }
}
