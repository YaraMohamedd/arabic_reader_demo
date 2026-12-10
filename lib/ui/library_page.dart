import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/library_cubit.dart';
import '../cubit/reader_cubit.dart';
import '../cubit/settings_cubit.dart';
import '../data/models/passage.dart';
import '../data/models/reader_settings.dart';
import '../data/repository/passage_repository.dart';
import 'reader_page.dart';

/// The library: every cached passage, with a refresh action and a theme switch.
class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('المكتبة'),
        actions: <Widget>[
          IconButton(
            key: const Key('library-refresh'),
            tooltip: 'تحديث النصوص',
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                context.read<LibraryCubit>().load(forceRefresh: true),
          ),
          BlocBuilder<SettingsCubit, ReaderSettings>(
            builder: (context, settings) => IconButton(
              key: const Key('theme-toggle'),
              tooltip: settings.darkMode ? 'الوضع النهاري' : 'الوضع الليلي',
              icon: Icon(
                settings.darkMode ? Icons.light_mode : Icons.dark_mode,
              ),
              onPressed: context.read<SettingsCubit>().toggleTheme,
            ),
          ),
        ],
      ),
      body: BlocBuilder<LibraryCubit, LibraryState>(
        builder: (context, state) {
          switch (state.status) {
            case LibraryStatus.loading:
              return const Center(child: CircularProgressIndicator());
            case LibraryStatus.failed:
              return _ErrorView(
                message: state.errorMessage ?? 'تعذّر تحميل النصوص.',
                onRetry: () => context.read<LibraryCubit>().load(),
              );
            case LibraryStatus.ready:
              return Column(
                children: <Widget>[
                  if (state.fromCache)
                    _CacheBanner(
                      cachedAt: state.cachedAt,
                      refreshFailed: state.refreshError != null,
                    ),
                  Expanded(
                    child: _PassageList(passages: state.passages),
                  ),
                ],
              );
          }
        },
      ),
    );
  }
}

class _CacheBanner extends StatelessWidget {
  const _CacheBanner({required this.cachedAt, required this.refreshFailed});

  final DateTime? cachedAt;
  final bool refreshFailed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stamp = cachedAt == null ? null : _formatStamp(cachedAt!);
    final text = refreshFailed
        ? 'تعذّر التحديث، وتُعرض النسخ المحفوظة على الجهاز.'
        : stamp == null
        ? 'تُعرض النسخ المحفوظة على الجهاز.'
        : 'نسخ محفوظة على الجهاز، آخر تحديث $stamp';
    return Container(
      key: const Key('cache-banner'),
      width: double.infinity,
      color: theme.colorScheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Text(text, style: theme.textTheme.bodySmall),
    );
  }

  String _formatStamp(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    return '${value.year}-${two(value.month)}-${two(value.day)} '
        '${two(value.hour)}:${two(value.minute)}';
  }
}

class _PassageList extends StatelessWidget {
  const _PassageList({required this.passages});

  final List<Passage> passages;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      itemCount: passages.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final passage = passages[index];
        return Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
            title: Text(passage.title, style: theme.textTheme.titleMedium),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SizedBox(height: 4),
                Text(
                  '${passage.author}، ${passage.wordCount} كلمة',
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  passage.preview,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => _open(context, passage),
          ),
        );
      },
    );
  }

  void _open(BuildContext context, Passage passage) {
    final repository = context.read<PassageRepository>();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => RepositoryProvider<PassageRepository>.value(
          value: repository,
          child: BlocProvider<ReaderCubit>(
            create: (_) =>
                ReaderCubit(repository: repository, passage: passage),
            child: const ReaderPage(),
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.cloud_off, size: 40),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('إعادة المحاولة')),
          ],
        ),
      ),
    );
  }
}
