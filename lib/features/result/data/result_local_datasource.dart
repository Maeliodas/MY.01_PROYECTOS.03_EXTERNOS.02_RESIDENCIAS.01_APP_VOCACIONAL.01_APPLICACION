import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart';

class ResultLocalDatasource {
  final AppDatabase _dbProvider = AppDatabase.instance;

  Future<String> saveResult({
    required String sessionId,
    required double scoreR,
    required double scoreI,
    required double scoreA,
    required double scoreS,
    required double scoreE,
    required double scoreC,
    required String hollandCode,
    required String topCareerId,
    required String topCareerName,
    required double topCareerAffinity,
    required List<Map<String, dynamic>> fullRanking,
  }) async {
    final db = await _dbProvider.database;
    final resultId = const Uuid().v4();
    await db.insert(
      Tables.results,
      {
        'id': resultId,
        'session_id': sessionId,
        'score_r': scoreR,
        'score_i': scoreI,
        'score_a': scoreA,
        'score_s': scoreS,
        'score_e': scoreE,
        'score_c': scoreC,
        'holland_code': hollandCode,
        'top_career_id': topCareerId,
        'top_career_name': topCareerName,
        'top_career_affinity': topCareerAffinity,
        'full_ranking_json': jsonEncode(fullRanking),
        'is_synced': 0,
        'created_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return resultId;
  }

  Future<void> markSynced(String resultId) async {
    final db = await _dbProvider.database;
    await db.update(
      Tables.results,
      {'is_synced': 1},
      where: 'id = ?',
      whereArgs: [resultId],
    );
  }

  Future<bool> isSynced(String resultId) async {
    final db = await _dbProvider.database;
    final rows = await db.query(
      Tables.results,
      columns: ['is_synced'],
      where: 'id = ?',
      whereArgs: [resultId],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    final value = rows.first['is_synced'];
    return value == 1 || value?.toString() == '1';
  }

  /// Estado en cola por resultado (`pending` o `failed`). Los resultados
  /// que no aparecen ya fueron confirmados por el servidor.
  Future<Map<String, String>> getQueueStates() async {
    final db = await _dbProvider.database;
    final rows = await db.query(
      Tables.syncQueue,
      columns: ['id', 'status'],
    );
    return {
      for (final row in rows)
        row['id']?.toString() ?? '': row['status']?.toString() ?? 'pending',
    }..remove('');
  }

  Future<Map<String, dynamic>?> getLatestResult() async {
    final db = await _dbProvider.database;
    final results = await db.query(
      Tables.results,
      orderBy: 'created_at DESC, id DESC',
      limit: 1,
    );
    return results.isEmpty ? null : results.first;
  }

  Future<Map<String, dynamic>?> getBySessionId(String sessionId) async {
    final db = await _dbProvider.database;
    final rows = await db.query(
      Tables.results,
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'created_at DESC, id DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<List<Map<String, dynamic>>> getAllResults() async {
    final db = await _dbProvider.database;
    return db.query(Tables.results, orderBy: 'created_at DESC, id DESC');
  }
}

final resultDatasourceProvider = Provider<ResultLocalDatasource>((ref) {
  return ResultLocalDatasource();
});
