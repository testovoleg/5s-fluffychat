// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/utils/pwa_installer.dart';
import 'package:flutter/material.dart';

class PwaInstallOffer extends StatelessWidget {
  const PwaInstallOffer({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: PwaInstaller.showOffer,
      builder: (context, visible, _) {
        if (!visible) return const SizedBox.shrink();
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final l10n = L10n.of(context);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Material(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: colors.onPrimaryContainer,
                      alignment: AlignmentDirectional.centerStart,
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                    onPressed: PwaInstaller.promptInstall,
                    icon: Icon(
                      theme.platform == TargetPlatform.android
                          ? Icons.install_mobile_outlined
                          : Icons.install_desktop_outlined,
                    ),
                    label: Text(l10n.installApp),
                  ),
                ),
                IconButton(
                  tooltip: l10n.close,
                  color: colors.onPrimaryContainer,
                  onPressed: PwaInstaller.dismissOffer,
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
