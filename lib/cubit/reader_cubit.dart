import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/models/passage.dart';
import '../data/repository/passage_repository.dart';

enum ReaderStatus { restoring, ready }

class ReaderState {
  const ReaderState({
    required this.passage,
    this.status = ReaderStatus.restoring,
    this.initialOffset = 0,
    this.errorMessage,
  });

  final Passage passage;
  final ReaderStatus status;

  /// Scroll offset restored from the last session.
  final double initialOffset;
  final String? errorMessage;
}

/// Owns one open passage: restoring the saved reading position and writing it
/// back as the reader scrolls.
class ReaderCubit extends Cubit<ReaderState> {
  ReaderCubit({required this._repository, required Passage passage})
    : super(ReaderState(passage: passage));

  final PassageRepository _repository;

  Future<void> restorePosition() async {
    try {
      final offset = await _repository.readReadingPosition(state.passage.id);
      if (isClosed) return;
      emit(
        ReaderState(
          passage: state.passage,
          status: ReaderStatus.ready,
          initialOffset: offset,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        ReaderState(
          passage: state.passage,
          status: ReaderStatus.ready,
          errorMessage: 'Could not restore the last reading position: $error',
        ),
      );
    }
  }

  /// Best effort: a failed write must not interrupt reading.
  Future<void> savePosition(double offset) async {
    if (!offset.isFinite || offset < 0) return;
    try {
      await _repository.saveReadingPosition(state.passage.id, offset);
    } catch (_) {
      // Losing one scroll position is not worth breaking the reader over.
    }
  }
}
