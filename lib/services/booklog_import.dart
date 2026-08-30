import 'dart:convert';

import 'package:charset/charset.dart';

import '../models/book_record.dart';

/// ブクログ（booklog.jp）の本棚エクスポートCSVを読み込む。
///
/// ブクログのCSVはヘッダー行を持たず、次の順に並ぶ。
/// サービスID / アイテムID / 13桁ISBN / カテゴリ / 評価 / 読書状況 /
/// レビュー / タグ / 読書メモ(非公開) / 登録日時 / 読了日 /
/// タイトル / 作者名 / 出版社名 / 発行年 / ジャンル / ページ数 / 価格
///
/// 移行用の短い11列形式（タイトル以降を持たない）や、表計算ソフトで
/// 見出しを付け直したファイルも読めるようにしている。
class BooklogImporter {
  const BooklogImporter();

  /// ヘッダーのない標準形式での列位置。
  static const _positions = {
    _Field.itemId: 1,
    _Field.isbn: 2,
    _Field.rating: 4,
    _Field.status: 5,
    _Field.registeredAt: 9,
    _Field.finishedAt: 10,
    _Field.title: 11,
    _Field.author: 12,
    _Field.publisher: 13,
  };

  /// 見出し付きで書き出し直されたファイル用の別名。
  static const _headerAliases = {
    _Field.itemId: ['アイテムid'],
    _Field.isbn: ['13桁isbn', 'isbn', 'isbn13'],
    _Field.rating: ['評価'],
    _Field.status: ['読書状況', 'ステータス', '状態'],
    _Field.registeredAt: ['登録日時', '登録日'],
    _Field.finishedAt: ['読了日', '読了日時', '読み終わった日'],
    _Field.title: ['タイトル', '書名', '本のタイトル'],
    _Field.author: ['作者名', '作者', '著者', '著者名'],
    _Field.publisher: ['出版社名', '出版社', '出版社・レーベル'],
  };

  /// バイト列を文字列にする。ブクログはUTF-8で書き出すが、表計算ソフトを
  /// 経由するとShift_JISになることがあるため両方を試す。
  String decode(List<int> bytes) {
    try {
      return _stripBom(utf8.decode(bytes));
    } on FormatException {
      // UTF-8として読めないのでShift_JISとみなす。
    }
    try {
      return _stripBom(shiftJis.decode(bytes));
    } catch (_) {
      return _stripBom(utf8.decode(bytes, allowMalformed: true));
    }
  }

  String _stripBom(String value) =>
      value.startsWith('﻿') ? value.substring(1) : value;

  /// RFC 4180準拠のCSVを行と列に分解する。引用符の中の改行やカンマも扱う。
  List<List<String>> parseRows(String text) {
    final rows = <List<String>>[];
    var row = <String>[];
    final cell = StringBuffer();
    var quoted = false;
    var index = 0;
    while (index < text.length) {
      final char = text[index];
      if (quoted) {
        if (char == '"') {
          if (index + 1 < text.length && text[index + 1] == '"') {
            cell.write('"');
            index += 2;
            continue;
          }
          quoted = false;
          index++;
          continue;
        }
        cell.write(char);
        index++;
        continue;
      }
      if (char == '"') {
        quoted = true;
      } else if (char == ',') {
        row.add(cell.toString());
        cell.clear();
      } else if (char == '\n') {
        row.add(cell.toString());
        cell.clear();
        rows.add(row);
        row = [];
      } else if (char != '\r') {
        cell.write(char);
      }
      index++;
    }
    if (cell.isNotEmpty || row.isNotEmpty) {
      row.add(cell.toString());
      rows.add(row);
    }
    return [
      for (final row in rows)
        if (row.any((value) => value.trim().isNotEmpty)) row,
    ];
  }

