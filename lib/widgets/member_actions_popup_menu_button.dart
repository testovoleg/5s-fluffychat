// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart';

import 'adaptive_dialogs/user_dialog.dart';
import 'avatar.dart';

Future<void> showMemberActionsPopupMenu({
  required BuildContext context,
  required User user,
  void Function()? onMention,
}) async {
  Future<void> openProfile() => UserDialog.show(
    context: context,
    profile: Profile(
      userId: user.id,
      displayName: user.displayName,
      avatarUrl: user.avatarUrl,
    ),
    space: user.room.isSpace ? user.room : null,
  );

  // Only the message composer can insert a mention.
  if (onMention == null) return openProfile();

  final displayname = user.calcDisplayname();
  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;

  final button = context.findRenderObject() as RenderBox;

  final position = RelativeRect.fromRect(
    Rect.fromPoints(
      button.localToGlobal(const Offset(0, -65), ancestor: overlay),
      button.localToGlobal(
        button.size.bottomRight(Offset.zero) + const Offset(-50, 0),
        ancestor: overlay,
      ),
    ),
    Offset.zero & overlay.size,
  );

  final action = await showMenu<_MemberActions>(
    context: context,
    position: position,
    items: [
      PopupMenuItem(
        value: _MemberActions.info,
        child: Row(
          spacing: 12,
          children: [
            Avatar(name: displayname, size: 30, mxContent: user.avatarUrl),
            Flexible(
              child: Text(
                displayname,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      PopupMenuItem(
        value: _MemberActions.mention,
        child: Row(
          spacing: 18,
          children: [
            const Icon(Icons.alternate_email_outlined),
            Flexible(child: Text(L10n.of(context).mention)),
          ],
        ),
      ),
    ],
  );
  if (!context.mounted || action == null) return;

  switch (action) {
    case _MemberActions.info:
      await openProfile();
    case _MemberActions.mention:
      onMention();
  }
}

enum _MemberActions { info, mention }
