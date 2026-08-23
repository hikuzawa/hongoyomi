import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import '../models/book_record.dart';

abstract interface class ReadingRepository {
  List<BookRecord> loadBooks();
  Map<String, Object?> loadPreferences();
  Future<void> saveBook(BookRecord book);
  Future<void> deleteBook(String id);
  Future<void> savePreference(String key, Object? value);
}

class HiveReadingRepository implements ReadingRepository {
  HiveReadingRepository._(this._box);

  static const boxName = 'hongoyomi_books_v1';
  final Box<dynamic> _box;
  static const preferencesKey = '__preferences__';

  static Future<HiveReadingRepository> open() async {
    await Hive.initFlutter();
    return HiveReadingRepository._(await Hive.openBox<dynamic>(boxName));
  }

  @override
  List<BookRecord> loadBooks() {
    final books = <BookRecord>[];
    for (final entry in _box.toMap().entries) {
      if (entry.key == preferencesKey) continue;
      final value = entry.value;
      if (value is Map) {
        books.add(BookRecord.fromJson(Map<Object?, Object?>.from(value)));
      }
    }
    books.sort((a, b) => b.registeredAt.compareTo(a.registeredAt));
    return books;
  }

  @override
  Map<String, Object?> loadPreferences() {
    final value = _box.get(preferencesKey);
    return value is Map ? Map<String, Object?>.from(value) : {};
  }

  @override
  Future<void> saveBook(BookRecord book) => _box.put(book.id, book.toJson());

  @override
  Future<void> deleteBook(String id) => _box.delete(id);

  @override
  Future<void> savePreference(String key, Object? value) async {
    final preferences = loadPreferences()..[key] = value;
    await _box.put(preferencesKey, preferences);
  }
}

class MemoryReadingRepository implements ReadingRepository {
  MemoryReadingRepository([Iterable<BookRecord> initial = const []])
    : _books = {for (final book in initial) book.id: book};

  final Map<String, BookRecord> _books;
  final Map<String, Object?> _preferences = {};

  @override
  List<BookRecord> loadBooks() => _books.values.toList();

  @override
  Map<String, Object?> loadPreferences() => Map.of(_preferences);

  @override
  Future<void> saveBook(BookRecord book) async => _books[book.id] = book;

  @override
  Future<void> deleteBook(String id) async => _books.remove(id);

  @override
  Future<void> savePreference(String key, Object? value) async {
    _preferences[key] = value;
  }
}
