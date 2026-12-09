import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/database/app_database.dart';
import '../../core/design/app_theme.dart';
import '../../core/design/common_widgets.dart';
import '../../core/design/page_layout.dart';
import '../../core/design/page_pager.dart';
import '../../core/design/subpage.dart';
import '../../data/repository/library_repository.dart';
import '../reader/reader_screen.dart';

/// Width of the index rail the chapter numbers sit in.
const double _chapterNumberWidth = 34;

class BookDetailPage extends ConsumerStatefulWidget {
  const BookDetailPage({super.key, required this.bookId});

  final String bookId;

  @override
  ConsumerState<BookDetailPage> createState() => _BookDetailPageState();
}

class _BookDetailPageState extends ConsumerState<BookDetailPage> {
  /// First visible chapter page. The book summary stays fixed above it.
  int _chapterPage = 0;

  /// One chapter row plus its divider.
  static const double _chapterRowExtent = 64;

  /// Space kept clear at the bottom for the floating pager.
  static const double _pagerRoom = 64;

  /// Room for the Chapters heading above the rows.
  static const double _chapterHeaderRoom = 44;

  @override
  Widget build(BuildContext context) {
    final bookAsync = ref.watch(bookProvider(widget.bookId));
    final chaptersAsync = ref.watch(chaptersProvider(widget.bookId));
    final stats =
        ref.watch(bookVocabularyStatsProvider(widget.bookId)).valueOrNull ??
        const ChapterVocabularyStats();
    final progress = ref
        .watch(latestProgressProvider(widget.bookId))
        .valueOrNull;
    final book = bookAsync.valueOrNull;
    final chapters = chaptersAsync.valueOrNull ?? const <ChapterListItem>[];

    final chapterIndex = progress == null
        ? -1
        : chapters.indexWhere((chapter) => chapter.id == progress.chapterId);
    final pageFraction = progress == null || progress.cachedPageCount <= 0
        ? 0.0
        : (progress.cachedPageIndex + 1) / progress.cachedPageCount;
    final overall = chapters.isEmpty
        ? 0.0
        : (((chapterIndex < 0 ? 0 : chapterIndex) + pageFraction) /
                  chapters.length)
              .clamp(0.0, 1.0);

    return SubpageScaffold(
      title: 'Home',
      scrollable: false,
      // The header sits on the same column as the book summary below, exactly
      // like the home library header does.
      headerInColumn: true,
      actions: [
        if (book != null)
          IconButton(
            tooltip: 'Remove book',
            onPressed: () => _removeBook(context, ref, book),
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
          ),
      ],
      child: bookAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('Could not load book: $error')),
        data: (book) {
          if (book == null) {
            return const EmptyState(
              icon: Icons.menu_book_outlined,
              title: 'Book not found',
              message: 'It may have been removed from your library.',
            );
          }
          return _buildBookBody(
            context,
            book: book,
            stats: stats,
            overall: overall,
            chapters: chapters,
            loadingChapters: chaptersAsync.isLoading && chapters.isEmpty,
            hasProgress: progress != null,
          );
        },
      ),
    );
  }

  Widget _buildBookBody(
    BuildContext context, {
    required Book book,
    required ChapterVocabularyStats stats,
    required double overall,
    required List<ChapterListItem> chapters,
    required bool loadingChapters,
    required bool hasProgress,
  }) {
    final palette = CafePalette.of(context);
    final description = book.description?.trim();
    final hasDescription = description != null && description.isNotEmpty;
    return LayoutBuilder(
      builder: (context, constraints) {
        final column = PageColumn.fit(constraints.maxWidth);
        final horizontal = column.contentInset;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            horizontal,
            PageGeometry.top,
            horizontal,
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _BookHero(
                book: book,
                stats: stats,
                overall: overall,
                hasProgress: hasProgress,
                onRead: () => _openReader(context),
                onAbout: hasDescription
                    ? () => _showAbout(context, description)
                    : null,
              ),
              const SizedBox(height: 18),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, inner) {
                    final rows = math.max(
                      1,
                      ((inner.maxHeight - _pagerRoom - _chapterHeaderRoom) /
                              _chapterRowExtent)
                          .floor(),
                    );
                    final pageCount = chapters.isEmpty
                        ? 1
                        : ((chapters.length + rows - 1) ~/ rows);
                    final pageIndex = _chapterPage.clamp(0, pageCount - 1);
                    final start = pageIndex * rows;
                    final end = math.min(chapters.length, start + rows);
                    final pageChapters = chapters.isEmpty
                        ? const <ChapterListItem>[]
                        : chapters.sublist(start, end);

                    final Widget body;
                    if (loadingChapters) {
                      body = const Center(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: 48),
                          child: CircularProgressIndicator(),
                        ),
                      );
                    } else if (chapters.isEmpty) {
                      body = const Padding(
                        padding: EdgeInsets.only(bottom: 48),
                        child: EmptyState(
                          icon: Icons.format_list_bulleted,
                          title: 'No chapters yet',
                          message:
                              'This book has no chapter structure. Open it '
                              'with Continue reading instead.',
                        ),
                      );
                    } else {
                      body = Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SectionHeader(
                            title: 'Chapters',
                            action: StatusLegend(),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: palette.line),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              child: Column(
                                children: [
                                  for (
                                    var index = 0;
                                    index < pageChapters.length;
                                    index++
                                  )
                                    SizedBox(
                                      height: _chapterRowExtent,
                                      child: Column(
                                        children: [
                                          Expanded(
                                            child: _ChapterRow(
                                              chapter: pageChapters[index],
                                              onTap: () => _openReader(
                                                context,
                                                chapterId:
                                                    pageChapters[index].id,
                                              ),
                                            ),
                                          ),
                                          if (index < pageChapters.length - 1)
                                            Divider(
                                              height: 1,
                                              indent: _chapterNumberWidth + 14,
                                              color: palette.line,
                                            ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    }

                    return PageFlipOverlay(
                      pageIndex: pageIndex,
                      pageCount: pageCount,
                      onPrevious: pageIndex > 0
                          ? () => setState(() => _chapterPage = pageIndex - 1)
                          : null,
                      onNext: pageIndex < pageCount - 1
                          ? () => setState(() => _chapterPage = pageIndex + 1)
                          : null,
                      child: body,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showAbout(BuildContext context, String description) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('About this book'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 420),
          child: SingleChildScrollView(
            child: Text(
              description,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: CafePalette.of(context).inkMuted,
                height: 1.65,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _openReader(BuildContext context, {String? chapterId}) {
    // Reading opens above the shell; every other secondary page stays in the
    // tab's content pane so the sidebar remains visible.
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ReaderScreen(bookId: widget.bookId, chapterId: chapterId),
      ),
    );
  }

  Future<void> _removeBook(
    BuildContext context,
    WidgetRef ref,
    Book book,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Remove “${book.title}”?',
      message:
          'The book and its word index will be removed from this library. '
          'Your global vocabulary states are kept.',
      confirmLabel: 'Remove book',
      destructive: true,
    );
    if (!confirmed) return;
    await ref.read(libraryRepositoryProvider).deleteBook(book.id);
    if (context.mounted) Navigator.pop(context);
  }
}

class _BookHero extends StatelessWidget {
  const _BookHero({
    required this.book,
    required this.stats,
    required this.overall,
    required this.hasProgress,
    required this.onRead,
    this.onAbout,
  });

  final Book book;
  final ChapterVocabularyStats stats;
  final double overall;
  final bool hasProgress;
  final VoidCallback onRead;
  final VoidCallback? onAbout;

  @override
  Widget build(BuildContext context) {
    final palette = CafePalette.of(context);
    final theme = Theme.of(context);
    final readButton = FilledButton.icon(
      onPressed: onRead,
      icon: const Icon(Icons.menu_book_outlined, size: 18),
      label: Text(hasProgress ? 'Continue reading' : 'Start reading'),
    );
    final aboutButton = onAbout == null
        ? null
        : TextButton.icon(
            onPressed: onAbout,
            icon: const Icon(Icons.info_outline, size: 16),
            label: const Text('About this book'),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BookCover(book: book, width: 72, height: 108, borderRadius: 10),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    book.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    book.author ?? 'Unknown author',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: palette.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      readButton,
                      ?aboutButton,
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        _BookStats(stats: stats, overall: overall),
      ],
    );
  }
}

/// The full-width read/learning/known band under the book summary.
///
/// Three equal cells, each stacking a figure over its label, split by the same
/// hairline the rest of the page uses.
class _BookStats extends StatelessWidget {
  const _BookStats({required this.stats, required this.overall});

  final ChapterVocabularyStats stats;
  final double overall;

  @override
  Widget build(BuildContext context) {
    final palette = CafePalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _BookStat(
                value: '${(overall * 100).round()}%',
                label: 'Read',
              ),
            ),
            _BookStatRule(color: palette.line),
            Expanded(
              child: _BookStat(
                value: formatCount(stats.learning),
                label: 'Learning',
              ),
            ),
            _BookStatRule(color: palette.line),
            Expanded(
              child: _BookStat(
                value: formatCount(stats.known),
                label: 'Known',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookStat extends StatelessWidget {
  const _BookStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = CafePalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          value,
          style: TextStyle(
            fontFamily: 'Literata',
            fontSize: 21,
            fontWeight: FontWeight.w700,
            height: 1.1,
            letterSpacing: -0.3,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label.toUpperCase(),
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: palette.inkMuted,
          ),
        ),
      ],
    );
  }
}

class _BookStatRule extends StatelessWidget {
  const _BookStatRule({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(width: 0.5, color: color);
  }
}

class _ChapterRow extends StatelessWidget {
  const _ChapterRow({required this.chapter, required this.onTap});
  final ChapterListItem chapter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = CafePalette.of(context);
    final theme = Theme.of(context);
    final stats = chapter.stats;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      hoverColor: palette.surfaceMuted,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: _chapterNumberWidth,
              child: Text(
                '${chapter.chapterIndex + 1}'.padLeft(2, '0'),
                style: TextStyle(
                  fontFamily: 'Literata',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: palette.inkMuted,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chapter.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Expanded(child: StatusBar(stats: stats, height: 4)),
                      const SizedBox(width: 10),
                      _ChapterTally(color: palette.ink, count: stats.known),
                      const SizedBox(width: 8),
                      _ChapterTally(
                        color: palette.inkMuted,
                        count: stats.learning,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right_rounded,
              color: palette.inkMuted,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}

/// The legend-dot plus number a chapter row shows next to its status bar.
class _ChapterTally extends StatelessWidget {
  const _ChapterTally({required this.color, required this.count});
  final Color color;
  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = CafePalette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          formatCount(count),
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: palette.inkMuted,
          ),
        ),
      ],
    );
  }
}
