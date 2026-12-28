import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reading_log_app/models/book_record.dart';

void main() {
  test('a reread creates a separate reading session', () {
    final book = BookRecord(
      id: 'book-1',
      title: 'テスト本',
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

    expect(book.status, ReadingStatus.completed);
    expect(book.readCount, 2);
    expect(book.sessions, hasLength(2));
    expect(book.sessions.first.startedAt, DateTime(2026, 8, 2));
    expect(book.sessions.first.durationDays, 2);
    expect(book.sessions.last.finishedAt, DateTime(2026, 8, 12));
    expect(book.sessions.last.durationDays, 3);
  });

  test('book, note, and sessions survive JSON persistence', () {
    final original = BookRecord(
      id: 'book-2',
      title: '保存テスト',
      author: '著者',
      status: ReadingStatus.reading,
      coverColor: Colors.blue,
      coverAccent: Colors.white,
      registeredAt: DateTime(2026, 8, 1, 10, 30),
      startedAt: DateTime(2026, 8, 2, 9),
      isbn: '9780000000000',
      coverImageUrl: 'https://example.com/cover.jpg',
      note: '静かな夜に読んだ。',
    );

    final restored = BookRecord.fromJson(original.toJson());

    expect(restored.id, original.id);
    expect(restored.title, original.title);
    expect(restored.status, ReadingStatus.reading);
    expect(restored.currentStartedAt, DateTime(2026, 8, 2, 9));
    expect(restored.isbn, '9780000000000');
    expect(restored.coverImageUrl, 'https://example.com/cover.jpg');
    expect(restored.note, '静かな夜に読んだ。');
  });

  test('legacy JSON without note field still deserializes safely', () {
    final legacy = {
      'id': 'legacy-1',
      'title': '旧データ',
      'author': '著者',
      'status': 'unread',
      'cover_color': 0xFF294B40,
      'cover_accent': 0xFFE7D9AE,
      'registered_at': DateTime(2026, 1, 1).toIso8601String(),
      'sessions': const <Object?>[],
    };

    final restored = BookRecord.fromJson(legacy);
    expect(restored.note, isNull);
  });

  test('shelf copy applies the status selected while adding', () {
    final catalogBook = BookRecord(
      id: 'catalog-book',
      title: '追加テスト',
      author: '著者',
      status: ReadingStatus.unread,
      coverColor: Colors.green,
      coverAccent: Colors.amber,
      registeredAt: DateTime(2026, 8, 1),
      coverImageUrl: 'https://example.com/cover.jpg',
    );

    final reading = catalogBook.asShelfCopy(status: ReadingStatus.reading);
    final completed = catalogBook.asShelfCopy(status: ReadingStatus.completed);
    final wanted = catalogBook.asShelfCopy(status: ReadingStatus.wantToRead);

    expect(reading.status, ReadingStatus.reading);
    expect(reading.currentStartedAt, isNotNull);
    expect(completed.status, ReadingStatus.completed);
    expect(completed.readCount, 0);
    expect(wanted.status, ReadingStatus.wantToRead);
    expect(completed.coverImageUrl, catalogBook.coverImageUrl);
  });

  test('changing status and undoing completion behave accurately', () {
    final book = BookRecord(
      id: 'book-status',
      title: 'ステータステスト',
      author: '著者',
      status: ReadingStatus.wantToRead,
      coverColor: Colors.green,
      coverAccent: Colors.amber,
      registeredAt: DateTime(2026, 8, 1),
    );

    book.changeStatus(ReadingStatus.unread, DateTime(2026, 8, 2));
    expect(book.readCount, 0);
    book.changeStatus(ReadingStatus.reading, DateTime(2026, 8, 3));
    expect(book.readingDaysSinceStart(DateTime(2026, 8, 6)), 4);
    book.changeStatus(ReadingStatus.completed, DateTime(2026, 8, 4));
    expect(book.readCount, 1);

    book.undoLastFinish(ReadingStatus.reading, DateTime(2026, 8, 3));
    expect(book.status, ReadingStatus.reading);
    expect(book.readCount, 0);
    expect(book.currentStartedAt, DateTime(2026, 8, 3));
  });
}
