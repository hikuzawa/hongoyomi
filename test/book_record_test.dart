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
    expect(book.sessions.last.finishedAt, DateTime(2026, 8, 12));
  });

  test('book and sessions survive JSON persistence', () {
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
    );

    final restored = BookRecord.fromJson(original.toJson());

    expect(restored.id, original.id);
    expect(restored.title, original.title);
    expect(restored.status, ReadingStatus.reading);
    expect(restored.currentStartedAt, DateTime(2026, 8, 2, 9));
    expect(restored.isbn, '9780000000000');
    expect(restored.coverImageUrl, 'https://example.com/cover.jpg');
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

  test('changing status records only actual completion actions', () {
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
    book.changeStatus(ReadingStatus.completed, DateTime(2026, 8, 4));

    expect(book.readCount, 1);
    expect(book.sessions.single.startedAt, DateTime(2026, 8, 3));
    expect(book.sessions.single.finishedAt, DateTime(2026, 8, 4));
  });
}
