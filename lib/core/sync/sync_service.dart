import 'package:flutter/foundation.dart';

import '../../features/profile/data/repositories/profile_repository.dart';
import '../../features/profile/domain/entities/user_profile.dart';
import '../../features/result/data/result_local_datasource.dart';
import '../../features/result/domain/models/career_match.dart';
import '../../features/result/domain/models/riasec_result.dart';
import '../../features/test/data/test_local_datasource.dart';
import '../database/app_database.dart';
import '../database/tables.dart';
import '../network/dashboard_api.dart';
import '../network/network_info.dart';
import 'sync_queue.dart';

class SyncService {
  SyncService({
    DashboardApi? api,
    SyncQueue? queue,
    ResultLocalDatasource? results,
    TestLocalDatasource? tests,
    ProfileRepository? profiles,
    Future<bool> Function()? hasBackend,
  })  : _api = api ?? DashboardApi(),
        _queue = queue ?? SyncQueue(),
        _results = results ?? ResultLocalDatasource(),
        _tests = tests ?? TestLocalDatasource(),
        _profiles = profiles ?? ProfileRepository(),
        _hasBackend = hasBackend ?? NetworkInfo.hasBackendConnection;

  final DashboardApi _api;
  final SyncQueue _queue;
  final ResultLocalDatasource _results;
  final TestLocalDatasource _tests;
  final ProfileRepository _profiles;
  final Future<bool> Function() _hasBackend;
  bool _processingQueue = false;

  Future<bool> processStudentResult({
    required String resultId,
    required String sessionId,
    required UserProfile profile,
    required RiasecResult riasec,
    required CareerMatch topCareer,
  }) async {
    final lenguas = <Map<String, dynamic>>[];
    final idiomas = <Map<String, dynamic>>[];
    // El tipo se lee de la tabla relacional (fuente de verdad). El orden por
    // id coincide con el orden de guardado del perfil.
    List<String> storedKinds = const [];
    List<String?> storedVariants = const [];
    try {
      final db = await AppDatabase.instance.database;
      final rows = await db.query(
        Tables.profileLanguages,
        columns: ['type', 'variant'],
        where: 'profile_id = ?',
        whereArgs: [profile.id],
        orderBy: 'id ASC',
      );
      storedKinds = rows.map((r) => r['type']?.toString() ?? '').toList();
      storedVariants = rows.map((r) {
        final v = r['variant']?.toString().trim() ?? '';
        return v.isEmpty ? null : v;
      }).toList();
    } catch (_) {
      storedKinds = const [];
      storedVariants = const [];
    }
    // Respaldo por catálogo: si falta la fila relacional del perfil, el tipo
    // se lee de la tabla de lenguas por id (los ids `lan_...` del panel no
    // distinguen lengua/idioma por prefijo).
    final catalogKindById = <String, String>{};
    final catalogVariantById = <String, String>{};
    try {
      final db = await AppDatabase.instance.database;
      final ids = profile.languageIds
          .where((id) => id.isNotEmpty && !id.contains('_custom_'))
          .toSet();
      if (ids.isNotEmpty) {
        final rows = await db.query(
          Tables.languages,
          columns: ['id', 'type', 'variant'],
          where: 'id IN (${List.filled(ids.length, '?').join(',')})',
          whereArgs: ids.toList(),
        );
        for (final row in rows) {
          final id = row['id']?.toString() ?? '';
          final type = row['type']?.toString() ?? '';
          if (id.isNotEmpty && (type == 'idioma' || type == 'lengua')) {
            catalogKindById[id] = type;
          }
          final variant = row['variant']?.toString().trim() ?? '';
          if (id.isNotEmpty && variant.isNotEmpty) {
            catalogVariantById[id] = variant;
          }
        }
      }
    } catch (_) {
      // Sin catálogo disponible se conserva el respaldo por prefijo.
    }

    for (var index = 0; index < profile.languagesList.length; index++) {
      final name = profile.languagesList[index];
      final stored = index < storedKinds.length ? storedKinds[index] : '';
      final rawId =
          index < profile.languageIds.length ? profile.languageIds[index] : '';
      final kind = stored == 'idioma' || stored == 'lengua'
          ? stored
          : (catalogKindById[rawId] ?? _fallbackKind(rawId));
      // Variante: la guardada en el perfil local manda; si falta (perfil
      // de versión anterior), se completa desde el catálogo; último
      // recurso, la que traiga el objeto de perfil en memoria.
      final storedVariant =
          index < storedVariants.length ? storedVariants[index] : null;
      final profileVariant = index < profile.languageVariants.length
          ? profile.languageVariants[index]?.trim()
          : null;
      final variant = storedVariant ??
          catalogVariantById[rawId] ??
          ((profileVariant == null || profileVariant.isEmpty)
              ? null
              : profileVariant);
      final entry = <String, dynamic>{'name': name, 'variant': variant};
      if (kind == 'idioma') {
        idiomas.add(entry);
      } else {
        lenguas.add(entry);
      }
    }

    // Diagnóstico acotado: si la procedencia llegara incompleta al envío,
    // el log lo dice con los valores exactos del perfil justo antes de
    // encolar (sin nombres del aspirante).
    if (profile.stateId == null || profile.municipalityId == null) {
      debugPrint(
        'SyncService: procedencia incompleta '
        '(state_id=${profile.stateId}, municipality_id=${profile.municipalityId}, '
        'school_id=${profile.schoolId}, '
        'sugerencia_pendiente=${profile.pendingSchoolSuggestionId != null})',
      );
    }

    final openAnswers = await _tests.getCareerOpenAnswers(sessionId);
    // Resuelve la escuela sugerida pendiente contra el panel (o el catálogo
    // local) antes de armar el payload: rechazada no se reenvía, aprobada se
    // enlaza como school_id y pendiente se sigue enviando.
    final pendingSchool = await _resolvePendingSchool(profile);
    final payload = <String, dynamic>{
      'result_id': resultId,
      'session_id': sessionId,
      'student': {
        'local_profile_id': profile.id,
        'name': profile.name,
        'age': profile.age,
        'gender': profile.gender,
        'state_id': profile.stateId,
        'state': profile.state,
        'municipality_id': profile.municipalityId,
        'municipality': profile.municipality,
        'school_id': pendingSchool.schoolId,
        'school': pendingSchool.schoolName,
        if (pendingSchool.schoolId == null &&
            pendingSchool.pendingName != null &&
            pendingSchool.pendingName!.isNotEmpty)
          'pending_school': {
            'name': pendingSchool.pendingName,
            'municipality_id': profile.municipalityId,
          },
        'language_ids': profile.languageIds,
        'languages': lenguas,
        'idioms': idiomas,
      },
      'result': {
        'holland_code': riasec.hollandCode,
        'score_r': riasec.scoreR,
        'score_i': riasec.scoreI,
        'score_a': riasec.scoreA,
        'score_s': riasec.scoreS,
        'score_e': riasec.scoreE,
        'score_c': riasec.scoreC,
        'top_career_id': topCareer.careerId,
        'top_career_name': topCareer.name,
        'top_career_affinity': topCareer.affinityPercentage,
      },
      'career_open_answers': openAnswers,
      'completed_at': DateTime.now().toIso8601String(),
    };

    // Primero a la cola: si el usuario cierra la app durante el intento de
    // envío, el payload ya quedó persistido y se reintenta al reabrir en
    // vez de perderse (el servidor deduplica por result_id si llegó).
    await _queue.addToQueue(
      id: resultId,
      sessionId: sessionId,
      payload: payload,
    );

    if (await _hasBackend()) {
      final success = await _api.sendEvaluation(payload);
      if (success) {
        await _queue.remove(resultId);
        await _results.markSynced(resultId);
        return true;
      }
    }
    return false;
  }

