import 'dart:convert';

import '../../../avatar/domain/models/avatar_config.dart';

class UserProfile {
  final String id;
  final String name;
  final int age;
  final String gender;
  final String? stateId;
  final String state;
  final String? municipalityId;
  final String municipality;
  final String? schoolId;
  final int? pendingSchoolSuggestionId;
  final String school;
  final String? pendingSchoolName;

  /// Último estado conocido de la sugerencia de escuela en el panel
  /// (`pending`, `rejected`, `approved`). Se persiste para no reenviar una
  /// sugerencia rechazada aunque en ese momento no haya red.
  final String? pendingSchoolStatus;
  final bool speaksLanguages;
  final List<String> languageIds;
  final List<String> languagesList;

  /// Variante elegida por lengua/idioma, en el mismo orden que
  /// [languagesList] (null = sin variante). Vive en la tabla relacional
  /// `user_languages.variant`; aquí es solo la vista para la UI/sync.
  final List<String?> languageVariants;
  final AvatarConfig avatarConfig;
  final DateTime createdAt;

  UserProfile({
    required this.id,
    required this.name,
    required this.age,
    required this.gender,
    this.stateId,
    required this.state,
    this.municipalityId,
    required this.municipality,
    this.schoolId,
    this.pendingSchoolSuggestionId,
    required this.school,
    this.pendingSchoolName,
    this.pendingSchoolStatus,
    required this.speaksLanguages,
    this.languageIds = const [],
    required this.languagesList,
    this.languageVariants = const [],
    required this.avatarConfig,
    required this.createdAt,
  });

  UserProfile copyWith({
    String? name,
    int? age,
    String? gender,
    String? stateId,
    String? state,
    String? municipalityId,
    String? municipality,
    String? schoolId,
    int? pendingSchoolSuggestionId,
    String? school,
    String? pendingSchoolName,
    String? pendingSchoolStatus,
    bool? speaksLanguages,
    List<String>? languageIds,
    List<String>? languagesList,
    List<String?>? languageVariants,
    AvatarConfig? avatarConfig,
  }) {
    return UserProfile(
      id: id,
      name: name ?? this.name,
      age: age ?? this.age,
      gender: gender ?? this.gender,
      stateId: stateId ?? this.stateId,
      state: state ?? this.state,
      municipalityId: municipalityId ?? this.municipalityId,
      municipality: municipality ?? this.municipality,
      schoolId: schoolId ?? this.schoolId,
      pendingSchoolSuggestionId:
          pendingSchoolSuggestionId ?? this.pendingSchoolSuggestionId,
      school: school ?? this.school,
      pendingSchoolName: pendingSchoolName ?? this.pendingSchoolName,
      pendingSchoolStatus: pendingSchoolStatus ?? this.pendingSchoolStatus,
      speaksLanguages: speaksLanguages ?? this.speaksLanguages,
      languageIds: languageIds ?? this.languageIds,
      languagesList: languagesList ?? this.languagesList,
      languageVariants: languageVariants ?? this.languageVariants,
      avatarConfig: avatarConfig ?? this.avatarConfig,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'age': age,
      'gender': gender,
      'school_id': schoolId,
      // La procedencia se persiste: al releer el perfil (reinicio de la
      // app o del test) no depende de resolverla desde la escuela o la
      // sugerencia pendiente, que puede no existir ya.
      'state_id': stateId,
      'municipality_id': municipalityId,
      'pending_school_suggestion_id': pendingSchoolSuggestionId,
      'pending_school_name': pendingSchoolName,
      'pending_school_status': pendingSchoolStatus,
      'speaks_languages': speaksLanguages ? 1 : 0,
      'languages_list': languagesList.join(','),
      'avatar_config_json': avatarConfig.toJson(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    };
  }

  factory UserProfile.fromMap(
    Map<String, dynamic> map, {
    List<String> languageIds = const [],
    List<String?> languageVariants = const [],
  }) {
    final rawLanguages = map['languages_list']?.toString() ?? '';
    return UserProfile(
      id: map['id']?.toString() ?? '1',
      name: map['name']?.toString() ?? 'Aspirante',
      age: (map['age'] as num?)?.toInt() ?? 18,
      gender: map['gender']?.toString() ?? 'Otro',
      stateId: map['state_id']?.toString(),
      state: map['state']?.toString() ?? 'No especificado',
      municipalityId: map['municipality_id']?.toString(),
      municipality: map['municipality']?.toString() ?? 'No especificado',
      schoolId: map['school_id']?.toString(),
      pendingSchoolSuggestionId:
          (map['pending_school_suggestion_id'] as num?)?.toInt(),
      school: map['school']?.toString() ??
          map['pending_school_name']?.toString() ??
          'Pendiente de aprobación',
      pendingSchoolName: map['pending_school_name']?.toString(),
      pendingSchoolStatus: map['pending_school_status']?.toString(),
      speaksLanguages: map['speaks_languages'] == 1,
      languageIds: languageIds,
      languageVariants: languageVariants,
      languagesList: rawLanguages.isEmpty ? const [] : rawLanguages.split(','),
      avatarConfig: AvatarConfig.fromJson(
        _normalizeAvatarJson(map['avatar_config_json']),
      ),
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  static String _normalizeAvatarJson(dynamic value) {
    if (value == null) return '{}';
    if (value is String) return value;
    return jsonEncode(value);
  }
}
