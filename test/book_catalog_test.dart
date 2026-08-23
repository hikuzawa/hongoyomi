import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:reading_log_app/services/book_catalog.dart';

void main() {
  test('keyword search maps Google Books results', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'www.googleapis.com');
      return http.Response(
        '''{"items":[{"id":"abc","volumeInfo":{"title":"夜の本","authors":["山田 太郎"],"publisher":"出版社","imageLinks":{"thumbnail":"http://books.google.com/cover.jpg"},"industryIdentifiers":[{"type":"ISBN_13","identifier":"9780000000001"}]}}]}''',
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final results = await HttpBookCatalog(client: client).search('夜の本');

    expect(results, hasLength(1));
    expect(results.single.title, '夜の本');
    expect(results.single.author, '山田 太郎');
    expect(results.single.isbn, '9780000000001');
    expect(results.single.coverImageUrl, 'https://books.google.com/cover.jpg');
  });

  test('ISBN search prefers and deduplicates openBD metadata', () async {
    final client = MockClient((request) async {
      if (request.url.host == 'api.openbd.jp') {
        return http.Response(
          '''[{"summary":{"title":"ISBNの本","author":"著者","publisher":"出版社","isbn":"9780000000002","cover":"https://example.com/cover.jpg"}}]''',
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response(
        '''{"items":[{"id":"same","volumeInfo":{"title":"ISBNの本","authors":["著者"],"industryIdentifiers":[{"type":"ISBN_13","identifier":"9780000000002"}]}}]}''',
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final results = await HttpBookCatalog(
      client: client,
    ).search('9780000000002');

    expect(results, hasLength(1));
    expect(results.single.id, 'openbd-9780000000002');
    expect(results.single.coverImageUrl, 'https://example.com/cover.jpg');
  });

  test('ISBN search fills a missing openBD cover from Google Books', () async {
    final client = MockClient((request) async {
      if (request.url.host == 'api.openbd.jp') {
        return http.Response(
          '''[{"summary":{"title":"表紙の本","author":"著者","isbn":"9780000000003","cover":""}}]''',
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      expect(request.url.queryParameters['q'], 'isbn:9780000000003');
      expect(request.headers['x-goog-api-key'], 'test-key');
      expect(
        request.headers['X-Ios-Bundle-Identifier'],
        'com.hikuzawa.hongoyomi',
      );
      return http.Response(
        '''{"items":[{"id":"google-cover","volumeInfo":{"title":"表紙の本","authors":["著者"],"imageLinks":{"medium":"http://books.google.com/medium.jpg"},"industryIdentifiers":[{"type":"ISBN_13","identifier":"9780000000003"}]}}]}''',
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final results = await HttpBookCatalog(
      client: client,
      googleBooksApiKey: 'test-key',
    ).search('978-0-0000-0000-3');

    expect(results, hasLength(1));
    expect(results.single.id, 'openbd-9780000000003');
    expect(results.single.coverImageUrl, 'https://books.google.com/medium.jpg');
  });
}
