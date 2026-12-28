import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reading_log_app/models/book_record.dart';
import 'package:reading_log_app/services/export_service.dart';

void main() {
  test('export contains books, note, completed_dates, and every reread session', () {
    final book = BookRecord(
      id: 'book-1',
      title: 'CSV,テスト',
      author: '著者',
      status: ReadingStatus.unread,
      coverColor: Colors.green,
      coverAccent: Colors.amber,
      registeredAt: DateTime(2026, 8, 1),
      isbn: '9784103549512',
      note: 'ひとこと"メモ"\n改行あり',
    );
    book.startReading(DateTime(2026, 8, 2));
    book.finishReading(DateTime(2026, 8, 3));
    book.startReading(DateTime(2026, 8, 10));
    book.finishReading(DateTime(2026, 8, 12));

    final bundle = const ExportService().buildBundle([book]);
    final json = jsonDecode(bundle.backupJson) as Map<String, dynamic>;

    expect(bundle.booksCsv, contains('"CSV,テスト"'));
    expect(bundle.booksCsv, contains('completed_dates'));
    expect(bundle.booksCsv, contains('note'));
    expect(bundle.booksCsv, contains('"ひとこと""メモ""\n改行あり"'));
    expect(bundle.sessionsCsv, contains('book-1-session-1-'));
    expect(bundle.sessionsCsv, contains('book-1-session-2-'));
    expect((json['books'] as List).single['sessions'], hasLength(2));
  });

  test('CSV import restores new books, notes, and reread sessions with BOM', () {
    final original = BookRecord(
      id: 'book-csv-1',
      title: '成瀬は天下を取りにいく',
      author: '宮島未奈',
      status: ReadingStatus.unread,
      coverColor: Colors.amber,
      coverAccent: Colors.black,
      registeredAt: DateTime(2026, 8, 1),
      isbn: '9784103549512',
      publisher: '新潮社',
      note: 'とても爽快だった。',
    );
    original.startReading(DateTime(2026, 8, 2));
    original.finishReading(DateTime(2026, 8, 5));
    original.startReading(DateTime(2026, 12, 1));
    original.finishReading(DateTime(2026, 12, 3));

    const service = ExportService();
    final bundle = service.buildBundle([original]);
    final restored = service.importFromCsv(
      '\ufeff${bundle.booksCsv}',
      existingBooks: const [],
      sessionsCsvText: bundle.sessionsCsv,
    );

    expect(restored.addedCount, 1);
    expect(restored.updatedCount, 0);
    expect(restored.books, hasLength(1));
    final book = restored.books.single;
    expect(book.title, '成瀬は天下を取りにいく');
    expect(book.note, 'とても爽快だった。');
    expect(book.readCount, 2);
  });

  test('CSV import merges duplicates by ISBN without creating extra records', () {
    final existing = BookRecord(
      id: 'local-1',
      title: '既存の本',
      author: '著者',
      status: ReadingStatus.unread,
      coverColor: Colors.green,
      coverAccent: Colors.white,
      registeredAt: DateTime(2026, 5, 1),
      isbn: '978-4-16-791130-0',
    );
    const csv =
        'book_id,title,author,isbn,publisher,cover_image_url,status,registered_at,started_at,completed_dates,note\r\n'
        'remote-1,コンビニ人間,村田沙耶香,9784167911300,文藝春秋,,completed,2026-05-01T00:00:00.000,,2026-08-14T00:00:00.000,再読したい';

    final result = const ExportService().importFromCsv(
      csv,
      existingBooks: [existing],
    );

    expect(result.books, hasLength(1));
    expect(result.addedCount, 0);
    expect(result.updatedCount, 1);
    expect(result.books.single.title, 'コンビニ人間');
    expect(result.books.single.note, '再読したい');
    expect(result.books.single.readCount, 1);
  });

  test('CSV import supports standalone sessions CSV', () {
    final existing = BookRecord(
      id: 'book-s1',
      title: 'セッション本',
      author: '著者',
      status: ReadingStatus.unread,
      coverColor: Colors.green,
      coverAccent: Colors.white,
      registeredAt: DateTime(2026, 1, 1),
    );
    const sessionsCsv =
        'session_id,book_id,sequence_number,started_at,finished_at\n'
        's-1,book-s1,1,2026-02-01T00:00:00.000,2026-02-05T00:00:00.000\n';

    final result = const ExportService().importFromCsv(
      sessionsCsv,
      existingBooks: [existing],
    );

    expect(result.sessionsRestoredCount, 1);
    expect(result.books.single.readCount, 1);
    expect(result.books.single.sessions.single.durationDays, 5);
  });
}
