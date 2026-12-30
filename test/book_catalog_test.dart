import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:reading_log_app/services/book_catalog.dart';

http.Response _jsonResponse(String body, [int status = 200]) => http.Response(
  body,
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

http.Response _xmlResponse(String body, [int status = 200]) => http.Response(
  body,
  status,
  headers: {'content-type': 'application/xml; charset=utf-8'},
);

void main() {
  test(
    'ONE PIECE keyword search uses iTunes with 600x600bb cover and skips Google Books without key',
    () async {
      final requestedHosts = <String>[];
      final client = MockClient((request) async {
        requestedHosts.add(request.url.host);
        if (request.url.host == 'itunes.apple.com') {
          expect(request.url.queryParameters['term'], 'ONE PIECE');
          expect(request.url.queryParameters['country'], 'jp');
          expect(request.url.queryParameters['media'], 'ebook');
          return _jsonResponse('''
{
  "results": [
    {
      "trackId": 1001,
      "trackName": "ONE PIECE モノクロ版 1",
      "artistName": "尾田栄一郎",
      "artworkUrl100": "https://is1-ssl.mzstatic.com/image/thumb/100x100bb.jpg"
    },
    {
      "trackId": 1002,
      "trackName": "ONE PIECE モノクロ版 2",
      "artistName": "尾田栄一郎",
      "artworkUrl100": "http://is1-ssl.mzstatic.com/image/thumb/100x100bb.jpg"
    }
  ]
}
''');
        }
        if (request.url.host == 'ndlsearch.ndl.go.jp') {
          return _xmlResponse('<rss><channel></channel></rss>');
        }
        if (request.url.host == 'openlibrary.org') {
          return _jsonResponse('{"docs": []}');
        }
        return _jsonResponse('{}', 404);
      });

      final results = await HttpBookCatalog(client: client).search('ONE PIECE');

      expect(requestedHosts, isNot(contains('www.googleapis.com')));
      expect(results, hasLength(2));
      expect(results.first.id, 'itunes-1001');
      expect(results.first.title, 'ONE PIECE モノクロ版 1');
      expect(results.first.author, '尾田栄一郎');
      expect(
        results.first.coverImageUrl,
        'https://is1-ssl.mzstatic.com/image/thumb/600x600bb.jpg',
      );
      expect(
        results[1].coverImageUrl,
        'https://is1-ssl.mzstatic.com/image/thumb/600x600bb.jpg',
      );
    },
  );

  test(
    'NDL OpenSearch XML parser decodes entities, adds volume, filters non-books, and enriches via openBD batch',
    () async {
      String? openBdIsbnParam;
      final client = MockClient((request) async {
        if (request.url.host == 'itunes.apple.com') {
          return _jsonResponse('{"results": []}');
        }
        if (request.url.host == 'ndlsearch.ndl.go.jp') {
          return _xmlResponse('''
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcndl="http://ndl.go.jp/dcndl/terms/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <channel>
    <item>
      <category>図書</category>
      <dc:title><![CDATA[海辺のカフカ &amp; ノート]]></dc:title>
      <dcndl:volume>上</dcndl:volume>
      <dc:creator>村上, 春樹, 1949-</dc:creator>
      <dc:publisher>新潮社</dc:publisher>
      <dc:identifier xsi:type="dcndl:ISBN">978-4-10-100154-8</dc:identifier>
    </item>
    <item>
      <category>録音資料</category>
      <dc:title>海辺のカフカ 朗読CD</dc:title>
      <dc:creator>村上, 春樹, 1949-</dc:creator>
      <dc:identifier xsi:type="dcndl:ISBN">978-4-10-999999-9</dc:identifier>
    </item>
    <item>
      <category>図書</category>
      <dc:title>ねじまき鳥クロニクル</dc:title>
      <dc:creator>村上/春樹 [著]</dc:creator>
      <dc:identifier xsi:type="dcndl:ISBN">4101001448</dc:identifier>
    </item>
  </channel>
</rss>
''');
        }
        if (request.url.host == 'api.openbd.jp') {
          openBdIsbnParam = request.url.queryParameters['isbn'];
          return _jsonResponse('''
[
  {
    "summary": {
      "isbn": "9784101001548",
      "title": "海辺のカフカ 上",
      "author": "村上春樹",
      "publisher": "新潮社",
      "cover": "https://cover.openbd.jp/9784101001548.jpg"
    }
  },
  null
]
''');
        }
        if (request.url.host == 'openlibrary.org') {
          return _jsonResponse('{"docs": []}');
        }
        return _jsonResponse('{}', 404);
      });

      final results = await HttpBookCatalog(client: client).search('海辺のカフカ');

      expect(openBdIsbnParam, '9784101001548,4101001448');
      expect(results, hasLength(2));
      expect(results.first.title, '海辺のカフカ & ノート 上');
      expect(results.first.author, '村上 春樹');
      expect(results.first.isbn, '9784101001548');
      expect(results.first.publisher, '新潮社');
      expect(
        results.first.coverImageUrl,
        'https://cover.openbd.jp/9784101001548.jpg',
      );
      expect(results[1].title, 'ねじまき鳥クロニクル');
      expect(results[1].author, '村上 春樹');
      expect(results[1].isbn, '4101001448');
    },
  );

  test(
    'merges matching iTunes and NDL entries and deduplicates identical iTunes titles',
    () async {
      final client = MockClient((request) async {
        if (request.url.host == 'itunes.apple.com') {
          return _jsonResponse('''
{
  "results": [
    {
      "trackId": 1,
      "trackName": "コンビニ人間(新潮文庫)",
      "artistName": "村田沙耶香",
      "artworkUrl100": "https://is1-ssl.mzstatic.com/100x100bb.jpg"
    },
    {
      "trackId": 2,
      "trackName": "コンビニ人間(新潮文庫)",
      "artistName": "村田沙耶香",
      "artworkUrl100": "https://is1-ssl.mzstatic.com/dup-100x100bb.jpg"
    }
  ]
}
''');
        }
        if (request.url.host == 'ndlsearch.ndl.go.jp') {
          return _xmlResponse('''
<rss xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <channel>
    <item>
      <category>図書</category>
      <dc:title>コンビニ人間</dc:title>
      <dc:creator>村田, 沙耶香, 1979-</dc:creator>
      <dc:publisher>文藝春秋</dc:publisher>
      <dc:identifier xsi:type="dcndl:ISBN">9784167911300</dc:identifier>
    </item>
  </channel>
</rss>
''');
        }
        if (request.url.host == 'api.openbd.jp') {
          return _jsonResponse('[null]');
        }
        if (request.url.host == 'openlibrary.org') {
          return _jsonResponse('{"docs": []}');
        }
        return _jsonResponse('{}', 404);
      });

      final results = await HttpBookCatalog(client: client).search('コンビニ人間');

      expect(results, hasLength(1));
      expect(results.single.isbn, '9784167911300');
      expect(results.single.publisher, '文藝春秋');
      expect(
        results.single.coverImageUrl,
        'https://is1-ssl.mzstatic.com/600x600bb.jpg',
      );
    },
  );

  test(
    'ranks relevant Japanese hits above noise and filters unrelated English fallbacks',
    () async {
      final client = MockClient((request) async {
        if (request.url.host == 'itunes.apple.com') {
          return _jsonResponse('''
{
  "results": [
    {
      "trackId": 10,
      "trackName": "Analytical Groundwater Modeling",
      "artistName": "Mark Bakker",
      "artworkUrl100": "https://is1-ssl.mzstatic.com/eng-100x100bb.jpg"
    },
    {
      "trackId": 11,
      "trackName": "リーダブルコード 無料お試し版",
      "artistName": "Dustin Boswell",
      "artworkUrl100": "https://is1-ssl.mzstatic.com/trial-100x100bb.jpg"
    },
    {
      "trackId": 12,
      "trackName": "リーダブルコード 楽譜",
      "artistName": "Test Author",
      "artworkUrl100": "https://is1-ssl.mzstatic.com/score-100x100bb.jpg"
    }
  ]
}
''');
        }
        if (request.url.host == 'ndlsearch.ndl.go.jp') {
          return _xmlResponse('''
<rss xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <channel>
    <item>
      <category>図書</category>
      <dc:title>リーダブルコード</dc:title>
      <dc:creator>Boswell, Dustin</dc:creator>
      <dc:publisher>オライリー・ジャパン</dc:publisher>
      <dc:identifier xsi:type="dcndl:ISBN">9784873115658</dc:identifier>
    </item>
  </channel>
</rss>
''');
        }
        if (request.url.host == 'api.openbd.jp') {
          return _jsonResponse('[null]');
        }
        if (request.url.host == 'openlibrary.org') {
          return _jsonResponse('{"docs": []}');
        }
        return _jsonResponse('{}', 404);
      });

      final results = await HttpBookCatalog(
        client: client,
      ).search('リーダブルコード');

      expect(
        results.any((b) => b.title == 'Analytical Groundwater Modeling'),
        isFalse,
      );
      expect(results.first.title, 'リーダブルコード');
      expect(results.first.isbn, '9784873115658');
      expect(results.last.title, contains('楽譜'));
    },
  );

  test(
    'falls back to NDL creator search and Open Library when primary results are sparse',
    () async {
      final ndlQueries = <Map<String, String>>[];
      final client = MockClient((request) async {
        if (request.url.host == 'itunes.apple.com') {
          return _jsonResponse('{"results": []}');
        }
        if (request.url.host == 'ndlsearch.ndl.go.jp') {
          ndlQueries.add(request.url.queryParameters);
          if (request.url.queryParameters.containsKey('creator')) {
            return _xmlResponse('''
<rss xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <channel>
    <item>
      <category>図書</category>
      <dc:title>作家代表作</dc:title>
      <dc:creator>James Clear</dc:creator>
      <dc:identifier xsi:type="dcndl:ISBN">9784000000100</dc:identifier>
    </item>
  </channel>
</rss>
''');
          }
          return _xmlResponse('<rss><channel></channel></rss>');
        }
        if (request.url.host == 'api.openbd.jp') {
          return _jsonResponse('[null]');
        }
        if (request.url.host == 'openlibrary.org') {
          return _jsonResponse('''
{
  "docs": [
    {
      "key": "/works/OL1W",
      "title": "Atomic Habits",
      "author_name": ["James Clear"],
      "publisher": ["Avery"],
      "isbn": ["0735211299", "9780735211292"],
      "cover_i": 123456
    }
  ]
}
''');
        }
        return _jsonResponse('{}', 404);
      });

      final results = await HttpBookCatalog(
        client: client,
      ).search('Atomic Habits');

      expect(ndlQueries.any((q) => q.containsKey('creator')), isTrue);
      final atomic = results.firstWhere((b) => b.title == 'Atomic Habits');
      expect(atomic.isbn, '9780735211292');
      expect(
        atomic.coverImageUrl,
        'https://covers.openlibrary.org/b/id/123456-M.jpg',
      );
      expect(results.any((b) => b.title == '作家代表作'), isTrue);
    },
  );

  test(
    'uses Google Books in parallel when API key is provided and survives HTTP 429',
    () async {
      var googleCalled = false;
      final client = MockClient((request) async {
        if (request.url.host == 'www.googleapis.com') {
          googleCalled = true;
          expect(request.headers['x-goog-api-key'], 'test-key');
          return _jsonResponse('{"error":{"code":429}}', 429);
        }
        if (request.url.host == 'itunes.apple.com') {
          return _jsonResponse('''
{
  "results": [
    {
      "trackId": 99,
      "trackName": "夜の本",
      "artistName": "山田太郎",
      "artworkUrl100": "https://is1-ssl.mzstatic.com/night-100x100bb.jpg"
    }
  ]
}
''');
        }
        if (request.url.host == 'ndlsearch.ndl.go.jp') {
          return _xmlResponse('<rss><channel></channel></rss>');
        }
        if (request.url.host == 'openlibrary.org') {
          return _jsonResponse('{"docs": []}');
        }
        return _jsonResponse('{}', 404);
      });

      final results = await HttpBookCatalog(
        client: client,
        googleBooksApiKey: 'test-key',
      ).search('夜の本');

      expect(googleCalled, isTrue);
      expect(results, hasLength(1));
      expect(results.single.title, '夜の本');
    },
  );

  test(
    'ISBN search returns openBD immediately with cover and normalizes fullwidth digits',
    () async {
      var otherHostCalled = false;
      final client = MockClient((request) async {
        if (request.url.host == 'api.openbd.jp') {
          expect(request.url.queryParameters['isbn'], '9780000000002');
          return _jsonResponse(
            '''[{"summary":{"title":"ISBNの本","author":"著者","publisher":"出版社","isbn":"9780000000002","cover":"https://example.com/cover.jpg"}}]''',
          );
        }
        otherHostCalled = true;
        return _jsonResponse('{}', 404);
      });

      final results = await HttpBookCatalog(
        client: client,
      ).search('９７８－０－００００－００００－２');

      expect(otherHostCalled, isFalse);
      expect(results, hasLength(1));
      expect(results.single.id, 'openbd-9780000000002');
      expect(results.single.coverImageUrl, 'https://example.com/cover.jpg');
    },
  );

  test('ISBN search fills missing openBD cover from Google Books', () async {
    final client = MockClient((request) async {
      if (request.url.host == 'api.openbd.jp') {
        return _jsonResponse(
          '''[{"summary":{"title":"表紙の本","author":"著者","isbn":"9780000000003","cover":""}}]''',
        );
      }
      if (request.url.host == 'www.googleapis.com') {
        expect(request.url.queryParameters['q'], 'isbn:9780000000003');
        expect(request.headers['x-goog-api-key'], 'test-key');
        expect(
          request.headers['X-Ios-Bundle-Identifier'],
          'com.hikuzawa.hongoyomi',
        );
        return _jsonResponse(
          '''{"items":[{"id":"google-cover","volumeInfo":{"title":"表紙の本","authors":["著者"],"imageLinks":{"medium":"http://books.google.com/medium.jpg"},"industryIdentifiers":[{"type":"ISBN_13","identifier":"9780000000003"}]}}]}''',
        );
      }
      if (request.url.host == 'ndlsearch.ndl.go.jp') {
        return _xmlResponse('<rss><channel></channel></rss>');
      }
      if (request.url.host == 'openlibrary.org') {
        return _jsonResponse('{"docs": []}');
      }
      return _jsonResponse('{}', 404);
    });

    final results = await HttpBookCatalog(
      client: client,
      googleBooksApiKey: 'test-key',
    ).search('978-0-0000-0000-3');

    expect(results, hasLength(1));
    expect(results.single.id, 'openbd-9780000000003');
    expect(results.single.coverImageUrl, 'https://books.google.com/medium.jpg');
  });

  test('ISBN search falls back to NDL when openBD returns null', () async {
    final client = MockClient((request) async {
      if (request.url.host == 'api.openbd.jp') {
        return _jsonResponse('[null]');
      }
      if (request.url.host == 'ndlsearch.ndl.go.jp') {
        expect(request.url.queryParameters['isbn'], '9784088725093');
        return _xmlResponse('''
<rss xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcndl="http://ndl.go.jp/dcndl/terms/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <channel>
    <item>
      <category>図書</category>
      <dc:title>ONE PIECE</dc:title>
      <dcndl:volume>巻一</dcndl:volume>
      <dc:creator>尾田/栄一郎</dc:creator>
      <dc:publisher>集英社</dc:publisher>
      <dc:identifier xsi:type="dcndl:ISBN">9784088725093</dc:identifier>
    </item>
  </channel>
</rss>
''');
      }
      if (request.url.host == 'openlibrary.org') {
        return _jsonResponse('{"docs": []}');
      }
      return _jsonResponse('{}', 404);
    });

    final results = await HttpBookCatalog(
      client: client,
    ).search('9784088725093');

    expect(results, hasLength(1));
    expect(results.single.title, 'ONE PIECE 巻一');
    expect(results.single.author, '尾田 栄一郎');
    expect(results.single.publisher, '集英社');
    expect(results.single.isbn, '9784088725093');
  });
}
