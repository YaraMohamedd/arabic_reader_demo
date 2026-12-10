import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Owns the sqflite connection and the schema behind the offline cache.
///
/// The factory and path are injectable so tests can run the same schema against
/// an in-memory database through sqflite_common_ffi, with no device involved.
class AppDatabase {
  AppDatabase({DatabaseFactory? factory, this._path})
    : _factory = factory ?? databaseFactory;

  static const String fileName = 'arabic_reader.db';
  static const int schemaVersion = 1;

  final DatabaseFactory _factory;
  final String? _path;
  Database? _database;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null) return existing;
    final opened = await _open();
    _database = opened;
    return opened;
  }

  Future<Database> _open() async {
    final path = _path ?? p.join(await _factory.getDatabasesPath(), fileName);
    return _factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onCreate: _createSchema,
      ),
    );
  }

  Future<void> _createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE passages (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        author TEXT NOT NULL,
        body TEXT NOT NULL,
        kind TEXT NOT NULL,
        source TEXT,
        position INTEGER NOT NULL,
        cached_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE reading_progress (
        passage_id TEXT PRIMARY KEY,
        scroll_offset REAL NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<void> close() async {
    final db = _database;
    _database = null;
    await db?.close();
  }
}
