// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/utils/five_s_room.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matrix/matrix.dart';

class _Space extends Fake implements Room {
  _Space(this.name, {this.type, this.isSpace = true});

  @override
  final String name;
  final String? type;
  @override
  final bool isSpace;

  @override
  StrippedStateEvent? getState(String typeKey, [String stateKey = '']) {
    if (typeKey != '5s.internal' || stateKey.isNotEmpty || type == null) {
      return null;
    }
    return StrippedStateEvent(
      type: typeKey,
      stateKey: stateKey,
      senderId: '@chat-api:localhost',
      content: {'space_type': type},
    );
  }
}

class _AccountRooms extends Fake implements Client {
  @override
  final rooms = <Room>[];
}

void main() {
  test('space count includes only joined chats of this account', () {
    final client = _AccountRooms();
    final space = Room(id: '!team:localhost', client: client);
    space.states[EventTypes.RoomCreate] = {
      '': StrippedStateEvent(
        type: EventTypes.RoomCreate,
        stateKey: '',
        senderId: '@crm:localhost',
        content: {'type': 'm.space'},
      ),
    };
    final folder = Room(id: '!folder:localhost', client: client)
      ..states[EventTypes.RoomCreate] = space.states[EventTypes.RoomCreate]!;
    final files = Room(id: '!files:localhost', client: client);
    final invited = Room(
      id: '!invite:localhost',
      client: client,
      membership: Membership.invite,
    );
    client.rooms.addAll([
      space,
      folder,
      invited,
      Room(id: '!other:localhost', client: client),
    ]);
    space.states[EventTypes.SpaceChild] = {
      for (final roomId in [
        folder.id,
        files.id,
        invited.id,
        '!private:localhost',
      ])
        roomId: StrippedStateEvent(
          type: EventTypes.SpaceChild,
          stateKey: roomId,
          senderId: '@crm:localhost',
          content: {
            'via': ['localhost'],
          },
        ),
    };
    expect(space.joinedChatCount, 0);
    client.rooms.add(files);
    expect(space.joinedChatCount, 1);
    client.rooms.remove(files);
    expect(space.joinedChatCount, 0);
  });

  test('company metadata takes precedence over the space name', () {
    expect(_Space('Office', type: 'company').isCompanySpace, isTrue);
    expect(_Space('Компания', type: 'telegram').isCompanySpace, isFalse);
  });

  test('only the exact company name matches for untyped spaces', () {
    expect(_Space('Компания').isCompanySpace, isTrue);
    expect(_Space('  КОМПАНИЯ ').isCompanySpace, isTrue);
    for (final name in [
      'Telegram',
      'MAX',
      'ВКонтакте',
      'Avito',
      'Архив',
      'Компания 2',
      '',
    ]) {
      expect(_Space(name).isCompanySpace, isFalse, reason: name);
    }
  });

  test('a regular room cannot be a company space', () {
    expect(_Space('Компания', isSpace: false).isCompanySpace, isFalse);
    expect(
      _Space('Office', type: 'company', isSpace: false).isCompanySpace,
      isFalse,
    );
  });
}
