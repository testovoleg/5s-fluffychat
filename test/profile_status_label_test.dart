// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/pages/chat_list/client_chooser_button.dart';
import 'package:fluffychat/widgets/adaptive_dialogs/user_dialog.dart';
import 'package:fluffychat/widgets/profile_status_dot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_linkify/flutter_linkify.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> showLabel(WidgetTester tester, String? status) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 150,
              child: ProfileStatusLabel(status: status),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'contact card places the indicator before the selectable status',
    (tester) async {
      Future<void> showCard(String status) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: TargetPlatform.windows),
            locale: const Locale('ru'),
            localizationsDelegates: L10n.localizationsDelegates,
            supportedLocales: L10n.supportedLocales,
            home: Scaffold(
              body: AlertDialog(
                content: SizedBox(
                  width: 200,
                  child: UserDialogStatus(status: status),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      final dot = find.byIcon(Icons.circle);
      final label = find.byType(SelectableLinkify);
      await showCard('На рабочем месте');
      expect(tester.widget<Icon>(dot).color, Colors.green);
      expect(tester.getTopRight(dot).dx, lessThan(tester.getTopLeft(label).dx));
      expect(tester.widget<SelectableLinkify>(label).text, 'На рабочем месте');
      await showCard('Обед');
      expect(tester.widget<Icon>(dot).color, Colors.orange);

      final custom = List.filled(
        15,
        'На встрече\nhttps://example.com',
      ).join('\n');
      await showCard(custom);
      expect(
        tester.widget<Icon>(dot).color,
        Theme.of(tester.element(dot)).colorScheme.onSurfaceVariant,
      );
      expect(tester.widget<SelectableLinkify>(label).text, custom);
      expect(tester.widget<SelectableLinkify>(label).onOpen, isNotNull);
      expect(tester.getSize(label).height, greaterThan(200));
      expect(tester.getSize(find.byType(UserDialogStatus)).height, 200);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('avatar updates its color and removes the dot for no status', (
    tester,
  ) async {
    Future<void> showDot(String? status) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Center(
            child: ProfileStatusDot(status: status, announceStatus: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await showDot(null);
    final dot = find.byIcon(Icons.circle);
    expect(dot, findsNothing);
    await showDot('На рабочем месте');
    expect(tester.widget<Icon>(dot).color, Colors.green);
    expect(tester.getSize(dot), const Size.square(10));
    await showDot('Больничный');
    expect(tester.widget<Icon>(dot).color, Colors.red);
    expect(tester.widget<Icon>(dot).semanticLabel, 'Больничный');
    await showDot('На встрече');
    expect(
      tester.widget<Icon>(dot).color,
      Theme.of(tester.element(dot)).colorScheme.onSurfaceVariant,
    );
    await showDot(' ');
    expect(dot, findsNothing);
  });

  testWidgets('missing or cleared status keeps the edit action', (
    tester,
  ) async {
    for (final status in [null, '', '  ']) {
      await showLabel(tester, status);
      expect(find.text('Задать статус'), findsOneWidget);
      expect(find.byIcon(Icons.circle), findsNothing);
    }
  });

  testWidgets('each preset shows the saved text and its color', (tester) async {
    const presets = {
      'На рабочем месте': Colors.green,
      'Обед': Colors.orange,
      'Выходной': Colors.blue,
      'Отпуск': Colors.purpleAccent,
      'Больничный': Colors.red,
    };
    for (final entry in presets.entries) {
      await showLabel(tester, entry.key);
      expect(find.text(entry.key), findsOneWidget);
      expect(find.text('Задать статус'), findsNothing);
      expect(tester.widget<Icon>(find.byIcon(Icons.circle)).color, entry.value);
    }
  });

  testWidgets('custom status uses one line and preserves the full tooltip', (
    tester,
  ) async {
    const message = 'На встрече до 15:00\nПосле встречи перезвоню';
    await showLabel(tester, message);
    final label = tester.widget<Text>(find.text(message.replaceAll('\n', ' ')));
    expect(label.maxLines, 1);
    expect(label.overflow, TextOverflow.ellipsis);
    expect(find.byTooltip(message), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
