// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swipe_to_action/swipe_to_action.dart';

void main() {
  testWidgets('resizing the conversation leaves no pending swipe updates', (
    tester,
  ) async {
    var replies = 0;
    for (final width in [393.0, 740.0, 320.0]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: MediaQueryData(size: Size(width, 600)),
            child: Align(
              alignment: Alignment.topLeft,
              child: Swipeable(
                key: const ValueKey('message'),
                direction: SwipeDirection.endToStart,
                onSwipe: (_) => replies++,
                child: SizedBox(width: width, height: 64),
              ),
            ),
          ),
        ),
      );
      expect(tester.binding.hasScheduledFrame, isFalse);
    }
    await tester.dragFrom(const Offset(280, 32), const Offset(-210, 0));
    await tester.pumpAndSettle();
    expect(replies, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
