import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:reading_log_app/data/hon_no_ura_seed.dart';
import 'package:reading_log_app/models/book_record.dart';
import 'package:reading_log_app/services/hon_no_ura_service.dart';

BookRecord _book(String title, String author) => BookRecord(
  id: 'id-$title',
  title: title,
  author: author,
  status: ReadingStatus.unread,
  coverColor: Colors.green,
  coverAccent: Colors.white,
  registeredAt: DateTime(2026, 1, 1),
);

void main() {
  test('seed dataset contains verified HON-NO-URA works', () {
    expect(kHonNoUraSeedWorks.length, greaterThanOrEqualTo(50));
    final catalog = DefaultHonNoUraCatalog();

    final naruse = catalog.findMatch(_book('成瀬は天下を取りにいく', '宮島 未奈'));
    expect(naruse, isNotNull);
    expect(naruse!.slug, 'naruse-wa-tenka');
    expect(
      naruse.workUrl.toString(),
      'https://hon-no-ura.pages.dev/works/naruse-wa-tenka/',
    );

    final konbini = catalog.findMatch(_book('コンビニ人間', '村田 沙耶香'));
    expect(konbini, isNotNull);
    expect(konbini!.slug, 'konbini-ningen');
  });

  test('short titles require author match to prevent false positives', () {
    final catalog = DefaultHonNoUraCatalog();

    expect(catalog.findMatch(_book('火花', '別の著者')), isNull);
    expect(catalog.findMatch(_book('火花', '又吉 直樹')), isNotNull);
  });

  test('refresh merges newly published works from HON-NO-URA feed.json', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'hon-no-ura.pages.dev');
      expect(request.url.path, '/api/feed.json');
      return http.Response(
        '''{
          "items": [
            {
              "url": "https://hon-no-ura.pages.dev/works/new-award-book/",
              "title": "新しい受賞作（テスト著者）— 第180回 芥川賞 受賞作",
              "summary": "公知の執筆裏話テスト。"
            }
          ]
        }''',
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final catalog = DefaultHonNoUraCatalog(client: client);
    await catalog.refresh();

    final match = catalog.findMatch(_book('新しい受賞作', 'テスト著者'));
    expect(match, isNotNull);
    expect(match!.slug, 'new-award-book');
    expect(match.primaryAwardSlug, 'akutagawa');
  });
}
