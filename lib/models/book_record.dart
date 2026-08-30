import 'package:flutter/material.dart';

enum ReadingStatus { wantToRead, unread, reading, completed }

/// 表紙画像がない本のための、やわらかい色みの背表紙パレット。
const bookCoverPalette = [
  Color(0xFF5F8A73),
  Color(0xFFC1795C),
  Color(0xFF6E86A0),
  Color(0xFF8E9C7B),
  Color(0xFFB0748A),
  Color(0xFFD2A25C),
];

const bookCoverAccents = [
  Color(0xFFF2E4C9),
  Color(0xFFF7E9DF),
  Color(0xFFE7EEF3),
  Color(0xFFEFF2E6),
  Color(0xFFF7E7EC),
  Color(0xFFFBF1DC),
];

int _paletteIndex(String title) {
  final sum = title.codeUnits.fold<int>(0, (total, unit) => total + unit);
  return sum % bookCoverPalette.length;
}

/// タイトルから決まる、いつも同じ表紙の地色。
Color coverColorFor(String title) => bookCoverPalette[_paletteIndex(title)];

/// [coverColorFor]と対になる差し色。
Color coverAccentFor(String title) => bookCoverAccents[_paletteIndex(title)];

String? normalizeIsbn(String? value) {
  if (value == null) return null;
  final normalized = value.replaceAll(RegExp(r'[^0-9Xx]'), '').toUpperCase();
  return normalized.length == 10 || normalized.length == 13 ? normalized : null;
}

class ReadingSession {
  ReadingSession({
    required this.id,
    required this.sequenceNumber,
    this.startedAt,
    this.finishedAt,
  });

  final String id;
  final int sequenceNumber;
  DateTime? startedAt;
  DateTime? finishedAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'sequence_number': sequenceNumber,
    'started_at': startedAt?.toIso8601String(),
    'finished_at': finishedAt?.toIso8601String(),
  };

  factory ReadingSession.fromJson(Map<Object?, Object?> json) => ReadingSession(
    id: json['id']! as String,
    sequenceNumber: json['sequence_number']! as int,
    startedAt: _date(json['started_at']),
    finishedAt: _date(json['finished_at']),
  );
}

class BookRecord {
  BookRecord({
    required this.id,
    required this.title,
    required this.author,
    required ReadingStatus status,
    required this.coverColor,
    required this.coverAccent,
    required this.registeredAt,
    DateTime? startedAt,
    List<DateTime>? completedDates,
    List<ReadingSession>? sessions,
    this.publisher,
    this.isbn,
    this.coverImageUrl,
  }) : _status = status,
       currentStartedAt = status == ReadingStatus.reading ? startedAt : null,
       sessions =
           sessions ??
           [
             for (var i = 0; i < (completedDates?.length ?? 0); i++)
               ReadingSession(
                 id: '$id-session-${i + 1}',
                 sequenceNumber: i + 1,
                 startedAt: i == (completedDates!.length - 1)
                     ? startedAt
                     : null,
                 finishedAt: completedDates[i],
               ),
           ];

  final String id;
  String title;
  String author;
  final Color coverColor;
  final Color coverAccent;
  DateTime registeredAt;
  String? publisher;
  String? isbn;
  String? coverImageUrl;
  ReadingStatus _status;
  DateTime? currentStartedAt;
  final List<ReadingSession> sessions;

  ReadingStatus get status => _status;
  DateTime? get startedAt => currentStartedAt ?? sessions.lastOrNull?.startedAt;
  List<DateTime> get completedDates => [
    for (final session in sessions)
      if (session.finishedAt != null) session.finishedAt!,
  ];
  int get readCount => completedDates.length;
  DateTime? get latestCompletion => completedDates.lastOrNull;

  void startReading(DateTime at) {
    _status = ReadingStatus.reading;
    currentStartedAt = at;
  }

  void finishReading(DateTime at) {
    sessions.add(
      ReadingSession(
        id: '$id-session-${sessions.length + 1}-${at.microsecondsSinceEpoch}',
        sequenceNumber: sessions.length + 1,
        startedAt: currentStartedAt,
        finishedAt: at,
      ),
    );
    currentStartedAt = null;
    _status = ReadingStatus.completed;
  }

  void changeStatus(ReadingStatus status, DateTime at) {
    if (status == _status) return;
    switch (status) {
      case ReadingStatus.wantToRead:
      case ReadingStatus.unread:
        currentStartedAt = null;
        _status = status;
        return;
      case ReadingStatus.reading:
        startReading(at);
        return;
      case ReadingStatus.completed:
        finishReading(at);
        return;
    }
  }

  void refreshStatusFromSessions() {
    if (currentStartedAt != null) {
      _status = ReadingStatus.reading;
    } else if (sessions.any((session) => session.finishedAt != null)) {
      _status = ReadingStatus.completed;
    } else if (_status == ReadingStatus.reading) {
      _status = ReadingStatus.unread;
    }
  }

  BookRecord asShelfCopy({ReadingStatus status = ReadingStatus.unread}) {
    final now = DateTime.now();
    final copy = BookRecord(
      id: 'book-${now.microsecondsSinceEpoch}',
      title: title,
      author: author,
      status: ReadingStatus.unread,
      coverColor: coverColor,
      coverAccent: coverAccent,
      registeredAt: now,
      publisher: publisher,
      isbn: isbn,
      coverImageUrl: coverImageUrl,
    );
    if (status == ReadingStatus.reading) copy.startReading(now);
    if (status == ReadingStatus.completed ||
        status == ReadingStatus.wantToRead) {
      return BookRecord(
        id: copy.id,
        title: copy.title,
        author: copy.author,
        status: status,
        coverColor: copy.coverColor,
        coverAccent: copy.coverAccent,
        registeredAt: copy.registeredAt,
        publisher: copy.publisher,
        isbn: copy.isbn,
        coverImageUrl: copy.coverImageUrl,
      );
    }
    return copy;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'author': author,
    'status': status.name,
    'cover_color': coverColor.toARGB32(),
    'cover_accent': coverAccent.toARGB32(),
    'registered_at': registeredAt.toIso8601String(),
    'current_started_at': currentStartedAt?.toIso8601String(),
    'publisher': publisher,
    'isbn': isbn,
    'cover_image_url': coverImageUrl,
    'sessions': sessions.map((session) => session.toJson()).toList(),
  };

  factory BookRecord.fromJson(Map<Object?, Object?> json) {
    final rawSessions = json['sessions'] as List<Object?>? ?? const [];
    return BookRecord(
      id: json['id']! as String,
      title: json['title']! as String,
      author: json['author']! as String,
      status: ReadingStatus.values.byName(json['status']! as String),
      coverColor: Color(json['cover_color']! as int),
      coverAccent: Color(json['cover_accent']! as int),
      registeredAt: DateTime.parse(json['registered_at']! as String),
      startedAt: _date(json['current_started_at']),
      publisher: json['publisher'] as String?,
      isbn: json['isbn'] as String?,
      coverImageUrl: json['cover_image_url'] as String?,
      sessions: rawSessions
          .map(
            (session) => ReadingSession.fromJson(
              Map<Object?, Object?>.from(session! as Map),
            ),
          )
          .toList(),
    );
  }
}

DateTime? _date(Object? value) =>
    value is String ? DateTime.parse(value) : null;