  /// Decide qué mandar como escuela: id enlazado, ninguna (rechazada) o
  /// pendiente. Nunca limpia nada si la consulta falla por red.
  Future<({String? schoolId, String schoolName, String? pendingName})>
      _resolvePendingSchool(UserProfile profile) async {
    var schoolId = profile.schoolId;
    var schoolName = profile.school;
    var pendingName = profile.pendingSchoolName;
    var persistedStatus = profile.pendingSchoolStatus;

    // Copia fresca de la BD: el estado en memoria puede ser viejo.
    try {
      final persisted = await _profiles.getPendingSchoolState(profile.id);
      if (persisted != null) {
        final status = persisted['pending_school_status']?.toString();
        if (status != null && status.isNotEmpty) persistedStatus = status;
        final persistedSchool = persisted['school_id']?.toString() ?? '';
        if ((schoolId == null || schoolId.isEmpty) &&
            persistedSchool.isNotEmpty) {
          schoolId = persistedSchool;
        }
        final persistedPending =
            persisted['pending_school_name']?.toString() ?? '';
        if ((pendingName == null || pendingName.isEmpty) &&
            persistedPending.isNotEmpty) {
          pendingName = persistedPending;
        }
      }
    } catch (_) {
      // Sin acceso a la BD se conserva lo que trae el perfil en memoria.
    }

    // Rechazada conocida: no se reenvía aunque no haya red ahora.
    if (persistedStatus == 'rejected' && schoolId == null) {
      pendingName = null;
    }

    if (pendingName != null && pendingName.isNotEmpty && schoolId == null) {
      // 1. ¿Ya existe en el catálogo local? (mismo municipio, sin mayúsculas)
      String? catalogId;
      try {
        final db = await AppDatabase.instance.database;
        final hasMunicipality = profile.municipalityId != null &&
            profile.municipalityId!.isNotEmpty;
        final rows = await db.query(
          Tables.schools,
          columns: ['id', 'name'],
          where: hasMunicipality
              ? 'municipality_id = ? AND LOWER(name) = LOWER(?) AND active = 1'
              : 'LOWER(name) = LOWER(?) AND active = 1',
          whereArgs: hasMunicipality
              ? [profile.municipalityId, pendingName]
              : [pendingName],
          limit: 1,
        );
        if (rows.isNotEmpty) {
          catalogId = rows.first['id']?.toString();
          schoolName = rows.first['name']?.toString() ?? schoolName;
        }
      } catch (_) {
        // Catálogo no disponible: se decide con el panel o se deja igual.
      }

      if (catalogId != null && catalogId.isNotEmpty) {
        schoolId = catalogId;
        pendingName = null;
        await _persistPendingSchool(
          profile.id,
          status: 'approved',
          schoolId: catalogId,
          clearPending: true,
        );
      } else if (await _hasBackend()) {
        final status = await _api.fetchSuggestionStatus(
          kind: 'escuela',
          name: pendingName,
          municipalityId: profile.municipalityId,
          stateId: profile.stateId,
        );
        final value = status?['status']?.toString();
        final approvedId = status?['school_id']?.toString() ?? '';
        if (value == 'rejected') {
          pendingName = null; // no se reenvía
          // Se conserva el nombre escrito para que el estudiante siga
          // viendo su escuela en el perfil; solo se deja de enviar.
          await _persistPendingSchool(profile.id, status: 'rejected');
        } else if (value == 'approved' && approvedId.isNotEmpty) {
          schoolId = approvedId;
          // El catálogo local aún puede no tenerla: se conserva el nombre
          // sugerido para mostrarlo en el panel.
          schoolName = pendingName;
          pendingName = null;
          await _persistPendingSchool(
            profile.id,
            status: 'approved',
            schoolId: approvedId,
            clearPending: true,
          );
        } else if (value == 'pending') {
          await _persistPendingSchool(profile.id, status: 'pending');
        }
      }
    }

    return (
      schoolId: schoolId,
      schoolName: schoolName,
      pendingName: pendingName,
    );
  }

