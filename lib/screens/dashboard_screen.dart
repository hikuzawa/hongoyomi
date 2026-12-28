import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/book_record.dart';
import '../theme/app_theme.dart';
import '../widgets/library_widgets.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.books,
    required this.onBookTap,
    required this.onQuickComplete,
    required this.onOpenShelf,
    required this.onSearch,
  });

  final List<BookRecord> books;
  final ValueChanged<BookRecord> onBookTap;
  final ValueChanged<BookRecord> onQuickComplete;
  final ValueChanged<ReadingStatus?> onOpenShelf;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final unread = books.where((b) => b.status == ReadingStatus.unread).length;
    final wantToRead = books
        .where((b) => b.status == ReadingStatus.wantToRead)
        .length;
    final reading = books
        .where((b) => b.status == ReadingStatus.reading)
        .length;
    final completed = books.where((b) => b.completedDates.isNotEmpty).length;
    final readCount = books.fold<int>(0, (n, b) => n + b.readCount);
    final current = books
        .where((b) => b.status == ReadingStatus.reading)
        .toList();
    final thisMonthReads = <(BookRecord, DateTime)>[
      for (final book in books)
        for (final date in book.completedDates)
          if (date.year == now.year && date.month == now.month) (book, date),
    ];
    final thisMonthBooks =
        thisMonthReads.map((read) => read.$1).toSet().toList()
          ..sort((a, b) => b.latestCompletion!.compareTo(a.latestCompletion!));
    final previousMonth = DateTime(now.year, now.month - 1);
    final previousMonthCount = books.fold<int>(
      0,
      (count, book) =>
          count +
          book.completedDates
              .where(
                (date) =>
                    date.year == previousMonth.year &&
                    date.month == previousMonth.month,
              )
              .length,
    );
    final difference = thisMonthReads.length - previousMonthCount;

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _PageHeader(onSearch: onSearch)),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 128),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${now.year}年${now.month}月',
                        style: const TextStyle(
                          color: C.muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '今月は',
                              style: serif(28, weight: FontWeight.w500),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${thisMonthReads.length}',
                              style: serif(48, color: C.clay, height: 0.95),
                            ),
                            const SizedBox(width: 4),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Text(
                                '回、',
                                style: serif(28, weight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '本を読み終えました。',
                        style: serif(28, weight: FontWeight.w500),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        difference == 0
                            ? '先月と同じペースです。'
                            : difference > 0
                            ? '先月より$difference回多いペースです。'
                            : '先月より${difference.abs()}回少ないペースです。',
                        style: const TextStyle(color: C.muted, fontSize: 13),
                      ),
                      const SizedBox(height: 26),
                      ReadingLedger(
                        totalBooks: books.length,
                        totalReadCount: readCount,
                        wantToReadCount: wantToRead,
                        unreadCount: unread,
                        readingCount: reading,
                        completedBooksCount: completed,
                        onSelectStatus: onOpenShelf,
                      ),
                      const SizedBox(height: 36),
                      const SectionTitle(
                        eyebrow: 'ON THE DESK',
                        title: 'いま読んでいる本',
                      ),
                      const SizedBox(height: 14),
                      if (current.isEmpty)
                        const Panel(
                          padding: EdgeInsets.all(18),
                          child: Row(
                            children: [
                              Icon(Icons.menu_book_outlined, color: C.muted),
                              SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'いま読書中の本はありません。本棚から次の1冊を選びましょう。',
                                  style: TextStyle(
                                    color: C.muted,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        LayoutBuilder(
                          builder: (_, box) {
                            final two = box.maxWidth >= 700;
                            return Wrap(
                              spacing: 14,
                              runSpacing: 12,
                              children: [
                                for (final b in current)
                                  SizedBox(
                                    width: two
                                        ? (box.maxWidth - 14) / 2
                                        : box.maxWidth,
                                    child: CurrentBookTile(
                                      book: b,
                                      onTap: () => onBookTap(b),
                                      onQuickComplete: () => onQuickComplete(b),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      const SizedBox(height: 36),
                      MonthlyPanel(
                        books: thisMonthBooks,
                        allBooks: books,
                        onBookTap: onBookTap,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({required this.onSearch});

  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1180),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
        child: Row(
          children: [
            const Brand(compact: true),
            const Spacer(),
            IconButton(
              onPressed: onSearch,
              tooltip: '検索',
              icon: const Icon(Icons.search, size: 22, color: C.ink),
            ),
          ],
        ),
      ),
    ),
  );
}

class ReadingLedger extends StatelessWidget {
  const ReadingLedger({
    super.key,
    required this.totalBooks,
    required this.totalReadCount,
    required this.wantToReadCount,
    required this.unreadCount,
    required this.readingCount,
    required this.completedBooksCount,
    required this.onSelectStatus,
  });

  final int totalBooks;
  final int totalReadCount;
  final int wantToReadCount;
  final int unreadCount;
  final int readingCount;
  final int completedBooksCount;
  final ValueChanged<ReadingStatus?> onSelectStatus;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: C.surface,
      border: Border.all(color: C.line),
      borderRadius: BorderRadius.circular(12),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        InkWell(
          onTap: () => onSelectStatus(null),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                const Text(
                  '蔵書 ',
                  style: TextStyle(
                    color: C.muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text('$totalBooks', style: serif(22, height: 1)),
                const Text(
                  ' 冊',
                  style: TextStyle(color: C.muted, fontSize: 12),
                ),
                const Spacer(),
                Text(
                  '累計読了 $totalReadCount 回',
                  style: const TextStyle(
                    color: C.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(Icons.chevron_right, size: 17, color: C.muted),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: _LedgerCell(
                  status: ReadingStatus.wantToRead,
                  count: wantToReadCount,
                  onTap: () => onSelectStatus(ReadingStatus.wantToRead),
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: _LedgerCell(
                  status: ReadingStatus.unread,
                  count: unreadCount,
                  onTap: () => onSelectStatus(ReadingStatus.unread),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: _LedgerCell(
                  status: ReadingStatus.reading,
                  count: readingCount,
                  onTap: () => onSelectStatus(ReadingStatus.reading),
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: _LedgerCell(
                  status: ReadingStatus.completed,
                  count: completedBooksCount,
                  extra: '計$totalReadCount回',
                  onTap: () => onSelectStatus(ReadingStatus.completed),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _LedgerCell extends StatelessWidget {
  const _LedgerCell({
    required this.status,
    required this.count,
    required this.onTap,
    this.extra,
  });

  final ReadingStatus status;
  final int count;
  final String? extra;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${status.label} $count冊を表示',
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StatusDot(color: status.color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    status.label,
                    style: const TextStyle(
                      color: C.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right, size: 16, color: C.muted),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('$count', style: serif(28, height: 1)),
                const SizedBox(width: 4),
                const Text(
                  '冊',
                  style: TextStyle(color: C.muted, fontSize: 12),
                ),
                if (extra != null) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '（$extra）',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: C.muted, fontSize: 10.5),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class CurrentBookTile extends StatelessWidget {
  const CurrentBookTile({
    super.key,
    required this.book,
    required this.onTap,
    required this.onQuickComplete,
  });

  final BookRecord book;
  final VoidCallback onTap;
  final VoidCallback onQuickComplete;

  @override
  Widget build(BuildContext context) {
    final started = book.currentStartedAt ?? book.startedAt;
    final days = book.readingDaysSinceStart();
    final dateText = started == null
        ? '読書中'
        : days != null
        ? '${started.month}月${started.day}日から読書中 · $days日目'
        : '${started.month}月${started.day}日から読書中';

    return Material(
      color: C.surface,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: C.line),
        borderRadius: BorderRadius.circular(10),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BookCover(book: book, width: 62, height: 92),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: serif(16, height: 1.3),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      book.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: C.muted, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      dateText,
                      style: const TextStyle(
                        color: C.clay,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Material(
                      color: C.forestSoft,
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        onTap: onQuickComplete,
                        borderRadius: BorderRadius.circular(8),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.check,
                                size: 15,
                                color: C.forest,
                              ),
                              SizedBox(width: 5),
                              Text(
                                '読了にする',
                                style: TextStyle(
                                  color: C.forest,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MonthlyPanel extends StatelessWidget {
  const MonthlyPanel({
    super.key,
    required this.books,
    required this.allBooks,
    required this.onBookTap,
  });

  final List<BookRecord> books;
  final List<BookRecord> allBooks;
  final ValueChanged<BookRecord> onBookTap;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle(
          eyebrow: 'MONTHLY NOTES',
          title: '月ごとの読了',
          trailing: Text(
            '直近6か月',
            style: TextStyle(color: C.muted, fontSize: 11),
          ),
        ),
        const SizedBox(height: 20),
        MonthlyBars(books: allBooks),
        const SizedBox(height: 20),
        const Divider(),
        const SizedBox(height: 15),
        const Text(
          '今月読み終えた本',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 124,
          child: books.isEmpty
              ? const Align(
                  alignment: Alignment.topLeft,
                  child: Text(
                    '今月の読了記録はまだありません。',
                    style: TextStyle(color: C.muted, fontSize: 12),
                  ),
                )
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: math.min(books.length, 6),
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () => onBookTap(books[i]),
                    child: BookCover(book: books[i], width: 78, height: 118),
                  ),
                ),
        ),
      ],
    ),
  );
}
