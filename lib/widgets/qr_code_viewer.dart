// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:typed_data';

import 'package:fluffychat/config/app_config.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/utils/chat_invite.dart';
import 'package:fluffychat/utils/fluffy_share.dart';
import 'package:fluffychat/utils/matrix_sdk_extensions/matrix_file_extension.dart';
import 'package:fluffychat/widgets/future_loading_dialog.dart';
import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart';
import 'package:particles_network/particles_network.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import '../config/themes.dart';

Future<void> showQrCodeViewer(BuildContext context, String content) =>
    showDialog(
      context: context,
      builder: (context) => QrCodeViewer(content: content),
    );

class InviteQrCode extends StatelessWidget {
  const InviteQrCode(this.link, {this.color, super.key});

  final String link;
  final Color? color;

  static const _pngDecoration = PrettyQrDecoration(
    background: Colors.white,
    quietZone: PrettyQrQuietZone.standard,
    shape: PrettyQrSmoothSymbol(color: AppConfig.primaryColor, roundFactor: 1),
  );

  QrImage get _image => QrImage(
    QrCode.fromData(data: link, errorCorrectLevel: QrErrorCorrectLevel.M),
  );

  Future<Uint8List?> toPng() async {
    final png = await _image.toImageAsBytes(
      size: 512,
      decoration: _pngDecoration,
    );
    return png?.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) => PrettyQrView(
    qrImage: _image,
    decoration: PrettyQrDecoration(
      shape: PrettyQrSmoothSymbol(
        roundFactor: 1,
        color: color ?? Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}

class QrCodeViewer extends StatelessWidget {
  final String content;

  const QrCodeViewer({required this.content, super.key});

  Future<void> _save(BuildContext context, InviteQrCode code) async {
    final imageResult = await showFutureLoadingDialog(
      context: context,
      future: code.toPng,
    );
    final bytes = imageResult.result;
    if (bytes == null) return;
    if (!context.mounted) return;

    await MatrixImageFile(
      bytes: bytes,
      name: '5S_Chat_QR.png',
      mimeType: 'image/png',
    ).save(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final code = InviteQrCode(
      ChatInvite.url(content),
      color: theme.colorScheme.onSurface,
    );
    return Scaffold(
      backgroundColor: Colors.black.withAlpha(128),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        elevation: 0,
        leading: IconButton(
          style: IconButton.styleFrom(
            backgroundColor: Colors.black.withAlpha(128),
          ),
          icon: const Icon(Icons.close),
          onPressed: Navigator.of(context).pop,
          color: Colors.white,
          tooltip: L10n.of(context).close,
        ),
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            style: IconButton.styleFrom(
              backgroundColor: Colors.black.withAlpha(128),
            ),
            icon: Icon(Icons.adaptive.share_outlined),
            onPressed: () => FluffyShare.share(code.link, context),
            color: Colors.white,
            tooltip: L10n.of(context).share,
          ),
          const SizedBox(width: 8),
          IconButton(
            style: IconButton.styleFrom(
              backgroundColor: Colors.black.withAlpha(128),
            ),
            icon: const Icon(Icons.download_outlined),
            onPressed: () => _save(context, code),
            color: Colors.white,
            tooltip: L10n.of(context).downloadFile,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          if (!MediaQuery.disableAnimationsOf(context))
            ParticleNetwork(maxSpeed: 0.25),
          Center(
            child: Container(
              margin: const EdgeInsets.all(32.0),
              padding: const EdgeInsets.all(32.0),
              decoration: BoxDecoration(
                border: Border.all(
                  color: theme.colorScheme.onSurface,
                  width: 8,
                ),
                color: theme.colorScheme.surfaceBright,
                borderRadius: BorderRadius.circular(AppConfig.borderRadius),
              ),
              child: Column(
                mainAxisSize: .min,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: FluffyThemes.columnWidth,
                    ),
                    child: code,
                  ),
                  const SizedBox(height: 8.0),
                  SelectableText(
                    content,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: theme.colorScheme.onPrimaryContainer,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
