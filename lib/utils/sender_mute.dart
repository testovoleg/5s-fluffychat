// SPDX-License-Identifier: AGPL-3.0-or-later

import 'dart:convert';

import 'package:matrix/matrix.dart';

/// Per-sender notification rules, independent of membership and message sync.
abstract final class SenderMute {
  static const _prefix = 'ru.5systems.mute.';

  static String ruleId(String userId) =>
      _prefix + base64Url.encode(utf8.encode(userId)).replaceAll('=', '');

  static PushCondition condition(String userId) =>
      PushCondition(kind: 'event_property_is', key: 'sender', value: userId);

  static String? sender(PushRule rule) {
    if (!rule.ruleId.startsWith(_prefix) || rule.actions.isNotEmpty) {
      return null;
    }
    final match = rule.conditions?.singleOrNull;
    final value = match?.value;
    if (match?.kind != 'event_property_is' ||
        match?.key != 'sender' ||
        value is! String ||
        rule.ruleId != ruleId(value)) {
      return null;
    }
    return value;
  }

  static bool isMuted(Client client, String userId) =>
      client.globalPushRules?.override?.any(
        (rule) => rule.enabled && sender(rule) == userId,
      ) ??
      false;

  static List<String> users(Client client) =>
      (client.globalPushRules?.override ?? const <PushRule>[])
          .where((rule) => rule.enabled)
          .map(sender)
          .whereType<String>()
          .toList()
        ..sort();

  static Future<void> set(Client client, String userId, bool muted) async {
    final id = ruleId(userId);
    if (!muted) {
      await client.deletePushRule(PushRuleKind.override, id);
      return;
    }
    // A sender rule has lower priority than mentions. Match the exact ID
    // before mention rules, including in encrypted rooms.
    final existing = client.globalPushRules?.override
        ?.where((rule) => rule.ruleId == id)
        .firstOrNull;
    if (existing != null) {
      if (!existing.enabled) {
        await client.setPushRuleEnabled(PushRuleKind.override, id, true);
      }
      return;
    }
    await client.setPushRule(
      PushRuleKind.override,
      id,
      [],
      conditions: [condition(userId)],
    );
  }
}
