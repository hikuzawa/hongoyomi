import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../models/book_record.dart';

abstract interface class BookCatalog {
  Future<List<BookRecord>> search(String query);
}

class _ScoredCandidate {
  _ScoredCandidate({required this.book, required this.rank});

  BookRecord book;
  int rank;
  double textScore = 0;
  double totalScore = 0;
}

class HttpBookCatalog implements BookCatalog {
  HttpBookCatalog({http.Client? client, String? googleBooksApiKey})
    : _client = client ?? http.Client(),
      _googleBooksApiKey =
          googleBooksApiKey ??
          const String.fromEnvironment('GOOGLE_BOOKS_API_KEY');

  static const Duration _timeout = Duration(seconds: 6);
  static const int _maxResults = 25;
  static const int _maxOpenBdBatch = 15;

  static final RegExp _japanesePattern = RegExp(
    r'[\u3040-\u309F\u30A0-\u30FF\u4E00-\u9FFF]',
  );
  static final RegExp _isbnPattern = RegExp(r'^([0-9]{9}[0-9Xx]|[0-9]{13})$');
  static final RegExp _bracketPattern = RegExp(
    r'\([^)]*\)|（[^）]*）|【[^】]*】',
  );
  static final RegExp _noiseTitlePattern = RegExp(
    r'無料お試し版|試し読み|楽譜|譜面|バンドスコア',
  );
  static final RegExp _excludedCategoryPattern = RegExp(
    r'録音資料|映像資料|点字資料|楽譜',
  );

  final http.Client _client;
  final String _googleBooksApiKey;

