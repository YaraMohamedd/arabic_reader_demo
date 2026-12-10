import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../audio/audio_player_handle.dart';

enum AudioStatus { idle, loading, playing, paused, failed }

/// What the audio bar shows for the recording attached to the open passage.
class AudioPlaybackState {
  const AudioPlaybackState({
    this.status = AudioStatus.idle,
    this.position = Duration.zero,
    this.duration,
    this.errorMessage,
  });

  final AudioStatus status;
  final Duration position;

  /// Length of the clip, once the player knows it.
  final Duration? duration;

  /// Set when the player failed: the reader shows it and keeps working.
  final String? errorMessage;

  bool get isPlaying => status == AudioStatus.playing;
  bool get isLoading => status == AudioStatus.loading;
  bool get hasFailed => status == AudioStatus.failed;

  /// 0..1, or null while the length is unknown.
  double? get progress {
    final total = duration;
    if (total == null || total.inMilliseconds <= 0) return null;
    final value = position.inMilliseconds / total.inMilliseconds;
    return value.clamp(0, 1).toDouble();
  }
}

/// Plays the recording bundled for one passage.
///
/// Every call into the player is guarded: a player that cannot load the asset,
/// or that fails mid-clip, ends up as [AudioStatus.failed] with a message the
/// reader can show. Reading the text never depends on the sound working.
class AudioCubit extends Cubit<AudioPlaybackState> {
  AudioCubit(this._handle, this._assetPath)
    : super(const AudioPlaybackState()) {
    _subscription = _handle.events.listen(
      _onEvent,
      onError: (Object error) => _fail(error),
    );
  }

  final AudioPlayerHandle _handle;
  final String _assetPath;
  StreamSubscription<AudioEvent>? _subscription;
  bool _loaded = false;

  Future<void> toggle() => state.isPlaying ? pause() : play();

  Future<void> play() async {
    if (state.isLoading) return;
    try {
      if (!_loaded) {
        _emit(
          AudioPlaybackState(
            status: AudioStatus.loading,
            duration: state.duration,
          ),
        );
        final duration = await _handle.load(_assetPath);
        _loaded = true;
        if (isClosed) return;
        _emit(AudioPlaybackState(status: AudioStatus.idle, duration: duration));
      }
      await _handle.play();
      if (isClosed) return;
      _emit(
        AudioPlaybackState(
          status: AudioStatus.playing,
          position: state.position,
          duration: state.duration,
        ),
      );
    } catch (error) {
      _fail(error);
    }
  }

  Future<void> pause() async {
    if (!state.isPlaying) return;
    try {
      await _handle.pause();
      if (isClosed) return;
      _emit(
        AudioPlaybackState(
          status: AudioStatus.paused,
          position: state.position,
          duration: state.duration,
        ),
      );
    } catch (error) {
      _fail(error);
    }
  }

  /// Stops playback and rewinds the clip, which is what leaving the passage or
  /// starting the clip again does.
  Future<void> stop() async {
    if (!_loaded) {
      _emit(const AudioPlaybackState());
      return;
    }
    try {
      if (state.isPlaying) await _handle.pause();
      await _handle.seek(Duration.zero);
      if (isClosed) return;
      _emit(
        AudioPlaybackState(
          status: AudioStatus.paused,
          duration: state.duration,
        ),
      );
    } catch (error) {
      _fail(error);
    }
  }

  void _onEvent(AudioEvent event) {
    if (isClosed) return;
    switch (event) {
      case AudioPositionEvent(:final position, :final duration):
        _emit(
          AudioPlaybackState(
            status: state.status,
            position: position,
            duration: duration ?? state.duration,
            errorMessage: state.errorMessage,
          ),
        );
      case AudioCompletedEvent():
        unawaited(_rewindAfterCompletion());
      case AudioFailureEvent(:final message):
        _emit(
          AudioPlaybackState(
            status: AudioStatus.failed,
            position: state.position,
            duration: state.duration,
            errorMessage: message,
          ),
        );
    }
  }

  /// A finished clip goes back to its start so the button plays it again.
  Future<void> _rewindAfterCompletion() async {
    try {
      await _handle.seek(Duration.zero);
    } catch (_) {
      // Rewinding is cosmetic; the clip is over either way.
    }
    if (isClosed) return;
    _emit(
      AudioPlaybackState(status: AudioStatus.paused, duration: state.duration),
    );
  }

  void _fail(Object error) {
    if (isClosed) return;
    _emit(
      AudioPlaybackState(
        status: AudioStatus.failed,
        position: state.position,
        duration: state.duration,
        errorMessage: 'تعذّر تشغيل التسجيل: $error',
      ),
    );
  }

  void _emit(AudioPlaybackState next) {
    if (isClosed) return;
    emit(next);
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    try {
      await _handle.dispose();
    } catch (_) {
      // Disposing a broken player must not throw out of the widget tree.
    }
    return super.close();
  }
}
