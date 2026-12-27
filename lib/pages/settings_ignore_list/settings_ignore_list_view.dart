// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/utils/sender_mute.dart';
import 'package:fluffychat/widgets/future_loading_dialog.dart';
import 'package:fluffychat/widgets/layouts/max_width_body.dart';
import 'package:flutter/material.dart';

import '../../widgets/matrix.dart';
import 'settings_ignore_list.dart';

class SettingsIgnoreListView extends StatelessWidget {
  final SettingsIgnoreListController controller;

  const SettingsIgnoreListView(this.controller, {super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final client = Matrix.of(context).client;
    return Scaffold(
      appBar: AppBar(
        leading: const Center(child: BackButton()),
        title: Text(L10n.of(context).mutedUsers),
      ),
      body: MaxWidthBody(
        withScrolling: false,
        child: StreamBuilder(
          stream: client.onSync.stream.where(
            (syncUpdate) =>
                syncUpdate.accountData?.any(
                  (accountData) => accountData.type == 'm.push_rules',
                ) ??
                false,
          ),
          builder: (context, asyncSnapshot) {
            if (client.prevBatch == null) {
              return const Center(child: CircularProgressIndicator.adaptive());
            }
            final muted = SenderMute.users(client);
            return Column(
              mainAxisSize: .min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    mainAxisSize: .min,
                    children: [
                      TextField(
                        controller: controller.controller,
                        autocorrect: false,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => controller.muteUser(),
                        decoration: InputDecoration(
                          errorText: controller.errorText,
                          hintText: '@name:m.5systems.ru',
                          floatingLabelBehavior: FloatingLabelBehavior.always,
                          labelText: L10n.of(context).userToMute,
                          suffixIcon: IconButton(
                            tooltip: L10n.of(context).mute,
                            icon: const Icon(Icons.add),
                            onPressed: controller.muteUser,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        L10n.of(context).senderMuteDescription,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                Divider(color: theme.dividerColor),
                Expanded(
                  child: ListView.builder(
                    itemCount: muted.length,
                    itemBuilder: (c, i) => ListTile(
                      title: Text(muted[i]),
                      trailing: IconButton(
                        tooltip: L10n.of(context).unmuteUser,
                        icon: const Icon(Icons.notifications_active_outlined),
                        onPressed: () => showFutureLoadingDialog(
                          context: context,
                          future: () => SenderMute.set(client, muted[i], false),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
