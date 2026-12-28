import 'package:flutter/material.dart';

import '../models/book_record.dart';
import '../theme/app_theme.dart';
import '../widgets/library_widgets.dart';

enum CalendarViewMode { month, year }

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.books,
    required this.onBookTap,
    required this.weekStartMonday,
    this.onOpenYearlySummary,
  });

  final List<BookRecord> books;
  final ValueChanged<BookRecord> onBookTap;
  final bool weekStartMonday;
  final VoidCallback? onOpenYearlySummary;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

typedef CalendarReadEntry = ({
  BookRecord book,
  ReadingSession session,
  DateTime finishedAt,
});

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime selectedMonth;
  int? selectedDay;
  CalendarViewMode viewMode = CalendarViewMode.month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    selectedMonth = DateTime(now.year, now.month);
  }

  void changeMonth(int offset) {
    setState(() {
      selectedMonth = DateTime(
        selectedMonth.year,
        selectedMonth.month + offset,
      );
      selectedDay = null;
    });
  }

  void changeYear(int offset) {
    setState(() {
      selectedMonth = DateTime(
        selectedMonth.year + offset,
        selectedMonth.month,
      );
      selectedDay = null;
    });
  }

  void selectDay(int day) {
    setState(() {
      selectedDay = selectedDay == day ? null : day;
    });
  }

  List<CalendarReadEntry> _readsForMonth(int year, int month) {
    final items = <CalendarReadEntry>[];
    for (final book in widget.books) {
      for (final session in book.sessions) {
        final finished = session.finishedAt;
        if (finished != null &&
            finished.year == year &&
            finished.month == month) {
          items.add((book: book, session: session, finishedAt: finished));
        }
      }
    }
    items.sort((a, b) => b.finishedAt.compareTo(a.finishedAt));
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final monthReads = _readsForMonth(selectedMonth.year, selectedMonth.month);
    final yearReads = [
      for (var m = 1; m <= 12; m++) _readsForMonth(selectedMonth.year, m),
    ];
    final yearTotal = yearReads.fold<int>(0, (sum, list) => sum + list.length);

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'READING CALENDAR',
                              style: TextStyle(
                                color: C.clay,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text('読書カレンダー', style: serif(30)),
                          ],
                        ),
                      ),
                      _ViewModeToggle(
                        mode: viewMode,
                        onChanged: (next) => setState(() => viewMode = next),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 128),
                  child: viewMode == CalendarViewMode.month
                      ? _buildMonthBody(monthReads)
                      : _buildYearBody(yearReads, yearTotal),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthBody(List<CalendarReadEntry> monthReads) {
    final visibleReads = selectedDay == null
        ? monthReads
        : monthReads
              .where((entry) => entry.finishedAt.day == selectedDay)
              .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            children: [
              _NavChevronButton(
                tooltip: '前の月',
                icon: Icons.chevron_left,
                onTap: () => changeMonth(-1),
              ),
              const SizedBox(width: 8),
              Text(
                '${selectedMonth.year}年 ${selectedMonth.month}月',
                style: serif(18, weight: FontWeight.w600),
              ),
              const SizedBox(width: 8),
              _NavChevronButton(
                tooltip: '次の月',
                icon: Icons.chevron_right,
                onTap: () => changeMonth(1),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: C.forestSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${monthReads.length} 回読了',
                  style: const TextStyle(
                    color: C.forest,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        LayoutBuilder(
          builder: (_, size) {
            final wide = size.maxWidth >= 760;
            final calendar = ReadingCalendar(
              month: selectedMonth,
              reads: monthReads,
              weekStartMonday: widget.weekStartMonday,
              selectedDay: selectedDay,
              onDayTap: selectDay,
            );
            final history = CalendarReadList(
              reads: visibleReads,
              monthTotal: monthReads.length,
              month: selectedMonth,
              selectedDay: selectedDay,
              onClearSelection: () => setState(() => selectedDay = null),
              onBookTap: widget.onBookTap,
            );
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: calendar),
                  const SizedBox(width: 24),
                  Expanded(flex: 5, child: history),
                ],
              );
            }
            return Column(
              children: [
                calendar,
                const SizedBox(height: 18),
                history,
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildYearBody(
    List<List<CalendarReadEntry>> yearReads,
    int yearTotal,
  ) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _NavChevronButton(
                      tooltip: '前の年',
                      icon: Icons.chevron_left,
                      onTap: () => changeYear(-1),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${selectedMonth.year}年',
                      style: serif(19, weight: FontWeight.w600),
                    ),
                    const SizedBox(width: 8),
                    _NavChevronButton(
                      tooltip: '次の年',
                      icon: Icons.chevron_right,
                      onTap: () => changeYear(1),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: HongoyomiPaperColors.of(context).forestSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '年間 $yearTotal 回読了',
                        style: const TextStyle(
                          color: C.forest,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (widget.onOpenYearlySummary != null) ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: widget.onOpenYearlySummary,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: C.forest,
                          side: const BorderSide(color: C.forest),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          minimumSize: const Size(0, 32),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        icon: const Icon(Icons.image_outlined, size: 15),
                        label: const Text(
                          'まとめカード',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.92,
          ),
          itemCount: 12,
          itemBuilder: (_, index) {
            final month = index + 1;
            final entries = yearReads[index];
            final isCurrentSelection = selectedMonth.month == month;
            return Material(
              color: C.surface,
              shape: RoundedRectangleBorder(
                side: BorderSide(
                  color: isCurrentSelection ? C.clay : C.line,
                  width: isCurrentSelection ? 1.5 : 1,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => setState(() {
                  selectedMonth = DateTime(selectedMonth.year, month);
                  selectedDay = null;
                  viewMode = CalendarViewMode.month;
                }),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('$month月', style: serif(14)),
                          const Spacer(),
                          Text(
                            '${entries.length}回',
                            style: TextStyle(
                              color: entries.isEmpty ? C.muted : C.forest,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      if (entries.isEmpty)
                        const Text(
                          '記録なし',
                          style: TextStyle(color: C.muted, fontSize: 10),
                        )
                      else
                        Wrap(
                          spacing: 3,
                          runSpacing: 3,
                          children: [
                            for (final entry in entries.take(6))
                              BookCover(
                                book: entry.book,
                                width: 16,
                                height: 24,
                                miniBookmark: true,
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _NavChevronButton extends StatelessWidget {
  const _NavChevronButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tooltip,
    child: Material(
      color: C.surface,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: C.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(icon, size: 19, color: C.ink),
        ),
      ),
    ),
  );
}

class _ViewModeToggle extends StatelessWidget {
  const _ViewModeToggle({required this.mode, required this.onChanged});

  final CalendarViewMode mode;
  final ValueChanged<CalendarViewMode> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: C.surface,
      border: Border.all(color: C.line),
      borderRadius: BorderRadius.circular(8),
    ),
    clipBehavior: Clip.antiAlias,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _toggleItem(
          label: '月',
          active: mode == CalendarViewMode.month,
          onTap: () => onChanged(CalendarViewMode.month),
        ),
        _toggleItem(
          label: '年',
          active: mode == CalendarViewMode.year,
          onTap: () => onChanged(CalendarViewMode.year),
        ),
      ],
    ),
  );

  Widget _toggleItem({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      color: active ? C.forest : Colors.transparent,
      child: Text(
        label,
        style: TextStyle(
          color: active ? Colors.white : C.ink,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

class ReadingCalendar extends StatelessWidget {
  const ReadingCalendar({
    super.key,
    required this.month,
    required this.reads,
    required this.weekStartMonday,
    required this.selectedDay,
    required this.onDayTap,
  });

  final DateTime month;
  final List<CalendarReadEntry> reads;
  final bool weekStartMonday;
  final int? selectedDay;
  final ValueChanged<int> onDayTap;

  @override
  Widget build(BuildContext context) {
    final byDay = <int, List<CalendarReadEntry>>{};
    for (final entry in reads) {
      byDay.putIfAbsent(entry.finishedAt.day, () => []).add(entry);
    }
    final firstWeekday = DateTime(month.year, month.month, 1).weekday;
    final firstWeekdayOffset = weekStartMonday
        ? firstWeekday - 1
        : firstWeekday % 7;
    final weekdayLabels = weekStartMonday
        ? const ['月', '火', '水', '木', '金', '土', '日']
        : const ['日', '月', '火', '水', '木', '金', '土'];
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final totalCells = ((firstWeekdayOffset + daysInMonth + 6) ~/ 7) * 7;
    final today = DateTime.now();

    return Panel(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 14),
      child: Column(
        children: [
          Row(
            children: [
              for (final d in weekdayLabels)
                Expanded(
                  child: Center(
                    child: Text(
                      d,
                      style: const TextStyle(
                        color: C.muted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 0.78,
              mainAxisSpacing: 4,
              crossAxisSpacing: 2,
            ),
            itemCount: totalCells,
            itemBuilder: (_, i) {
              final day = i - firstWeekdayOffset + 1;
              if (day < 1 || day > daysInMonth) return const SizedBox();
              final entries = byDay[day] ?? const [];
              final isSelected = selectedDay == day;
              final isToday =
                  today.year == month.year &&
                  today.month == month.month &&
                  today.day == day;
              final firstEntry = entries.isEmpty ? null : entries.first;
              return Semantics(
                button: true,
                label:
                    '${month.month}月$day日${entries.isEmpty ? '' : '、${entries.length}回読了'}',
                child: InkWell(
                  onTap: () => onDayTap(day),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? C.clay.withValues(alpha: .07)
                          : Colors.transparent,
                      border: isSelected
                          ? Border.all(color: C.clay, width: 1.5)
                          : null,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: isToday && !isSelected
                              ? BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: C.forest,
                                    width: 1.3,
                                  ),
                                )
                              : null,
                          child: Text(
                            '$day',
                            style: TextStyle(
                              color: isSelected
                                  ? C.clay
                                  : isToday
                                  ? C.forest
                                  : C.ink,
                              fontSize: 11,
                              fontWeight: (isSelected || isToday)
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        if (firstEntry != null)
                          Expanded(
                            child: Stack(
                              clipBehavior: Clip.none,
                              alignment: Alignment.center,
                              children: [
                                BookCover(
                                  book: firstEntry.book,
                                  width: 22,
                                  height: 30,
                                  miniBookmark: true,
                                ),
                                if (entries.length > 1 ||
                                    firstEntry.book.readCount > 1)
                                  Positioned(
                                    right: -5,
                                    bottom: -1,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 3,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: C.forestSoft,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        entries.length > 1
                                            ? '×${entries.length}'
                                            : '×${firstEntry.book.readCount}',
                                        style: const TextStyle(
                                          color: C.forest,
                                          fontSize: 7.5,
                                          fontWeight: FontWeight.w800,
                                          height: 1,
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
            },
          ),
        ],
      ),
    );
  }
}

class CalendarReadList extends StatelessWidget {
  const CalendarReadList({
    super.key,
    required this.reads,
    required this.monthTotal,
    required this.month,
    required this.selectedDay,
    required this.onClearSelection,
    required this.onBookTap,
  });

  final List<CalendarReadEntry> reads;
  final int monthTotal;
  final DateTime month;
  final int? selectedDay;
  final VoidCallback onClearSelection;
  final ValueChanged<BookRecord> onBookTap;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(eyebrow: 'THIS MONTH', title: '${month.month}月に読んだ本'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (selectedDay != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: C.clay.withValues(alpha: .08),
                  border: Border.all(color: C.clay),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${month.month}月$selectedDay日を選択中 (${reads.length}件)',
                  style: const TextStyle(
                    color: C.clay,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                onPressed: onClearSelection,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(0, 28),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  '今月すべてを表示 ($monthTotal件)',
                  style: const TextStyle(
                    color: C.ink,
                    fontSize: 11.5,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ] else
              Text(
                '$monthTotal回の読了記録',
                style: const TextStyle(color: C.muted, fontSize: 12),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (reads.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              selectedDay == null
                  ? 'この月の読了記録はまだありません。'
                  : 'この日の読了記録はありません。',
              style: const TextStyle(color: C.muted, fontSize: 13),
            ),
          )
        else
          for (var index = 0; index < reads.length; index++) ...[
            if (index > 0) const Divider(height: 1),
            _ReadHistoryRow(
              entry: reads[index],
              onTap: () => onBookTap(reads[index].book),
            ),
          ],
      ],
    ),
  );
}

class _ReadHistoryRow extends StatelessWidget {
  const _ReadHistoryRow({required this.entry, required this.onTap});

  final CalendarReadEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final days = entry.session.durationDays;
    final isReread = entry.book.readCount > 1;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            BookCover(book: entry.book, width: 44, height: 64),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.book.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: serif(15, height: 1.3),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.book.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: C.muted, fontSize: 11.5),
                  ),
                  if (isReread) ...[
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: C.forestSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '×${entry.book.readCount} 再読',
                        style: const TextStyle(
                          color: C.forest,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${entry.finishedAt.month}月${entry.finishedAt.day}日',
                  style: const TextStyle(
                    color: C.forest,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                if (days != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    '$days日間',
                    style: const TextStyle(color: C.muted, fontSize: 11),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
