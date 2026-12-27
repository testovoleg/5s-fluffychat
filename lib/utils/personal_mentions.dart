// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

// Escape the broadcast token before the Matrix SDK parses the message.
// Keep personal mentions, including a full @room:server user ID, intact.
String escapeRoomMention(String text) => text.replaceAll(
  RegExp(r'@room(?=$|\s|[.,!?:;…]+(?:\s|$)|@)'),
  '@\u200broom',
);

Map<String, Object?> personalMentionsOnly(Map<String, Object?> content) {
  final result = Map<String, Object?>.of(content);
  final mentions = result['m.mentions'];
  if (mentions is Map<String, Object?> && mentions.containsKey('room')) {
    result['m.mentions'] = Map<String, Object?>.of(mentions)..remove('room');
  }
  final body = result['body'];
  if (body is String) result['body'] = escapeRoomMention(body);
  final replacement = result['m.new_content'];
  if (replacement is Map<String, Object?>) {
    result['m.new_content'] = personalMentionsOnly(replacement);
  }
  return result;
}
