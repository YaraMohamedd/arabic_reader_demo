# arabic_reader_demo

A small Flutter app for reading short Arabic texts offline: a library screen, an
RTL reader with adjustable type and a dark theme, and a sqflite cache that keeps
the texts on the device.

[![CI](https://github.com/YaraMohamedd/arabic_reader_demo/actions/workflows/ci.yml/badge.svg)](https://github.com/YaraMohamedd/arabic_reader_demo/actions/workflows/ci.yml)

**This is a demo, not a product.** It exists to show one slice of an app done
properly: a cache that actually caches, state in Cubits, and tests that run in CI
without a device. It is deliberately small.

## What it demonstrates

- **Offline-first loading.** The repository is cache-first: the first load reads
  the bundled JSON and writes it to sqflite, and every later load is served from
  the database. A failed refresh keeps the cached copy instead of emptying the
  screen.
- **Cubit state.** `LibraryCubit` (list + where it came from), `SettingsCubit`
  (font size and theme, persisted), `ReaderCubit` (one open text and its reading
  position).
- **RTL Arabic reading.** The whole app runs in Arabic with `Locale('ar')` and
  the Material Arabic localizations, so the directionality is real rather than a
  hard-coded `Directionality` wrapper.
- **Reader controls.** Font size from 16 to 34 in steps of 2, light/dark theme,
  and the scroll position saved on scroll end and restored when the text is
  opened again.
- **Tests without a device.** Repository and cache tests run against
  `sqflite_common_ffi`; the widget tests drive the real app with the same
  in-memory database.

## Architecture

```
lib/
  main.dart                     builds the repository and runs the app
  app.dart                      MaterialApp, Arabic locale, theme, app cubits
  data/
    models/                     Passage, ReaderSettings
    source/passage_source.dart  PassageSource -> AssetPassageSource (bundled JSON)
    local/app_database.dart     sqflite connection and schema
    repository/                 PassageRepository and its sqflite implementation
  cubit/                        library, settings and reader cubits
  ui/                           library page and reader page
assets/data/passages.json       the four texts, with their sources
```

The UI only talks to `PassageRepository`. `PassageSource` is the seam where a
real app would put HTTP: swap `AssetPassageSource` for an HTTP client and the
cache, the cubits and the screens do not change.

Three tables: `passages` (the cache), `reading_progress` (one row per text) and
`settings` (key/value for font size and theme).

## Run it

```bash
flutter pub get
flutter run          # Android device or emulator
```

Built and tested with Flutter 3.50.2 / Dart 3.14.2. Only the Android platform
folder is included; `flutter create --platforms=ios .` adds iOS if you want it.

## Tests

```bash
flutter analyze
flutter test
```

15 tests: 9 unit tests over the repository and cache (first load fills the cache,
later loads do not touch the source, a failed refresh keeps the cache, an empty
cache plus a failing source throws, a successful refresh replaces the cache,
reading position and settings round-trip, JSON parsing rejects bad entries) and
6 widget tests (the list renders, the reader is RTL, font size changes and
persists, the theme toggle works, the saved position is restored, and scrolling
writes the position back).

The same two commands run in CI on every push and pull request.

## Screenshots

<!-- Replace this section with real screenshots from a device or emulator. -->

_Placeholder: add a library screenshot and a reader screenshot here._

## Honest limitations

- The "remote" source is a bundled JSON asset standing in for an API. The cache
  path around it is real and covered by tests, but nothing here makes a network
  call.
- The texts are short excerpts, not full works.
- No audio. Playback would need a bundled asset to be worth wiring up, so it is
  left out rather than faked.
- No search, no bookmarks, no annotations, no pagination (it is one scroll view).
- Reading position is a scroll offset in pixels, which is stable for the same
  font size and window width; changing the font size moves the text, not the
  offset.

## Texts

The four passages are public-domain Arabic texts, transcribed from Arabic
Wikisource and truncated with an ellipsis where the excerpt stops:

- أبو الطيب المتنبي, على قدر أهل العزم (seven verses)
- ابن المقفع, كليلة ودمنة: باب الأسد والثور (opening)
- ابن المقفع, كليلة ودمنة: باب الحمامة المطوقة (opening)
- ابن خلدون, المقدمة: في فضل علم التاريخ (opening)

Each entry in `assets/data/passages.json` keeps its `source` URL.

## License

MIT, see [LICENSE](LICENSE).
