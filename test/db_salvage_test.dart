import 'dart:io';

import 'package:app_vocacional/core/database/db_salvage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _createOldSchema(dynamic db) async {
  final statements = [
    'CREATE TABLE user_profile (id TEXT PRIMARY KEY, name TEXT, legacy_col TEXT)',
    'CREATE TABLE user_languages (id INTEGER PRIMARY KEY AUTOINCREMENT, profile_id TEXT, language_id TEXT, type TEXT, custom_name TEXT)',
    'CREATE TABLE test_sessions (id TEXT PRIMARY KEY, started_at TEXT, completed_at TEXT, current_index INTEGER, question_order TEXT, open_answer TEXT)',
    'CREATE TABLE test_answers (session_id TEXT, question_id INTEGER, value REAL)',
    'CREATE TABLE career_open_answers (session_id TEXT, career_id TEXT, question_text TEXT, answer TEXT)',
    'CREATE TABLE test_results (id TEXT PRIMARY KEY, session_id TEXT, score_r REAL, is_synced INTEGER, created_at TEXT)',
    'CREATE TABLE sync_queue (id TEXT PRIMARY KEY, session_id TEXT, payload_json TEXT, attempts INTEGER, status TEXT, created_at TEXT)',
    'CREATE TABLE catalog_suggestion_queue (id INTEGER PRIMARY KEY AUTOINCREMENT, kind TEXT, name TEXT, municipality_id TEXT, created_at TEXT)',
    'CREATE TABLE content_metadata (key TEXT PRIMARY KEY, value TEXT)',
  ];
  for (final sql in statements) {
    await db.execute(sql);
  }
}

