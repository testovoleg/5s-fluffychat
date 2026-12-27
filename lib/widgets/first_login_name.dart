// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:matrix/matrix.dart';

/// Keep the requested route (including QR invitations) intact while the
/// current account completes its profile.
class FirstLoginName extends StatefulWidget {
  final Client client;
  final Widget child;

  FirstLoginName({required this.client, required this.child})
    : super(key: ValueKey((client, client.userID)));

  @override
  State<FirstLoginName> createState() => _FirstLoginNameState();
}

enum _Step { checking, failed, enterName, ready }

class _FirstLoginNameState extends State<FirstLoginName> {
  static const _confirmation = 'ru.5systems.chat.display_name';
  final _name = TextEditingController();
  late final Client _client = widget.client;
  late final String _userId = _client.userID!;
  _Step _step = _Step.checking;
  bool _saving = false;
  bool _saveFailed = false;

  @override
  void initState() {
    super.initState();
    _checkProfile();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _active => mounted && _client.userID == _userId;

  bool _needsName(String? value) {
    final name = value?.trim().toLowerCase() ?? '';
    return name.isEmpty ||
        name == _userId.localpart?.toLowerCase() ||
        name == _userId.toLowerCase();
  }

  Future<void> _checkProfile() async {
    try {
      await _client.accountDataLoading;
      if (_client.prevBatch == null) await _client.firstSyncReceived;
      if (!_active) return;
      if (_client.accountData[_confirmation]?.content['confirmed'] == true) {
        setState(() => _step = _Step.ready);
        return;
      }

      // The convenience profile getter also returns an empty name on errors.
      String? name;
      try {
        final profile = await _client
            .getProfileField(_userId, 'displayname')
            .timeout(const Duration(seconds: 15));
        name = profile['displayname'] as String?;
      } on MatrixException catch (e) {
        if (e.error != MatrixError.M_NOT_FOUND) rethrow;
      }
      if (!_active) return;
      setState(() => _step = _needsName(name) ? _Step.enterName : _Step.ready);
    } catch (error, stack) {
      Logs().w('Could not check the account name', error, stack);
      if (_active) setState(() => _step = _Step.failed);
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty || _saving || !_active) return;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      await _client
          .setProfileField(_userId, 'displayname', {'displayname': name})
          .timeout(const Duration(seconds: 30));
      if (!_active) return;
      // A user can deliberately confirm a name identical to their login.
      await _client
          .setAccountData(_userId, _confirmation, {'confirmed': true})
          .timeout(const Duration(seconds: 15));
    } catch (error, stack) {
      Logs().w('Could not save the account name', error, stack);
      if (!_active) return;
      setState(() {
        _saving = false;
        _saveFailed = true;
      });
      return;
    }
    if (!_active) return;
    try {
      await _client.database.markUserProfileAsOutdated(_userId);
    } catch (error, stack) {
      Logs().w('Could not invalidate the profile cache', error, stack);
    }
    if (_active) setState(() => _step = _Step.ready);
  }

  @override
  Widget build(BuildContext context) {
    if (_step == _Step.ready) return widget.child;
    final l10n = L10n.of(context);
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: theme.colorScheme.surfaceContainerLow,
        resizeToAvoidBottomInset: false,
        body: SafeArea(
          child: switch (_step) {
            _Step.checking => const Center(
              child: CircularProgressIndicator.adaptive(),
            ),
            _Step.failed => AlertDialog(
              content: Text(l10n.nameCheckFailed),
              actions: [
                FilledButton(
                  onPressed: () {
                    setState(() => _step = _Step.checking);
                    _checkProfile();
                  },
                  child: Text(l10n.tryAgain),
                ),
              ],
            ),
            _Step.enterName => AlertDialog(
              scrollable: true,
              icon: Center(
                child: Image.asset(
                  'assets/logo/mini/logo_mini.png',
                  width: 56,
                  height: 56,
                ),
              ),
              title: Text(l10n.firstLoginWelcome, textAlign: TextAlign.center),
              content: SizedBox(
                width: 360,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l10n.firstLoginNameHelp),
                    const SizedBox(height: 20),
                    TextField(
                      autofocus: true,
                      controller: _name,
                      readOnly: _saving,
                      textCapitalization: TextCapitalization.words,
                      autofillHints: const [AutofillHints.name],
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: l10n.firstLoginNameLabel,
                        hintText: l10n.firstLoginNameExample,
                        border: const OutlineInputBorder(),
                        errorMaxLines: 3,
                        errorText: _saveFailed ? l10n.nameSaveFailed : null,
                      ),
                      onChanged: (_) => setState(() => _saveFailed = false),
                      onSubmitted: (_) => _save(),
                    ),
                  ],
                ),
              ),
              actions: [
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: _saving || _name.text.trim().isEmpty
                        ? null
                        : _save,
                    child: _saving
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(l10n.save),
                  ),
                ),
              ],
            ),
            _Step.ready => widget.child,
          },
        ),
      ),
    );
  }
}
