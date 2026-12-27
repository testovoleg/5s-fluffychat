// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/utils/client_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';

class _Chat extends Fake implements Room {
  _Chat(
    int minute, {
    this.membership = Membership.join,
    this.isFavourite = false,
    this.isLowPriority = false,
  }) : latestEventReceivedTime = DateTime.utc(2026, 12, 17, 10, minute);

  @override
  final Membership membership;
  @override
  final bool isFavourite;
  @override
  final bool isLowPriority;
  @override
  final DateTime latestEventReceivedTime;
}

void main() {
  test('legacy low-priority chats keep their chronological position', () {
    final recent = _Chat(25, isLowPriority: true);
    final older = _Chat(12);
    expect(ClientManager.compareRooms(recent, older), lessThan(0));
    expect(ClientManager.compareRooms(older, recent), greaterThan(0));
  });

  test('invitations and pins still precede the latest chats', () {
    final invitation = _Chat(1, membership: Membership.invite);
    final pinned = _Chat(4, isFavourite: true, isLowPriority: true);
    final chat = _Chat(20);
    final rooms = <Room>[chat, pinned, invitation]
      ..sort(ClientManager.compareRooms);
    expect(rooms, [invitation, pinned, chat]);
  });
}
