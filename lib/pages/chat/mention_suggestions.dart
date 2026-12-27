// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:flutter/widgets.dart';
import 'package:matrix/matrix.dart';

/// One loader per composer so consecutive keystrokes share the member request.
class MentionSuggestions {
  static final _pattern = RegExp(
    r"(?:^|\s)@([\p{L}\p{M}\p{N}_.'’-]+(?: +[\p{L}\p{M}\p{N}_.'’-]+)*|)$",
    unicode: true,
  );

  static String? query(String beforeCursor) =>
      _pattern.firstMatch(beforeCursor)?[1];

  final autocompleteKey = GlobalKey();

  /// A first Enter completes the highlighted person, leaving the draft intact.
  /// Let Flutter handle the highlighted index and dismissal with Escape.
  bool completeOnEnter(TextEditingController controller) {
    final value = controller.value;
    final cursor = value.selection;
    if (!cursor.isValid ||
        !cursor.isCollapsed ||
        query(value.text.substring(0, cursor.start)) == null) {
      return false;
    }
    // Never commit an unfinished name while participants are loading.
    if (_loading != null || !value.composing.isCollapsed) return true;
    if (autocompleteKey.currentState == null) return false;
    RawAutocomplete.onFieldSubmitted<Map<String, String?>>(autocompleteKey);
    return controller.text != value.text;
  }

  Room? _loadingRoom;
  Future<List<User>>? _loading;

  Future<List<User>> _participants(Room room) async {
    const joined = [Membership.join];
    if (room.participantListComplete) return room.getParticipants(joined);
    final request = identical(_loadingRoom, room) && _loading != null
        ? _loading!
        : room.requestParticipants(joined, true, true);
    _loadingRoom = room;
    _loading = request;
    try {
      return await request;
    } catch (error, stack) {
      Logs().w('Could not load mention suggestions', error, stack);
      return room.getParticipants(joined);
    } finally {
      if (_loading == request) {
        _loadingRoom = null;
        _loading = null;
      }
    }
  }

  static String _normalize(String text) =>
      text.toLowerCase().replaceAll('ё', 'е');

  Future<List<Map<String, String?>>> options(
    Room room,
    String query,
    String prefix,
    String suffix,
  ) async {
    // Autocomplete re-reads the selected option after every edit. Its text
    // must stay independent of later changes to the composer.
    final context = {
      'prefix': prefix,
      'suffix': suffix.startsWith(' ') ? suffix.substring(1) : suffix,
    };
    final me = room.client.userID;
    final search = _normalize(query);
    final nameSeparator = RegExp(r'[\s–—-]+');
    final words = search.split(RegExp(r' +'));
    final users = await _participants(room);
    final matches = <Map<String, String?>>[];
    for (final user in users) {
      if (user.id == me || user.membership != Membership.join) continue;
      final name = user.displayName?.trim() ?? '';
      if (search.isNotEmpty) {
        final normalized = _normalize(name);
        final parts = [normalized, ...normalized.split(nameSeparator)];
        if (!words.every(
          (word) => parts.any((part) => part.startsWith(word)),
        )) {
          continue;
        }
      }
      matches.add({
        'type': 'user',
        'mxid': user.id,
        ...context,
        'displayname': name,
        'avatar_url': user.avatarUrl?.toString(),
      });
    }
    return matches;
  }
}
