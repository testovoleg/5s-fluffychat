// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:matrix/matrix.dart';

const fiveSInternalEvent = '5s.internal';
const updateMyRoomsCommand = '!update_my_rooms';

extension FiveSRoomEvent on Event {
  // The Matrix sync echoes the command even with displayPendingEvent disabled.
  // Match only our own exact command in a verified CRM file exchange.
  bool get isRoomUpdateCommand =>
      type == EventTypes.Message &&
      content['body'] == updateMyRoomsCommand &&
      content['msgtype'] == MessageTypes.Text &&
      senderId == room.client.userID &&
      room.isFileExchangeFor('@chat-api:${senderId.domain}');
}

extension FiveSRoom on Room {
  bool isFileExchangeFor(String botId) {
    final state = getState(fiveSInternalEvent);
    final type = state?.content['room_type'];
    return state?.senderId == botId &&
        type is String &&
        type.toLowerCase() == 'attachfiles';
  }

  int get joinedChatCount {
    final childIds = spaceChildren.map((child) => child.roomId).toSet();
    return client.rooms
        .where(
          (chat) =>
              !chat.isSpace &&
              chat.membership == Membership.join &&
              childIds.contains(chat.id),
        )
        .length;
  }

  bool get isCompanySpace {
    if (!isSpace) return false;
    final type = getState(fiveSInternalEvent)?.content['space_type'];
    if (type != null) return type == 'company';

    // Older spaces may not include 5s.internal in their initial state.
    return name.trim().toLowerCase() == 'компания';
  }
}
