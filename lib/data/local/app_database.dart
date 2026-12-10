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
  static const int schemaVersion = 2;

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
        onUpgrade: _upgradeSchema,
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
        audio TEXT,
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

  /// v2 added the `audio` column, which keeps a passage's recording through the
  /// cache. Rows written by v1 simply have no recording.
  Future<void> _upgradeSchema(Database db, int from, int to) async {
    if (from < 2) {
      await db.execute('ALTER TABLE passages ADD COLUMN audio TEXT');
    }
  }

  Future<void> close() async {
    final db = _database;
    _database = null;
    await db?.close();
  }
}
