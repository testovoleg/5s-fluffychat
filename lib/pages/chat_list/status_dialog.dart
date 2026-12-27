// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/widgets/profile_status_dot.dart';
import 'package:flutter/material.dart';

enum _Status { none, atWork, lunch, dayOff, vacation, sickLeave, other }

class StatusDialog extends StatefulWidget {
  final String currentStatus;

  const StatusDialog({super.key, required this.currentStatus});

  @override
  State<StatusDialog> createState() => _StatusDialogState();
}

class _StatusDialogState extends State<StatusDialog> {
  _Status? _selection;
  String _custom = '';

  Map<_Status, String> get _presets {
    final l10n = L10n.of(context);
    return {
      _Status.atWork: l10n.statusAtWork,
      _Status.lunch: l10n.statusLunch,
      _Status.dayOff: l10n.statusDayOff,
      _Status.vacation: l10n.statusVacation,
      _Status.sickLeave: l10n.statusSickLeave,
    };
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_selection != null) return;
    final current = widget.currentStatus.trim();
    if (current.isEmpty) {
      _selection = _Status.none;
      return;
    }
    final presets = _presets;
    _selection = presets.keys.firstWhere(
      (key) => presets[key] == current,
      orElse: () => _Status.other,
    );
    if (_selection == _Status.other) _custom = current;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final options = {
      _Status.none: l10n.no,
      ..._presets,
      _Status.other: l10n.statusOther,
    };
    final value = switch (_selection!) {
      _Status.none => '',
      _Status.other => _custom.trim(),
      _ => options[_selection]!,
    };

    return AlertDialog(
      title: Text(l10n.setStatus),
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioGroup<_Status>(
              groupValue: _selection,
              onChanged: (choice) {
                if (choice != null) setState(() => _selection = choice);
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final option in options.entries)
                    RadioListTile<_Status>(
                      value: option.key,
                      title: Row(
                        children: [
                          SizedBox(
                            width: 10,
                            child: ProfileStatusDot(
                              status: option.key == _Status.none
                                  ? null
                                  : option.value,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(option.value)),
                        ],
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ),
            if (_selection == _Status.other)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: TextFormField(
                  initialValue: _custom,
                  autofocus: true,
                  minLines: 1,
                  maxLines: 6,
                  maxLength: 255,
                  decoration: InputDecoration(
                    hintText: l10n.statusCustomHint,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (text) => setState(() => _custom = text),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _selection == _Status.other && value.isEmpty
              ? null
              : () => Navigator.of(context).pop(value),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
