/// What the reader needs from an audio player, and nothing more.
///
/// The playback controller talks to this interface instead of to a plugin, so
/// it can be driven by a fake in tests: CI has no speaker and no platform
/// channel, and the tests assert on the calls the controller makes and the
/// state it emits.
abstract class AudioPlayerHandle {
  /// Position, duration, completion and failure updates from the player.
  Stream<AudioEvent> get events;

  /// Loads [assetPath] from the app bundle and returns its length when known.
  Future<Duration?> load(String assetPath);

  /// Starts or resumes playback.
  Future<void> play();

  Future<void> pause();

  Future<void> seek(Duration position);

  Future<void> dispose();
}

/// Something the player reported while it was running.
sealed class AudioEvent {
  const AudioEvent();
}

/// Playback reached [position]; [duration] is set when the player knows it.
class AudioPositionEvent extends AudioEvent {
  const AudioPositionEvent({required this.position, this.duration});

  final Duration position;
  final Duration? duration;
}

/// The clip reached its end.
class AudioCompletedEvent extends AudioEvent {
  const AudioCompletedEvent();
}

/// The player broke while running; [message] is what it reported.
class AudioFailureEvent extends AudioEvent {
  const AudioFailureEvent(this.message);

  final String message;
}

/// Builds one handle per open passage.
abstract class AudioHandleFactory {
  AudioPlayerHandle create();
}
