// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/utils/five_s_room.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:matrix/matrix.dart';

class UpdateRoomsTile extends StatefulWidget {
  final Client client;

  const UpdateRoomsTile({super.key, required this.client});

  @override
  State<UpdateRoomsTile> createState() => _UpdateRoomsTileState();
}

class _UpdateRoomsTileState extends State<UpdateRoomsTile> {
  bool _sending = false;

  // chat-api posts its membership report back to the command's source room.
  // A display name alone cannot identify a personal file exchange.
  Future<Room?> _fileExchange(Client client) async {
    final userId = client.userID;
    final domain = userId?.domain;
    if (userId == null || domain == null) return null;
    final botId = '@chat-api:$domain';
    final room = client.rooms.where((room) {
      if (room.membership != Membership.join || room.isSpace) return false;
      return room.isFileExchangeFor(botId) &&
          room.getState(EventTypes.RoomTombstone) == null;
    }).singleOrNull;
    if (room == null || room.encrypted || !room.canSendDefaultMessages) {
      return null;
    }

    final members = await client
        .getJoinedMembersByRoom(room.id)
        .timeout(const Duration(seconds: 15));
    if (!setEquals(members?.keys.toSet(), {userId, botId})) return null;
    return room;
  }

  Future<void> _updateRooms() async {
    if (_sending) return;
    setState(() => _sending = true);
    final client = widget.client;
    final l10n = L10n.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final room = await _fileExchange(client);
      if (!mounted || widget.client != client) return;
      if (room == null) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.fileExchangeUnavailable)),
        );
        return;
      }
      final eventId = await room.sendEvent({
        'msgtype': MessageTypes.Text,
        'body': updateMyRoomsCommand,
      }, displayPendingEvent: false);
      if (!mounted || widget.client != client) return;
      if (eventId == null || eventId.isEmpty) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.updateRoomsFailed)));
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.updateRoomsSent),
          action: SnackBarAction(
            label: l10n.open,
            onPressed: () {
              if (mounted && widget.client == client) {
                context.go('/rooms/${room.id}');
              }
            },
          ),
        ),
      );
    } catch (error, stack) {
      Logs().w('Unable to request room update', error, stack);
      if (!mounted || widget.client != client) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.updateRoomsFailed)));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: _sending
          ? const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator.adaptive(strokeWidth: 2),
            )
          : const Icon(Icons.sync_outlined),
      title: Text(L10n.of(context).updateRooms),
      onTap: _sending ? null : _updateRooms,
    );
  }
}
