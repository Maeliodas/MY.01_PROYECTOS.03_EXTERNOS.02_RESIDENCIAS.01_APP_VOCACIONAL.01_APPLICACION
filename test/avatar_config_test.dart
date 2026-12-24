import 'dart:convert';

import 'package:app_vocacional/features/avatar/domain/models/avatar_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AvatarConfig', () {
    test('solo serializa baseAvatarId y avatarPath', () {
      const config = AvatarConfig(
        baseAvatarId: 'avatar_02',
        avatarPath: 'assets/avatars/avatar_02.png',
      );
      final map = jsonDecode(config.toJson()) as Map<String, dynamic>;
      expect(map, {
        'baseAvatarId': 'avatar_02',
        'avatarPath': 'assets/avatars/avatar_02.png',
      });
      for (final removed in const [
        'hairStyle',
        'hairColor',
        'outfit',
        'accessory',
        'skinTone',
      ]) {
        expect(map.containsKey(removed), isFalse);
      }
    });

    test('JSON viejo con personalización sigue cargando', () {
      const legacy = '{"baseAvatarId":"avatar_03",'
          '"avatarPath":"assets/avatars/avatar_03.png",'
          '"hairStyle":"braids","hairColor":"brown","outfit":"formal",'
          '"accessory":"glasses","skinTone":"dark"}';
      final config = AvatarConfig.fromJson(legacy);
      expect(config.baseAvatarId, 'avatar_03');
      expect(config.avatarPath, 'assets/avatars/avatar_03.png');
      // Al volver a guardar, el JSON viejo queda normalizado.
      expect(
        jsonDecode(config.toJson()),
        {
          'baseAvatarId': 'avatar_03',
          'avatarPath': 'assets/avatars/avatar_03.png',
        },
      );
    });

    test('JSON vacío o mapa incompleto usa los valores iniciales', () {
      expect(AvatarConfig.fromJson('').baseAvatarId, 'avatar_01');
      final partial = AvatarConfig.fromMap({'avatarPath': 'x.png'});
      expect(partial.baseAvatarId, 'avatar_01');
      expect(partial.avatarPath, 'x.png');
    });
  });
}
