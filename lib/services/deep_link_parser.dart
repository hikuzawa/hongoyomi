import 'package:flutter/material.dart';

import '../models/book_record.dart';
import '../theme/app_theme.dart';

/// Parses `hongoyomi://add?...` deep links sent from HON-NO-URA or shortcuts.
///
/// Supported query parameters:
/// - `title` (required): book title
/// - `author` (optional): defaults to `著者不明`
/// - `publisher` (optional): publisher name
/// - `isbn` (optional): ISBN-10 or ISBN-13
/// - `status` (optional): `wantToRead` (default), `unread`, `reading`, `completed`
BookRecord? parseHongoyomiAddUri(Uri uri, {DateTime? now}) {
  final isHongoyomiAdd =
      uri.scheme == 'hongoyomi' && (uri.host == 'add' || uri.path == '/add');
  final isPathAdd = uri.path == '/add' && uri.queryParameters.containsKey('title');
  if (!isHongoyomiAdd && !isPathAdd) return null;

  final title = uri.queryParameters['title']?.trim();
  if (title == null || title.isEmpty) return null;

  final rawAuthor = uri.queryParameters['author']?.trim();
  final author = (rawAuthor == null || rawAuthor.isEmpty) ? '著者不明' : rawAuthor;
  final rawPublisher = uri.queryParameters['publisher']?.trim();
  final publisher = (rawPublisher == null || rawPublisher.isEmpty)
      ? null
      : rawPublisher;
  final rawIsbn = uri.queryParameters['isbn']?.trim();
  final isbn = (rawIsbn == null || rawIsbn.isEmpty) ? null : rawIsbn;
  final status = _parseStatus(uri.queryParameters['status']);
  final ts = now ?? DateTime.now();

  return BookRecord(
    id: 'link-${ts.microsecondsSinceEpoch}',
    title: title,
    author: author,
    status: status,
    coverColor: C.forest,
    coverAccent: const Color(0xFFE7D9AE),
    registeredAt: ts,
    startedAt: status == ReadingStatus.reading ? ts : null,
    publisher: publisher,
    isbn: isbn,
  );
}

ReadingStatus _parseStatus(String? raw) {
  if (raw == null || raw.trim().isEmpty) return ReadingStatus.wantToRead;
  final lower = raw.trim().toLowerCase();
  for (final value in ReadingStatus.values) {
    if (value.name.toLowerCase() == lower) return value;
  }
  return switch (raw.trim()) {
    '読みたい' => ReadingStatus.wantToRead,
    '積読' => ReadingStatus.unread,
    '読書中' => ReadingStatus.reading,
    '読了' => ReadingStatus.completed,
    _ => ReadingStatus.wantToRead,
  };
}
