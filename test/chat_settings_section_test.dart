// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/pages/settings_chat/settings_chat.dart';
import 'package:fluffychat/utils/platform_infos.dart';
import 'package:fluffychat/widgets/settings_switch_list_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'chat preferences are an inline section using the existing settings',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        AppSettings.sendOnEnter.key: false,
        AppSettings.hideRoomsInSpaces.key: true,
      });
      await AppSettings.init(loadWebConfigFile: false);

      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Scaffold(body: SingleChildScrollView(child: SettingsChat())),
        ),
      );
      await tester.pumpAndSettle();

      final l10n = L10n.of(tester.element(find.byType(SettingsChat)));
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byType(AppBar), findsNothing);
      expect(find.text(l10n.chat), findsOneWidget);
      expect(find.text(l10n.customEmojisAndStickers), findsNothing);
      expect(find.text(l10n.calls), findsNothing);

      final tiles = tester.widgetList<SettingsSwitchListTile>(
        find.byType(SettingsSwitchListTile),
      );
      expect(tiles.map((tile) => tile.setting), [
        AppSettings.hideRedactedEvents,
        if (PlatformInfos.isMobile) AppSettings.autoplayImages,
        AppSettings.sendOnEnter,
        AppSettings.swipeRightToLeftToReply,
        AppSettings.showThumbnailsInTimeline,
      ]);
      expect(AppSettings.sendOnEnter.value, isFalse);
      await tester.tap(find.text(l10n.sendOnEnter));
      await tester.pumpAndSettle();
      expect(AppSettings.sendOnEnter.value, isTrue);
      expect(AppSettings.hideRoomsInSpaces.value, isTrue);
    },
  );
}