  @override
  Future<List<BookRecord>> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    final isbn = _extractIsbnQuery(trimmed);
    if (isbn != null) {
      return _searchByIsbn(isbn);
    }
    return _searchByKeyword(trimmed);
  }

  Future<List<BookRecord>> _searchByIsbn(String isbn) async {
    final openBdList = await _searchOpenBdBatch([isbn]);
    if (openBdList.isNotEmpty) {
      final first = openBdList.first;
      if (first.coverImageUrl != null && first.coverImageUrl!.isNotEmpty) {
        return [first];
      }
    }

    final futures = <Future<List<BookRecord>>>[
      _searchNdl({'isbn': isbn, 'cnt': '5'}),
      _searchOpenLibrary({'isbn': isbn, 'limit': '3'}),
      if (_googleBooksApiKey.isNotEmpty) _searchGoogleBooks('isbn:$isbn'),
    ];
    final groups = await Future.wait(futures);

    final candidates = <_ScoredCandidate>[];
    var rank = 0;
    for (final book in openBdList) {
      candidates.add(_ScoredCandidate(book: book, rank: rank++));
    }
    for (final group in groups) {
      for (final book in group) {
        candidates.add(_ScoredCandidate(book: book, rank: rank++));
      }
    }

    final merged = _mergeCandidates(candidates);
    return merged.map((c) => c.book).take(_maxResults).toList();
  }

  Future<List<BookRecord>> _searchByKeyword(String query) async {
    final primaryGroups = await Future.wait(<Future<List<BookRecord>>>[
      _searchItunes(query),
      _searchNdlWithOpenBd({
        'title': query,
        'cnt': '15',
        'mediatype': 'books',
      }),
      if (_googleBooksApiKey.isNotEmpty) _searchGoogleBooks(query),
    ]);

    final allCandidates = <_ScoredCandidate>[];
    for (final group in primaryGroups) {
      for (var i = 0; i < group.length; i++) {
        allCandidates.add(_ScoredCandidate(book: group[i], rank: i));
      }
    }

    var merged = _mergeCandidates(allCandidates);
    _scoreAll(merged, query);

    final primaryRelevantCount = merged.where((c) => c.textScore > 0).length;
    if (primaryRelevantCount < 3) {
      final fallbackGroups = await Future.wait(<Future<List<BookRecord>>>[
        _searchNdlWithOpenBd({
          'creator': query,
          'cnt': '10',
          'mediatype': 'books',
        }),
        _searchOpenLibrary({'q': query, 'limit': '10'}),
      ]);
      for (final group in fallbackGroups) {
        for (var i = 0; i < group.length; i++) {
          allCandidates.add(_ScoredCandidate(book: group[i], rank: i));
        }
      }
      merged = _mergeCandidates(allCandidates);
      _scoreAll(merged, query);
    }

    if (_containsJapanese(query) && merged.any((c) => c.textScore > 0)) {
      merged = merged.where((c) {
        if (c.textScore > 0) return true;
        final author = c.book.author == '著者不明' ? '' : c.book.author;
        return _containsJapanese(c.book.title) || _containsJapanese(author);
      }).toList();
    }

    merged.sort((a, b) {
      final scoreCompare = b.totalScore.compareTo(a.totalScore);
      if (scoreCompare != 0) return scoreCompare;
      return a.rank.compareTo(b.rank);
    });

    return merged.take(_maxResults).map((c) => c.book).toList();
  }

  Future<List<BookRecord>> _searchItunes(String query) async {
    try {
      final response = await _client
          .get(
            Uri.https('itunes.apple.com', '/search', {
              'term': query,
              'country': 'jp',
              'media': 'ebook',
              'limit': '25',
            }),
          )
          .timeout(_timeout);
      if (response.statusCode != 200) return [];
      final decoded = jsonDecode(
        utf8.decode(response.bodyBytes, allowMalformed: true),
      );
      if (decoded is! Map<String, dynamic>) return [];
      final items = decoded['results'] as List<dynamic>? ?? const [];
      final books = <BookRecord>[];
      for (final raw in items) {
        if (raw is! Map<String, dynamic>) continue;
        final title = (raw['trackName'] as String?)?.trim();
        if (title == null || title.isEmpty) continue;
        final author = (raw['artistName'] as String?)?.trim();
        final rawCover =
            (raw['artworkUrl100'] as String?) ??
            (raw['artworkUrl60'] as String?);
        final cover = _upgradeItunesCover(rawCover);
        final trackId = raw['trackId'] ?? title.hashCode;
        books.add(
          _book(
            sourceId: 'itunes-$trackId',
            title: title,
            author: author,
            coverImageUrl: cover,
          ),
        );
      }
      return books;
    } catch (_) {
      return [];
    }
  }

  Future<List<BookRecord>> _searchNdlWithOpenBd(
    Map<String, String> params,
  ) async {
    final ndlBooks = await _searchNdl(params);
    if (ndlBooks.isEmpty) return [];

    final isbns = <String>[];
    final seenIsbns = <String>{};
    for (final book in ndlBooks) {
      final isbn = normalizeIsbn(book.isbn);
      if (isbn != null && seenIsbns.add(isbn)) {
        isbns.add(isbn);
        if (isbns.length >= _maxOpenBdBatch) break;
      }
    }

    if (isbns.isNotEmpty) {
      final enriched = await _searchOpenBdBatch(isbns);
      final byIsbn = <String, BookRecord>{
        for (final item in enriched)
          if (normalizeIsbn(item.isbn) case final String key) key: item,
      };
      for (final book in ndlBooks) {
        final key = normalizeIsbn(book.isbn);
        final obd = key != null ? byIsbn[key] : null;
        if (obd == null) continue;
        if (_isEmpty(book.coverImageUrl) && !_isEmpty(obd.coverImageUrl)) {
          book.coverImageUrl = obd.coverImageUrl;
        }
        if (_isEmpty(book.publisher) && !_isEmpty(obd.publisher)) {
          book.publisher = obd.publisher;
        }
        if ((book.author == '著者不明' || book.author.trim().isEmpty) &&
            obd.author != '著者不明' &&
            obd.author.trim().isNotEmpty) {
          book.author = obd.author;
        }
        if (_isEmpty(book.title) && !_isEmpty(obd.title)) {
          book.title = obd.title;
        }
      }
    }

    return ndlBooks;
  }

  Future<List<BookRecord>> _searchNdl(Map<String, String> params) async {
    try {
      final response = await _client
          .get(Uri.https('ndlsearch.ndl.go.jp', '/api/opensearch', params))
          .timeout(_timeout);
      if (response.statusCode != 200) return [];
      final xml = utf8.decode(response.bodyBytes, allowMalformed: true);
      final itemPattern = RegExp(
        r'<item\b[^>]*>([\s\S]*?)</item>',
        caseSensitive: false,
      );
      final books = <BookRecord>[];
      var index = 0;
      for (final match in itemPattern.allMatches(xml)) {
        final itemXml = match.group(1) ?? '';
        final categories = _xmlValues(itemXml, 'category');
        if (categories.any(_excludedCategoryPattern.hasMatch)) continue;

        final titles = _xmlValues(itemXml, 'dc:title');
        var title = titles.isNotEmpty ? titles.first : '';
        if (title.isEmpty) {
          final fallbackTitles = _xmlValues(itemXml, 'title');
          title = fallbackTitles.isNotEmpty ? fallbackTitles.first : '';
        }
        title = title.trim();
        if (title.isEmpty) continue;

        final volumes = _xmlValues(itemXml, 'dcndl:volume');
        final volume = volumes.isNotEmpty ? volumes.first.trim() : '';
        if (volume.isNotEmpty && !title.contains(volume)) {
          title = '$title $volume';
        }

        final creators = _xmlValues(itemXml, 'dc:creator');
        var rawAuthor = creators.isNotEmpty ? creators.first : '';
        if (rawAuthor.isEmpty) {
          final fallbackAuthors = _xmlValues(itemXml, 'author');
          rawAuthor = fallbackAuthors.isNotEmpty ? fallbackAuthors.first : '';
        }
        final author = _cleanNdlAuthor(rawAuthor);

        final publishers = _xmlValues(itemXml, 'dc:publisher');
        final publisher = publishers.isNotEmpty && publishers.first.isNotEmpty
            ? publishers.first.trim()
            : null;

        final isbn = _extractNdlIsbn(itemXml);
        books.add(
          _book(
            sourceId: 'ndl-${isbn ?? '${title.hashCode}-${index++}'}',
            title: title,
            author: author,
            publisher: publisher,
            isbn: isbn,
          ),
        );
      }
      return books;
    } catch (_) {
      return [];
    }
  }

  Future<List<BookRecord>> _searchOpenBdBatch(List<String> isbns) async {
    if (isbns.isEmpty) return [];
    try {
      final response = await _client
          .get(
            Uri.https('api.openbd.jp', '/v1/get', {'isbn': isbns.join(',')}),
          )
          .timeout(_timeout);
      if (response.statusCode != 200) return [];
      final decoded = jsonDecode(
        utf8.decode(response.bodyBytes, allowMalformed: true),
      );
      if (decoded is! List<dynamic>) return [];
      final books = <BookRecord>[];
      for (var i = 0; i < decoded.length; i++) {
        final raw = decoded[i];
        if (raw is! Map<String, dynamic>) continue;
        final summary = raw['summary'] as Map<String, dynamic>?;
        if (summary == null) continue;
        final title = (summary['title'] as String?)?.trim();
        if (title == null || title.isEmpty) continue;
        final fallbackIsbn = i < isbns.length ? isbns[i] : null;
        final isbn = (summary['isbn'] as String?)?.trim() ?? fallbackIsbn;
        final publisher = (summary['publisher'] as String?)?.trim();
        books.add(
          _book(
            sourceId: 'openbd-${isbn ?? title.hashCode}',
            title: title,
            author: (summary['author'] as String?)?.trim(),
            publisher: publisher?.isNotEmpty == true ? publisher : null,
            isbn: isbn,
            coverImageUrl: summary['cover'] as String?,
          ),
        );
      }
      return books;
    } catch (_) {
      return [];
    }
  }

  Future<List<BookRecord>> _searchOpenLibrary(
    Map<String, String> params,
  ) async {
    try {
      final queryParams = {
        ...params,
        'fields': 'key,title,author_name,publisher,isbn,cover_i',
      };
      final response = await _client
          .get(Uri.https('openlibrary.org', '/search.json', queryParams))
          .timeout(_timeout);
      if (response.statusCode != 200) return [];
      final decoded = jsonDecode(
        utf8.decode(response.bodyBytes, allowMalformed: true),
      );
      if (decoded is! Map<String, dynamic>) return [];
      final docs = decoded['docs'] as List<dynamic>? ?? const [];
      final books = <BookRecord>[];
      for (final raw in docs) {
        if (raw is! Map<String, dynamic>) continue;
        final title = (raw['title'] as String?)?.trim();
        if (title == null || title.isEmpty) continue;
        final authors = (raw['author_name'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .map((a) => a.trim())
            .where((a) => a.isNotEmpty)
            .join('、');
        final publishers = (raw['publisher'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .map((p) => p.trim())
            .where((p) => p.isNotEmpty)
            .toList();
        final isbn = _pickBestIsbn(raw['isbn']);
        final coverId = raw['cover_i'];
        final coverUrl = coverId is int
            ? 'https://covers.openlibrary.org/b/id/$coverId-M.jpg'
            : null;
        final key = (raw['key'] as String?) ?? '${title.hashCode}';
        books.add(
          _book(
            sourceId: 'openlibrary-$key',
            title: title,
            author: authors,
            publisher: publishers.isNotEmpty ? publishers.first : null,
            isbn: isbn,
            coverImageUrl: coverUrl,
          ),
        );
      }
      return books;
    } catch (_) {
      return [];
    }
  }

  Future<List<BookRecord>> _searchGoogleBooks(String query) async {
    try {
      final response = await _client
          .get(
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
          )
          .timeout(_timeout);
      if (response.statusCode != 200) return [];
      final body = jsonDecode(
        utf8.decode(response.bodyBytes, allowMalformed: true),
      );
      if (body is! Map<String, dynamic>) return [];
      final items = body['items'] as List<dynamic>? ?? const [];
      return [
        for (final raw in items)
          if (raw is Map<String, dynamic> &&
              raw['volumeInfo'] is Map<String, dynamic>)
            _bookFromGoogle(
              raw['id'] as String,
              raw['volumeInfo'] as Map<String, dynamic>,
            ),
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
        break;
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

  List<_ScoredCandidate> _mergeCandidates(List<_ScoredCandidate> raw) {
    final merged = <_ScoredCandidate>[];
    final isbnIndex = <String, _ScoredCandidate>{};
    final titleAuthorIndex = <String, _ScoredCandidate>{};

    for (final candidate in raw) {
      final book = candidate.book;
      final isbn = normalizeIsbn(book.isbn);
      final titleAuthorKey =
          '${_normalizeForMatch(book.title)}|${_compactAuthor(book.author)}';

      _ScoredCandidate? target;
      if (isbn != null && isbnIndex.containsKey(isbn)) {
        target = isbnIndex[isbn];
      } else if (titleAuthorIndex.containsKey(titleAuthorKey)) {
        target = titleAuthorIndex[titleAuthorKey];
      } else {
        final strippedTitle = _stripBrackets(book.title);
        if (strippedTitle.isNotEmpty) {
          for (final existing in merged) {
            final existingIsbn = normalizeIsbn(existing.book.isbn);
            // Cross-source merge between ISBN-bearing and ISBN-less records.
            if ((isbn == null) == (existingIsbn == null)) continue;
            if (_stripBrackets(existing.book.title) != strippedTitle) continue;
            if (_authorsOverlap(existing.book.author, book.author)) {
              target = existing;
              break;
            }
          }
        }
      }

      if (target == null) {
        final entry = _ScoredCandidate(book: book, rank: candidate.rank);
        merged.add(entry);
        if (isbn != null) isbnIndex[isbn] = entry;
        titleAuthorIndex[titleAuthorKey] = entry;
      } else {
        _mergeInto(target, candidate);
        final mergedIsbn = normalizeIsbn(target.book.isbn);
        if (mergedIsbn != null) isbnIndex[mergedIsbn] = target;
        titleAuthorIndex[titleAuthorKey] = target;
      }
    }
    return merged;
  }

  void _mergeInto(_ScoredCandidate target, _ScoredCandidate incoming) {
    final dst = target.book;
    final src = incoming.book;
    if (_isEmpty(dst.coverImageUrl) && !_isEmpty(src.coverImageUrl)) {
      dst.coverImageUrl = src.coverImageUrl;
    }
    if (normalizeIsbn(dst.isbn) == null && normalizeIsbn(src.isbn) != null) {
      dst.isbn = src.isbn;
    }
    if (_isEmpty(dst.publisher) && !_isEmpty(src.publisher)) {
      dst.publisher = src.publisher;
    }
    if ((dst.author == '著者不明' || dst.author.trim().isEmpty) &&
        src.author != '著者不明' &&
        src.author.trim().isNotEmpty) {
      dst.author = src.author;
    }
    if (incoming.rank < target.rank) {
      target.rank = incoming.rank;
    }
  }

  void _scoreAll(List<_ScoredCandidate> candidates, String query) {
    final normQuery = _normalizeForMatch(query);
    final tokens = normQuery
        .split(' ')
        .where((token) => token.isNotEmpty)
        .toList();
    for (final candidate in candidates) {
      final book = candidate.book;
      final normTitle = _normalizeForMatch(book.title);
      final normAuthor = _normalizeForMatch(
        book.author == '著者不明' ? '' : book.author,
      );

      var textScore = 0.0;
      if (normQuery.isNotEmpty) {
        if (normTitle == normQuery) {
          textScore += 100;
        } else if (normTitle.startsWith(normQuery)) {
          textScore += 70;
        } else if (normTitle.contains(normQuery)) {
          textScore += 50;
        }

        if (tokens.isNotEmpty) {
          final haystack = '$normTitle $normAuthor';
          final matched = tokens.where(haystack.contains).length;
          if (matched == tokens.length) {
            textScore += 40;
          } else if (matched > 0) {
            textScore += 15 * matched / tokens.length;
          }
        }

        if (normAuthor.isNotEmpty &&
            (normAuthor == normQuery || normAuthor.contains(normQuery))) {
          textScore += 45;
        }
      }

      var total = textScore;
      if (!_isEmpty(book.coverImageUrl)) total += 15;
      if (normalizeIsbn(book.isbn) != null) total += 10;
      if (!_isEmpty(book.publisher)) total += 5;
      total += (25 - candidate.rank).clamp(0, 25) * 0.4;
      if (_noiseTitlePattern.hasMatch(book.title)) total -= 25;

      candidate.textScore = textScore;
      candidate.totalScore = total;
    }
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

  String _normalizeWidth(String text) {
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      if (rune == 0x3000) {
        buffer.write(' ');
      } else if (rune >= 0xFF01 && rune <= 0xFF5E) {
        buffer.writeCharCode(rune - 0xFEE0);
      } else if (rune == 0xFF0D ||
          rune == 0x2015 ||
          rune == 0x2010 ||
          rune == 0x2212) {
        buffer.write('-');
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }

  String _normalizeForMatch(String text) => _normalizeWidth(
    text,
  ).toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

  String _stripBrackets(String title) => _normalizeForMatch(
    title.replaceAll(_bracketPattern, ''),
  );

  String _compactAuthor(String author) => _normalizeForMatch(
    author == '著者不明' ? '' : author,
  ).replaceAll(RegExp(r'[\s,、・&]+'), '');

  bool _authorsOverlap(String a, String b) {
    final ca = _compactAuthor(a);
    final cb = _compactAuthor(b);
    if (ca.isEmpty || cb.isEmpty) return true;
    return ca == cb || ca.contains(cb) || cb.contains(ca);
  }

  String? _extractIsbnQuery(String query) {
    final compact = _normalizeWidth(query).replaceAll(RegExp(r'[\s\-]+'), '');
    if (_isbnPattern.hasMatch(compact)) {
      return compact.toUpperCase();
    }
    return null;
  }

  bool _containsJapanese(String text) => _japanesePattern.hasMatch(text);

  bool _isEmpty(String? value) => value == null || value.trim().isEmpty;

  String? _upgradeItunesCover(String? rawUrl) {
    final https = _httpsUrl(rawUrl);
    if (https == null) return null;
    return https.replaceAll(RegExp(r'\d+x\d+bb'), '600x600bb');
  }

  List<String> _xmlValues(String xml, String tagName) {
    final escaped = RegExp.escape(tagName);
    final pattern = RegExp(
      '<$escaped(?:\\s[^>]*)?>([\\s\\S]*?)</$escaped>',
      caseSensitive: false,
    );
    return [
      for (final match in pattern.allMatches(xml))
        _decodeXml(match.group(1) ?? ''),
    ];
  }

  String? _extractNdlIsbn(String itemXml) {
    final pattern = RegExp(
      r'<dc:identifier\b([^>]*)>([\s\S]*?)</dc:identifier>',
      caseSensitive: false,
    );
    String? isbn10;
    for (final match in pattern.allMatches(itemXml)) {
      final attrs = match.group(1) ?? '';
      if (!attrs.toUpperCase().contains('ISBN')) continue;
      final normalized = _extractIsbnQuery(_decodeXml(match.group(2) ?? ''));
      if (normalized == null) continue;
      if (normalized.length == 13) return normalized;
      isbn10 ??= normalized;
    }
    return isbn10;
  }

  String _cleanNdlAuthor(String raw) {
    var text = raw.trim();
    if (text.isEmpty) return '';
    text = text.replaceAll(RegExp(r',\s*\d{3,4}-\d{0,4}'), '');
    text = text.replaceAll(RegExp(r'\s*\[(?:著|作|編|訳|絵|画)\]\s*$'), '');
    text = text.replaceAll(RegExp(r'\s+(?:著|作)\s*$'), '');
    text = text.replaceAll(RegExp(r'[/,]'), ' ');
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  String _decodeXml(String raw) {
    var text = raw.replaceAllMapped(
      RegExp(r'<!\[CDATA\[([\s\S]*?)\]\]>'),
      (m) => m.group(1) ?? '',
    );
    text = text.replaceAllMapped(
      RegExp(r'&(#x[0-9a-fA-F]+|#[0-9]+|amp|lt|gt|quot|apos);'),
      (m) {
        final entity = m.group(1)!;
        if (entity.startsWith('#x')) {
          final code = int.tryParse(entity.substring(2), radix: 16);
          return code != null ? String.fromCharCode(code) : m.group(0)!;
        }
        if (entity.startsWith('#')) {
          final code = int.tryParse(entity.substring(1));
          return code != null ? String.fromCharCode(code) : m.group(0)!;
        }
        return switch (entity) {
          'amp' => '&',
          'lt' => '<',
          'gt' => '>',
          'quot' => '"',
          'apos' => "'",
          _ => m.group(0)!,
        };
      },
    );
    return text.trim();
  }

  String? _pickBestIsbn(Object? rawList) {
    if (rawList is! List<dynamic>) return null;
    String? isbn10;
    for (final raw in rawList) {
      if (raw is! String) continue;
      final normalized = _extractIsbnQuery(raw);
      if (normalized == null) continue;
      if (normalized.length == 13) return normalized;
      isbn10 ??= normalized;
    }
    return isbn10;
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
