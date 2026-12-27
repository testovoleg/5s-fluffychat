// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:flutter/material.dart';

class ProfileStatusDot extends StatelessWidget {
  final String? status;
  final bool announceStatus;

  const ProfileStatusDot({
    super.key,
    required this.status,
    this.announceStatus = false,
  });

  @override
  Widget build(BuildContext context) {
    final message = status?.trim() ?? '';
    if (message.isEmpty) return const SizedBox.shrink();

    final l10n = L10n.of(context);
    final color =
        {
          l10n.statusAtWork: Colors.green,
          l10n.statusLunch: Colors.orange,
          l10n.statusDayOff: Colors.blue,
          l10n.statusVacation: Colors.purpleAccent,
          l10n.statusSickLeave: Colors.red,
        }[message] ??
        Theme.of(context).colorScheme.onSurfaceVariant;

    return Icon(
      Icons.circle,
      color: color,
      size: 10,
      semanticLabel: announceStatus ? message : null,
    );
  }
}