Future<void> _createNewSchema(dynamic db) async {
  // Esquema nuevo simulado: user_profile sin legacy_col y sin la tabla
  // catalog_suggestion_queue (cambio de esquema entre versiones).
  final statements = [
    'CREATE TABLE user_profile (id TEXT PRIMARY KEY, name TEXT)',
    'CREATE TABLE user_languages (id INTEGER PRIMARY KEY AUTOINCREMENT, profile_id TEXT, language_id TEXT, type TEXT, custom_name TEXT)',
    'CREATE TABLE test_sessions (id TEXT PRIMARY KEY, started_at TEXT, completed_at TEXT, current_index INTEGER, question_order TEXT, open_answer TEXT)',
    'CREATE TABLE test_answers (session_id TEXT, question_id INTEGER, value REAL)',
    'CREATE TABLE career_open_answers (session_id TEXT, career_id TEXT, question_text TEXT, answer TEXT)',
    'CREATE TABLE test_results (id TEXT PRIMARY KEY, session_id TEXT, score_r REAL, is_synced INTEGER, created_at TEXT)',
    'CREATE TABLE sync_queue (id TEXT PRIMARY KEY, session_id TEXT, payload_json TEXT, attempts INTEGER, status TEXT, created_at TEXT)',
    'CREATE TABLE content_metadata (key TEXT PRIMARY KEY, value TEXT)',
  ];
  for (final sql in statements) {
    await db.execute(sql);
  }
  // El asset nuevo trae su propia versión de catálogo sembrada.
  await db.insert('content_metadata', {
    'key': 'server_catalog_version',
    'value': '1',
  });
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('filterRow conserva solo columnas existentes en destino', () {
    expect(
      DbSalvage.filterRow({'a': 1, 'b': 2, 'c': 3}, {'a', 'c'}),
      {'a': 1, 'c': 3},
    );
  });

  test('salva y restaura los datos del usuario entre versiones', () async {
    final dir = await Directory.systemTemp.createTemp('db_salvage_test');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    final oldDb = await openDatabase(p.join(dir.path, 'old.db'));
    addTearDown(oldDb.close);
    await _createOldSchema(oldDb);
    await oldDb.insert('user_profile', {
      'id': 'p1',
      'name': 'Ana',
      'legacy_col': 'x',
    });
    await oldDb.insert('user_languages', {
      'profile_id': 'p1',
      'language_id': 'lan_1',
      'type': 'idioma',
      'custom_name': null,
    });
    await oldDb.insert('test_sessions', {
      'id': 's1',
      'started_at': '2026-01-01',
      'completed_at': null,
      'current_index': 1,
      'question_order': '1,2',
      'open_answer': '',
    });
    await oldDb.insert('test_answers', {
      'session_id': 's1',
      'question_id': 1,
      'value': 7.5,
    });
    await oldDb.insert('test_results', {
      'id': 'r1',
      'session_id': 's1',
      'score_r': 25.0,
      'is_synced': 0,
      'created_at': '2026-01-01',
    });
    await oldDb.insert('sync_queue', {
      'id': 'r1',
      'session_id': 's1',
      'payload_json': '{"a":1}',
      'attempts': 2,
      'status': 'pending',
      'created_at': '2026-01-01',
    });
    await oldDb.insert('catalog_suggestion_queue', {
      'kind': 'lengua',
      'name': 'Test',
      'municipality_id': null,
      'created_at': '2026-01-01',
    });
    await oldDb.insert('content_metadata', {
      'key': 'server_catalog_version',
      'value': '9',
    });
    await oldDb.insert('content_metadata', {
      'key': 'active_session_id',
      'value': 's1',
    });
    await oldDb.insert('content_metadata', {
      'key': 'otra_llave',
      'value': 'zzz',
    });

    final newDb = await openDatabase(p.join(dir.path, 'new.db'));
    addTearDown(newDb.close);
    await _createNewSchema(newDb);

    final salvaged = await DbSalvage.readAll(oldDb);
    final counts = await DbSalvage.restore(newDb, salvaged);

    expect(counts['user_profile'], 1);
    expect(counts['sync_queue'], 1);
    // La tabla que el esquema nuevo eliminó se omite sin romper.
    expect(counts.containsKey('catalog_suggestion_queue'), isFalse);

    final profiles = await newDb.query('user_profile');
    expect(profiles.single['name'], 'Ana');
    expect(profiles.single.containsKey('legacy_col'), isFalse);

    final answers = await newDb.query('test_answers');
    expect(answers.single['value'], 7.5);

    final results = await newDb.query('test_results');
    expect(results.single['id'], 'r1');

    final queue = await newDb.query('sync_queue');
    expect(queue.single['attempts'], 2);
    expect(queue.single['status'], 'pending');

    final metadata = await newDb.query('content_metadata');
    final byKey = {for (final r in metadata) r['key']: r['value']};
    expect(byKey['server_catalog_version'], '9');
    expect(byKey['active_session_id'], 's1');
    expect(byKey.containsKey('otra_llave'), isFalse);
  });

  test('restaura con FK activas: perfil con escuela sugerida pendiente',
      () async {
    final dir = await Directory.systemTemp.createTemp('db_salvage_fk');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    const ddl = [
      'CREATE TABLE municipalities (id TEXT PRIMARY KEY, name TEXT)',
      'CREATE TABLE schools (id TEXT PRIMARY KEY, name TEXT)',
      'CREATE TABLE catalog_suggestion_queue (id INTEGER PRIMARY KEY AUTOINCREMENT, kind TEXT, name TEXT, municipality_id TEXT, created_at TEXT, variant TEXT, FOREIGN KEY(municipality_id) REFERENCES municipalities(id))',
      'CREATE TABLE user_profile (id TEXT PRIMARY KEY, name TEXT, school_id TEXT, pending_school_suggestion_id INTEGER, FOREIGN KEY(school_id) REFERENCES schools(id), FOREIGN KEY(pending_school_suggestion_id) REFERENCES catalog_suggestion_queue(id))',
    ];

    final oldDb = await openDatabase(p.join(dir.path, 'old.db'));
    addTearDown(oldDb.close);
    for (final sql in ddl) {
      await oldDb.execute(sql);
    }
    await oldDb.insert('municipalities', {'id': 'm1', 'name': 'Tuxtepec'});
    await oldDb.insert('catalog_suggestion_queue', {
      'kind': 'escuela',
      'name': 'Escuela X',
      'municipality_id': 'm1',
      'created_at': '2026-01-01',
      'variant': null,
    });
    await oldDb.insert('user_profile', {
      'id': '1',
      'name': 'Ana',
      'school_id': null,
      'pending_school_suggestion_id': 1,
    });

    final newDb = await openDatabase(p.join(dir.path, 'new.db'));
    addTearDown(newDb.close);
    for (final sql in ddl) {
      await newDb.execute(sql);
    }
    // El asset nuevo ya trae su catálogo (municipios); las FK quedan ON,
    // igual que en AppDatabase al restaurar.
    await newDb.insert('municipalities', {'id': 'm1', 'name': 'Tuxtepec'});
    await newDb.execute('PRAGMA foreign_keys = ON');

    final salvaged = await DbSalvage.readAll(oldDb);
    final counts = await DbSalvage.restore(newDb, salvaged);

    expect(counts['catalog_suggestion_queue'], 1);
    expect(counts['user_profile'], 1);
    final profiles = await newDb.query('user_profile');
    expect(profiles.single['pending_school_suggestion_id'], 1);
  });
}
