import 'dart:convert';

/// Avatar del aspirante: solo lo que la app realmente usa y muestra.
///
/// La personalización por piezas (peinado, ropa, accesorio, tono de piel…)
/// se retiró junto con su editor: nadie la leía ni la pintaba, y solo
/// engordaba el JSON guardado en `user_profile.avatar_config_json`. Los
/// perfiles con JSON viejo siguen cargando porque [fromMap] ignora las
/// llaves desconocidas, y al siguiente guardado quedan normalizados.
class AvatarConfig {
  final String baseAvatarId;
  final String avatarPath;

  const AvatarConfig({
    required this.baseAvatarId,
    required this.avatarPath,
  });

  factory AvatarConfig.initial() {
    return const AvatarConfig(
      baseAvatarId: 'avatar_01',
      avatarPath: 'assets/avatars/avatar_01.png',
    );
  }

  AvatarConfig copyWith({
    String? baseAvatarId,
    String? avatarPath,
  }) {
    return AvatarConfig(
      baseAvatarId: baseAvatarId ?? this.baseAvatarId,
      avatarPath: avatarPath ?? this.avatarPath,
    );
  }

  // ---------- Map (útil para SQLite) ----------
  Map<String, dynamic> toMap() {
    return {
      'baseAvatarId': baseAvatarId,
      'avatarPath': avatarPath,
    };
  }

  factory AvatarConfig.fromMap(Map<String, dynamic> map) {
    return AvatarConfig(
      baseAvatarId: map['baseAvatarId'] as String? ?? 'avatar_01',
      avatarPath:
          map['avatarPath'] as String? ?? 'assets/avatars/avatar_01.png',
    );
  }

  // ---------- JSON (lo que usa UserProfile) ----------
  String toJson() => jsonEncode(toMap());

  factory AvatarConfig.fromJson(String source) {
    if (source.isEmpty) return AvatarConfig.initial();
    final map = jsonDecode(source) as Map<String, dynamic>;
    return AvatarConfig.fromMap(map);
  }
}
