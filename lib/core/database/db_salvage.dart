import 'package:sqflite/sqflite.dart';

import 'tables.dart';

/// Datos de usuario rescatados de una BD local anterior a un reemplazo
/// del asset de catálogo. Los catálogos NO se salvan: los posee el asset
/// y la sincronización con el panel (se re-descargan siempre).
class SalvagedUserData {
  final Map<String, List<Map<String, Object?>>> tables;
  final List<Map<String, Object?>> metadata;

  const SalvagedUserData({required this.tables, required this.metadata});
}

/// Salvamento/restauración de datos del usuario al sustituir la BD local
/// por una versión nueva del asset (ver AppDatabase._ensureAssetDb).
///
/// Garantía: un cambio de versión del catálogo jamás pierde el perfil,
/// los resultados, las sesiones ni las colas de sincronización del
/// usuario. Si el esquema nuevo ya no tiene una tabla o columna, esa
/// parte simplemente se omite (nunca lanza por esquema distinto).
class DbSalvage {
  DbSalvage._();

  /// Tablas del usuario, en un orden seguro para llaves foráneas
  /// (padres antes que hijos). La cola de sugerencias va primero porque
  /// `user_profile.pending_school_suggestion_id` la referencia: restaurar
  /// el perfil antes que su escuela sugerida violaría la FK y tiraría
  /// todo el salvamento.
  static const userTables = [
    Tables.catalogSuggestionQueue,
    Tables.profile,
    Tables.profileLanguages,
    Tables.sessions,
    Tables.answers,
    Tables.careerOpenAnswers,
    Tables.results,
    Tables.syncQueue,
  ];

  /// Llaves de content_metadata que describen el estado local (las demás
  /// pertenecen al catálogo sembrado y las pone el asset).
  static const preservedMetadataKeys = [
    CatalogSalvageKeys.serverCatalogVersion,
    CatalogSalvageKeys.activeSessionId,
  ];

  /// Filtra una fila a las columnas que existen en la tabla destino.
  static Map<String, Object?> filterRow(
    Map<String, Object?> row,
    Set<String> allowedColumns,
  ) =>
      {
        for (final entry in row.entries)
          if (allowedColumns.contains(entry.key)) entry.key: entry.value,
      };

  /// Lee todas las tablas de usuario (y metadata relevante) de [from].
  /// Las tablas inexistentes en una BD vieja se omiten en silencio.
  static Future<SalvagedUserData> readAll(DatabaseExecutor from) async {
    final tables = <String, List<Map<String, Object?>>>{};
    for (final table in userTables) {
      try {
        final rows = await from.query(table);
        tables[table] = rows.map((r) => Map<String, Object?>.from(r)).toList();
      } catch (_) {
        // Tabla inexistente en la BD anterior: no aporta datos.
      }
    }

    var metadata = <Map<String, Object?>>[];
    try {
      final placeholders =
          List.filled(preservedMetadataKeys.length, '?').join(',');
      final rows = await from.query(
        Tables.metadata,
        where: 'key IN ($placeholders)',
        whereArgs: preservedMetadataKeys,
      );
      metadata = rows.map((r) => Map<String, Object?>.from(r)).toList();
    } catch (_) {
      // Sin metadata legible: el asset pondrá la suya.
    }

    return SalvagedUserData(tables: tables, metadata: metadata);
  }

  /// Restaura [salvaged] en [to] (una BD recién sembrada del asset), en
  /// una sola transacción. Devuelve el conteo restaurado por tabla.
  static Future<Map<String, int>> restore(
    Database to,
    SalvagedUserData salvaged,
  ) async {
    final counts = <String, int>{};
    await to.transaction((txn) async {
      for (final table in userTables) {
        final rows = salvaged.tables[table] ?? const [];
        if (rows.isEmpty) {
          counts[table] = 0;
          continue;
        }
        final columns = await _columns(txn, table);
        if (columns.isEmpty) continue; // La tabla ya no existe: se omite.
        for (final row in rows) {
          await txn.insert(
            table,
            filterRow(row, columns),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        counts[table] = rows.length;
      }

      final metadataColumns = await _columns(txn, Tables.metadata);
      if (metadataColumns.isNotEmpty) {
        for (final row in salvaged.metadata) {
          await txn.insert(
            Tables.metadata,
            filterRow(row, metadataColumns),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
    return counts;
  }

  static Future<Set<String>> _columns(
    DatabaseExecutor db,
    String table,
  ) async {
    final rows = await db.rawQuery('PRAGMA table_info("$table")');
    return {
      for (final row in rows) row['name']?.toString() ?? '',
    }..remove('');
  }
}

/// Llaves de metadata cuyo valor pertenece al dispositivo, no al catálogo.
class CatalogSalvageKeys {
  CatalogSalvageKeys._();

  static const serverCatalogVersion = 'server_catalog_version';
  static const activeSessionId = 'active_session_id';
}
