import 'dart:convert';

import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reading_log_app/models/book_record.dart';
import 'package:reading_log_app/services/booklog_import.dart';

/// ブクログの本棚エクスポートは見出し行を持たない18列のCSV。
String booklogRow({
  required String isbn,
  required String status,
  required String title,
  String itemId = '',
  String rating = '',
  String review = '',
  String tags = '',
  String memo = '',
  String registeredAt = '',
  String finishedAt = '',
  String author = '',
  String publisher = '',
}) {
  final values = [
    '1',
    itemId.isEmpty ? isbn : itemId,
    isbn,
    '本',
    rating,
    status,
    review,
    tags,
    memo,
    registeredAt,
    finishedAt,
    title,
    author,
    publisher,
    '2016',
    '文庫',
    '320',
    '780',
  ];
  return values.map((value) => '"${value.replaceAll('"', '""')}"').join(',');
}

void main() {
  const importer = BooklogImporter();

  test('reads the headerless booklog export layout', () {
    final csv = [
      booklogRow(
        isbn: '9784167911300',
        status: '読み終わった',
        title: 'コンビニ人間',
        author: '村田 沙耶香',
        publisher: '文藝春秋',
        registeredAt: '2026-04-09 21:03:11',
        finishedAt: '2026-08-14',
      ),
      booklogRow(
        isbn: '9784101001548',
        status: 'いま読んでる',
        title: '海辺のカフカ',
        author: '村上 春樹',
        publisher: '新潮社',
        registeredAt: '2026-07-02 08:00:00',
      ),
      booklogRow(
        isbn: '9784043878024',
        status: '積読',
        title: '夜は短し歩けよ乙女',
        author: '森見 登美彦',
      ),
      booklogRow(
        isbn: '9784480098221',
        status: '読みたい',
        title: '暇と退屈の倫理学',
        author: '國分 功一郎',
      ),
    ].join('\r\n');

    final result = importer.parse(csv);

    expect(result.unreadableRows, 0);
    expect(result.entries.length, 4);
    expect(result.entries.map((entry) => entry.status), [
      ReadingStatus.completed,
      ReadingStatus.reading,
      ReadingStatus.unread,
      ReadingStatus.wantToRead,
    ]);
    final first = result.entries.first;
    expect(first.title, 'コンビニ人間');
    expect(first.author, '村田 沙耶香');
    expect(first.publisher, '文藝春秋');
    expect(first.isbn, '9784167911300');
    expect(first.registeredAt, DateTime(2026, 4, 9, 21, 3, 11));
    expect(first.finishedAt, DateTime(2026, 8, 14));
  });

  test('keeps commas, quotes and newlines inside quoted cells', () {
    final csv = booklogRow(
      isbn: '9784101001548',
      status: '読み終わった',
      title: '雨、そして"風"',
      author: '甲野\n乙川',
    );

    final entries = importer.parse(csv).entries;

    expect(entries.single.title, '雨、そして"風"');
    expect(entries.single.author, '甲野\n乙川');
  });

  test('reads a file that was re-saved with a header row', () {
    const csv =
        'タイトル,作者,出版社,ISBN,読書状況,登録日,読了日\r\n'
        'コンビニ人間,村田 沙耶香,文藝春秋,9784167911300,読み終わった,2026/4/9,2026/8/14\r\n';

    final result = importer.parse(csv);

    expect(result.entries.length, 1);
    expect(result.entries.single.title, 'コンビニ人間');
    expect(result.entries.single.isbn, '9784167911300');
    expect(result.entries.single.finishedAt, DateTime(2026, 8, 14));
  });

  test('turns a completed row into a finished reading session', () {
    final csv = booklogRow(
      isbn: '9784167911300',
      status: '読み終わった',
      title: 'コンビニ人間',
      registeredAt: '2026-04-09 21:03:11',
      finishedAt: '2026-08-14',
    );

    final book = importer.parse(csv).entries.single.toBookRecord('imported-1');

    expect(book.status, ReadingStatus.completed);
    expect(book.registeredAt, DateTime(2026, 4, 9, 21, 3, 11));
    expect(book.completedDates, [DateTime(2026, 8, 14)]);
    expect(book.readCount, 1);
  });

  test('a reading row always keeps a start date the shelf can show', () {
    final csv = booklogRow(
      isbn: '9784101001548',
      status: 'いま読んでる',
      title: '海辺のカフカ',
      registeredAt: '2026-07-02 08:00:00',
    );

    final book = importer.parse(csv).entries.single.toBookRecord('imported-2');

    expect(book.status, ReadingStatus.reading);
    expect(book.startedAt, DateTime(2026, 7, 2, 8));
  });

  test('a row without a finish date still counts as completed', () {
    final csv = booklogRow(
      isbn: '9784167911300',
      status: '読み終わった',
      title: 'コンビニ人間',
    );

    final book = importer.parse(csv).entries.single.toBookRecord('imported-3');

    expect(book.status, ReadingStatus.completed);
    expect(book.completedDates, isEmpty);
  });

  test('skips books already on the shelf and repeats within the file', () {
    final csv = [
      booklogRow(isbn: '9784167911300', status: '読み終わった', title: 'コンビニ人間'),
      booklogRow(isbn: '9784167911300', status: '積読', title: 'コンビニ人間'),
      booklogRow(isbn: '9784101001548', status: '積読', title: '海辺のカフカ'),
    ].join('\n');
    final shelf = [
      BookRecord(
        id: 'existing',
        title: 'コンビニ人間',
        author: '村田 沙耶香',
        status: ReadingStatus.unread,
        coverColor: coverColorFor('コンビニ人間'),
        coverAccent: coverAccentFor('コンビニ人間'),
        registeredAt: DateTime(2026, 1, 1),
        isbn: '978-4-16-791130-0',
      ),
    ];

    final plan = importer.plan(csv, shelf);

    expect(plan.books.map((book) => book.title), ['海辺のカフカ']);
    expect(plan.duplicates, 2);
    expect(plan.unreadableRows, 0);
  });

  test('matches a shelf book by title when neither side has an ISBN', () {
    final csv = booklogRow(
      isbn: '',
      status: '積読',
      title: '積読の本',
      author: '著者A',
    );
    final shelf = [
      BookRecord(
        id: 'existing',
        title: '積読の本',
        author: '著者A',
        status: ReadingStatus.unread,
        coverColor: coverColorFor('積読の本'),
        coverAccent: coverAccentFor('積読の本'),
        registeredAt: DateTime(2026, 1, 1),
      ),
    ];

    final plan = importer.plan(csv, shelf);

    expect(plan.books, isEmpty);
    expect(plan.duplicates, 1);
  });

  test('counts rows with neither a title nor an ISBN as unreadable', () {
    final csv = [
      booklogRow(isbn: '', status: '積読', title: ''),
      booklogRow(isbn: '9784101001548', status: '積読', title: '海辺のカフカ'),
    ].join('\n');

    final plan = importer.plan(csv, const []);

    expect(plan.books.length, 1);
    expect(plan.unreadableRows, 1);
  });

  test('falls back to the item id when the ISBN column is empty', () {
    final csv = booklogRow(
      isbn: '',
      itemId: '4101001545',
      status: '積読',
      title: '海辺のカフカ',
    );

    expect(importer.parse(csv).entries.single.isbn, '4101001545');
  });

  test('decodes UTF-8 with a BOM and Shift_JIS files alike', () {
    const line =
        '"1","x","9784167911300","本","","読み終わった","","","","","","コンビニ人間","村田 沙耶香","文藝春秋","","","",""';

    final utf8Bytes = [0xEF, 0xBB, 0xBF, ...utf8.encode(line)];
    expect(
      importer.parse(importer.decode(utf8Bytes)).entries.single.title,
      'コンビニ人間',
    );

    final shiftJisBytes = shiftJis.encode(line);
    expect(
      importer.parse(importer.decode(shiftJisBytes)).entries.single.title,
      'コンビニ人間',
    );
  });

  test('ignores impossible dates instead of shifting them', () {
    expect(importer.parseDate('2026-02-31'), isNull);
    expect(importer.parseDate(''), isNull);
    expect(importer.parseDate('未読了'), isNull);
    expect(importer.parseDate('2026-08-14'), DateTime(2026, 8, 14));
  });
}
