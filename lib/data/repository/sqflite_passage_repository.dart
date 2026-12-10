import 'package:sqflite/sqflite.dart';

import '../local/app_database.dart';
import '../models/passage.dart';
import '../models/reader_settings.dart';
import '../source/passage_source.dart';
import 'passage_repository.dart';

/// Cache-first repository backed by sqflite.
///
/// First load reads [PassageSource] and writes the cache; every later load is
/// served from the database, so the app opens and reads with no network and no
/// source at all. Pulling to refresh (or the refresh button) asks the source
/// again and keeps the cache when that fails.
class SqflitePassageRepository implements PassageRepository {
  SqflitePassageRepository({
    required this._database,
    required this._source,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AppDatabase _database;
  final PassageSource _source;
  final DateTime Function() _clock;

  @override
  Future<LibrarySnapshot> loadLibrary({bool forceRefresh = false}) async {
    final db = await _database.database;
    final cached = await _readCache(db);

    if (!forceRefresh && cached.passages.isNotEmpty) {
      return LibrarySnapshot(
        passages: cached.passages,
        fromCache: true,
        cachedAt: cached.cachedAt,
      );
    }

    try {
      final fresh = await _source.fetchPassages();
      final cachedAt = _clock();
      await _writeCache(db, fresh, cachedAt);
      return LibrarySnapshot(
        passages: fresh,
        fromCache: false,
        cachedAt: cachedAt,
      );
    } catch (error) {
      if (cached.passages.isNotEmpty) {
        return LibrarySnapshot(
          passages: cached.passages,
          fromCache: true,
          cachedAt: cached.cachedAt,
          refreshError: _describe(error),
        );
      }
      throw LibraryLoadException(
        'No passages are cached yet and the source failed: ${_describe(error)}',
      );
    }
  }

  @override
  Future<void> saveReadingPosition(String passageId, double offset) async {
    final db = await _database.database;
    await db.insert('reading_progress', <String, Object?>{
      'passage_id': passageId,
      'scroll_offset': offset,
      'updated_at': _clock().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<double> readReadingPosition(String passageId) async {
    final db = await _database.database;
    final rows = await db.query(
      'reading_progress',
      columns: <String>['scroll_offset'],
      where: 'passage_id = ?',
      whereArgs: <Object?>[passageId],
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    final value = rows.first['scroll_offset'];
    return value is num ? value.toDouble() : 0;
  }

  @override
  Future<ReaderSettings> loadSettings() async {
    final db = await _database.database;
    final rows = await db.query('settings');
    final values = <String, String>{
      for (final row in rows) row['key'] as String: row['value'] as String,
    };
    return ReaderSettings.fromStorage(values);
  }

  @override
  Future<void> saveSettings(ReaderSettings settings) async {
    final db = await _database.database;
    final batch = db.batch();
    settings.toStorage().forEach((key, value) {
      batch.insert('settings', <String, Object?>{
        'key': key,
        'value': value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    await batch.commit(noResult: true);
  }

  Future<_CachedLibrary> _readCache(Database db) async {
    final rows = await db.query('passages', orderBy: 'position ASC');
    if (rows.isEmpty) return const _CachedLibrary(<Passage>[], null);
    final passages = rows.map(_passageFromRow).toList(growable: false);
    final cachedAtMillis = rows.first['cached_at'] as int?;
    return _CachedLibrary(
      passages,
      cachedAtMillis == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(cachedAtMillis),
    );
  }

  Future<void> _writeCache(
    Database db,
    List<Passage> passages,
    DateTime cachedAt,
  ) async {
    final cachedAtMillis = cachedAt.millisecondsSinceEpoch;
    await db.transaction((txn) async {
      await txn.delete('passages');
      for (var index = 0; index < passages.length; index++) {
        final passage = passages[index];
        await txn.insert('passages', <String, Object?>{
          'id': passage.id,
          'title': passage.title,
          'author': passage.author,
          'body': passage.body,
          'kind': passage.kind.name,
          'source': passage.source,
          'audio': passage.audioAsset,
          'position': index,
          'cached_at': cachedAtMillis,
        });
      }
    });
  }

  Passage _passageFromRow(Map<String, Object?> row) => Passage(
    id: row['id'] as String,
    title: row['title'] as String,
    author: row['author'] as String,
    body: row['body'] as String,
    kind: row['kind'] == 'poem' ? PassageKind.poem : PassageKind.prose,
    source: row['source'] as String?,
    audioAsset: row['audio'] as String?,
  );
}

String _describe(Object error) =>
    error is LibraryLoadException ? error.message : error.toString();

class _CachedLibrary {
  const _CachedLibrary(this.passages, this.cachedAt);

  final List<Passage> passages;
  final DateTime? cachedAt;
}
