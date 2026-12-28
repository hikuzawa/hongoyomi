import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../models/book_record.dart';

typedef ExportBundle = ({
  String booksCsv,
  String sessionsCsv,
  String backupJson,
});

typedef CsvImportResult = ({
  List<BookRecord> books,
  int addedCount,
  int updatedCount,
  int sessionsRestoredCount,
});

class ExportService {
  const ExportService();

  static const List<String> _coverPalette = [
    '#294B40',
    '#8A432F',
    '#435C6D',
    '#7D896D',
    '#C65C3D',
  ];

  Future<ShareResult> share(
    BuildContext context,
    List<BookRecord> books, {
    String? destinationLabel,
    bool includeJson = false,
  }) {
    final bundle = buildBundle(books);
    final box = context.findRenderObject() as RenderBox?;
    final files = <XFile>[
      _file('hongoyomi-books.csv', bundle.booksCsv, 'text/csv'),
      _file(
        'hongoyomi-reading-sessions.csv',
        bundle.sessionsCsv,
        'text/csv',
      ),
      if (includeJson)
        _file('hongoyomi-backup.json', bundle.backupJson, 'application/json'),
    ];
    final names = <String>[
      'hongoyomi-books.csv',
      'hongoyomi-reading-sessions.csv',
      if (includeJson) 'hongoyomi-backup.json',
    ];
    return SharePlus.instance.share(
      ShareParams(
        title: '本ごよみのCSVバックアップ',
        subject: '本ごよみのCSVバックアップ',
        text: destinationLabel == null
            ? '本ごよみから書き出したCSVバックアップです。'
            : '本ごよみから$destinationLabelへ書き出すCSVバックアップです。',
        files: files,
        fileNameOverrides: names,
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  ExportBundle buildBundle(List<BookRecord> books) {
    final jsonText = const JsonEncoder.withIndent('  ').convert({
      'schema_version': 1,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'books': books.map((book) => book.toJson()).toList(),
    });
    return (
      booksCsv: _booksCsv(books),
      sessionsCsv: _sessionsCsv(books),
      backupJson: jsonText,
    );
  }

  /// Restores or merges books and/or reading sessions from an RFC 4180 CSV file.
  /// Accepts either `hongoyomi-books.csv` or `hongoyomi-reading-sessions.csv`
  /// standalone, plus optional [sessionsCsvText] alongside a books CSV.
  CsvImportResult importFromCsv(
    String csvText, {
    required List<BookRecord> existingBooks,
    String? sessionsCsvText,
  }) {
    final books = [for (final book in existingBooks) _cloneBook(book)];
    var added = 0;
    var updated = 0;
    var sessionsRestored = 0;

    final rows = parseCsv(csvText);
    if (rows.isEmpty) {
      return (
        books: books,
        addedCount: 0,
        updatedCount: 0,
        sessionsRestoredCount: 0,
      );
    }

    final header = rows.first.map((c) => c.trim().toLowerCase()).toList();
    final isSessionsCsv =
        header.contains('session_id') &&
        header.contains('book_id') &&
        !header.contains('title');

    if (isSessionsCsv) {
      sessionsRestored += _applySessionsRows(books, header, rows.skip(1));
    } else if (header.contains('title')) {
      final result = _applyBooksRows(books, header, rows.skip(1));
      added += result.added;
      updated += result.updated;
      sessionsRestored += result.sessionsRestored;
    } else {
      throw const FormatException('本ごよみのCSVヘッダー（title または session_id）が見つかりません。');
    }

    if (sessionsCsvText != null && sessionsCsvText.trim().isNotEmpty) {
      final sessionRows = parseCsv(sessionsCsvText);
      if (sessionRows.isNotEmpty) {
        final sHeader =
            sessionRows.first.map((c) => c.trim().toLowerCase()).toList();
        sessionsRestored += _applySessionsRows(
          books,
          sHeader,
          sessionRows.skip(1),
        );
      }
    }

    return (
      books: books,
      addedCount: added,
      updatedCount: updated,
      sessionsRestoredCount: sessionsRestored,
    );
  }

  /// Minimal zero-dependency RFC 4180 CSV parser (handles BOM, CRLF/LF, quotes).
  List<List<String>> parseCsv(String input) {
    final cleaned = input.startsWith('\ufeff') ? input.substring(1) : input;
    final rows = <List<String>>[];
    var row = <String>[];
    final field = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < cleaned.length; i++) {
      final ch = cleaned[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < cleaned.length && cleaned[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          field.write(ch);
        }
      } else {
        if (ch == '"') {
          inQuotes = true;
        } else if (ch == ',') {
          row.add(field.toString());
          field.clear();
        } else if (ch == '\r') {
          if (i + 1 < cleaned.length && cleaned[i + 1] == '\n') i++;
          row.add(field.toString());
          field.clear();
          if (row.any((c) => c.trim().isNotEmpty)) rows.add(row);
          row = <String>[];
        } else if (ch == '\n') {
          row.add(field.toString());
          field.clear();
          if (row.any((c) => c.trim().isNotEmpty)) rows.add(row);
          row = <String>[];
        } else {
          field.write(ch);
        }
      }
    }

    if (field.isNotEmpty || row.isNotEmpty) {
      row.add(field.toString());
      if (row.any((c) => c.trim().isNotEmpty)) rows.add(row);
    }
    return rows;
  }

  ({int added, int updated, int sessionsRestored}) _applyBooksRows(
    List<BookRecord> books,
    List<String> header,
    Iterable<List<String>> dataRows,
  ) {
    var added = 0;
    var updated = 0;
    var sessionsRestored = 0;

    String? cell(List<String> row, String key) {
      final idx = header.indexOf(key);
      if (idx < 0 || idx >= row.length) return null;
      final val = row[idx].trim();
      return val.isEmpty ? null : val;
    }

    for (final row in dataRows) {
      final title = cell(row, 'title');
      if (title == null) continue;
      final rawId = cell(row, 'book_id') ??
          'csv-${DateTime.now().microsecondsSinceEpoch}-$added-$updated';
      final author = cell(row, 'author') ?? '著者不明';
      final isbn = cell(row, 'isbn');
      final normalized = normalizeIsbn(isbn);
      final publisher = cell(row, 'publisher');
      final coverUrl = cell(row, 'cover_image_url');
      final status = _parseStatus(cell(row, 'status'));
      final registeredAt = _parseDate(cell(row, 'registered_at')) ?? DateTime.now();
      final startedAt = _parseDate(cell(row, 'started_at'));
      final note = cell(row, 'note');
      final completedRaw = cell(row, 'completed_dates');
      final completedDates = completedRaw == null
          ? <DateTime>[]
          : [
              for (final part in completedRaw.split('|'))
                if (_parseDate(part.trim()) case final DateTime d) d,
            ];

      final existingIndex = books.indexWhere(
        (b) =>
            b.id == rawId ||
            (normalized != null && normalizeIsbn(b.isbn) == normalized),
      );

      if (existingIndex >= 0) {
        final target = books[existingIndex];
        target
          ..title = title
          ..author = author
          ..isbn = isbn ?? target.isbn
          ..publisher = publisher ?? target.publisher
          ..coverImageUrl = coverUrl ?? target.coverImageUrl
          ..registeredAt = registeredAt
          ..note = note ?? target.note;
        if (status == ReadingStatus.reading && startedAt != null) {
          target.startReading(startedAt);
        }
        for (final date in completedDates) {
          final exists = target.completedDates.any(
            (d) =>
                d.year == date.year &&
                d.month == date.month &&
                d.day == date.day,
          );
          if (!exists) {
            target.addOrUpdateSession(
              ReadingSession(
                id: '${target.id}-csv-${target.sessions.length + 1}-${date.millisecondsSinceEpoch}',
                sequenceNumber: target.sessions.length + 1,
                finishedAt: date,
              ),
            );
            sessionsRestored++;
          }
        }
        target.refreshStatusFromSessions();
        updated++;
      } else {
        final colorIndex =
            title.codeUnits.fold<int>(0, (sum, v) => sum + v) %
            _coverPalette.length;
        final colorHex = _coverPalette[colorIndex];
        final created = BookRecord(
          id: rawId,
          title: title,
          author: author,
          status: status,
          coverColor: _colorFromHex(colorHex),
          coverAccent: const Color(0xFFE7D9AE),
          registeredAt: registeredAt,
          startedAt: startedAt,
          completedDates: completedDates,
          publisher: publisher,
          isbn: isbn,
          coverImageUrl: coverUrl,
          note: note,
        );
        sessionsRestored += completedDates.length;
        books.insert(0, created);
        added++;
      }
    }
    return (added: added, updated: updated, sessionsRestored: sessionsRestored);
  }

  int _applySessionsRows(
    List<BookRecord> books,
    List<String> header,
    Iterable<List<String>> dataRows,
  ) {
    String? cell(List<String> row, String key) {
      final idx = header.indexOf(key);
      if (idx < 0 || idx >= row.length) return null;
      final val = row[idx].trim();
      return val.isEmpty ? null : val;
    }

    var restored = 0;
    for (final row in dataRows) {
      final bookId = cell(row, 'book_id');
      final sessionId = cell(row, 'session_id');
      if (bookId == null || sessionId == null) continue;
      final bookIndex = books.indexWhere((b) => b.id == bookId);
      if (bookIndex < 0) continue;
      final book = books[bookIndex];
      final startedAt = _parseDate(cell(row, 'started_at'));
      final finishedAt = _parseDate(cell(row, 'finished_at'));
      final seq =
          int.tryParse(cell(row, 'sequence_number') ?? '') ??
          (book.sessions.length + 1);

      if (finishedAt == null && startedAt != null) {
        book.startReading(startedAt);
        restored++;
      } else if (finishedAt != null) {
        final alreadyHas = book.sessions.any(
          (s) =>
              s.id == sessionId ||
              (s.finishedAt != null &&
                  s.finishedAt!.year == finishedAt.year &&
                  s.finishedAt!.month == finishedAt.month &&
                  s.finishedAt!.day == finishedAt.day &&
                  s.sequenceNumber == seq),
        );
        if (!alreadyHas) {
          book.addOrUpdateSession(
            ReadingSession(
              id: sessionId,
              sequenceNumber: seq,
              startedAt: startedAt,
              finishedAt: finishedAt,
            ),
          );
          restored++;
        }
      }
    }
    return restored;
  }

  BookRecord _cloneBook(BookRecord src) => BookRecord.fromJson(src.toJson());

  ReadingStatus _parseStatus(String? raw) {
    if (raw == null) return ReadingStatus.unread;
    final lower = raw.toLowerCase();
    for (final status in ReadingStatus.values) {
      if (status.name.toLowerCase() == lower) return status;
    }
    return switch (raw) {
      '読みたい' => ReadingStatus.wantToRead,
      '積読' => ReadingStatus.unread,
      '読書中' => ReadingStatus.reading,
      '読了' => ReadingStatus.completed,
      _ => ReadingStatus.unread,
    };
  }

  DateTime? _parseDate(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw) ??
        DateTime.tryParse(raw.replaceAll('/', '-'));
  }

  Color _colorFromHex(String hex) {
    final cleaned = hex.replaceFirst('#', '');
    return Color(int.parse('FF$cleaned', radix: 16));
  }

  XFile _file(String name, String content, String mimeType) => XFile.fromData(
    Uint8List.fromList(utf8.encode('\ufeff$content')),
    name: name,
    mimeType: mimeType,
  );

  String _booksCsv(List<BookRecord> books) {
    final rows = <List<Object?>>[
      [
        'book_id',
        'title',
        'author',
        'isbn',
        'publisher',
        'cover_image_url',
        'status',
        'registered_at',
        'started_at',
        'completed_dates',
        'note',
      ],
      for (final book in books)
        [
          book.id,
          book.title,
          book.author,
          book.isbn,
          book.publisher,
          book.coverImageUrl,
          book.status.name,
          book.registeredAt.toIso8601String(),
          book.startedAt?.toIso8601String(),
          book.completedDates.map((d) => d.toIso8601String()).join('|'),
          book.note,
        ],
    ];
    return rows.map(_csvRow).join('\r\n');
  }

  String _sessionsCsv(List<BookRecord> books) {
    final rows = <List<Object?>>[
      ['session_id', 'book_id', 'sequence_number', 'started_at', 'finished_at'],
      for (final book in books)
        for (final session in book.sessions)
          [
            session.id,
            book.id,
            session.sequenceNumber,
            session.startedAt?.toIso8601String(),
            session.finishedAt?.toIso8601String(),
          ],
      for (final book in books)
        if (book.status == ReadingStatus.reading)
          [
            '${book.id}-current',
            book.id,
            book.sessions.length + 1,
            book.currentStartedAt?.toIso8601String(),
            null,
          ],
    ];
    return rows.map(_csvRow).join('\r\n');
  }

  String _csvRow(List<Object?> values) => values
      .map((value) {
        final text = value?.toString() ?? '';
        return '"${text.replaceAll('"', '""')}"';
      })
      .join(',');
}
