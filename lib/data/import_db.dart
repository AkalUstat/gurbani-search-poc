import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class BaniDB {
  static Database? _db;

  static Future<Database> get instance async {
    final existing = _db;
    if (existing != null) return existing;

    _db = await _openFromAsset(
      assetPath: 'assets/db/banidb.db3',
      fileName: 'banidb.db3',
      readOnly: true,
    );
    return _db!;
  }

  static Future<Database> _openFromAsset({
    required String assetPath,
    required String fileName,
    required bool readOnly,
  }) async {
    final dbDir = await getDatabasesPath();
    final dbPath = join(dbDir, fileName);

    print('DB path: $dbPath');

    final exists = await databaseExists(dbPath);
    if (!exists) {
      await Directory(dirname(dbPath)).create(recursive: true);

      final data = await rootBundle.load(assetPath);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      await File(dbPath).writeAsBytes(bytes, flush: true);
    }

    return openDatabase(dbPath, readOnly: readOnly);
  }
}
