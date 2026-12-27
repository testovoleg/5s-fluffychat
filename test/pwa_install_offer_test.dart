// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/utils/pwa_installer.dart';
import 'package:fluffychat/widgets/pwa_install_offer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Only offer installation when available, keep settings on dismissal',
    (tester) async {
      PwaInstaller.init();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: const Scaffold(
            body: SizedBox(width: 242, child: PwaInstallOffer()),
          ),
        ),
      );
      const title = 'Установить приложение';
      expect(find.text(title), findsNothing);
      PwaInstaller.canInstall.value = true;
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      PwaInstaller.canInstall.value = false;
      await tester.pumpAndSettle();
      expect(find.text(title), findsNothing);
      PwaInstaller.canInstall.value = true;
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      expect(find.text(title), findsNothing);
      expect(PwaInstaller.canInstall.value, isTrue);
      PwaInstaller.canInstall.value = false;
      PwaInstaller.canInstall.value = true;
      await tester.pumpAndSettle();
      expect(find.text(title), findsNothing);
    },
  );
}
