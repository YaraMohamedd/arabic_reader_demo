import 'dart:async';

import 'package:arabic_reader_demo/app.dart';
import 'package:arabic_reader_demo/audio/audio_player_handle.dart';
import 'package:arabic_reader_demo/data/local/app_database.dart';
import 'package:arabic_reader_demo/data/models/passage.dart';
import 'package:arabic_reader_demo/data/repository/sqflite_passage_repository.dart';
import 'package:arabic_reader_demo/data/source/passage_source.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const String _clipPath = 'assets/audio/udhr-art1-ar.ogg';
const String _spokenTitle = 'الإعلان العالمي لحقوق الإنسان: المادة الأولى';
const String _silentTitle = 'نص بلا تسجيل';

class _FixedSource implements PassageSource {
  _FixedSource(this.passages);

  final List<Passage> passages;

  @override
  Future<List<Passage>> fetchPassages() async => passages;
}

class _FakePlayer implements AudioPlayerHandle {
  _FakePlayer({this.loadFails = false});

  final bool loadFails;
  final StreamController<AudioEvent> _events =
      StreamController<AudioEvent>.broadcast();
  int playCalls = 0;
  int pauseCalls = 0;

  @override
  Stream<AudioEvent> get events => _events.stream;

  @override
  Future<Duration?> load(String assetPath) async {
    if (loadFails) throw StateError('asset missing from the bundle');
    return const Duration(seconds: 13);
  }

  @override
  Future<void> play() async => playCalls++;

  @override
  Future<void> pause() async => pauseCalls++;

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> dispose() async => _events.close();
}

class _FakeFactory implements AudioHandleFactory {
  _FakeFactory(this.player);

  final AudioPlayerHandle player;
  int created = 0;

  @override
  AudioPlayerHandle create() {
    created++;
    return player;
  }
}

void main() {
  sqfliteFfiInit();

  late AppDatabase database;
  late SqflitePassageRepository repository;

  setUp(() {
    database = AppDatabase(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    repository = SqflitePassageRepository(
      database: database,
      source: _FixedSource(<Passage>[
        Passage(
          id: 'spoken',
          title: _spokenTitle,
          author: 'الجمعية العامة للأمم المتحدة',
          body: 'يولد جميع الناس أحرارًا متساوين في الكرامة والحقوق.',
          audioAsset: _clipPath,
        ),
        const Passage(
          id: 'silent',
          title: _silentTitle,
          author: 'ابن المقفع',
          body: 'نصٌّ بلا تسجيل صوتي.',
        ),
      ]),
    );
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> pumpApp(WidgetTester tester, AudioHandleFactory factory) async {
    await tester.pumpWidget(
      ArabicReaderApp(repository: repository, audioFactory: factory),
    );
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, String title) async {
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
  }

  testWidgets('the reader plays and pauses the clip of the open passage', (
    tester,
  ) async {
    final player = _FakePlayer();
    await pumpApp(tester, _FakeFactory(player));
    await open(tester, _spokenTitle);

    expect(find.byKey(const Key('audio-toggle')), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);

    await tester.tap(find.byKey(const Key('audio-toggle')));
    await tester.pumpAndSettle();

    expect(player.playCalls, 1);
    expect(find.byIcon(Icons.pause), findsOneWidget);

    await tester.tap(find.byKey(const Key('audio-toggle')));
    await tester.pumpAndSettle();

    expect(player.pauseCalls, 1);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
  });

  testWidgets('a passage without a recording shows no player', (tester) async {
    final factory = _FakeFactory(_FakePlayer());
    await pumpApp(tester, factory);
    await open(tester, _silentTitle);

    expect(find.byKey(const Key('audio-toggle')), findsNothing);
    expect(factory.created, 0);
    expect(find.byKey(const Key('reader-body')), findsOneWidget);
  });

  testWidgets('a failing player shows an error and leaves the text readable', (
    tester,
  ) async {
    await pumpApp(tester, _FakeFactory(_FakePlayer(loadFails: true)));
    await open(tester, _spokenTitle);

    await tester.tap(find.byKey(const Key('audio-toggle')));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('تعذّر تشغيل التسجيل'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Tooltip &&
            (widget.message ?? '').contains('asset missing'),
      ),
      findsOneWidget,
      reason: 'the player message stays available on the failed control',
    );
    expect(find.byKey(const Key('reader-body')), findsOneWidget);
  });

  test('the clip really is in the app bundle', () async {
    TestWidgetsFlutterBinding.ensureInitialized();

    final data = await rootBundle.load(_clipPath);

    expect(data.lengthInBytes, greaterThan(50000));
    // An Ogg stream starts with the "OggS" capture pattern.
    expect(String.fromCharCodes(data.buffer.asUint8List(0, 4)), 'OggS');
  });
}
