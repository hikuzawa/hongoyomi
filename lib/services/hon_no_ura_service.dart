import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/hon_no_ura_seed.dart';
import '../models/book_record.dart';

class HonNoUraWork {
  const HonNoUraWork({
    required this.slug,
    required this.title,
    required this.author,
    required this.primaryAwardSlug,
    required this.awardBadge,
    required this.hookStory,
  });

  final String slug;
  final String title;
  final String author;
  final String primaryAwardSlug;
  final String awardBadge;
  final String hookStory;

  static const String baseUrl = 'https://hon-no-ura.pages.dev';

  Uri get workUrl => Uri.parse('$baseUrl/works/$slug/');
  Uri get awardUrl => Uri.parse('$baseUrl/awards/$primaryAwardSlug/');
}

abstract interface class HonNoUraCatalog {
  HonNoUraWork? findMatch(BookRecord book);
  List<HonNoUraWork> relatedWorks(HonNoUraWork work, {int limit = 2});
  Future<void> refresh();
}

String normalizeBookKey(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'[\s　『』「」【】（）()・：:!?！？、。—―\-]'), '');

class DefaultHonNoUraCatalog implements HonNoUraCatalog {
  DefaultHonNoUraCatalog({
    http.Client? client,
    List<HonNoUraWork> seedWorks = kHonNoUraSeedWorks,
  }) : _client = client ?? http.Client(),
       _works = {for (final work in seedWorks) work.slug: work};

  final http.Client _client;
  final Map<String, HonNoUraWork> _works;

  static final Uri feedUri = Uri.parse(
    '${HonNoUraWork.baseUrl}/api/feed.json',
  );

  @override
  HonNoUraWork? findMatch(BookRecord book) {
    final targetTitle = normalizeBookKey(book.title);
    if (targetTitle.isEmpty) return null;
    final targetAuthor = normalizeBookKey(book.author);

    for (final work in _works.values) {
      final workTitle = normalizeBookKey(work.title);
      if (workTitle != targetTitle) continue;
      if (targetTitle.length <= 3) {
        final workAuthor = normalizeBookKey(work.author);
        if (targetAuthor.length < 2 ||
            (!workAuthor.contains(targetAuthor) &&
                !targetAuthor.contains(workAuthor))) {
          continue;
        }
      }
      return work;
    }
    return null;
  }

  @override
  List<HonNoUraWork> relatedWorks(HonNoUraWork work, {int limit = 2}) {
    final sameAward = <HonNoUraWork>[];
    final others = <HonNoUraWork>[];
    for (final item in _works.values) {
      if (item.slug == work.slug) continue;
      if (item.primaryAwardSlug == work.primaryAwardSlug) {
        sameAward.add(item);
      } else {
        others.add(item);
      }
    }
    return [...sameAward, ...others].take(limit).toList();
  }

  @override
  Future<void> refresh() async {
    try {
      final response = await _client
          .get(feedUri)
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return;
      final items = decoded['items'];
      if (items is! List) return;
      for (final raw in items) {
        if (raw is! Map<String, dynamic>) continue;
        final parsed = _parseFeedItem(raw);
        if (parsed != null) {
          _works.putIfAbsent(parsed.slug, () => parsed);
        }
      }
    } catch (_) {
      // Fail silently and keep verified offline seed works.
    }
  }

  HonNoUraWork? _parseFeedItem(Map<String, dynamic> item) {
    final rawUrl = item['url'] as String?;
    final rawTitle = item['title'] as String?;
    if (rawUrl == null || rawTitle == null) return null;

    final slugMatch = RegExp(r'/works/([^/]+)/?$').firstMatch(rawUrl);
    final slug = slugMatch?.group(1);
    if (slug == null || slug.isEmpty) return null;

    // Expected format: "成瀬は天下を取りにいく（宮島未奈）— 2024年 本屋大賞 第1位"
    final titleMatch = RegExp(
      r'^(.+?)（([^）]+)）\s*[—―-]\s*(.+)$',
    ).firstMatch(rawTitle.trim());
    if (titleMatch == null) return null;

    final summary = (item['summary'] as String?)?.trim() ?? '';
    return HonNoUraWork(
      slug: slug,
      title: titleMatch.group(1)!.trim(),
      author: titleMatch.group(2)!.trim(),
      primaryAwardSlug: _inferAwardSlug(titleMatch.group(3)!),
      awardBadge: titleMatch.group(3)!.trim(),
      hookStory: summary,
    );
  }

  String _inferAwardSlug(String badge) {
    if (badge.contains('芥川')) return 'akutagawa';
    if (badge.contains('直木')) return 'naoki';
    if (badge.contains('本屋大賞')) return 'honya';
    if (badge.contains('マンガ大賞')) return 'manga-taisho';
    return 'awards';
  }
}
