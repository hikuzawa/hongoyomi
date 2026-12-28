import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reading_log_app/main.dart';
import 'package:reading_log_app/models/book_record.dart';
import 'package:reading_log_app/services/deep_link_parser.dart';

void _usePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  test('parseHongoyomiAddUri parses encoded Japanese parameters', () {
    final uri = Uri.parse(
      'hongoyomi://add?title=%E7%81%AB%E8%8A%B1&author=%E5%8F%88%E5%90%89%E7%9B%B4%E6%A8%B9&publisher=%E6%96%87%E8%97%9D%E6%98%A5%E7%A7%8B&status=wantToRead',
    );
    final book = parseHongoyomiAddUri(uri, now: DateTime(2026, 12, 29));

    expect(book, isNotNull);
    expect(book!.title, '火花');
    expect(book.author, '又吉直樹');
    expect(book.publisher, '文藝春秋');
    expect(book.status, ReadingStatus.wantToRead);
  });

  test('parseHongoyomiAddUri returns null when title is missing or blank', () {
    expect(parseHongoyomiAddUri(Uri.parse('hongoyomi://add')), isNull);
    expect(parseHongoyomiAddUri(Uri.parse('hongoyomi://add?title=%20')), isNull);
    expect(parseHongoyomiAddUri(Uri.parse('hongoyomi://other?title=abc')), isNull);
  });

  testWidgets('initialDeepLink adds a new book and navigates to bookshelf', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final uri = Uri(
      scheme: 'hongoyomi',
      host: 'add',
      queryParameters: {
        'title': '君と宇宙を歩くために',
        'author': '泥ノ田犬彦',
        'publisher': '講談社',
        'status': 'wantToRead',
      },
    );
    await tester.pumpWidget(ReadingLogApp(initialDeepLink: uri));
    await tester.pumpAndSettle();

    expect(find.text('MY LIBRARY'), findsOneWidget);
    expect(find.text('君と宇宙を歩くために'), findsWidgets);
    expect(find.textContaining('読みたいで追加しました'), findsOneWidget);
  });

  testWidgets('initialDeepLink avoids duplicate title+author entries', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final uri = Uri(
      scheme: 'hongoyomi',
      host: 'add',
      queryParameters: {
        'title': '成瀬は天下を取りにいく',
        'author': '宮島未奈',
        'status': 'wantToRead',
      },
    );
    await tester.pumpWidget(ReadingLogApp(initialDeepLink: uri));
    await tester.pumpAndSettle();

    expect(find.textContaining('すでに本棚にあります'), findsOneWidget);
  });
}
