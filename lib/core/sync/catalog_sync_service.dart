import 'package:sqflite/sqflite.dart';

import '../../features/catalog/data/catalog_repository.dart';
import '../../features/profile/data/repositories/profile_repository.dart';
import '../database/app_database.dart';
import '../database/tables.dart';
import '../network/dashboard_api.dart';
import '../network/network_info.dart';

class CatalogSyncService {
  CatalogSyncService({
    DashboardApi? api,
    CatalogRepository? repository,
    ProfileRepository? profiles,
    Future<bool> Function()? hasBackend,
  })  : _api = api ?? DashboardApi(),
        _repository = repository ?? CatalogRepository(),
        _profiles = profiles ?? ProfileRepository(),
        _hasBackend = hasBackend ?? NetworkInfo.hasBackendConnection;

  final DashboardApi _api;
  final CatalogRepository _repository;
  final ProfileRepository _profiles;
  final Future<bool> Function() _hasBackend;
  Future<bool>? _inFlightDownload;

  /// Descarga el catálogo maestro del servidor institucional y lo guarda
  /// localmente. Si no hay conexión, se conserva el catálogo SQLite actual.
  ///
  /// Vuelo único: si otra sincronización ya está descargando (splash,
  /// reintento en fondo, sync en vivo o botón manual), se comparte su
  /// resultado en vez de descargar el snapshot dos veces.
  Future<bool> sync() async {
    if (!await _hasBackend()) return false;
    return _downloadAndApply();
  }

  /// Descarga y aplica el snapshot compartiendo la operación en curso.
  Future<bool> _downloadAndApply() {
    return _inFlightDownload ??= _downloadAndApplyInternal().whenComplete(() {
      _inFlightDownload = null;
    });
  }

  Future<bool> _downloadAndApplyInternal() async {
    await _flushSuggestionQueue();
    final snapshot = await _api.fetchCatalogSnapshot();
    if (snapshot == null) return false;
    await _repository.applyServerSnapshot(snapshot);
    // Si la escuela pendiente ya llegó al catálogo (p. ej. el panel aprobó
    // la sugerencia), se enlaza al perfil y se limpia el pendiente.
    try {
      await _profiles.linkPendingSchoolFromCatalog();
    } catch (_) {
      // El enlace se reintenta en el siguiente sync; no bloquea catálogos.
    }
    return true;
  }