  /// CSV本文を読み込み、取り込める行を[BooklogEntry]に変換する。
  BooklogParseResult parse(String text) {
    final rows = parseRows(text);
    if (rows.isEmpty) {
      return const BooklogParseResult(entries: [], unreadableRows: 0);
    }
    final columns = _resolveColumns(rows.first);
    final body = columns.fromHeader ? rows.skip(1) : rows;
    final entries = <BooklogEntry>[];
    var unreadable = 0;
    for (final row in body) {
      final entry = _entry(row, columns);
      if (entry == null) {
        unreadable++;
      } else {
        entries.add(entry);
      }
    }
    return BooklogParseResult(entries: entries, unreadableRows: unreadable);
  }

  BooklogEntry? _entry(List<String> row, _Columns columns) {
    String value(_Field field) {
      final index = columns.indexOf(field);
      if (index == null || index >= row.length) return '';
      return row[index].trim();
    }

    final title = value(_Field.title);
    final isbn =
        normalizeIsbn(value(_Field.isbn)) ??
        normalizeIsbn(value(_Field.itemId));
    if (title.isEmpty && isbn == null) return null;
    return BooklogEntry(
      title: title,
      author: value(_Field.author),
      publisher: _orNull(value(_Field.publisher)),
      isbn: isbn,
      status: _status(value(_Field.status)),
      rating: int.tryParse(value(_Field.rating)),
      registeredAt: parseDate(value(_Field.registeredAt)),
      finishedAt: parseDate(value(_Field.finishedAt)),
    );
  }

  String? _orNull(String value) => value.isEmpty ? null : value;

  _Columns _resolveColumns(List<String> firstRow) {
    final normalized = [for (final cell in firstRow) cell.trim().toLowerCase()];
    final byName = <_Field, int>{};
    for (final entry in _headerAliases.entries) {
      final index = normalized.indexWhere(entry.value.contains);
      if (index >= 0) byName[entry.key] = index;
    }
    // タイトルと読書状況の見出しが揃っていれば見出し行とみなす。
    if (byName.containsKey(_Field.title) &&
        (byName.containsKey(_Field.status) ||
            byName.containsKey(_Field.isbn))) {
      return _Columns(byName, fromHeader: true);
    }
    return _Columns(_positions, fromHeader: false);
  }

  /// ブクログの読書状況をアプリのステータスに対応させる。
  ReadingStatus _status(String value) {
    final text = value.trim();
    if (text.contains('読みたい')) return ReadingStatus.wantToRead;
    if (text.contains('いま読んでる') ||
        text.contains('今読んでる') ||
        text.contains('読書中')) {
      return ReadingStatus.reading;
    }
    if (text.contains('読み終わった') || text.contains('読了')) {
      return ReadingStatus.completed;
    }
    if (text.contains('積読')) return ReadingStatus.unread;
    // 数値の読書状況コードで書き出された場合。
    return switch (text) {
      '1' => ReadingStatus.wantToRead,
      '2' => ReadingStatus.reading,
      '3' => ReadingStatus.completed,
      _ => ReadingStatus.unread,
    };
  }

  /// 「2026-08-14 09:30:00」「2026/8/14」などを日付にする。
  DateTime? parseDate(String value) {
    final text = value.trim();
    if (text.isEmpty) return null;
    final match = RegExp(
      r'(\d{4})\D{1,3}(\d{1,2})\D{1,3}(\d{1,2})(?:\D{1,3}(\d{1,2})\D(\d{1,2})(?:\D(\d{1,2}))?)?',
    ).firstMatch(text);
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final parsed = DateTime(
      year,
      month,
      day,
      int.tryParse(match.group(4) ?? '') ?? 0,
      int.tryParse(match.group(5) ?? '') ?? 0,
      int.tryParse(match.group(6) ?? '') ?? 0,
    );
    // 「2026-02-31」のような存在しない日付を弾く。
    return parsed.month == month && parsed.day == day ? parsed : null;
  }

