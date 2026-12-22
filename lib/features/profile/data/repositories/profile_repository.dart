import 'package:sqflite/sqflite.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/tables.dart';
import '../../domain/entities/user_profile.dart';

class ProfileRepository {
  final AppDatabase _dbProvider = AppDatabase.instance;

  Future<void> saveProfile(UserProfile profile) async {
    final db = await _dbProvider.database;
    // Resuelve el tipo real desde el catálogo para no depender del prefijo
    // del id (los ids generados por el panel usan prefijo `lan_` tanto para
    // lenguas como para idiomas).
    final catalogIds = <String>{};
    for (var index = 0; index < profile.languagesList.length; index++) {
      final rawId =
          index < profile.languageIds.length ? profile.languageIds[index] : '';
      if (!rawId.contains('_custom_') && rawId.isNotEmpty) {
        catalogIds.add(rawId);
      }
    }
    final kindById = <String, String>{};
    if (catalogIds.isNotEmpty) {
      try {
        final rows = await db.query(
          Tables.languages,
          columns: ['id', 'type'],
          where: 'id IN (${List.filled(catalogIds.length, '?').join(',')})',
          whereArgs: catalogIds.toList(),
        );
        for (final row in rows) {
          final id = row['id']?.toString() ?? '';
          final type = row['type']?.toString() ?? '';
          if (id.isNotEmpty && (type == 'idioma' || type == 'lengua')) {
            kindById[id] = type;
          }
        }
      } catch (_) {
        // Tablas antiguas sin columna `type`: se usa el prefijo como respaldo.
      }
    }
    // Variante registrada en el catálogo por id (respaldo cuando el perfil
    // se guardó antes de capturar la variante elegida por el usuario).
    final variantById = <String, String>{};
    if (catalogIds.isNotEmpty) {
      try {
        final rows = await db.query(
          Tables.languages,
          columns: ['id', 'variant'],
          where: 'id IN (${List.filled(catalogIds.length, '?').join(',')})',
          whereArgs: catalogIds.toList(),
        );
        for (final row in rows) {
          final id = row['id']?.toString() ?? '';
          final variant = row['variant']?.toString().trim() ?? '';
          if (id.isNotEmpty && variant.isNotEmpty) variantById[id] = variant;
        }
      } catch (_) {
        // Esquema anterior sin columna `variant`: se omite el respaldo.
      }
    }
    await db.transaction((txn) async {
      await txn.insert(Tables.profile, profile.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.delete(Tables.profileLanguages,
          where: 'profile_id = ?', whereArgs: [profile.id]);
      for (var index = 0; index < profile.languagesList.length; index++) {
        final rawId = index < profile.languageIds.length
            ? profile.languageIds[index]
            : '';
        final name = profile.languagesList[index];
        final isCustom = rawId.contains('_custom_') || rawId.isEmpty;
        final kind = isCustom
            ? (rawId.startsWith('idioma_') ? 'idioma' : 'lengua')
            : (kindById[rawId] ??
                (rawId.startsWith('idioma_') ? 'idioma' : 'lengua'));
        final enteredVariant = index < profile.languageVariants.length
            ? profile.languageVariants[index]?.trim()
            : null;
        final variant = (enteredVariant != null && enteredVariant.isNotEmpty)
            ? enteredVariant
            : (isCustom ? null : variantById[rawId]);
        await txn.insert(Tables.profileLanguages, {
          'profile_id': profile.id,
          'language_id': isCustom ? null : rawId,
          'type': kind,
          'custom_name': isCustom ? name : null,
          'variant': variant,
        });
      }
    });
  }

  /// Estado local de la escuela sugerida pendiente (para decidir el envío
  /// sin depender de la copia en memoria del proveedor). Null si no hay
  /// perfil.
  Future<Map<String, Object?>?> getPendingSchoolState(String profileId) async {
    final db = await _dbProvider.database;
    final rows = await db.query(
      Tables.profile,
      columns: [
        'school_id',
        'pending_school_suggestion_id',
        'pending_school_name',
        'pending_school_status',
        'municipality_id',
        'state_id',
      ],
      where: 'id = ?',
      whereArgs: [profileId],
      limit: 1,
    );
    return rows.isEmpty ? null : Map<String, Object?>.from(rows.first);
  }

  /// Persiste lo aprendido sobre la sugerencia de escuela: último estado
  /// del panel, escuela enlazada y si se limpia el pendiente.
  Future<void> updatePendingSchool({
    required String profileId,
    required String? status,
    String? schoolId,
    bool clearPending = false,
    String? pendingName,
  }) async {
    final db = await _dbProvider.database;
    await db.update(
      Tables.profile,
      {
        'pending_school_status': status,
        if (schoolId != null) 'school_id': schoolId,
        if (clearPending) 'pending_school_suggestion_id': null,
        if (clearPending) 'pending_school_name': null,
        if (!clearPending && pendingName != null)
          'pending_school_name': pendingName,
      },
      where: 'id = ?',
      whereArgs: [profileId],
    );
  }

  /// Tras sincronizar catálogos: si la escuela pendiente ya existe en el
  /// catálogo local (mismo municipio, sin distinguir mayúsculas), se enlaza
  /// y se limpia el pendiente. Devuelve el id enlazado o null.
  Future<String?> linkPendingSchoolFromCatalog() async {
    final db = await _dbProvider.database;
    final profiles = await db.query(Tables.profile, limit: 1);
    if (profiles.isEmpty) return null;
    final profileRow = profiles.first;
    final profileId = profileRow['id']?.toString() ?? '1';
    final municipalityId = profileRow['municipality_id']?.toString() ?? '';
    var pendingName =
        profileRow['pending_school_name']?.toString().trim() ?? '';
    final pendingId = profileRow['pending_school_suggestion_id'];

    // Perfiles viejos: el nombre pendiente vive en la cola local.
    if (pendingName.isEmpty && pendingId != null) {
      final queueRows = await db.query(
        Tables.catalogSuggestionQueue,
        columns: ['name', 'municipality_id'],
        where: 'id = ? AND kind = ?',
        whereArgs: [pendingId, 'escuela'],
        limit: 1,
      );
      if (queueRows.isNotEmpty) {
        pendingName = queueRows.first['name']?.toString().trim() ?? '';
      }
    }
    if (pendingName.isEmpty) return null;

    final schools = await db.query(
      Tables.schools,
      columns: ['id'],
      where: municipalityId.isEmpty
          ? 'LOWER(name) = LOWER(?) AND active = 1'
          : 'municipality_id = ? AND LOWER(name) = LOWER(?) AND active = 1',
      whereArgs: municipalityId.isEmpty
          ? [pendingName]
          : [municipalityId, pendingName],
      limit: 1,
    );
    if (schools.isEmpty) return null;
    final schoolId = schools.first['id']?.toString();
    if (schoolId == null || schoolId.isEmpty) return null;

    await updatePendingSchool(
      profileId: profileId,
      status: 'approved',
      schoolId: schoolId,
      clearPending: true,
    );
    return schoolId;
  }

  Future<UserProfile?> getProfile() async {
    try {
      final db = await _dbProvider.database;

      // 1. Consultar el perfil básico sin JOINs (nunca falla por tablas relacionadas)
      final profileRows = await db.query(
        Tables.profile,
        limit: 1,
      );
      if (profileRows.isEmpty) return null;
      final profileRow = Map<String, dynamic>.from(profileRows.first);
      final id = profileRow['id']?.toString() ?? '1';

      // 2. Resolver escuela, municipio y estado desde los datos del perfil
      // Prioridad: escuela → municipio → estado (porque school_id tiene los IDs
      // de municipio y estado a través de las relaciones de las tablas)
      String? schoolName;
      String? municipalityName;
      String? stateName;
      String? municipalityId = profileRow['municipality_id']?.toString();
      String? stateId = profileRow['state_id']?.toString();
      final schoolId = profileRow['school_id']?.toString();

      // 2a. Primero intentar desde la escuela (school_id → municipality_id → state_id)
      if (schoolId != null && schoolId.isNotEmpty) {
        final sRows = await db.query(
          Tables.schools,
          columns: ['name', 'municipality_id'],
          where: 'id = ?',
          whereArgs: [schoolId],
          limit: 1,
        );
        if (sRows.isNotEmpty) {
          schoolName = sRows.first['name']?.toString();
          final sMunicipalityId = sRows.first['municipality_id']?.toString();
          if (sMunicipalityId != null && sMunicipalityId.isNotEmpty) {
            municipalityId = sMunicipalityId;
            final mRows = await db.query(
              Tables.municipalities,
              columns: ['name', 'state_id'],
              where: 'id = ?',
              whereArgs: [sMunicipalityId],
              limit: 1,
            );
            if (mRows.isNotEmpty) {
              municipalityName = mRows.first['name']?.toString();
              stateId = mRows.first['state_id']?.toString() ?? stateId;
            }
          }
        }
      }

      // 2b. Si no hay municipio/estado desde la escuela, intentar desde municipality_id del perfil
      if ((municipalityName == null || municipalityName.isEmpty) &&
          municipalityId != null &&
          municipalityId.isNotEmpty) {
        final mRows = await db.query(
          Tables.municipalities,
          columns: ['name', 'state_id'],
          where: 'id = ?',
          whereArgs: [municipalityId],
          limit: 1,
        );
        if (mRows.isNotEmpty) {
          municipalityName = mRows.first['name']?.toString();
          stateId = mRows.first['state_id']?.toString() ?? stateId;
        }
      }

      // 2c. Si tenemos state_id, obtener nombre del estado
      if (stateId != null && stateId.isNotEmpty) {
        final sRows = await db.query(
          Tables.states,
          columns: ['name'],
          where: 'id = ?',
          whereArgs: [stateId],
          limit: 1,
        );
        if (sRows.isNotEmpty) {
          stateName = sRows.first['name']?.toString();
        }
      }

      // 3. Obtener nombre de escuela sugerida pendiente (si aplica)
      String? pendingSchoolName = profileRow['pending_school_name']?.toString();
      final pendingSuggestionId = profileRow['pending_school_suggestion_id'];
      if ((pendingSchoolName == null || pendingSchoolName.isEmpty) &&
          pendingSuggestionId != null) {
        final qRows = await db.query(
          Tables.catalogSuggestionQueue,
          columns: ['name'],
          where: 'id = ? AND kind = ?',
          whereArgs: [pendingSuggestionId, 'escuela'],
          limit: 1,
        );
        if (qRows.isNotEmpty) {
          pendingSchoolName = qRows.first['name']?.toString();
        }
      }

      // 4. Si aún no hay municipio/estado, intentar desde la sugerencia pendiente
      if ((municipalityName == null || municipalityName.isEmpty) &&
          pendingSuggestionId != null) {
        final qRows = await db.query(
          Tables.catalogSuggestionQueue,
          columns: ['municipality_id', 'name'],
          where: 'id = ? AND kind = ?',
          whereArgs: [pendingSuggestionId, 'escuela'],
          limit: 1,
        );
        if (qRows.isNotEmpty) {
          final sugMunicipalityId = qRows.first['municipality_id']?.toString();
          if (sugMunicipalityId != null && sugMunicipalityId.isNotEmpty) {
            final mRows = await db.query(
              Tables.municipalities,
              columns: ['name', 'state_id'],
              where: 'id = ?',
              whereArgs: [sugMunicipalityId],
              limit: 1,
            );
            if (mRows.isNotEmpty) {
              municipalityName =
                  mRows.first['name']?.toString() ?? municipalityName;
              final sugStateId = mRows.first['state_id']?.toString();
              if (sugStateId != null &&
                  sugStateId.isNotEmpty &&
                  stateName == null) {
                final sRows = await db.query(
                  Tables.states,
                  columns: ['name'],
                  where: 'id = ?',
                  whereArgs: [sugStateId],
                  limit: 1,
                );
                if (sRows.isNotEmpty) {
                  stateName = sRows.first['name']?.toString();
                }
              }
            }
          }
        }
      }

      // 5. Construir el mapa para UserProfile.fromMap con todos los datos resueltos
      final row = <String, dynamic>{
        'id': profileRow['id'],
        'name': profileRow['name'],
        'age': profileRow['age'],
        'gender': profileRow['gender'],
        'school_id': schoolId,
        'pending_school_suggestion_id': pendingSuggestionId,
        'speaks_languages': profileRow['speaks_languages'],
        'languages_list': profileRow['languages_list'],
        'avatar_config_json': profileRow['avatar_config_json'],
        'created_at': profileRow['created_at'],
        'state_id': stateId,
        'state': stateName ?? profileRow['state'] ?? 'No especificado',
        'municipality_id': municipalityId,
        'municipality':
            municipalityName ?? profileRow['municipality'] ?? 'No especificado',
        'school': schoolName ??
            pendingSchoolName ??
            profileRow['school'] ??
            'No especificada',
        'pending_school_name': pendingSchoolName,
        'pending_school_status': profileRow['pending_school_status'],
      };

      // 6. Consultar idiomas del perfil
      final languageRows = await db.query(
        Tables.profileLanguages,
        columns: ['language_id', 'type', 'custom_name'],
        where: 'profile_id = ?',
        whereArgs: [id],
        orderBy: 'id ASC',
      );
      final ids = <String>[];
      for (var i = 0; i < languageRows.length; i++) {
        final langRow = languageRows[i];
        final catalogId = langRow['language_id']?.toString();
        if (catalogId != null && catalogId.isNotEmpty) {
          ids.add(catalogId);
        } else {
          final kind =
              langRow['type']?.toString() == 'idioma' ? 'idioma' : 'lengua';
          ids.add('${kind}_custom_saved_$i');
        }
      }

      // 6b. Variantes guardadas por renglón (misma ordenación por id).
      final variants = <String?>[];
      try {
        final variantRows = await db.query(
          Tables.profileLanguages,
          columns: ['variant'],
          where: 'profile_id = ?',
          whereArgs: [id],
          orderBy: 'id ASC',
        );
        for (final r in variantRows) {
          final v = r['variant']?.toString().trim() ?? '';
          variants.add(v.isEmpty ? null : v);
        }
      } catch (_) {
        // Esquema anterior sin columna `variant`: se rellena desde catálogo.
      }
      while (variants.length < ids.length) {
        variants.add(null);
      }
      // Perfiles guardados antes de esta función: completar la variante
      // desde el catálogo cuando el renglón no traía ninguna.
      try {
        final catalogIds =
            ids.where((e) => e.isNotEmpty && !e.contains('_custom_')).toSet();
        if (catalogIds.isNotEmpty) {
          final catRows = await db.query(
            Tables.languages,
            columns: ['id', 'variant'],
            where: 'id IN (${List.filled(catalogIds.length, '?').join(',')})',
            whereArgs: catalogIds.toList(),
          );
          final catalogVariantById = <String, String>{};
          for (final r in catRows) {
            final cid = r['id']?.toString() ?? '';
            final cv = r['variant']?.toString().trim() ?? '';
            if (cid.isNotEmpty && cv.isNotEmpty) catalogVariantById[cid] = cv;
          }
          for (var i = 0; i < ids.length; i++) {
            variants[i] ??= catalogVariantById[ids[i]];
          }
        }
      } catch (_) {
        // Sin catálogo disponible: las variantes quedan como se guardaron.
      }

      return UserProfile.fromMap(row,
          languageIds: ids, languageVariants: variants);
    } catch (e) {
      // Perfil no disponible; se retorna null para que el splash maneje el caso
      return null;
    }
  }
}
