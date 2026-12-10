import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/audio_cubit.dart';

/// The player for the recording attached to the open passage: play, pause, and
/// where the clip is. A failure shows as text and leaves the passage readable.
class AudioBar extends StatelessWidget {
  const AudioBar({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return BlocBuilder<AudioCubit, AudioPlaybackState>(
      builder: (context, state) {
        final cubit = context.read<AudioCubit>();
        return Material(
          color: scheme.surfaceContainerHighest,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(4, 6, 16, 6),
              child: Row(
                children: <Widget>[
                  IconButton(
                    key: const Key('audio-toggle'),
                    tooltip: state.isPlaying ? 'إيقاف مؤقت' : 'تشغيل التسجيل',
                    icon: Icon(
                      state.isPlaying ? Icons.pause : Icons.play_arrow,
                    ),
                    onPressed: state.isLoading ? null : cubit.toggle,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            key: const Key('audio-progress'),
                            // Always determinate: an indeterminate bar animates
                            // forever, so the screen (and any test that settles)
                            // would never come to rest.
                            value: state.progress ?? 0,
                            minHeight: 5,
                            color: scheme.primary,
                            backgroundColor: scheme.outlineVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _label(context, state),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _label(BuildContext context, AudioPlaybackState state) {
    final style = Theme.of(context).textTheme.bodySmall;
    if (state.hasFailed) {
      // One short line keeps the bar from growing over the text; the player's
      // own message is still there for anyone who long-presses it.
      return Tooltip(
        message: state.errorMessage ?? '',
        child: Text(
          'تعذّر تشغيل التسجيل',
          key: const Key('audio-status'),
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    if (state.isLoading) {
      return Text(
        'جارٍ تحميل التسجيل…',
        key: const Key('audio-status'),
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    // A clock reading is left-to-right even on an Arabic screen, otherwise the
    // two times swap places.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          _times(state),
          key: const Key('audio-status'),
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  String _times(AudioPlaybackState state) {
    final duration = state.duration;
    if (duration == null) return 'تسجيل صوتي';
    return '${_format(state.position)} / ${_format(duration)}';
  }

  String _format(Duration value) {
    final minutes = value.inMinutes;
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
