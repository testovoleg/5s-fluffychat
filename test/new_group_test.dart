// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/pages/new_group/new_group.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('new group has no type, visibility or directory controls', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: NewGroup(),
      ),
    );
    await tester.pumpAndSettle();
    final l10n = L10n.of(tester.element(find.byType(NewGroup)));
    expect(find.byType(SegmentedButton<CreateGroupType>), findsNothing);
    expect(find.byType(SwitchListTile), findsNothing);
    expect(find.text(l10n.groupName), findsOneWidget);
    expect(find.text(l10n.createGroupAndInviteUsers), findsOneWidget);
    expect(find.text(l10n.space), findsNothing);
    expect(find.text(l10n.groupIsPublic), findsNothing);
    expect(find.text(l10n.groupCanBeFoundViaSearch), findsNothing);
  });
}
