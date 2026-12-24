import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'db_salvage.dart';

class AppDatabase {
  AppDatabase._();

  static final instance = AppDatabase._();

  /// Incrementar este valor cada vez que cambie el contenido de
  /// `assets/database/app_vocacional_catalog.db`. Fuerza a que los
  /// dispositivos ya instalados sustituyan su archivo local (que podría
  /// conservar tablas o catálogos antiguos, como `avatar_configuration`).
  static const _assetDbVersion = 10;

  static const _assetPath = 'assets/database/app_vocacional_catalog.db';
  static const _dbFileName = 'app_vocacional_ittux.db';

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;

    final root = await getDatabasesPath();
    final dbPath = join(root, _dbFileName);

    await _ensureAssetDb(dbPath);

    _db = await openDatabase(
      dbPath,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
    return _db!;
  }

  /// Copia la base preconstruida desde assets la primera vez, o cuando la
  /// versión del asset difiere de la que ya está instalada en el dispositivo.
  ///
  /// Al reemplazar (cambio de versión del asset) PRIMERO se salvan las
  /// tablas de usuario de la BD anterior y se restauran en la nueva
  /// (ver DbSalvage): los catálogos los posee el asset/sync, pero el
  /// perfil, los resultados y las colas del usuario nunca se pierden
  /// por un cambio de versión de la BD de catálogo.
  Future<void> _ensureAssetDb(String dbPath) async {
    final dbFile = File(dbPath);
    final marker = File('$dbPath.version');

    final installedVersion =
        await marker.exists() ? (await marker.readAsString()).trim() : null;
    final upToDate =
        await dbFile.exists() && installedVersion == '$_assetDbVersion';
    if (upToDate) return;

    // Salvar los datos de usuario de la versión anterior, si existe.
    SalvagedUserData? salvaged;
    if (await dbFile.exists()) {
      try {
        final oldDb = await openDatabase(dbPath, readOnly: true);
        try {
          salvaged = await DbSalvage.readAll(oldDb);
        } finally {
          await oldDb.close();
        }
      } catch (error) {
        debugPrint('AppDatabase: no se pudo salvar la BD anterior: $error');
      }
    }

    final data = await rootBundle.load(_assetPath);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );

    // Eliminar el archivo anterior y sus auxiliares antes de reemplazarlo.
    for (final suffix in const ['', '-wal', '-shm', '-journal']) {
      final aux = File('$dbPath$suffix');
      if (await aux.exists()) {
        await aux.delete();
      }
    }

    await dbFile.writeAsBytes(bytes, flush: true);
    await marker.writeAsString('$_assetDbVersion', flush: true);

    // Restaurar el perfil, resultados y colas del usuario en la BD nueva.
    if (salvaged != null) {
      try {
        final newDb = await openDatabase(
          dbPath,
          onConfigure: (db) async {
            await db.execute('PRAGMA foreign_keys = ON');
          },
        );
        try {
          final counts = await DbSalvage.restore(newDb, salvaged);
          debugPrint('AppDatabase: datos de usuario salvados: $counts');
        } finally {
          await newDb.close();
        }
      } catch (error) {
        debugPrint(
          'AppDatabase: no se pudieron restaurar los datos salvados: $error',
        );
      }
    }
  }
}
