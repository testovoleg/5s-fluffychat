// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/utils/sender_mute.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';

void main() {
  const id = '@a.sokolova:m.5systems.ru';

  test('sender mutes use an exact identifier and a URL-safe rule ID', () {
    expect(SenderMute.ruleId(id), matches(RegExp(r'^[a-zA-Z0-9._-]+$')));
    expect(
      SenderMute.ruleId(id),
      isNot(SenderMute.ruleId('@a.sokolova:other.ru')),
    );
    expect(SenderMute.condition(id).toJson(), {
      'kind': 'event_property_is',
      'key': 'sender',
      'value': id,
    });
  });

  test('only our silent override rules appear in the muted list', () {
    final rule = PushRule.fromJson({
      'rule_id': SenderMute.ruleId(id),
      'default': false,
      'enabled': true,
      'actions': [],
      'conditions': [SenderMute.condition(id).toJson()],
    });
    expect(SenderMute.sender(rule), id);
    rule.actions = ['notify'];
    expect(SenderMute.sender(rule), isNull);
    rule.actions = [];
    rule.ruleId = '.m.rule.master';
    expect(SenderMute.sender(rule), isNull);
  });
}
