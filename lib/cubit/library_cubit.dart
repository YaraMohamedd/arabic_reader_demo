import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/models/passage.dart';
import '../data/repository/passage_repository.dart';

enum LibraryStatus { loading, ready, failed }

/// The library list plus the provenance the screen shows (cache or fresh).
class LibraryState {
  const LibraryState({
    this.status = LibraryStatus.loading,
    this.passages = const <Passage>[],
    this.fromCache = true,
    this.cachedAt,
    this.refreshError,
    this.errorMessage,
  });

  final LibraryStatus status;
  final List<Passage> passages;
  final bool fromCache;
  final DateTime? cachedAt;
  final String? refreshError;
  final String? errorMessage;
}

class LibraryCubit extends Cubit<LibraryState> {
  LibraryCubit(this._repository) : super(const LibraryState());

  final PassageRepository _repository;

  Future<void> load({bool forceRefresh = false}) async {
    final previous = state;
    emit(
      LibraryState(
        passages: previous.passages,
        fromCache: previous.fromCache,
        cachedAt: previous.cachedAt,
      ),
    );
    try {
      final snapshot = await _repository.loadLibrary(forceRefresh: forceRefresh);
      if (isClosed) return;
      emit(
        LibraryState(
          status: LibraryStatus.ready,
          passages: snapshot.passages,
          fromCache: snapshot.fromCache,
          cachedAt: snapshot.cachedAt,
          refreshError: snapshot.refreshError,
        ),
      );
    } on LibraryLoadException catch (error) {
      if (isClosed) return;
      emit(
        LibraryState(
          status: LibraryStatus.failed,
          errorMessage: error.message,
        ),
      );
    }
  }
}
