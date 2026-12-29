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
    final candidates = client.rooms.where(
      (room) =>
          room.membership == Membership.join &&
          !room.isSpace &&
          room.getState(EventTypes.RoomTombstone) == null,
    );
    final verified = candidates.where((room) => room.isFileExchangeFor(botId));
    final room = verified.isEmpty
        ? await _recoverFileExchange(client, candidates)
        : verified.singleOrNull;
    if (room == null ||
        !room.isFileExchangeFor(botId) ||
        room.membership != Membership.join ||
        room.getState(EventTypes.RoomTombstone) != null ||
        room.encrypted ||
        !room.canSendDefaultMessages) {
      return null;
    }

    final members = await client
        .getJoinedMembersByRoom(room.id)
        .timeout(const Duration(seconds: 15));
    if (!setEquals(members?.keys.toSet(), {userId, botId})) return null;
    return room;
  }

  // Older clients stored 5s.internal outside the preloaded state cache.
  // Use the name only to narrow the lookup. The full state includes the
  // sender, which we must verify before sending a personal report request.
  Future<Room?> _recoverFileExchange(
    Client client,
    Iterable<Room> rooms,
  ) async {
    final room = rooms
        .where(
          (room) =>
              room.getState(fiveSInternalEvent) == null &&
              room.name.trim().toLowerCase() == 'обмен файлами',
        )
        .singleOrNull;
    if (room == null || room.encrypted || !room.canSendDefaultMessages) {
      return null;
    }

    final state = await client
        .getRoomState(room.id)
        .timeout(const Duration(seconds: 15));
    if (state.any(
      (event) =>
          event.type == EventTypes.RoomTombstone ||
          event.type == EventTypes.Encryption,
    )) {
      return null;
    }
    final marker = state
        .where(
          (event) =>
              event.type == fiveSInternalEvent &&
              event.stateKey == '' &&
              (event.roomId == null || event.roomId == room.id),
        )
        .singleOrNull;
    if (marker == null) return null;
    if (room.getState(fiveSInternalEvent) == null) room.setState(marker);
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
