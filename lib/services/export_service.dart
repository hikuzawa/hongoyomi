import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../models/book_record.dart';

class ExportService {
  const ExportService();

  Future<ShareResult> share(
    BuildContext context,
    List<BookRecord> books, {
    String? destinationLabel,
  }) {
    final bundle = buildBundle(books);
    final box = context.findRenderObject() as RenderBox?;
    return SharePlus.instance.share(
      ShareParams(
        title: '本ごよみの読書データ',
        subject: '本ごよみの読書データ',
        text: destinationLabel == null
            ? '本ごよみから書き出したCSV・JSONです。'
            : '本ごよみから$destinationLabelへ書き出すCSV・JSONです。',
        files: [
          _file('hongoyomi-books.csv', bundle.booksCsv, 'text/csv'),
          _file(
            'hongoyomi-reading-sessions.csv',
            bundle.sessionsCsv,
            'text/csv',
          ),
          _file('hongoyomi-backup.json', bundle.backupJson, 'application/json'),
        ],
        fileNameOverrides: const [
          'hongoyomi-books.csv',
          'hongoyomi-reading-sessions.csv',
          'hongoyomi-backup.json',
        ],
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

typedef ExportBundle = ({
  String booksCsv,
  String sessionsCsv,
  String backupJson,
});
