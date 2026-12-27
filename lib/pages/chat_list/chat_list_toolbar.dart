// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/themes.dart';
import 'package:flutter/material.dart';

/// Shared search and account controls for chats and individual spaces.
class ChatListToolbar extends StatelessWidget {
  final Widget? profileButton;
  final Widget Function(Widget? suffixIcon) searchBuilder;
  final bool pinOnDesktop;

  const ChatListToolbar({
    super.key,
    required this.profileButton,
    required this.searchBuilder,
    this.pinOnDesktop = false,
  });

  @override
  Widget build(BuildContext context) {
    final compact = !FluffyThemes.isColumnMode(context);
    final profile = profileButton;
    final extraHeight = (MediaQuery.textScalerOf(context).scale(16) - 16).clamp(
      0.0,
      32.0,
    );
    return SliverAppBar(
      floating: true,
      pinned: compact
          ? MediaQuery.orientationOf(context) == Orientation.portrait
          : pinOnDesktop,
      toolbarHeight: compact ? 64 + extraHeight : 72,
      titleSpacing: compact ? 8 : null,
      scrolledUnderElevation: 0,
      backgroundColor: compact
          ? Theme.of(context).colorScheme.surface
          : Colors.transparent,
      automaticallyImplyLeading: false,
      title: compact
          ? Row(
              children: [
                Expanded(child: searchBuilder(null)),
                if (profile != null) ...[
                  const SizedBox(width: 4),
                  SizedBox.square(dimension: 48, child: profile),
                ],
              ],
            )
          : searchBuilder(
              profile == null ? null : SizedBox(width: 0, child: profile),
            ),
    );
  }
}
