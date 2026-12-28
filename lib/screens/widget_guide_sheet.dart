import 'package:flutter/material.dart';

import '../models/book_record.dart';
import '../services/widget_sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/library_widgets.dart';

class WidgetGuideSheet extends StatelessWidget {
  const WidgetGuideSheet({super.key, required this.books});

  final List<BookRecord> books;

  @override
  Widget build(BuildContext context) {
    final snapshot = buildWidgetSnapshot(books);
    final palette = HongoyomiPaperColors.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Center(child: SheetHandle()),
          const SizedBox(height: 12),
          const Text(
            'HOME SCREEN WIDGET',
            style: TextStyle(
              color: C.clay,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.8,
            ),
          ),
          const SizedBox(height: 6),
          Text('ホーム画面ウィジェット', style: serif(22)),
          const SizedBox(height: 8),
          const Text(
            'iPhoneのホーム画面に「今月の読了数」と「いま読んでいる本」を静かに表示できます。記録を更新すると自動で反映されます。',
            style: TextStyle(color: C.muted, fontSize: 13, height: 1.6),
          ),
          const SizedBox(height: 18),
          const Text(
            '小サイズ（2×2）プレビュー',
            style: TextStyle(
              color: C.muted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: _SmallWidgetPreview(snapshot: snapshot),
          ),
          const SizedBox(height: 16),
          const Text(
            '中サイズ（4×2）プレビュー',
            style: TextStyle(
              color: C.muted,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          _MediumWidgetPreview(snapshot: snapshot),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: palette.paper,
              border: Border.all(color: palette.line),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '追加の手順（iPhone）',
                  style: TextStyle(
                    color: C.ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 10),
                _StepLine(number: '1', text: 'ホーム画面の空きスペースを長押し'),
                _StepLine(number: '2', text: '左上の「＋」（または「編集 → ウィジェットを追加」）をタップ'),
                _StepLine(number: '3', text: '「本ごよみ」を検索して小・中サイズを追加'),
              ],
            ),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            style: FilledButton.styleFrom(
              backgroundColor: C.forest,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('閉じる'),
          ),
        ],
      ),
    );
  }
}

class _SmallWidgetPreview extends StatelessWidget {
  const _SmallWidgetPreview({required this.snapshot});
  final WidgetSnapshot snapshot;

  @override
  Widget build(BuildContext context) => Container(
    width: 158,
    height: 158,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: C.paper,
      border: Border.all(color: C.line),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CustomPaint(size: const Size(11, 14), painter: BookmarkPainter()),
            const SizedBox(width: 5),
            const Text(
              '本ごよみ',
              style: TextStyle(
                color: C.ink,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Text(
              snapshot.monthLabel,
              style: const TextStyle(color: C.muted, fontSize: 10),
            ),
          ],
        ),
        const Spacer(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${snapshot.monthCompletedCount}',
              style: serif(38, color: C.clay, height: 1),
            ),
            const SizedBox(width: 4),
            const Padding(
              padding: EdgeInsets.only(bottom: 5),
              child: Text(
                '回読了',
                style: TextStyle(
                  color: C.muted,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const Spacer(),
        Text(
          snapshot.currentTitle.isEmpty
              ? '蔵書 ${snapshot.totalBooks}冊'
              : snapshot.currentTitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: serif(11, color: C.forest, height: 1.3),
        ),
      ],
    ),
  );
}

class _MediumWidgetPreview extends StatelessWidget {
  const _MediumWidgetPreview({required this.snapshot});
  final WidgetSnapshot snapshot;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: C.paper,
      border: Border.all(color: C.line),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      children: [
        Expanded(
          flex: 4,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CustomPaint(
                    size: const Size(11, 14),
                    painter: BookmarkPainter(),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${snapshot.monthLabel}の読了',
                    style: const TextStyle(
                      color: C.muted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${snapshot.monthCompletedCount}',
                    style: serif(34, color: C.clay, height: 1),
                  ),
                  const SizedBox(width: 4),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 5),
                    child: Text(
                      '回',
                      style: TextStyle(color: C.muted, fontSize: 11),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '年間 ${snapshot.yearCompletedCount}回 · 蔵書 ${snapshot.totalBooks}冊',
                style: const TextStyle(
                  color: C.forest,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 6,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: C.surface,
              border: Border.all(color: C.line),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  snapshot.currentTitle.isNotEmpty
                      ? 'NOW READING'
                      : 'LATEST FINISHED',
                  style: const TextStyle(
                    color: C.clay,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  snapshot.currentTitle.isNotEmpty
                      ? snapshot.currentTitle
                      : (snapshot.latestCompletedTitle.isNotEmpty
                            ? snapshot.latestCompletedTitle
                            : '読書記録を追加しましょう'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: serif(13.5, height: 1.3),
                ),
                const SizedBox(height: 4),
                Text(
                  snapshot.currentTitle.isNotEmpty
                      ? '${snapshot.currentReadingDays}日目 · ${snapshot.currentAuthor}'
                      : (snapshot.latestCompletedDate.isNotEmpty
                            ? '${snapshot.latestCompletedDate} 読了'
                            : '本棚から1冊はじめましょう'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: C.muted, fontSize: 10.5),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _StepLine extends StatelessWidget {
  const _StepLine({required this.number, required this.text});
  final String number;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 19,
          height: 19,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: C.forestSoft,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: C.forest,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: C.ink, fontSize: 12.5, height: 1.45),
          ),
        ),
      ],
    ),
  );
}
