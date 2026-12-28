import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:reading_log_app/data/reading_repository.dart';
import 'package:reading_log_app/models/book_record.dart';
import 'package:reading_log_app/screens/yearly_summary_sheet.dart';
import 'package:reading_log_app/services/plus_controller.dart';
import 'package:reading_log_app/services/widget_sync_service.dart';

BookRecord _book({
  required String id,
  required String title,
  String author = '著者名',
  ReadingStatus status = ReadingStatus.unread,
  DateTime? registeredAt,
  DateTime? startedAt,
  List<DateTime>? completedDates,
}) => BookRecord(
  id: id,
  title: title,
  author: author,
  status: status,
  coverColor: const Color(0xFF294B40),
  coverAccent: const Color(0xFFE7D9AE),
  registeredAt: registeredAt ?? DateTime(2026, 1, 1),
  startedAt: startedAt,
  completedDates: completedDates,
);

void main() {
  group('PlusController', () {
    test('loads default free state and persists unlock via repository', () async {
      final repo = MemoryReadingRepository();
      final controller = PlusController(
        repository: repo,
        enableStoreListener: false,
      );
      addTearDown(controller.dispose);

      expect(controller.isPlus, isFalse);
      expect(controller.priceLabel, '¥600');

      await controller.buyPlus();
      expect(controller.isPlus, isFalse);
      expect(controller.statusMessage, contains('TestFlight'));

      await controller.setPlusForTesting(true);
      expect(controller.isPlus, isTrue);
      expect(repo.loadPreferences()[PlusController.prefKey], isTrue);

      final reloaded = PlusController(
        repository: repo,
        enableStoreListener: false,
      );
      addTearDown(reloaded.dispose);
      expect(reloaded.isPlus, isTrue);
    });
  });

  group('buildWidgetSnapshot', () {
    test('returns clean empty defaults when no books exist', () {
      final snapshot = buildWidgetSnapshot(const [], now: DateTime(2026, 12, 29));
      expect(snapshot.monthLabel, '12月');
      expect(snapshot.monthCompletedCount, 0);
      expect(snapshot.yearCompletedCount, 0);
      expect(snapshot.totalBooks, 0);
      expect(snapshot.readingCount, 0);
      expect(snapshot.currentTitle, isEmpty);
      expect(snapshot.currentReadingDays, 0);
      expect(snapshot.latestCompletedTitle, isEmpty);
      expect(snapshot.latestCompletedDate, isEmpty);
    });

    test('aggregates monthly/yearly completions, reading days, and latest book', () {
      final books = [
        _book(
          id: '1',
          title: '過去の名作',
          status: ReadingStatus.completed,
          completedDates: [DateTime(2025, 11, 2), DateTime(2026, 12, 10)],
        ),
        _book(
          id: '2',
          title: '今年の1冊',
          status: ReadingStatus.completed,
          completedDates: [DateTime(2026, 3, 15), DateTime(2026, 12, 25)],
        ),
        _book(
          id: '3',
          title: '海辺のカフカ',
          author: '村上 春樹',
          status: ReadingStatus.reading,
          startedAt: DateTime(2026, 12, 25),
        ),
      ];

      final snapshot = buildWidgetSnapshot(books, now: DateTime(2026, 12, 29));
      expect(snapshot.monthLabel, '12月');
      expect(snapshot.monthCompletedCount, 2);
      expect(snapshot.yearCompletedCount, 3);
      expect(snapshot.totalBooks, 3);
      expect(snapshot.readingCount, 1);
      expect(snapshot.currentTitle, '海辺のカフカ');
      expect(snapshot.currentAuthor, '村上 春樹');
      expect(snapshot.currentReadingDays, 5);
      expect(snapshot.latestCompletedTitle, '今年の1冊');
      expect(snapshot.latestCompletedDate, '12/25');
    });
  });

  group('computeYearlyReadingStats', () {
    test('counts completions, unique books, rereads, monthly bars, and featured books', () {
      final books = [
        _book(
          id: 'a',
          title: 'コンビニ人間',
          status: ReadingStatus.completed,
          completedDates: [DateTime(2025, 12, 12), DateTime(2026, 1, 10)],
        ),
        _book(
          id: 'b',
          title: '方舟',
          status: ReadingStatus.completed,
          completedDates: [DateTime(2026, 8, 5), DateTime(2026, 8, 22)],
        ),
        _book(
          id: 'c',
          title: '博士の愛した数式',
          status: ReadingStatus.completed,
          completedDates: [DateTime(2026, 12, 1)],
        ),
      ];

      final stats = computeYearlyReadingStats(books, 2026);
      expect(stats.year, 2026);
      expect(stats.totalCompletions, 4);
      expect(stats.uniqueBooksCount, 3);
      expect(stats.rereadCount, 2);
      expect(stats.monthlyCounts[0], 1);
      expect(stats.monthlyCounts[7], 2);
      expect(stats.monthlyCounts[11], 1);
      expect(stats.featuredBooks.map((b) => b.title).toList(), [
        '博士の愛した数式',
        '方舟',
        'コンビニ人間',
      ]);
    });
  });
}
