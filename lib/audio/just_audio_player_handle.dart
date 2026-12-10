import 'dart:async';

import 'package:just_audio/just_audio.dart';

import 'audio_player_handle.dart';

/// [AudioPlayerHandle] over the just_audio plugin.
///
/// This is the only file that imports the plugin, which keeps the controller
/// and its tests free of platform channels.
class JustAudioPlayerHandle implements AudioPlayerHandle {
  JustAudioPlayerHandle([AudioPlayer? player])
    : _player = player ?? AudioPlayer() {
    _subscriptions.add(
      _player.positionStream.listen(
        (position) => _emit(
          AudioPositionEvent(position: position, duration: _player.duration),
        ),
      ),
    );
    _subscriptions.add(
      _player.durationStream.listen(
        (duration) => _emit(
          AudioPositionEvent(position: _player.position, duration: duration),
        ),
      ),
    );
    _subscriptions.add(
      _player.playerStateStream.listen((state) {
        if (state.processingState == ProcessingState.completed) {
          _emit(const AudioCompletedEvent());
        }
      }),
    );
  }

  final AudioPlayer _player;
  final StreamController<AudioEvent> _events =
      StreamController<AudioEvent>.broadcast();
  final List<StreamSubscription<dynamic>> _subscriptions =
      <StreamSubscription<dynamic>>[];

  @override
  Stream<AudioEvent> get events => _events.stream;

  @override
  Future<Duration?> load(String assetPath) => _player.setAsset(assetPath);

  @override
  Future<void> play() async {
    // just_audio resolves play() when playback stops, not when it starts, so the
    // future is not awaited here: waiting would hold the button down for the
    // length of the clip. A failure during playback still reaches the caller
    // through the event stream.
    unawaited(
      _player.play().catchError((Object error) {
        _emit(AudioFailureEvent(error.toString()));
      }),
    );
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    await _events.close();
    await _player.dispose();
  }

  void _emit(AudioEvent event) {
    if (_events.isClosed) return;
    _events.add(event);
  }
}

/// Creates a real player for each passage the reader opens.
class JustAudioHandleFactory implements AudioHandleFactory {
  const JustAudioHandleFactory();

  @override
  AudioPlayerHandle create() => JustAudioPlayerHandle();
}