  /// 取り込み結果を組み立てる。すでに本棚にある本は追加しない。
  BooklogImportPlan plan(String text, List<BookRecord> shelf) {
    final parsed = parse(text);
    final seenIsbn = <String>{
      for (final book in shelf) ?normalizeIsbn(book.isbn),
    };
    final seenTitles = <String>{
      for (final book in shelf) _titleKey(book.title, book.author),
    };
    final books = <BookRecord>[];
    var duplicates = 0;
    final stamp = DateTime.now().microsecondsSinceEpoch;
    for (var index = 0; index < parsed.entries.length; index++) {
      final entry = parsed.entries[index];
      final isbn = entry.isbn;
      final titleKey = _titleKey(entry.title, entry.author);
      if ((isbn != null && !seenIsbn.add(isbn)) ||
          (isbn == null &&
              entry.title.isNotEmpty &&
              !seenTitles.add(titleKey))) {
        duplicates++;
        continue;
      }
      if (isbn != null) seenTitles.add(titleKey);
      books.add(entry.toBookRecord('booklog-$stamp-$index'));
    }
    return BooklogImportPlan(
      books: books,
      duplicates: duplicates,
      unreadableRows: parsed.unreadableRows,
    );
  }

  String _titleKey(String title, String author) =>
      '${title.trim().toLowerCase()}|${author.trim().toLowerCase()}';
}

enum _Field {
  itemId,
  isbn,
  rating,
  status,
  registeredAt,
  finishedAt,
  title,
  author,
  publisher,
}

class _Columns {
  const _Columns(this._indexes, {required this.fromHeader});

  final Map<_Field, int> _indexes;
  final bool fromHeader;

  int? indexOf(_Field field) => _indexes[field];
}

/// CSV1行分の読書記録。
class BooklogEntry {
  const BooklogEntry({
    required this.title,
    required this.author,
    required this.status,
    this.publisher,
    this.isbn,
    this.rating,
    this.registeredAt,
    this.finishedAt,
  });

  final String title;
  final String author;
  final ReadingStatus status;
  final String? publisher;
  final String? isbn;
  final int? rating;
  final DateTime? registeredAt;
  final DateTime? finishedAt;

  /// タイトルが空のときはISBNを仮の見出しにして、あとから編集できるようにする。
  String get displayTitle =>
      title.isNotEmpty ? title : (isbn == null ? 'タイトル未取得' : 'ISBN $isbn');

  BookRecord toBookRecord(String id) {
    final registered = registeredAt ?? DateTime.now();
    return BookRecord(
      id: id,
      title: displayTitle,
      author: author.isEmpty ? '著者不明' : author,
      status: status,
      coverColor: coverColorFor(displayTitle),
      coverAccent: coverAccentFor(displayTitle),
      registeredAt: registered,
      // 「いま読んでる」本には必ず開始日を持たせる。ブクログは開始日を
      // 書き出さないので、登録日を開始日として扱う。
      startedAt: status == ReadingStatus.reading ? registered : null,
      publisher: publisher,
      isbn: isbn,
      sessions: [
        if (finishedAt case final finished?)
          ReadingSession(
            id: '$id-session-1',
            sequenceNumber: 1,
            finishedAt: finished,
          ),
      ],
    );
  }
}

class BooklogParseResult {
  const BooklogParseResult({
    required this.entries,
    required this.unreadableRows,
  });

  final List<BooklogEntry> entries;
  final int unreadableRows;
}

/// 取り込み前に利用者へ見せる内訳。
class BooklogImportPlan {
  const BooklogImportPlan({
    required this.books,
    required this.duplicates,
    required this.unreadableRows,
  });

  final List<BookRecord> books;

  /// すでに本棚にある、またはCSV内で重複していた冊数。
  final int duplicates;

  /// タイトルもISBNも読み取れなかった行数。
  final int unreadableRows;

  bool get isEmpty => books.isEmpty;

  int countOf(ReadingStatus status) =>
      books.where((book) => book.status == status).length;
}
