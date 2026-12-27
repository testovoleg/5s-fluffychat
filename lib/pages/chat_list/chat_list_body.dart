// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/config/themes.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/pages/chat_list/chat_list.dart';
import 'package:fluffychat/pages/chat_list/chat_list_item.dart';
import 'package:fluffychat/pages/chat_list/client_chooser_button.dart';
import 'package:fluffychat/pages/chat_list/dummy_chat_list_item.dart';
import 'package:fluffychat/pages/chat_list/empty_chats_placeholder.dart';
import 'package:fluffychat/pages/chat_list/search_title.dart';
import 'package:fluffychat/pages/chat_list/space_view.dart';
import 'package:fluffychat/utils/stream_extension.dart';
import 'package:fluffychat/widgets/pwa_install_offer.dart';
import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart';

import '../../widgets/matrix.dart';
import 'chat_list_header.dart';

class ChatListViewBody extends StatelessWidget {
  final ChatListController controller;

  const ChatListViewBody(this.controller, {super.key});

  @override
  Widget build(BuildContext context) {
    final client = Matrix.of(context).client;
    final compact = !FluffyThemes.isColumnMode(context);
    final activeSpace = controller.activeSpaceId;
    if (activeSpace != null) {
      return SpaceView(
        key: ValueKey(activeSpace),
        spaceId: activeSpace,
        profileButton: ClientChooserButton(controller),
        onBack: controller.clearActiveSpace,
        onChatTab: controller.onChatTap,
        activeChat: controller.activeChat,
      );
    }
    final spaces = client.rooms.where((r) => r.isSpace);
    final spaceDelegateCandidates = <String, Room>{};
    for (final space in spaces) {
      for (final spaceChild in space.spaceChildren) {
        final roomId = spaceChild.roomId;
        if (roomId == null) continue;
        spaceDelegateCandidates[roomId] = space;
      }
    }

    const dummyChatCount = 4;
    return StreamBuilder(
      key: ValueKey(client.userID.toString()),
      stream: client.onSync.stream
          .where((s) => s.hasRoomUpdate)
          .rateLimit(const Duration(seconds: 1)),
      builder: (context, _) {
        final archivedIds = controller.isSearchMode
            ? ChatListController.archiveSpaceChildIds(client)
            : const <String>{};
        final rooms = controller.filteredRooms
            .where(
              (room) =>
                  controller.isSearchMode ||
                  !AppSettings.hideRoomsInSpaces.value ||
                  spaceDelegateCandidates[room.id] == null,
            )
            .toList();

        return CustomScrollView(
          controller: controller.scrollController,
          slivers: [
            ChatListHeader(controller: controller),
            SliverList(
              delegate: SliverChildListDelegate([
                if (client.rooms.isNotEmpty && !controller.isSearchMode)
                  Container(
                    height: compact ? 48 : 52,
                    padding: EdgeInsets.symmetric(vertical: compact ? 0 : 8),
                    child: ListView(
                      padding: EdgeInsets.symmetric(
                        horizontal: compact ? 5 : 12,
                      ),
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final filter in ActiveFilter.values)
                          if (filter == ActiveFilter.tag)
                            for (final tag in controller.roomTags.keys)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 3.0,
                                ),
                                child: Center(
                                  child: _ListFilterChip(
                                    selected: tag == controller.activeTag,
                                    onSelected: () =>
                                        controller.setActiveFilter(filter, tag),
                                    label: tag.replaceFirst('u.', ''),
                                  ),
                                ),
                              )
                          else
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3.0,
                              ),
                              child: Center(
                                child: _ListFilterChip(
                                  selected: filter == controller.activeFilter,
                                  onSelected: () =>
                                      controller.setActiveFilter(filter, null),
                                  label: filter.toLocalizedString(context),
                                  count: filter == ActiveFilter.unread
                                      ? client.rooms
                                            .where(
                                              controller
                                                  .getRoomFilterByActiveFilter(
                                                    filter,
                                                  ),
                                            )
                                            .length
                                      : null,
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
                if (!controller.isSearchMode) const PwaInstallOffer(),
                if (controller.isSearchMode)
                  SearchTitle(
                    title: L10n.of(context).chats,
                    icon: const Icon(Icons.forum_outlined),
                  ),
              ]),
            ),
            if (client.prevBatch != null && rooms.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: controller.isSearchMode
                    ? Center(child: Text(L10n.of(context).nothingFound))
                    : const EmptyChatsPlaceholder(),
              ),
            if (client.prevBatch == null)
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) => DummyChatListItem(
                    opacity: (dummyChatCount - i) / dummyChatCount,
                    animate: true,
                  ),
                  childCount: dummyChatCount,
                ),
              ),
            if (client.prevBatch != null)
              SliverSafeArea(
                top: false,
                sliver: SliverList.builder(
                  itemCount: rooms.length,
                  itemBuilder: (BuildContext context, int i) {
                    final room = rooms[i];
                    final space = spaceDelegateCandidates[room.id];
                    return ChatListItem(
                      room,
                      space: space,
                      key: Key('chat_list_item_${room.id}'),
                      isArchived: archivedIds.contains(room.id),
                      onTap: () => controller.onChatTap(room),
                      onLongPress: (context) =>
                          controller.chatContextAction(room, context, space),
                      activeChat: controller.activeChat == room.id,
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Фильтр над списком чатов: компактная таблетка с рамкой, выбранный —
/// с заливкой primaryContainer; [count] — число справа (у «Непрочитанных»)
class _ListFilterChip extends StatelessWidget {
  final bool selected;
  final VoidCallback onSelected;
  final String label;
  final int? count;

  const _ListFilterChip({
    required this.selected,
    required this.onSelected,
    required this.label,
    this.count,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = !FluffyThemes.isColumnMode(context);
    final count = this.count;
    return FilterChip(
      selected: selected,
      onSelected: (_) => onSelected(),
      showCheckmark: false,
      visualDensity: compact ? VisualDensity.standard : VisualDensity.compact,
      materialTapTargetSize: compact
          ? MaterialTapTargetSize.padded
          : MaterialTapTargetSize.shrinkWrap,
      backgroundColor: Colors.transparent,
      selectedColor: theme.colorScheme.primaryContainer,
      shape: const StadiumBorder(),
      side: selected
          ? BorderSide.none
          : BorderSide(color: theme.colorScheme.outlineVariant),
      labelStyle: TextStyle(
        fontSize: 13,
        color: selected
            ? theme.colorScheme.onPrimaryContainer
            : theme.colorScheme.onSurfaceVariant,
      ),
      label: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: label),
            if (count != null && count > 0)
              TextSpan(
                text: '  $count',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
