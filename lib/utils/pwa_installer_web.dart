// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

extension type _BeforeInstallPromptEvent._(web.Event _) implements web.Event {
  external JSPromise<JSAny?> prompt();
}

final ValueNotifier<bool> canInstall = ValueNotifier(false);

@JS('chatInstallPrompt')
external _BeforeInstallPromptEvent? get _deferredPrompt;
@JS('chatInstallPrompt')
external set _deferredPrompt(_BeforeInstallPromptEvent? value);

const _dismissedKey = '5s.chat.install.dismissed';

bool get offerDismissed {
  try {
    return web.window.sessionStorage.getItem(_dismissedKey) == '1';
  } catch (_) {
    return false;
  }
}

void rememberDismissal() {
  try {
    web.window.sessionStorage.setItem(_dismissedKey, '1');
  } catch (_) {
    // The in-memory dismissal still works when browser storage is disabled.
  }
}

bool _initialized = false;

void init() {
  if (_initialized) return;
  _initialized = true;

  void refresh() {
    canInstall.value = !isInstalled && _deferredPrompt != null;
  }

  final onChange = ((web.Event _) => refresh()).toJS;
  web.window.addEventListener('beforeinstallprompt', onChange);
  web.window.addEventListener('appinstalled', onChange);
  refresh();
}

bool get isInstalled =>
    web.window.matchMedia('(display-mode: standalone)').matches ||
    web.window.matchMedia('(display-mode: window-controls-overlay)').matches;

Future<void> promptInstall() async {
  final deferred = _deferredPrompt;
  if (deferred == null || isInstalled) return;
  // A browser prompt is single-use. Consume it before awaiting the choice.
  _deferredPrompt = null;
  canInstall.value = false;
  try {
    await deferred.prompt().toDart;
  } catch (error) {
    debugPrint('Could not open the browser install prompt: $error');
  }
}
