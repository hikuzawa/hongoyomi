import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../models/book_record.dart';
import '../services/plus_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/library_widgets.dart';

class YearlyReadingStats {
  const YearlyReadingStats({
    required this.year,
    required this.totalCompletions,
    required this.uniqueBooksCount,
    required this.rereadCount,
    required this.monthlyCounts,
    required this.featuredBooks,
  });

  final int year;
  final int totalCompletions;
  final int uniqueBooksCount;
  final int rereadCount;
  final List<int> monthlyCounts;
  final List<BookRecord> featuredBooks;
}

YearlyReadingStats computeYearlyReadingStats(
  List<BookRecord> books,
  int year,
) {
  final monthlyCounts = List<int>.filled(12, 0);
  final uniqueBookIds = <String>{};
  final finishedEntries = <({BookRecord book, DateTime finishedAt})>[];
  var totalCompletions = 0;
  var rereadCount = 0;

  for (final book in books) {
    final completedSessions = book.sessions
        .where((s) => s.finishedAt != null)
        .toList()
      ..sort((a, b) => a.finishedAt!.compareTo(b.finishedAt!));
    for (var i = 0; i < completedSessions.length; i++) {
      final finished = completedSessions[i].finishedAt!;
      if (finished.year != year) continue;
      totalCompletions++;
      uniqueBookIds.add(book.id);
      monthlyCounts[finished.month - 1]++;
      if (i > 0) rereadCount++;
      finishedEntries.add((book: book, finishedAt: finished));
    }
  }

  finishedEntries.sort((a, b) => b.finishedAt.compareTo(a.finishedAt));
  final seen = <String>{};
  final featuredBooks = <BookRecord>[];
  for (final entry in finishedEntries) {
    if (seen.add(entry.book.id)) {
      featuredBooks.add(entry.book);
      if (featuredBooks.length >= 6) break;
    }
  }

  return YearlyReadingStats(
    year: year,
    totalCompletions: totalCompletions,
    uniqueBooksCount: uniqueBookIds.length,
    rereadCount: rereadCount,
    monthlyCounts: monthlyCounts,
    featuredBooks: featuredBooks,
  );
}

class YearlySummarySheet extends StatefulWidget {
  const YearlySummarySheet({
    super.key,
    required this.books,
    required this.initialYear,
    required this.plusController,
    required this.onOpenPlus,
    this.onShareImageBytes,
  });

  final List<BookRecord> books;
  final int initialYear;
  final PlusController plusController;
  final VoidCallback onOpenPlus;
  final Future<void> Function(Uint8List bytes, int year)? onShareImageBytes;

  @override
  State<YearlySummarySheet> createState() => _YearlySummarySheetState();
}

class _YearlySummarySheetState extends State<YearlySummarySheet> {
  final GlobalKey _cardKey = GlobalKey();
  late int _year;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _year = widget.initialYear;
  }

  Future<void> _exportCard() async {
    if (!widget.plusController.isPlus) {
      widget.onOpenPlus();
      return;
    }
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) return;
      final bytes = byteData.buffer.asUint8List();
      if (widget.onShareImageBytes != null) {
        await widget.onShareImageBytes!(bytes, _year);
      } else {
        if (!mounted) return;
        final box = context.findRenderObject() as RenderBox?;
        final fileName = 'hongoyomi_summary_$_year.png';
        await SharePlus.instance.share(
          ShareParams(
            subject: '本ごよみ $_year年の読書まとめ',
            text: '$_year年の読書まとめカード（本ごよみ）',
            files: [
              XFile.fromData(bytes, mimeType: 'image/png', name: fileName),
            ],
            fileNameOverrides: [fileName],
            sharePositionOrigin: box == null
                ? null
                : box.localToGlobal(Offset.zero) & box.size,
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('画像の書き出しに失敗しました。')));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.plusController,
    builder: (context, _) {
      final stats = computeYearlyReadingStats(widget.books, _year);
      final isPlus = widget.plusController.isPlus;

      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(child: SheetHandle()),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'YEARLY SUMMARY CARD',
                        style: TextStyle(
                          color: C.clay,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.8,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('年間読書まとめカード', style: serif(22)),
                    ],
                  ),
                ),
                _YearStepButton(
                  icon: Icons.chevron_left,
                  tooltip: '前の年',
                  onTap: () => setState(() => _year--),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text('$_year年', style: serif(15)),
                ),
                _YearStepButton(
                  icon: Icons.chevron_right,
                  tooltip: '次の年',
                  onTap: () => setState(() => _year++),
                ),
              ],
            ),
            const SizedBox(height: 16),
            RepaintBoundary(
              key: _cardKey,
              child: _SummaryShareCard(stats: stats),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _sharing ? null : _exportCard,
              style: FilledButton.styleFrom(
                backgroundColor: isPlus ? C.forest : C.ink,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              icon: _sharing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      isPlus ? Icons.ios_share : Icons.lock_outline,
                      size: 18,
                    ),
              label: Text(
                isPlus
                    ? 'まとめ画像を保存・共有（PNG）'
                    : 'まとめ画像を保存・共有（Plusで解放）',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (!isPlus) ...[
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'カードの閲覧は無料です。PNG書き出しは買い切り Plus（${widget.plusController.priceLabel}）で利用できます。',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: C.muted,
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}

class _YearStepButton extends StatelessWidget {
  const _YearStepButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = HongoyomiPaperColors.of(context);
    return Semantics(
      button: true,
      label: tooltip,
      child: Material(
        color: palette.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: palette.line),
          borderRadius: BorderRadius.circular(8),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(icon, size: 18, color: C.ink),
          ),
        ),
      ),
    );
  }
}

