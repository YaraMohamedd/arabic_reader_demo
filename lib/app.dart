import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import 'audio/audio_player_handle.dart';
import 'audio/just_audio_player_handle.dart';
import 'cubit/library_cubit.dart';
import 'cubit/settings_cubit.dart';
import 'data/models/reader_settings.dart';
import 'data/repository/passage_repository.dart';
import 'ui/library_page.dart';

/// Root widget: owns the app-level cubits and the Arabic, RTL theme.
class ArabicReaderApp extends StatelessWidget {
  const ArabicReaderApp({
    super.key,
    required this.repository,
    this.audioFactory = const JustAudioHandleFactory(),
  });

  final PassageRepository repository;

  /// Builds the player behind the reader's audio bar. Tests pass a fake so no
  /// platform channel is involved.
  final AudioHandleFactory audioFactory;

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<AudioHandleFactory>.value(
      value: audioFactory,
      child: RepositoryProvider<PassageRepository>.value(
        value: repository,
        child: MultiBlocProvider(
          providers: <BlocProvider<dynamic>>[
            BlocProvider<SettingsCubit>(
              create: (_) => SettingsCubit(repository)..load(),
            ),
            BlocProvider<LibraryCubit>(
              create: (_) => LibraryCubit(repository)..load(),
            ),
          ],
          child: BlocBuilder<SettingsCubit, ReaderSettings>(
            builder: (context, settings) => MaterialApp(
              title: 'قارئ عربي',
              debugShowCheckedModeBanner: false,
              theme: _buildTheme(Brightness.light),
              darkTheme: _buildTheme(Brightness.dark),
              themeMode: settings.darkMode ? ThemeMode.dark : ThemeMode.light,
              locale: const Locale('ar'),
              supportedLocales: const <Locale>[Locale('ar')],
              localizationsDelegates: <LocalizationsDelegate<dynamic>>[
                ...GlobalMaterialLocalizations.delegates,
                GlobalWidgetsLocalizations.delegate,
              ],
              home: const LibraryPage(),
            ),
          ),
        ),
      ),
    );
  }
}

ThemeData _buildTheme(Brightness brightness) => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF7A5230),
    brightness: brightness,
  ),
);
