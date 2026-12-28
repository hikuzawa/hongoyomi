import 'package:flutter/material.dart';

enum ReadingStatus { wantToRead, unread, reading, completed }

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

  /// Inclusive calendar-day count between [startedAt] and [finishedAt].
  /// Returns `null` if either endpoint is missing.
  int? get durationDays {
    final start = startedAt;
    final finish = finishedAt;
    if (start == null || finish == null) return null;
    final s = DateTime(start.year, start.month, start.day);
    final f = DateTime(finish.year, finish.month, finish.day);
    final diff = f.difference(s).inDays + 1;
    return diff < 1 ? 1 : diff;
  }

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
    this.note,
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
  String? note;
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

  /// Inclusive calendar-day count since [currentStartedAt] while reading.
  int? readingDaysSinceStart([DateTime? now]) {
    if (_status != ReadingStatus.reading || currentStartedAt == null) {
      return null;
    }
    final ref = now ?? DateTime.now();
    final start = DateTime(
      currentStartedAt!.year,
      currentStartedAt!.month,
      currentStartedAt!.day,
    );
    final today = DateTime(ref.year, ref.month, ref.day);
    final diff = today.difference(start).inDays + 1;
    return diff < 1 ? 1 : diff;
  }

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

  /// Reverts the most recent completion session back to its prior reading state.
  void undoLastFinish(ReadingStatus previousStatus, DateTime? previousStart) {
    if (sessions.isNotEmpty) {
      sessions.removeLast();
    }
    _status = previousStatus;
    currentStartedAt = previousStatus == ReadingStatus.reading
        ? previousStart
        : null;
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

  void addOrUpdateSession(ReadingSession session) {
    final index = sessions.indexWhere((item) => item.id == session.id);
    if (index >= 0) {
      sessions[index] = session;
    } else {
      sessions.add(session);
      sessions.sort((a, b) => a.sequenceNumber.compareTo(b.sequenceNumber));
    }
    refreshStatusFromSessions();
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
      note: note,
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
        note: copy.note,
      );
    }
    return copy;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'author': author,
    'status': _status.name,
    'cover_color': coverColor.toARGB32(),
    'cover_accent': coverAccent.toARGB32(),
    'registered_at': registeredAt.toIso8601String(),
    'current_started_at': currentStartedAt?.toIso8601String(),
    'publisher': publisher,
    'isbn': isbn,
    'cover_image_url': coverImageUrl,
    'note': note,
    'sessions': [for (final session in sessions) session.toJson()],
  };

  factory BookRecord.fromJson(Map<Object?, Object?> json) {
    final rawSessions = json['sessions'] as List<dynamic>? ?? const [];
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
      note: json['note'] as String?,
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
