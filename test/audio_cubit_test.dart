import 'dart:async';

import 'package:arabic_reader_demo/audio/audio_player_handle.dart';
import 'package:arabic_reader_demo/cubit/audio_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

/// A player that records what it was asked to do. CI has no speaker and no
/// platform channel, so the tests assert on these calls and on the state the
/// controller emits.
class FakePlayer implements AudioPlayerHandle {
  FakePlayer({
    this.loadFails = false,
    this.playFails = false,
    this.duration = const Duration(seconds: 13),
  });

  final bool loadFails;
  final bool playFails;
  final Duration? duration;

  final StreamController<AudioEvent> _events =
      StreamController<AudioEvent>.broadcast();

  int loadCalls = 0;
  int playCalls = 0;
  int pauseCalls = 0;
  int seekCalls = 0;
  int disposeCalls = 0;
  String? lastAsset;
  Duration? lastSeek;

  @override
  Stream<AudioEvent> get events => _events.stream;

  @override
  Future<Duration?> load(String assetPath) async {
    loadCalls++;
    lastAsset = assetPath;
    if (loadFails) throw StateError('asset missing from the bundle');
    return duration;
  }

  @override
  Future<void> play() async {
    playCalls++;
    if (playFails) throw StateError('decoder refused the clip');
  }

  @override
  Future<void> pause() async => pauseCalls++;

  @override
  Future<void> seek(Duration position) async {
    seekCalls++;
    lastSeek = position;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    await _events.close();
  }

  /// Pretends the player reported something while it ran.
  void emit(AudioEvent event) => _events.add(event);

  void emitPosition(Duration position) =>
      emit(AudioPositionEvent(position: position, duration: duration));
}

const String _assetPath = 'assets/audio/udhr-art1-ar.ogg';

void main() {
  late FakePlayer player;
  late AudioCubit cubit;

  AudioCubit buildPlayer([FakePlayer? fake]) {
    player = fake ?? FakePlayer();
    return AudioCubit(player, _assetPath);
  }

  tearDown(() async => cubit.close());

  test('play loads the clip for the open passage and starts it', () async {
    cubit = buildPlayer();

    await cubit.play();

    expect(player.lastAsset, _assetPath);
    expect(player.loadCalls, 1);
    expect(player.playCalls, 1);
    expect(cubit.state.status, AudioStatus.playing);
    expect(cubit.state.isPlaying, isTrue);
    expect(cubit.state.duration, const Duration(seconds: 13));
    expect(cubit.state.errorMessage, isNull);
  });

  test('pause stops the sound and keeps the position', () async {
    cubit = buildPlayer();
    await cubit.play();
    player.emitPosition(const Duration(seconds: 4));

    await cubit.pause();

    expect(player.pauseCalls, 1);
    expect(cubit.state.status, AudioStatus.paused);
    expect(cubit.state.isPlaying, isFalse);
    expect(cubit.state.position, const Duration(seconds: 4));
    expect(player.loadCalls, 1, reason: 'pausing must not reload the clip');
  });

  test('playing again resumes instead of reloading the clip', () async {
    cubit = buildPlayer();
    await cubit.play();
    player.emitPosition(const Duration(seconds: 4));
    await cubit.pause();

    await cubit.play();

    expect(player.loadCalls, 1);
    expect(player.playCalls, 2);
    expect(cubit.state.status, AudioStatus.playing);
    expect(cubit.state.position, const Duration(seconds: 4));
  });

  test('toggle alternates between play and pause', () async {
    cubit = buildPlayer();

    await cubit.toggle();
    expect(cubit.state.status, AudioStatus.playing);

    await cubit.toggle();
    expect(cubit.state.status, AudioStatus.paused);
    expect(player.playCalls, 1);
    expect(player.pauseCalls, 1);
  });

  test('stop rewinds the clip to its start', () async {
    cubit = buildPlayer();
    await cubit.play();
    player.emitPosition(const Duration(seconds: 5));

    await cubit.stop();

    expect(player.pauseCalls, 1);
    expect(player.seekCalls, 1);
    expect(player.lastSeek, Duration.zero);
    expect(cubit.state.position, Duration.zero);
    expect(cubit.state.status, AudioStatus.paused);
  });

  test('the end of the clip resets the position for the next play', () async {
    cubit = buildPlayer();
    await cubit.play();
    player.emitPosition(const Duration(seconds: 12, milliseconds: 600));

    player.emit(const AudioCompletedEvent());
    await Future<void>.delayed(Duration.zero);

    expect(player.lastSeek, Duration.zero);
    expect(cubit.state.position, Duration.zero);
    expect(cubit.state.status, AudioStatus.paused);
    expect(cubit.state.isPlaying, isFalse);

    await cubit.play();
    expect(cubit.state.status, AudioStatus.playing);
    expect(player.loadCalls, 1);
  });

  test('position updates from the player reach the state', () async {
    cubit = buildPlayer();
    await cubit.play();

    player.emitPosition(const Duration(seconds: 3));
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.position, const Duration(seconds: 3));
    expect(cubit.state.progress, closeTo(3 / 13, 0.01));
  });

  test('a player that cannot load the clip reports an error', () async {
    cubit = buildPlayer(FakePlayer(loadFails: true));

    await cubit.play();

    expect(cubit.state.status, AudioStatus.failed);
    expect(cubit.state.hasFailed, isTrue);
    expect(cubit.state.errorMessage, contains('asset missing'));
    expect(
      player.playCalls,
      0,
      reason: 'nothing should play after a failed load',
    );
  });

  test('a player that fails to start reports an error', () async {
    cubit = buildPlayer(FakePlayer(playFails: true));

    await expectLater(cubit.play(), completes);

    expect(cubit.state.status, AudioStatus.failed);
    expect(cubit.state.errorMessage, contains('decoder refused'));
  });

  test('a failure reported mid-clip becomes an error state', () async {
    cubit = buildPlayer();
    await cubit.play();

    player.emit(const AudioFailureEvent('audio focus lost'));
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.status, AudioStatus.failed);
    expect(cubit.state.errorMessage, 'audio focus lost');
  });

  test('closing the controller disposes the player', () async {
    cubit = buildPlayer();
    await cubit.play();

    await cubit.close();

    expect(player.disposeCalls, 1);
  });
}
