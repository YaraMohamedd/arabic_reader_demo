import 'dart:io';

import 'package:arabic_reader_demo/data/local/app_database.dart';
import 'package:arabic_reader_demo/data/models/passage.dart';
import 'package:arabic_reader_demo/data/models/reader_settings.dart';
import 'package:arabic_reader_demo/data/repository/passage_repository.dart';
import 'package:arabic_reader_demo/data/repository/sqflite_passage_repository.dart';
import 'package:arabic_reader_demo/data/source/passage_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const List<Passage> _seed = <Passage>[
  Passage(id: 'one', title: 'الأول', author: 'كاتب أول', body: 'نصّ الأول'),
  Passage(
    id: 'two',
    title: 'الثاني',
    author: 'كاتب ثانٍ',
    body: 'نصّ الثاني',
    kind: PassageKind.poem,
  ),
];

/// A stand-in for the bundled asset (or, in a real app, an HTTP API).
class _FakeSource implements PassageSource {
  _FakeSource(this.passages);

  List<Passage> passages;
  int calls = 0;
  bool offline = false;

  @override
  Future<List<Passage>> fetchPassages() async {
    calls++;
    if (offline) throw StateError('source unreachable');
    return passages;
  }
}

void main() {
  sqfliteFfiInit();

  late AppDatabase database;
  late _FakeSource source;
  late SqflitePassageRepository repository;

  setUp(() {
    database = AppDatabase(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    source = _FakeSource(_seed);
    repository = SqflitePassageRepository(database: database, source: source);
  });

  tearDown(() async {
    await database.close();
  });

  group('SqflitePassageRepository cache', () {
    test('fills the cache from the source on the first load', () async {
      final snapshot = await repository.loadLibrary();

      expect(snapshot.fromCache, isFalse);
      expect(snapshot.passages.map((passage) => passage.id), <String>[
        'one',
        'two',
      ]);
      expect(source.calls, 1);

      final db = await database.database;
      final rows = await db.query('passages', orderBy: 'position ASC');
      expect(rows, hasLength(2));
      expect(rows.first['title'], 'الأول');
    });

    test('serves later loads from the cache without the source', () async {
      await repository.loadLibrary();
      final second = await repository.loadLibrary();

      expect(second.fromCache, isTrue);
      expect(second.passages.map((passage) => passage.title), <String>[
        'الأول',
        'الثاني',
      ]);
      expect(second.passages.last.kind, PassageKind.poem);
      expect(second.cachedAt, isNotNull);
      expect(source.calls, 1);
    });

    test('keeps serving the cache when a refresh fails', () async {
      await repository.loadLibrary();
      source.offline = true;

      final refreshed = await repository.loadLibrary(forceRefresh: true);

      expect(refreshed.fromCache, isTrue);
      expect(refreshed.refreshError, isNotNull);
      expect(refreshed.passages, hasLength(2));
    });

    test('throws when the source fails and nothing is cached', () async {
      source.offline = true;

      await expectLater(
        repository.loadLibrary(),
        throwsA(isA<LibraryLoadException>()),
      );
    });

    test('replaces the cache when a refresh succeeds', () async {
      await repository.loadLibrary();
      source.passages = const <Passage>[
        Passage(id: 'three', title: 'الثالث', author: 'كاتب ثالث', body: 'نصّ'),
      ];

      final refreshed = await repository.loadLibrary(forceRefresh: true);

      expect(refreshed.fromCache, isFalse);
      expect(refreshed.passages.single.id, 'three');

      final fromCache = await repository.loadLibrary();
      expect(fromCache.fromCache, isTrue);
      expect(fromCache.passages.single.title, 'الثالث');
    });
  });

  group('SqflitePassageRepository audio', () {
    test('keeps a passage recording through the cache', () async {
      source.passages = const <Passage>[
        Passage(
          id: 'spoken',
          title: 'نص مسموع',
          author: 'كاتب',
          body: 'نصّ',
          audioAsset: 'assets/audio/udhr-art1-ar.ogg',
        ),
      ];

      final first = await repository.loadLibrary();
      expect(first.passages.single.audioAsset, 'assets/audio/udhr-art1-ar.ogg');

      final cached = await repository.loadLibrary();
      expect(cached.fromCache, isTrue);
      expect(
        cached.passages.single.audioAsset,
        'assets/audio/udhr-art1-ar.ogg',
      );
      expect(cached.passages.single.hasAudio, isTrue);
    });

    test('upgrades a version 1 cache that has no audio column', () async {
      final directory = Directory.systemTemp.createTempSync('arabic_reader');
      final path = '${directory.path}/v1.db';
      final legacy = await databaseFactoryFfiNoIsolate.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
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
          },
        ),
      );
      await legacy.close();

      final upgraded = AppDatabase(
        factory: databaseFactoryFfiNoIsolate,
        path: path,
      );
      final repository = SqflitePassageRepository(
        database: upgraded,
        source: _FakeSource(_seed),
      );
      addTearDown(() async {
        await upgraded.close();
        directory.deleteSync(recursive: true);
      });

      final snapshot = await repository.loadLibrary();

      expect(snapshot.passages, hasLength(2));
      expect(snapshot.passages.first.audioAsset, isNull);
    });
  });

  group('SqflitePassageRepository reading state', () {
    test('round-trips the reading position', () async {
      await repository.saveReadingPosition('one', 421.5);

      expect(await repository.readReadingPosition('one'), 421.5);
      expect(await repository.readReadingPosition('never-opened'), 0);

      await repository.saveReadingPosition('one', 12);
      expect(await repository.readReadingPosition('one'), 12);
    });

    test('round-trips settings and falls back to defaults', () async {
      final defaults = await repository.loadSettings();
      expect(defaults.fontSize, ReaderSettings.defaultFontSize);
      expect(defaults.darkMode, isFalse);

      await repository.saveSettings(
        const ReaderSettings(fontSize: 28, darkMode: true),
      );
      final stored = await repository.loadSettings();
      expect(stored.fontSize, 28);
      expect(stored.darkMode, isTrue);
    });
  });

  group('Passage.fromJson', () {
    test('rejects entries that miss required fields', () {
      expect(
        () => Passage.fromJson(const <String, dynamic>{'id': 'x'}),
        throwsFormatException,
      );
    });

    test('reads the poem kind and keeps the source', () {
      final passage = Passage.fromJson(const <String, dynamic>{
        'id': 'p',
        'title': 't',
        'author': 'a',
        'body': 'b',
        'kind': 'poem',
        'source': 'https://example.org/p',
      });

      expect(passage.kind, PassageKind.poem);
      expect(passage.source, 'https://example.org/p');
    });

    test('reads the bundled recording and ignores a blank one', () {
      final spoken = Passage.fromJson(const <String, dynamic>{
        'id': 'p',
        'title': 't',
        'author': 'a',
        'body': 'b',
        'audio': 'assets/audio/udhr-art1-ar.ogg',
      });
      final silent = Passage.fromJson(const <String, dynamic>{
        'id': 'q',
        'title': 't',
        'author': 'a',
        'body': 'b',
        'audio': '',
      });

      expect(spoken.audioAsset, 'assets/audio/udhr-art1-ar.ogg');
      expect(spoken.hasAudio, isTrue);
      expect(silent.audioAsset, isNull);
      expect(silent.hasAudio, isFalse);
    });
  });
}