  /// Versión del catálogo ya aplicada localmente (0 si nunca se sincronizó).
  Future<int> getLocalCatalogVersion() async {
    try {
      final db = await AppDatabase.instance.database;
      final rows = await db.query(
        Tables.metadata,
        columns: ['value'],
        where: 'key = ?',
        whereArgs: [CatalogRepository.serverVersionKey],
        limit: 1,
      );
      if (rows.isEmpty) return 0;
      return int.tryParse(rows.first['value']?.toString() ?? '') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Revisa si hay novedades en el panel y solo entonces descarga y aplica.
  /// Devuelve true únicamente cuando se aplicó una versión nueva. Sin red
  /// devuelve false y todo queda para el siguiente arranque con red.
  Future<bool> checkAndSync() async {
    if (!await _hasBackend()) return false;
    final remote = await _api.fetchCatalogVersion();
    // Sin endpoint de versión (panel viejo) se descarga directo, sin
    // repetir el chequeo de salud que sync() ya hizo innecesario.
    if (remote == null) return _downloadAndApply();
    if (CatalogRepository.isCatalogUpToDate(
      await getLocalCatalogVersion(),
      remote,
    )) {
      return false;
    }
    return _downloadAndApply();
  }

  /// Envía una propuesta de lengua/idioma. Si el servidor no está disponible,
  /// queda en una cola relacional local (sin JSON) para enviarse después.
  Future<bool> suggest({
    required String kind,
    required String name,
    String? variant,
  }) async {
    final raw = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    final lower = raw.toLowerCase();
    final clean =
        lower.isEmpty ? '' : lower[0].toUpperCase() + lower.substring(1);
    if (clean.isEmpty) return false;
    final cleanVariant = variant?.trim().replaceAll(RegExp(r'\s+'), ' ');
    final normalizedVariant =
        (cleanVariant == null || cleanVariant.isEmpty) ? null : cleanVariant;
    if (await _hasBackend()) {
      final sent = await _api.sendCatalogSuggestion(
          kind: kind, name: clean, variant: normalizedVariant);
      if (sent) return true;
    }
    final db = await AppDatabase.instance.database;
    // Sin duplicados: si la misma sugerencia ya está en cola, se reutiliza.
    if (await _findQueueRowId(
          db,
          kind: kind,
          name: clean,
          variant: normalizedVariant,
        ) ==
        null) {
      await db.insert(
        Tables.catalogSuggestionQueue,
        {
          'kind': kind,
          'name': clean,
          'variant': normalizedVariant,
          'created_at': DateTime.now().toIso8601String()
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    return false;
  }

  /// Fila de la cola con la misma sugerencia (tipo+nombre+variante+municipio),
  /// para no insertar ni reenviar duplicados.
  Future<int?> _findQueueRowId(
    Database db, {
    required String kind,
    required String name,
    String? variant,
    String? municipalityId,
  }) async {
    final rows = await db.query(
      Tables.catalogSuggestionQueue,
      columns: ['id'],
      where: "kind = ? AND name = ? AND COALESCE(variant,'') = ? "
          "AND COALESCE(municipality_id,'') = ?",
      whereArgs: [kind, name, variant ?? '', municipalityId ?? ''],
      limit: 1,
    );
    return rows.isEmpty ? null : (rows.first['id'] as num?)?.toInt();
  }

  /// Registra una escuela no encontrada asociada a su municipio. La fila local
  /// se conserva porque user_profile puede referenciarla mientras está pendiente.
  Future<int?> suggestSchool(
      {required String name, required String municipalityId}) async {
    final raw = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    final lower = raw.toLowerCase();
    final clean =
        lower.isEmpty ? '' : lower[0].toUpperCase() + lower.substring(1);
    if (clean.length < 2) return null;
    final db = await AppDatabase.instance.database;
    // Reutiliza la fila existente en vez de duplicarla (el UNIQUE antiguo ya
    // no existe) y no reenvía una sugerencia que el panel ya recibió.
    final existing = await db.query(
      Tables.catalogSuggestionQueue,
      columns: ['id', 'sent_at'],
      where:
          "kind = 'escuela' AND name = ? AND COALESCE(municipality_id,'') = ? "
          "AND COALESCE(variant,'') = ''",
      whereArgs: [clean, municipalityId],
      limit: 1,
    );
    int? id;
    var alreadySent = false;
    if (existing.isNotEmpty) {
      id = (existing.first['id'] as num?)?.toInt();
      alreadySent = existing.first['sent_at'] != null;
    } else {
      id = await db.insert(
        Tables.catalogSuggestionQueue,
        {
          'kind': 'escuela',
          'name': clean,
          'municipality_id': municipalityId,
          'created_at': DateTime.now().toIso8601String(),
        },
      );
    }
    if (!alreadySent && await _hasBackend()) {
      final sent = await _api.sendCatalogSuggestion(
          kind: 'escuela', name: clean, municipalityId: municipalityId);
      if (sent && id != null) {
        await db.update(
          Tables.catalogSuggestionQueue,
          {'sent_at': DateTime.now().toIso8601String()},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    }
    return id;
  }

  Future<void> _flushSuggestionQueue() async {
    try {
      final db = await AppDatabase.instance.database;
      // Solo lo nunca enviado: una sugerencia ya entregada no se repite en
      // cada sincronización (las escuelas se conservan por la FK del perfil).
      final rows = await db.query(
        Tables.catalogSuggestionQueue,
        where: 'sent_at IS NULL',
        orderBy: 'id ASC',
      );
      for (final row in rows) {
        final id = row['id'];
        final kind = row['kind']?.toString() ?? '';
        final name = row['name']?.toString() ?? '';
        if (kind.isEmpty || name.isEmpty) continue;
        final municipalityId = row['municipality_id']?.toString();
        final rawVariant = row['variant']?.toString().trim() ?? '';
        final sent = await _api.sendCatalogSuggestion(
            kind: kind,
            name: name,
            municipalityId: municipalityId,
            variant: rawVariant.isEmpty ? null : rawVariant);
        if (sent) {
          if (kind == 'escuela') {
            // La fila se conserva (el perfil la referencia): se marca enviada.
            await db.update(
              Tables.catalogSuggestionQueue,
              {'sent_at': DateTime.now().toIso8601String()},
              where: 'id = ?',
              whereArgs: [id],
            );
          } else {
            await db.delete(Tables.catalogSuggestionQueue,
                where: 'id = ?', whereArgs: [id]);
          }
        }
      }
    } catch (_) {
      // La cola se reintenta en el siguiente sync; un fallo aquí nunca
      // debe bloquear la descarga de catálogos.
    }
  }
}