class _SummaryShareCard extends StatelessWidget {
  const _SummaryShareCard({required this.stats});

  final YearlyReadingStats stats;

  @override
  Widget build(BuildContext context) {
    final maxCount = math.max(1, stats.monthlyCounts.reduce(math.max));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: C.paper,
        border: Border.all(color: C.line, width: 1.2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CustomPaint(size: const Size(16, 20), painter: BookmarkPainter()),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'HONGOYOMI READING LOG',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: C.clay,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${stats.year}',
                style: serif(15, color: C.forest, weight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${stats.totalCompletions}',
                style: serif(46, color: C.forest, height: 1),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '回、本を読み終えました。',
                    style: serif(15.5, color: C.ink),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: C.surface,
              border: Border.all(color: C.line),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _MiniKpi(label: '読了した冊数', value: '${stats.uniqueBooksCount}冊'),
                ),
                Container(width: 1, height: 24, color: C.line),
                Expanded(
                  child: _MiniKpi(label: '再読回数', value: '${stats.rereadCount}回'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 68,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var m = 0; m < 12; m++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Flexible(
                            child: FractionallySizedBox(
                              heightFactor: stats.monthlyCounts[m] == 0
                                  ? 0.08
                                  : stats.monthlyCounts[m] / maxCount,
                              alignment: Alignment.bottomCenter,
                              child: Container(
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: stats.monthlyCounts[m] == 0
                                      ? C.line
                                      : m == DateTime.now().month - 1 &&
                                            stats.year == DateTime.now().year
                                      ? C.clay
                                      : C.forest,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${m + 1}',
                            style: const TextStyle(
                              color: C.muted,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (stats.featuredBooks.isNotEmpty) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                for (var i = 0; i < stats.featuredBooks.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 0.69,
                      child: LayoutBuilder(
                        builder: (_, c) => BookCover(
                          book: stats.featuredBooks[i],
                          width: c.maxWidth,
                          height: c.maxHeight,
                          miniBookmark: true,
                        ),
                      ),
                    ),
                  ),
                ],
                for (var i = stats.featuredBooks.length; i < 6; i++) ...[
                  const SizedBox(width: 8),
                  const Expanded(child: SizedBox()),
                ],
              ],
            ),
          ],
          const SizedBox(height: 16),
          const Divider(height: 1, color: C.line),
          const SizedBox(height: 10),
          Row(
            children: [
              Text('本ごよみ · 静かな個人書庫', style: serif(11.5, color: C.muted)),
              const Spacer(),
              Text(
                '${stats.year}年 読書記録',
                style: const TextStyle(color: C.muted, fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniKpi extends StatelessWidget {
  const _MiniKpi({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(label, style: const TextStyle(color: C.muted, fontSize: 10.5)),
      const SizedBox(height: 2),
      Text(value, style: serif(16, color: C.ink)),
    ],
  );
}
