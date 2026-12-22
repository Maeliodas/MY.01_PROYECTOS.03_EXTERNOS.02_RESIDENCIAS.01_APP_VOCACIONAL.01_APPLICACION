import 'package:app_vocacional/features/avatar/domain/models/avatar_config.dart';
import 'package:app_vocacional/features/profile/domain/entities/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

UserProfile _profile({String? stateId, String? municipalityId}) => UserProfile(
      id: '1',
      name: 'Ana',
      age: 18,
      gender: 'Femenino',
      stateId: stateId,
      state: 'Oaxaca',
      municipalityId: municipalityId,
      municipality: 'Tuxtepec',
      school: 'Escuela pendiente',
      speaksLanguages: false,
      languagesList: const [],
      avatarConfig: const AvatarConfig(
        baseAvatarId: 'avatar_01',
        avatarPath: 'assets/avatars/avatar_01.png',
      ),
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  group('UserProfile procedencia', () {
    test('toMap persiste state_id y municipality_id', () {
      final map = _profile(stateId: '20', municipalityId: '114').toMap();
      expect(map['state_id'], '20');
      expect(map['municipality_id'], '114');
    });

    test('fromMap recupera la procedencia persistida', () {
      final restored = UserProfile.fromMap({
        'id': '1',
        'name': 'Ana',
        'state_id': '20',
        'municipality_id': '114',
        'state': 'Oaxaca',
        'municipality': 'Tuxtepec',
      });
      expect(restored.stateId, '20');
      expect(restored.municipalityId, '114');
    });
  });
}
