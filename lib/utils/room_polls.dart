// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/utils/five_s_room.dart';
import 'package:matrix/matrix.dart';

extension RoomPolls on Room {
  bool get canStartPoll {
    if (isSpace || isDirectChat) return false;

    // 5S bridges and file exchange rooms are also non-direct Matrix rooms.
    // User-created groups have no internal state. The company group is commonChat.
    final internal = getState(fiveSInternalEvent);
    if (internal != null) {
      final type = internal.content['room_type'];
      if (type is! String || type.toLowerCase() != 'commonchat') return false;
    }
    return canSendEvent(PollEventContent.startType);
  }
}
