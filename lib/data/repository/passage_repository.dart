import '../models/passage.dart';
import '../models/reader_settings.dart';

/// What the library screen shows after a load, including where it came from.
class LibrarySnapshot {
  const LibrarySnapshot({
    required this.passages,
    required this.fromCache,
    this.cachedAt,
    this.refreshError,
  });

  final List<Passage> passages;

  /// True when the list was served from the sqflite cache.
  final bool fromCache;

  /// When the cached copy was written, if it came from the cache.
  final DateTime? cachedAt;

  /// Set when a refresh failed and the cached copy was served instead.
  final String? refreshError;
}

/// Raised when there is nothing to show: the source failed and the cache is empty.
class LibraryLoadException implements Exception {
  const LibraryLoadException(this.message);

  final String message;

  @override
  String toString() => 'LibraryLoadException: $message';
}

/// The single boundary the UI talks to for content and reading state.
abstract class PassageRepository {
  /// Cache-first: serves the sqflite copy when there is one, otherwise fills the
  /// cache from [PassageSource]. A failed refresh keeps the cached copy.
  Future<LibrarySnapshot> loadLibrary({bool forceRefresh = false});

  Future<void> saveReadingPosition(String passageId, double offset);

  Future<double> readReadingPosition(String passageId);

  Future<ReaderSettings> loadSettings();

  Future<void> saveSettings(ReaderSettings settings);
}
