import 'package:detective_dark/core/content/content_text_scope.dart';
import 'package:detective_dark/core/l10n/l10n.dart';
import 'package:detective_dark/core/theme/app_colors.dart';
import 'package:detective_dark/core/theme/app_spacing.dart';
import 'package:detective_dark/features/notebook/presentation/cubit/notebook_cubit.dart';
import 'package:flutter/material.dart';

/// The right page of the notebook: the selected note with its title, its
/// text and, below, the lines it has gained so far (ADR 0015), oldest
/// first.
///
/// A note with several pages (a diary, plan 5.9) shows one page at a time
/// with buttons to turn and "2 / 5"; its lines stay below every page.
class NotePage extends StatelessWidget {
  const NotePage({
    required this.entry,
    this.highlightedLineId,
    this.onShow,
    this.page = 0,
    this.onNextPage,
    this.onPreviousPage,
    super.key,
  });

  /// Key of the line that is marked as new, for tests.
  static const Key highlightKey = ValueKey('note_page_new_line');

  static const _bodyLineHeight = 1.5;

  final NotebookEntry? entry;

  /// The line that made the note unread; drawn marked.
  final String? highlightedLineId;

  /// When set, the page offers a "Show" button that calls this with the ID
  /// of the note (the notebook was opened to pick evidence).
  final ValueChanged<String>? onShow;

  /// The open page of a note with several pages, from 0.
  final int page;

  final VoidCallback? onNextPage;
  final VoidCallback? onPreviousPage;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final entry = this.entry;
    final onShow = this.onShow;

    if (entry == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Text(
            onShow == null
                ? context.l10n.notebookSelectHint
                : context.l10n.notebookPickEvidenceHint,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: AppColors.inkFaded),
          ),
        ),
      );
    }

    final texts = context.storyTexts;
    final pages = entry.note.pages;
    final pageIndex = page.clamp(0, pages.length - 1);
    final bodyStyle = textTheme.titleSmall?.copyWith(
      color: AppColors.ink,
      height: _bodyLineHeight,
    );
    final text = SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            texts.text(entry.note.titleKey),
            style: textTheme.titleLarge?.copyWith(color: AppColors.ink),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(texts.text(pages[pageIndex]), style: bodyStyle),
          for (final line in entry.lines)
            _NoteLine(
              key: line.id == highlightedLineId ? highlightKey : null,
              text: texts.text(line.textKey),
              style: bodyStyle,
              isNew: line.id == highlightedLineId,
            ),
        ],
      ),
    );

    if (onShow == null && !entry.note.isPaged) return text;
    // The page turner and the "Show" button stay under the text, always in
    // reach.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: text),
        if (entry.note.isPaged)
          _PageTurner(
            page: pageIndex,
            pageCount: pages.length,
            onNext: onNextPage,
            onPrevious: onPreviousPage,
          ),
        if (onShow != null)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.ink,
                foregroundColor: AppColors.paper,
              ),
              onPressed: () => onShow(entry.note.id),
              icon: const Icon(Icons.front_hand_outlined),
              label: Text(context.l10n.notebookShowButton),
            ),
          ),
      ],
    );
  }
}

/// "‹ 2 / 5 ›" under the text of a note with several pages.
class _PageTurner extends StatelessWidget {
  const _PageTurner({
    required this.page,
    required this.pageCount,
    required this.onNext,
    required this.onPrevious,
  });

  final int page;
  final int pageCount;
  final VoidCallback? onNext;
  final VoidCallback? onPrevious;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: l10n.notebookPreviousPage,
          color: AppColors.ink,
          disabledColor: AppColors.paperShade,
          onPressed: page > 0 ? onPrevious : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Text(
          l10n.notebookPageOf(page + 1, pageCount),
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(color: AppColors.inkFaded),
        ),
        IconButton(
          tooltip: l10n.notebookNextPage,
          color: AppColors.ink,
          disabledColor: AppColors.paperShade,
          onPressed: page < pageCount - 1 ? onNext : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

/// One added line: a short rule on the left, like a margin note. The
/// newest line of an updated note lies on shaded paper.
class _NoteLine extends StatelessWidget {
  const _NoteLine({
    required this.text,
    required this.style,
    required this.isNew,
    super.key,
  });

  final String text;
  final TextStyle? style;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isNew ? AppColors.paperShade : null,
          border: const Border(
            left: BorderSide(
              color: AppColors.inkFaded,
              width: AppSizes.selectedBorder,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Text(
            text,
            style: style?.copyWith(
              fontWeight: isNew ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}
