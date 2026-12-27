// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:fluffychat/widgets/settings_switch_list_tile.dart';
import 'package:flutter/material.dart';

import 'settings_chat.dart';

class SettingsChatView extends StatelessWidget {
  final SettingsChatController controller;
  const SettingsChatView(this.controller, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        ListTile(
          title: Text(
            L10n.of(context).chat,
            style: TextStyle(
              color: theme.colorScheme.secondary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        SettingsSwitchListTile.adaptive(
          title: L10n.of(context).hideRedactedMessages,
          subtitle: L10n.of(context).hideRedactedMessagesBody,
          setting: AppSettings.hideRedactedEvents,
        ),
        if (PlatformInfos.isMobile)
          SettingsSwitchListTile.adaptive(
            title: L10n.of(context).autoplayImages,
            setting: AppSettings.autoplayImages,
          ),
        SettingsSwitchListTile.adaptive(
          title: L10n.of(context).sendOnEnter,
          setting: AppSettings.sendOnEnter,
        ),
        SettingsSwitchListTile.adaptive(
          title: L10n.of(context).swipeRightToLeftToReply,
          setting: AppSettings.swipeRightToLeftToReply,
        ),
        SettingsSwitchListTile.adaptive(
          title: L10n.of(context).showThumbnailsInTimeline,
          setting: AppSettings.showThumbnailsInTimeline,
        ),
      ],
    );
  }
}
