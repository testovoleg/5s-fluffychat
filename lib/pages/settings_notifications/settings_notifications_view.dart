// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/config/themes.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/pages/settings_notifications/push_rule_extensions.dart';
import 'package:fluffychat/utils/background_push.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:fluffychat/utils/push_helper.dart';
import 'package:fluffychat/utils/sender_mute.dart';
import 'package:fluffychat/widgets/layouts/max_width_body.dart';
import 'package:fluffychat/widgets/settings_switch_list_tile.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:matrix/matrix.dart';
import 'package:unifiedpush/unifiedpush.dart';
import 'package:unifiedpush_ui/unifiedpush_ui.dart';

import '../../widgets/matrix.dart';
import 'settings_notifications.dart';

class SettingsNotificationsView extends StatelessWidget {
  final SettingsNotificationsController controller;

  const SettingsNotificationsView(this.controller, {super.key});

  @override
  Widget build(BuildContext context) {
    final pushService = Matrix.of(context).backgroundPush;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !FluffyThemes.isColumnMode(context),
        centerTitle: FluffyThemes.isColumnMode(context),
        title: Text(L10n.of(context).notifications),
      ),
      body: MaxWidthBody(
        child: StreamBuilder(
          stream: Matrix.of(context).client.onSync.stream.where(
            (syncUpdate) =>
                syncUpdate.accountData?.any(
                  (accountData) => accountData.type == 'm.push_rules',
                ) ??
                false,
          ),
          builder: (BuildContext context, _) {
            final client = Matrix.of(context).client;
            final pushRules = client.globalPushRules;
            final masterRule = pushRules?.override
                ?.where((rule) => rule.ruleId == '.m.rule.master')
                .firstOrNull;
            final generalRules = pushRules?.override?.where(
              (rule) =>
                  SenderMute.sender(rule) == null &&
                  rule.ruleId != '.m.rule.master' &&
                  rule.ruleId != '.m.rule.is_room_mention' &&
                  rule.ruleId != '.m.rule.roomnotif' &&
                  rule.ruleId != '.m.rule.room.server_acl' &&
                  rule.ruleId != '.m.rule.room_server_acl' &&
                  rule.ruleId != '.m.rule.suppress_edits',
            );
            final pushCategories = [
              if (generalRules != null && generalRules.isNotEmpty)
                (rules: generalRules, kind: PushRuleKind.override),
              if (pushRules?.content?.isNotEmpty ?? false)
                (rules: pushRules?.content ?? [], kind: PushRuleKind.content),
              if (pushRules?.sender?.isNotEmpty ?? false)
                (rules: pushRules?.sender ?? [], kind: PushRuleKind.sender),
            ];

            Widget ruleTile(PushRuleKind kind, PushRule rule) => ListTile(
              title: Text(rule.getPushRuleName(L10n.of(context))),
              subtitle: Text(rule.getPushRuleDescription(L10n.of(context))),
              trailing: Switch.adaptive(
                value: rule.enabled,
                onChanged: controller.isLoading
                    ? null
                    : rule.ruleId != '.m.rule.master' &&
                          Matrix.of(context).client.allPushNotificationsMuted
                    ? null
                    : (_) => controller.togglePushRule(kind, rule),
              ),
            );

            final theme = Theme.of(context);
            final lastReceivedPush =
                lastReceivedPushNotification[Matrix.of(
                  context,
                ).client.clientName];
            return SelectionArea(
              child: Column(
                children: [
                  if (masterRule != null)
                    ruleTile(PushRuleKind.override, masterRule),
                  if (kDebugMode && lastReceivedPush != null)
                    ListTile(
                      title: Text('Last received push notification'),
                      subtitle: Text(lastReceivedPush.toIso8601String()),
                    ),
                  if (kIsWeb)
                    SettingsSwitchListTile.adaptive(
                      title: L10n.of(context).playSoundOnNotification,
                      setting: AppSettings.webNotificationSound,
                    ),
                  ListTile(
                    trailing: const Icon(Icons.chevron_right_outlined),
                    title: Text(L10n.of(context).mutedUsers),
                    subtitle: Text(
                      L10n.of(
                        context,
                      ).mutedUsersCount(SenderMute.users(client).length),
                    ),
                    onTap: () =>
                        context.go('/rooms/settings/notifications/muted-users'),
                  ),
                  if (pushRules != null)
                    for (final category in pushCategories) ...[
                      if (category.kind != PushRuleKind.override)
                        ListTile(
                          title: Text(
                            category.kind.localized(L10n.of(context)),
                            style: TextStyle(
                              color: theme.colorScheme.secondary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      for (final rule in category.rules)
                        ruleTile(category.kind, rule),
                      if (category != pushCategories.last ||
                          PlatformInfos.isAndroid)
                        Divider(color: theme.dividerColor),
                    ],
                  if (PlatformInfos.isAndroid)
                    FutureBuilder(
                      future: UnifiedPush.getDistributors(),
                      builder: (context, snapshot) {
                        final distributors = snapshot.data;
                        if (distributors == null || distributors.isEmpty) {
                          if (pushService?.firebaseEnabled == true &&
                              pushService?.fcmToken == null) {
                            return ListTile(
                              title: Text(
                                L10n.of(
                                  context,
                                ).unableToRegisterDeviceForFirebase,
                              ),
                              leading: Icon(
                                Icons.close,
                                color: theme.colorScheme.error,
                              ),
                            );
                          }
                          return SizedBox.shrink();
                        }
                        return ListTile(
                          title: Text(L10n.of(context).unifiedPushDistributors),
                          leading: Icon(Icons.info_outlined),
                          subtitle: SelectableText(distributors.join(', ')),
                          trailing: distributors.length >= 2
                              ? IconButton(
                                  onPressed: () => UnifiedPushUi(
                                    context: context,
                                    instances: ['default'],
                                    unifiedPushFunctions: UPFunctions(),
                                    showNoDistribDialog: false,
                                    onNoDistribDialogDismissed:
                                        () {}, // TODO: Implement me
                                  ).registerAppWithDialog(),
                                  icon: Icon(Icons.edit_outlined),
                                  style: IconButton.styleFrom(
                                    backgroundColor:
                                        theme.colorScheme.primaryContainer,
                                    foregroundColor:
                                        theme.colorScheme.onPrimaryContainer,
                                  ),
                                )
                              : null,
                        );
                      },
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
