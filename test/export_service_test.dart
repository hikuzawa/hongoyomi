import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reading_log_app/models/book_record.dart';
import 'package:reading_log_app/services/export_service.dart';

void main() {
  test('export contains books and every reread session', () {
    final book = BookRecord(
      id: 'book-1',
      title: 'CSV,テスト',
      author: '著者',
      status: ReadingStatus.unread,
      coverColor: Colors.green,
      coverAccent: Colors.amber,
      registeredAt: DateTime(2026, 8, 1),
    );
    book.startReading(DateTime(2026, 8, 2));
    book.finishReading(DateTime(2026, 8, 3));
    book.startReading(DateTime(2026, 8, 10));
    book.finishReading(DateTime(2026, 8, 12));

    final bundle = const ExportService().buildBundle([book]);
    final json = jsonDecode(bundle.backupJson) as Map<String, dynamic>;

    expect(bundle.booksCsv, contains('"CSV,テスト"'));
    expect(bundle.sessionsCsv, contains('book-1-session-1-'));
    expect(bundle.sessionsCsv, contains('book-1-session-2-'));
    expect((json['books'] as List).single['sessions'], hasLength(2));
  });
}
