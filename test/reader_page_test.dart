import 'package:arabic_reader_demo/app.dart';
import 'package:arabic_reader_demo/data/local/app_database.dart';
import 'package:arabic_reader_demo/data/models/passage.dart';
import 'package:arabic_reader_demo/data/models/reader_settings.dart';
import 'package:arabic_reader_demo/data/repository/sqflite_passage_repository.dart';
import 'package:arabic_reader_demo/data/source/passage_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FixedSource implements PassageSource {
  _FixedSource(this.passages);

  final List<Passage> passages;

  @override
  Future<List<Passage>> fetchPassages() async => passages;
}

const String _longTitle = 'نص طويل للاختبار';

/// Long enough that the reader has somewhere to scroll.
Passage _longPassage() => Passage(
  id: 'long',
  title: _longTitle,
  author: 'ابن المقفع',
  body: List<String>.filled(
    30,
    'هذا نصٌّ تجريبي طويل، غايته أن يجعل الصفحة قابلة للتمرير حتى نختبر حفظ '
    'موضع القراءة واستعادته بعد إعادة فتح النص.',
  ).join('\n\n'),
);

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
      source: _FixedSource(<Passage>[_longPassage()]),
    );
  });

  tearDown(() async {
    await database.close();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(ArabicReaderApp(repository: repository));
    await tester.pumpAndSettle();
  }

  Future<void> openPassage(WidgetTester tester) async {
    await tester.tap(find.text(_longTitle));
    await tester.pumpAndSettle();
  }

  double bodyFontSize(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('reader-body'))).style!.fontSize!;

  testWidgets('lists the cached passage with its author', (tester) async {
    // Second launch: the list is served from the sqflite cache.
    await repository.loadLibrary();
    await pumpApp(tester);

    expect(find.text(_longTitle), findsOneWidget);
    expect(find.textContaining('ابن المقفع'), findsOneWidget);
    expect(find.textContaining('تُعرض النسخ المحفوظة'), findsOneWidget);
  });

  testWidgets('opens the passage in a right-to-left reader', (tester) async {
    await pumpApp(tester);
    await openPassage(tester);

    final body = find.byKey(const Key('reader-body'));
    expect(body, findsOneWidget);

    final direction = tester.widget<Directionality>(
      find.ancestor(of: body, matching: find.byType(Directionality)).first,
    );
    expect(direction.textDirection, TextDirection.rtl);
    expect(tester.widget<Text>(body).textAlign, TextAlign.start);
  });

  testWidgets('font size buttons resize the body and persist the choice', (
    tester,
  ) async {
    await pumpApp(tester);
    await openPassage(tester);

    expect(bodyFontSize(tester), ReaderSettings.defaultFontSize);

    await tester.tap(find.byKey(const Key('font-increase')));
    await tester.pumpAndSettle();
    expect(
      bodyFontSize(tester),
      ReaderSettings.defaultFontSize + ReaderSettings.fontSizeStep,
    );

    await tester.tap(find.byKey(const Key('font-decrease')));
    await tester.pumpAndSettle();
    expect(bodyFontSize(tester), ReaderSettings.defaultFontSize);

    await tester.tap(find.byKey(const Key('font-increase')));
    await tester.pumpAndSettle();
    final stored = await repository.loadSettings();
    expect(
      stored.fontSize,
      ReaderSettings.defaultFontSize + ReaderSettings.fontSizeStep,
    );
  });

  testWidgets('dark mode toggle switches the app theme', (tester) async {
    await pumpApp(tester);

    ThemeData theme() => Theme.of(tester.element(find.byType(Scaffold).first));

    expect(theme().brightness, Brightness.light);

    await tester.tap(find.byKey(const Key('theme-toggle')));
    await tester.pumpAndSettle();

    expect(theme().brightness, Brightness.dark);
    expect((await repository.loadSettings()).darkMode, isTrue);
  });

  testWidgets('restores the saved reading position', (tester) async {
    await repository.loadLibrary();
    await repository.saveReadingPosition('long', 320);

    await pumpApp(tester);
    await openPassage(tester);

    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(SingleChildScrollView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scrollable.position.maxScrollExtent, greaterThan(320));
    expect(scrollable.position.pixels, closeTo(320, 1));
  });

  testWidgets('writes the position back when the reader stops scrolling', (
    tester,
  ) async {
    await pumpApp(tester);
    await openPassage(tester);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();

    expect(await repository.readReadingPosition('long'), greaterThan(0));
  });
}
