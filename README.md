# arabic_reader_demo

A small Flutter app for reading short Arabic texts offline: a library screen, an
RTL reader with adjustable type, a dark theme, audio playback for the texts that
have a recording, and a sqflite cache that keeps the texts on the device.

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
- **Audio.** A passage that ships with a recording gets a play/pause bar with
  its position; the clip is a bundled asset played through `just_audio`. The
  player sits behind an interface, so the controller is tested with a fake and
  a broken player shows an error instead of taking the screen down.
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
  audio/                        AudioPlayerHandle, its just_audio implementation
  cubit/                        library, settings, reader and audio cubits
  ui/                           library page, reader page, audio bar
assets/data/passages.json       the five texts, with their sources
assets/audio/                   the one bundled recording
CREDITS.md                      where the recording and the texts came from
```

The UI only talks to `PassageRepository`. `PassageSource` is the seam where a
real app would put HTTP: swap `AssetPassageSource` for an HTTP client and the
cache, the cubits and the screens do not change.

Three tables: `passages` (the cache, including the recording's asset path),
`reading_progress` (one row per text) and `settings` (key/value for font size
and theme). The schema is at version 2: version 1 had no `audio` column, and
`onUpgrade` adds it, so a cache written by the first version keeps working.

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

33 tests:

- 12 unit tests over the repository and cache: the first load fills the cache,
  later loads do not touch the source, a failed refresh keeps the cache, an
  empty cache plus a failing source throws, a successful refresh replaces the
  cache, a recording survives the cache round trip, a version 1 database is
  upgraded, reading position and settings round-trip, and JSON parsing handles
  bad entries and the `audio` field.
- 11 controller tests for audio (`test/audio_cubit_test.dart`) against a fake
  player: play loads the clip and starts it, pause keeps the position, resuming
  does not reload, toggle alternates, stop and the end of the clip rewind to
  zero, positions reach the state, and three failure paths (cannot load, cannot
  start, fails mid-clip) end in an error state instead of an exception.
- 10 widget tests: the list renders, the reader is RTL, font size changes and
  persists, the theme toggle works, the saved position is restored, scrolling
  writes the position back, the audio bar plays and pauses the open passage's
  clip, a passage without a recording shows no player, a failing player shows
  its error and leaves the text readable, and the clip really is in the bundle.

The same two commands run in CI on every push and pull request.

## Screenshots

<!-- Replace this section with real screenshots from a device or emulator. -->

_Placeholder: add a library screenshot and a reader screenshot here._

## Honest limitations

- The "remote" source is a bundled JSON asset standing in for an API. The cache
  path around it is real and covered by tests, but nothing here makes a network
  call.
- The texts are short excerpts, not full works.
- **CI tests the audio controller, not a speaker.** The test suite drives a fake
  player and asserts on the state the controller emits; the continuous
  integration runner has no sound device, so nothing in CI proves that a real
  device makes noise, and no test here covers `just_audio`'s own asset loading.
  Treat "the audio works" as: the controller is tested, the plugin wiring is
  not.
- **Only one text has a recording.** The clip is Article 1 of the Universal
  Declaration of Human Rights, and the passage that carries it is the same text.
  The other four texts open without a player rather than play a clip that does
  not match the words on screen.
- Audio is play/pause only: no scrubbing, no speed control, no background
  playback or notification controls, and no audio focus handling beyond what
  `just_audio` does by default.
- No search, no bookmarks, no annotations, no pagination (it is one scroll view).
- Reading position is a scroll offset in pixels, which is stable for the same
  font size and window width; changing the font size moves the text, not the
  offset.

## Audio

The reader has a play/pause bar for any passage that ships with a recording.
One does:

- **Clip:** `assets/audio/udhr-art1-ar.ogg` - 12.6 seconds of Arabic, Article 1
  of the Universal Declaration of Human Rights, read by Faris for LibriVox.
- **Licence:** public domain. LibriVox releases its recordings into the public
  domain, and the Wikimedia Commons file page carries that dedication plus a
  "Copyrighted free use" tag. No attribution is required; it is in
  [CREDITS.md](CREDITS.md) anyway, with the source page and the file it was cut
  from.
- **Source:** [the Commons file page](https://commons.wikimedia.org/wiki/File:Universal_Declaration_of_Human_Rights_-_arz_-_ef_-_Art1.ogg).

It plays through `just_audio` from the app bundle: a passage in
`assets/data/passages.json` names its recording in an `audio` field, the reader
builds an `AudioCubit` for it, and the bar calls `play` and `pause` on it. The
player is reached through `AudioPlayerHandle`, so the tests swap in a fake and
the widget tree never touches a platform channel. Only Android is set up, as
before; `just_audio` needs no extra Android configuration for asset playback.

## Texts

The four passages are public-domain Arabic texts, transcribed from Arabic
Wikisource and truncated with an ellipsis where the excerpt stops:

- أبو الطيب المتنبي, على قدر أهل العزم (seven verses)
- ابن المقفع, كليلة ودمنة: باب الأسد والثور (opening)
- ابن المقفع, كليلة ودمنة: باب الحمامة المطوقة (opening)
- ابن خلدون, المقدمة: في فضل علم التاريخ (opening)
- الجمعية العامة للأمم المتحدة, الإعلان العالمي لحقوق الإنسان: المادة الأولى
  (the text the bundled recording reads)

Each entry in `assets/data/passages.json` keeps its `source` URL.

## License

MIT, see [LICENSE](LICENSE).
