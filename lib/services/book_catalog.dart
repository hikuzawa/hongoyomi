import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../models/book_record.dart';

abstract interface class BookCatalog {
  Future<List<BookRecord>> search(String query);
}

class HttpBookCatalog implements BookCatalog {
  HttpBookCatalog({http.Client? client, String? googleBooksApiKey})
    : _client = client ?? http.Client(),
      _googleBooksApiKey =
          googleBooksApiKey ??
          const String.fromEnvironment('GOOGLE_BOOKS_API_KEY');

  final http.Client _client;
  final String _googleBooksApiKey;

  @override
  Future<List<BookRecord>> search(String query) async {
    final normalizedIsbn = query.replaceAll(RegExp(r'[^0-9Xx]'), '');
    final results = <BookRecord>[];
    if (normalizedIsbn.length == 10 || normalizedIsbn.length == 13) {
      final openBd = await _searchOpenBd(normalizedIsbn);
      if (openBd != null) results.add(openBd);
    }
    results.addAll(
      await _searchGoogleBooks(
        normalizedIsbn.length == 10 || normalizedIsbn.length == 13
            ? 'isbn:$normalizedIsbn'
            : query,
      ),
    );
    final merged = <String, BookRecord>{};
    for (final book in results) {
      final key = normalizeIsbn(book.isbn) ?? book.title.trim().toLowerCase();
      final existing = merged[key];
      if (existing == null) {
        merged[key] = book;
      } else if ((existing.coverImageUrl == null ||
              existing.coverImageUrl!.isEmpty) &&
          book.coverImageUrl?.isNotEmpty == true) {
        existing.coverImageUrl = book.coverImageUrl;
      }
    }
    return merged.values.toList();
  }

  Future<BookRecord?> _searchOpenBd(String isbn) async {
    try {
      final response = await _client.get(
        Uri.https('api.openbd.jp', '/v1/get', {'isbn': isbn}),
      );
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body) as List<dynamic>;
      if (body.isEmpty || body.first == null) return null;
      final summary =
          (body.first as Map<String, dynamic>)['summary']
              as Map<String, dynamic>?;
      if (summary == null || summary['title'] == null) return null;
      return _book(
        sourceId: 'openbd-$isbn',
        title: summary['title'] as String,
        author: (summary['author'] as String?)?.trim(),
        publisher: summary['publisher'] as String?,
        isbn: summary['isbn'] as String? ?? isbn,
        coverImageUrl: summary['cover'] as String?,
      );
    } catch (_) {
      return null;
    }
  }

  Future<List<BookRecord>> _searchGoogleBooks(String query) async {
    try {
      final response = await _client.get(
        Uri.https('www.googleapis.com', '/books/v1/volumes', {
          'q': query,
          'maxResults': '20',
          'printType': 'books',
          'country': 'JP',
        }),
        headers: {
          'X-Ios-Bundle-Identifier': 'com.hikuzawa.hongoyomi',
          if (_googleBooksApiKey.isNotEmpty)
            'x-goog-api-key': _googleBooksApiKey,
        },
      );
      if (response.statusCode != 200) return [];
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final items = body['items'] as List<dynamic>? ?? const [];
      return [
        for (final raw in items)
          if ((raw as Map<String, dynamic>)['volumeInfo']
              case final Map<String, dynamic> info)
            _bookFromGoogle(raw['id'] as String, info),
      ];
    } catch (_) {
      return [];
    }
  }

  BookRecord _bookFromGoogle(String id, Map<String, dynamic> info) {
    final identifiers =
        info['industryIdentifiers'] as List<dynamic>? ?? const [];
    String? isbn;
    for (final raw in identifiers) {
      final identifier = raw as Map<String, dynamic>;
      if (identifier['type'] == 'ISBN_13') {
        isbn = identifier['identifier'] as String?;
      }
      isbn ??= identifier['identifier'] as String?;
    }
    final authors = (info['authors'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .join('、');
    return _book(
      sourceId: 'google-$id',
      title: info['title'] as String? ?? 'タイトル不明',
      author: authors,
      publisher: info['publisher'] as String?,
      isbn: isbn,
      coverImageUrl: _bestGoogleCover(info['imageLinks']),
    );
  }

  BookRecord _book({
    required String sourceId,
    required String title,
    String? author,
    String? publisher,
    String? isbn,
    String? coverImageUrl,
  }) {
    const colors = [
      Color(0xFF294B40),
      Color(0xFF8A432F),
      Color(0xFF435C6D),
      Color(0xFF7D896D),
      Color(0xFFC65C3D),
    ];
    final index = title.codeUnits.fold<int>(0, (sum, value) => sum + value);
    return BookRecord(
      id: sourceId,
      title: title,
      author: author?.isNotEmpty == true ? author! : '著者不明',
      status: ReadingStatus.unread,
      coverColor: colors[index % colors.length],
      coverAccent: const Color(0xFFE7D9AE),
      registeredAt: DateTime.now(),
      publisher: publisher,
      isbn: isbn,
      coverImageUrl: _httpsUrl(coverImageUrl),
    );
  }

  String? _httpsUrl(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return value.trim().replaceFirst(RegExp(r'^http:'), 'https:');
  }

  String? _bestGoogleCover(Object? rawLinks) {
    if (rawLinks is! Map<String, dynamic>) return null;
    for (final size in const [
      'large',
      'medium',
      'small',
      'thumbnail',
      'smallThumbnail',
    ]) {
      final value = _httpsUrl(rawLinks[size] as String?);
      if (value != null) return value;
    }
    return null;
  }
}

class MemoryBookCatalog implements BookCatalog {
  MemoryBookCatalog(this.books);
  final List<BookRecord> books;

  @override
  Future<List<BookRecord>> search(String query) async {
    final value = query.trim().toLowerCase();
    if (value.isEmpty) return [];
    return books.where((book) {
      return book.title.toLowerCase().contains(value) ||
          book.author.toLowerCase().contains(value) ||
          (book.isbn?.contains(value) ?? false);
    }).toList();
  }
}
