// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/pages/chat_list/status_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const labels = [
    'Нет',
    'На рабочем месте',
    'Обед',
    'Выходной',
    'Отпуск',
    'Больничный',
    'Другое (напишите)',
  ];

  String? result;

  Future<void> open(WidgetTester tester, String current) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ru'),
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: Scaffold(),
      ),
    );
    await tester.pumpAndSettle();
    result = 'pending';
    showDialog<String>(
      context: tester.element(find.byType(Scaffold)),
      builder: (_) => StatusDialog(currentStatus: current),
    ).then<void>((value) {
      result = value;
    });
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    final target = find.text(text);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('status dots match the profile and keep all labels aligned', (
    tester,
  ) async {
    await open(tester, 'Выходной');
    final dots = find.byIcon(Icons.circle);
    final neutral = Theme.of(
      tester.element(find.byType(StatusDialog)),
    ).colorScheme.onSurfaceVariant;
    expect(
      tester.widgetList<Icon>(dots).map((icon) => icon.color),
      orderedEquals([
        Colors.green,
        Colors.orange,
        Colors.blue,
        Colors.purpleAccent,
        Colors.red,
        neutral,
      ]),
    );
    final start = tester.getTopLeft(find.text(labels.first)).dx;
    for (var i = 1; i < labels.length; i++) {
      final label = find.text(labels[i]);
      final dot = dots.at(i - 1);
      expect(tester.getTopLeft(label).dx, start);
      expect(tester.getTopRight(dot).dx, lessThan(start));
      expect(tester.getCenter(dot).dy, closeTo(tester.getCenter(label).dy, 1));
    }
    await tester.tap(dots.at(1));
    await tester.pumpAndSettle();
    await tap(tester, 'Сохранить');
    expect(result, 'Обед');
  });

  testWidgets('seven options in order and preset values round-trip', (
    tester,
  ) async {
    for (final label in labels.skip(1).take(5)) {
      await open(tester, '');
      final positions = labels
          .map((s) => tester.getCenter(find.text(s)).dy)
          .toList();
      expect(positions, orderedEquals(positions.toList()..sort()));
      await tap(tester, label);
      expect(find.byType(TextFormField), findsNothing);
      await tap(tester, 'Сохранить');
      expect(result, label);
      await open(tester, label);
      await tap(tester, 'Сохранить');
      expect(result, label);
    }
  });

  testWidgets('none clears the status and cancel leaves it alone', (
    tester,
  ) async {
    await open(tester, 'Отпуск');
    await tap(tester, 'Нет');
    await tap(tester, 'Сохранить');
    expect(result, '');
    await open(tester, 'Обед');
    await tap(tester, 'Выходной');
    await tap(tester, 'Отмена');
    expect(result, isNull);
  });

  testWidgets('custom text is editable, preserved and cannot be blank', (
    tester,
  ) async {
    await open(tester, 'На встрече');
    final field = find.byType(TextFormField);
    expect(find.text('На встрече'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).maxLength, 255);
    await tester.enterText(field, '   ');
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.enterText(field, '  На выезде  ');
    await tap(tester, 'Обед');
    await tap(tester, labels.last);
    expect(find.text('  На выезде  '), findsOneWidget);
    await tap(tester, 'Сохранить');
    expect(result, 'На выезде');
  });
}
