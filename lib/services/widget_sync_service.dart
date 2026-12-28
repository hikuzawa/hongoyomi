import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../models/book_record.dart';

class WidgetSnapshot {
  const WidgetSnapshot({
    required this.monthLabel,
    required this.monthCompletedCount,
    required this.yearCompletedCount,
    required this.totalBooks,
    required this.readingCount,
    required this.currentTitle,
    required this.currentAuthor,
    required this.currentReadingDays,
    required this.latestCompletedTitle,
    required this.latestCompletedDate,
  });

  final String monthLabel;
  final int monthCompletedCount;
  final int yearCompletedCount;
  final int totalBooks;
  final int readingCount;
  final String currentTitle;
  final String currentAuthor;
  final int currentReadingDays;
  final String latestCompletedTitle;
  final String latestCompletedDate;
}

WidgetSnapshot buildWidgetSnapshot(List<BookRecord> books, {DateTime? now}) {
  final ref = now ?? DateTime.now();
  final today = DateTime(ref.year, ref.month, ref.day);
  var monthCompletedCount = 0;
  var yearCompletedCount = 0;
  BookRecord? latestBook;
  DateTime? latestFinished;

  for (final book in books) {
    for (final session in book.sessions) {
      final finished = session.finishedAt;
      if (finished == null) continue;
      if (finished.year == ref.year) {
        yearCompletedCount++;
        if (finished.month == ref.month) {
          monthCompletedCount++;
        }
      }
      if (latestFinished == null || finished.isAfter(latestFinished)) {
        latestFinished = finished;
        latestBook = book;
      }
    }
  }

  final readingBooks = books
      .where((b) => b.status == ReadingStatus.reading)
      .toList()
    ..sort((a, b) {
      final aDate = a.currentStartedAt ?? a.registeredAt;
      final bDate = b.currentStartedAt ?? b.registeredAt;
      return bDate.compareTo(aDate);
    });

  final currentBook = readingBooks.isEmpty ? null : readingBooks.first;
  var currentReadingDays = 0;
  if (currentBook != null) {
    final startRef = currentBook.currentStartedAt ?? currentBook.registeredAt;
    final startDay = DateTime(startRef.year, startRef.month, startRef.day);
    currentReadingDays = math.max(1, today.difference(startDay).inDays + 1);
  }

  return WidgetSnapshot(
    monthLabel: '${ref.month}月',
    monthCompletedCount: monthCompletedCount,
    yearCompletedCount: yearCompletedCount,
    totalBooks: books.length,
    readingCount: readingBooks.length,
    currentTitle: currentBook?.title ?? '',
    currentAuthor: currentBook?.author ?? '',
    currentReadingDays: currentReadingDays,
    latestCompletedTitle: latestBook?.title ?? '',
    latestCompletedDate: latestFinished == null
        ? ''
        : '${latestFinished.month}/${latestFinished.day}',
  );
}

/// Synchronizes reading summary metrics to the shared iOS App Group so
/// WidgetKit (`HongoyomiWidget`) renders Small & Medium home widgets.
class WidgetSyncService {
  WidgetSyncService._();

  static const String appGroupId = 'group.com.hikuzawa.hongoyomi';
  static const String iOSWidgetName = 'HongoyomiWidget';

  static Future<void> sync(List<BookRecord> books, {DateTime? now}) async {
    if (kIsWeb) return;
    final snapshot = buildWidgetSnapshot(books, now: now);
    try {
      await HomeWidget.setAppGroupId(appGroupId);
      await Future.wait([
        HomeWidget.saveWidgetData<String>('monthLabel', snapshot.monthLabel),
        HomeWidget.saveWidgetData<int>(
          'monthCompletedCount',
          snapshot.monthCompletedCount,
        ),
        HomeWidget.saveWidgetData<int>(
          'yearCompletedCount',
          snapshot.yearCompletedCount,
        ),
        HomeWidget.saveWidgetData<int>('totalBooks', snapshot.totalBooks),
        HomeWidget.saveWidgetData<int>('readingCount', snapshot.readingCount),
        HomeWidget.saveWidgetData<String>(
          'currentTitle',
          snapshot.currentTitle,
        ),
        HomeWidget.saveWidgetData<String>(
          'currentAuthor',
          snapshot.currentAuthor,
        ),
        HomeWidget.saveWidgetData<int>(
          'currentReadingDays',
          snapshot.currentReadingDays,
        ),
        HomeWidget.saveWidgetData<String>(
          'latestCompletedTitle',
          snapshot.latestCompletedTitle,
        ),
        HomeWidget.saveWidgetData<String>(
          'latestCompletedDate',
          snapshot.latestCompletedDate,
        ),
      ]);
      await HomeWidget.updateWidget(iOSName: iOSWidgetName);
    } catch (_) {
      // Safe no-op on unsupported platforms / unit tests.
    }
  }
}
