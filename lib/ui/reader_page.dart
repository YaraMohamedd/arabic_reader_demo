import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/audio_player_handle.dart';
import '../cubit/audio_cubit.dart';
import '../cubit/reader_cubit.dart';
import '../cubit/settings_cubit.dart';
import '../data/models/passage.dart';
import 'audio_bar.dart';

/// The reader: RTL text, adjustable type, and the position it was left at.
class ReaderPage extends StatefulWidget {
  const ReaderPage({super.key});

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  final ScrollController _controller = ScrollController();
  late final ReaderCubit _cubit;
  AudioCubit? _audio;
  StreamSubscription<ReaderState>? _subscription;
  bool _positionRestored = false;

  @override
  void initState() {
    super.initState();
    _cubit = context.read<ReaderCubit>();
    final audioAsset = _cubit.state.passage.audioAsset;
    if (audioAsset != null) {
      _audio = AudioCubit(
        context.read<AudioHandleFactory>().create(),
        audioAsset,
      );
    }
    _subscription = _cubit.stream.listen((state) {
      if (state.status == ReaderStatus.ready) {
        _restoreScrollOffset(state.initialOffset);
      }
    });
    unawaited(_cubit.restorePosition());
  }

  @override
  void dispose() {
    if (_controller.hasClients) {
      unawaited(_cubit.savePosition(_controller.offset));
    }
    unawaited(_subscription?.cancel());
    unawaited(_audio?.close());
    _controller.dispose();
    super.dispose();
  }

  void _restoreScrollOffset(double offset) {
    if (_positionRestored) return;
    _positionRestored = true;
    if (offset <= 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_controller.hasClients) return;
      final max = _controller.position.maxScrollExtent;
      _controller.jumpTo(offset > max ? max : offset);
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsCubit>().state;
    return BlocBuilder<ReaderCubit, ReaderState>(
      builder: (context, state) {
        final passage = state.passage;
        if (state.status == ReaderStatus.ready) {
          _restoreScrollOffset(state.initialOffset);
        }
        return Scaffold(
          appBar: AppBar(
            actions: <Widget>[
              IconButton(
                key: const Key('font-decrease'),
                tooltip: 'تصغير الخط',
                icon: const Icon(Icons.text_decrease),
                onPressed: settings.canDecreaseFontSize
                    ? context.read<SettingsCubit>().decreaseFontSize
                    : null,
              ),
              IconButton(
                key: const Key('font-increase'),
                tooltip: 'تكبير الخط',
                icon: const Icon(Icons.text_increase),
                onPressed: settings.canIncreaseFontSize
                    ? context.read<SettingsCubit>().increaseFontSize
                    : null,
              ),
              IconButton(
                key: const Key('reader-theme-toggle'),
                tooltip: settings.darkMode ? 'الوضع النهاري' : 'الوضع الليلي',
                icon: Icon(
                  settings.darkMode ? Icons.light_mode : Icons.dark_mode,
                ),
                onPressed: context.read<SettingsCubit>().toggleTheme,
              ),
            ],
          ),
          bottomNavigationBar: _audio == null
              ? null
              : BlocProvider<AudioCubit>.value(
                  value: _audio!,
                  child: const AudioBar(),
                ),
          body: state.status == ReaderStatus.restoring
              ? const Center(child: CircularProgressIndicator())
              : NotificationListener<ScrollEndNotification>(
                  onNotification: (notification) {
                    unawaited(_cubit.savePosition(notification.metrics.pixels));
                    return false;
                  },
                  child: SingleChildScrollView(
                    controller: _controller,
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 48),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          passage.title,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          passage.author,
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        const SizedBox(height: 8),
                        const Divider(),
                        const SizedBox(height: 12),
                        Text(
                          passage.body,
                          key: const Key('reader-body'),
                          textAlign: passage.kind == PassageKind.poem
                              ? TextAlign.center
                              : TextAlign.start,
                          style: TextStyle(
                            fontSize: settings.fontSize,
                            height: passage.kind == PassageKind.poem
                                ? 2.2
                                : 1.9,
                          ),
                        ),
                        if (state.errorMessage != null) ...<Widget>[
                          const SizedBox(height: 24),
                          Text(
                            state.errorMessage!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }
}