  Future<void> _persistPendingSchool(
    String profileId, {
    required String status,
    String? schoolId,
    bool clearPending = false,
  }) async {
    try {
      await _profiles.updatePendingSchool(
        profileId: profileId,
        status: status,
        schoolId: schoolId,
        clearPending: clearPending,
      );
    } catch (_) {
      // Si no se puede persistir, el siguiente envío lo reintenta.
    }
  }

  /// Solo por compatibilidad con ids antiguos o personalizados sin fila
  /// relacional. Los ids del panel (`lan_...`) no distinguen por prefijo.
  String _fallbackKind(String id) =>
      id.startsWith('idioma_') ? 'idioma' : 'lengua';

  static const int maxQueueAttempts = 5;

  Future<void> syncPendingQueue() async {
    // Vuelo único: arranque, reintentos manuales y fondos no procesan la
    // cola en paralelo (evita envíos duplicados del mismo payload).
    if (_processingQueue) return;
    if (!await _hasBackend()) return;
    _processingQueue = true;
    try {
      final pending = await _queue.getPendingItems();
      for (final item in pending) {
        if (item.attempts >= maxQueueAttempts) {
          await _queue.markFailed(item.id);
          continue;
        }
        final success = await _api.sendEvaluation(item.payload);
        if (success) {
          await _queue.remove(item.id);
          await _results.markSynced(item.id);
        } else if (item.attempts + 1 >= maxQueueAttempts) {
          // Al agotar los intentos queda como fallido visible en el historial
          // (nunca se borra el payload sin confirmación del servidor).
          await _queue.markFailed(item.id);
        } else {
          await _queue.incrementAttempts(item.id, item.attempts);
        }
      }
    } finally {
      _processingQueue = false;
    }
  }

  /// Reintento manual de un envío desde el historial: regresa a pendiente
  /// con intentos en cero y procesa la cola. Devuelve si el servidor ya
  /// confirmó ese resultado.
  Future<bool> retryItem(String resultId) async {
    await _queue.resetAttempts(resultId);
    await syncPendingQueue();
    return _results.isSynced(resultId);
  }

  /// Reintento manual de todos los envíos fallidos.
  Future<int> retryFailed() async {
    final reactivated = await _queue.resetFailed();
    if (reactivated > 0) await syncPendingQueue();
    return reactivated;
  }
}
