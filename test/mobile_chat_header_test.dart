// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/pages/chat_list/chat_list_toolbar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> showHeader(
    WidgetTester tester,
    Size size, {
    EdgeInsets insets = EdgeInsets.zero,
    double textScale = 1,
    bool searching = false,
    VoidCallback? onProfile,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.iOS),
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            padding: insets,
            viewPadding: insets,
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: SafeArea(
              bottom: false,
              child: Row(
                children: [
                  const SizedBox(width: 54),
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        ChatListToolbar(
                          profileButton: searching
                              ? null
                              : IconButton(
                                  onPressed: onProfile ?? () {},
                                  icon: const Icon(Icons.person),
                                ),
                          searchBuilder: (suffix) => TextField(
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.menu),
                              hintText: 'Поиск',
                              suffixIcon: suffix,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                        const SliverToBoxAdapter(child: SizedBox(height: 1400)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final width in [320.0, 393.0, 430.0]) {
    testWidgets(
      'Mobile toolbar fits at width $width and stays visible on scroll',
      (tester) async {
        var opened = false;
        await showHeader(
          tester,
          Size(width, 852),
          insets: const EdgeInsets.only(top: 59),
          textScale: width == 320 ? 1.5 : 1,
          onProfile: () => opened = true,
        );
        final field = tester.getRect(find.byType(TextField));
        final profile = tester.getRect(find.byType(IconButton));
        expect(field.top, greaterThanOrEqualTo(59));
        expect(field.left, greaterThanOrEqualTo(54));
        expect(field.right, lessThan(profile.left));
        expect(profile.right, lessThanOrEqualTo(width));
        expect(profile.size, const Size.square(48));
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(tester.getRect(find.byType(TextField)), field);
        await tester.tap(find.byIcon(Icons.person));
        expect(opened, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Landscape leaves room for the notch and hides the toolbar on scroll',
    (tester) async {
      await showHeader(
        tester,
        const Size(740, 360),
        insets: const EdgeInsets.symmetric(horizontal: 44),
      );
      expect(
        tester.getTopLeft(find.byType(TextField)).dx,
        greaterThanOrEqualTo(44 + 54),
      );
      expect(
        tester.getTopRight(find.byType(IconButton)).dx,
        lessThanOrEqualTo(740 - 44),
      );
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.person).hitTestable(), findsNothing);
    },
  );

  testWidgets('Search reuses the profile space when active', (tester) async {
    const size = Size(375, 812);
    await showHeader(tester, size);
    final initial = tester.getSize(find.byType(TextField)).width;
    await showHeader(tester, size, searching: true);
    expect(find.byIcon(Icons.person), findsNothing);
    expect(tester.getSize(find.byType(TextField)).width, greaterThan(initial));
  });

  testWidgets('Desktop keeps profile in the field', (tester) async {
    await showHeader(tester, const Size(1200, 800));
    expect(
      find.descendant(
        of: find.byType(TextField),
        matching: find.byIcon(Icons.person),
      ),
      findsOneWidget,
    );
  });
}
