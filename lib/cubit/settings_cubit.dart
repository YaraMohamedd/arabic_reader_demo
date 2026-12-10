import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/models/reader_settings.dart';
import '../data/repository/passage_repository.dart';

/// Reader preferences for the whole app: font size and theme.
class SettingsCubit extends Cubit<ReaderSettings> {
  SettingsCubit(this._repository) : super(const ReaderSettings());

  final PassageRepository _repository;

  Future<void> load() async {
    final stored = await _repository.loadSettings();
    if (isClosed) return;
    emit(stored);
  }

  Future<void> increaseFontSize() => _persist(state.withLargerFont());

  Future<void> decreaseFontSize() => _persist(state.withSmallerFont());

  Future<void> toggleTheme() => _persist(state.withToggledTheme());

  Future<void> _persist(ReaderSettings settings) async {
    if (isClosed) return;
    emit(settings);
    await _repository.saveSettings(settings);
  }
}
