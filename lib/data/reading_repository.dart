import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import '../models/book_record.dart';

abstract interface class ReadingRepository {
  List<BookRecord> loadBooks();
  Future<void> saveBook(BookRecord book);
  Future<void> deleteBook(String id);
}

class HiveReadingRepository implements ReadingRepository {
  HiveReadingRepository._(this._box);

  static const boxName = 'hongoyomi_books_v1';
  final Box<dynamic> _box;

  static Future<HiveReadingRepository> open() async {
    await Hive.initFlutter();
    return HiveReadingRepository._(await Hive.openBox<dynamic>(boxName));
  }

  @override
  List<BookRecord> loadBooks() {
    final books = <BookRecord>[];
    for (final value in _box.values) {
      if (value is Map) {
        books.add(BookRecord.fromJson(Map<Object?, Object?>.from(value)));
      }
    }
    books.sort((a, b) => b.registeredAt.compareTo(a.registeredAt));
    return books;
  }

  @override
  Future<void> saveBook(BookRecord book) => _box.put(book.id, book.toJson());

  @override
  Future<void> deleteBook(String id) => _box.delete(id);
}

class MemoryReadingRepository implements ReadingRepository {
  MemoryReadingRepository([Iterable<BookRecord> initial = const []])
    : _books = {for (final book in initial) book.id: book};

  final Map<String, BookRecord> _books;

  @override
  List<BookRecord> loadBooks() => _books.values.toList();

  @override
  Future<void> saveBook(BookRecord book) async => _books[book.id] = book;

  @override
  Future<void> deleteBook(String id) async => _books.remove(id);
}
