// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/utils/room_polls.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';

class _Room extends Fake implements Room {
  _Room({
    this.isDirectChat = false,
    this.isSpace = false,
    this.internal,
    this.allowed = true,
  });

  @override
  final bool isDirectChat;
  @override
  final bool isSpace;
  final Map<String, Object?>? internal;
  final bool allowed;

  @override
  StrippedStateEvent? getState(String typeKey, [String stateKey = '']) {
    final content = internal;
    if (typeKey != '5s.internal' || stateKey.isNotEmpty || content == null) {
      return null;
    }
    return StrippedStateEvent(
      type: typeKey,
      stateKey: stateKey,
      senderId: '@chat-api:localhost',
      content: content,
    );
  }

  @override
  bool canSendEvent(String eventType) =>
      allowed && eventType == PollEventContent.startType;
}

void main() {
  test('ordinary and company groups can start polls regardless of size', () {
    expect(_Room().canStartPoll, isTrue);
    for (final type in ['commonchat', 'commonChat']) {
      expect(_Room(internal: {'room_type': type}).canStartPoll, isTrue);
    }
  });

  test('direct chats and spaces cannot start polls', () {
    expect(_Room(isDirectChat: true).canStartPoll, isFalse);
    expect(_Room(isSpace: true).canStartPoll, isFalse);
    expect(
      _Room(
        isDirectChat: true,
        internal: {'room_type': 'commonchat'},
      ).canStartPoll,
      isFalse,
    );
  });

  test('non-direct 5S dialogs and service rooms cannot start polls', () {
    for (final type in [
      'bridge_max',
      'bridge_telegram',
      'bridge_vk',
      'bridge_avito',
      'bridge_web',
      'attachfiles',
      'other',
      null,
      1,
    ]) {
      expect(
        _Room(internal: {'room_type': type}).canStartPoll,
        isFalse,
        reason: '$type',
      );
    }
    expect(_Room(internal: {}).canStartPoll, isFalse);
  });

  test('group membership alone does not grant poll permissions', () {
    expect(_Room(allowed: false).canStartPoll, isFalse);
  });
}
