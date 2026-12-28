import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:reading_log_app/data/reading_repository.dart';
import 'package:reading_log_app/main.dart';
import 'package:reading_log_app/models/book_record.dart';
import 'package:reading_log_app/screens/add_book_sheet.dart';
import 'package:reading_log_app/screens/book_detail_sheet.dart';
import 'package:reading_log_app/screens/plus_sheet.dart';
import 'package:reading_log_app/screens/widget_guide_sheet.dart';
import 'package:reading_log_app/screens/yearly_summary_sheet.dart';
import 'package:reading_log_app/services/plus_controller.dart';

void _usePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('dashboard shows spacious ledger and quick complete action', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(const ReadingLogApp());

    expect(find.text('本ごよみ'), findsOneWidget);
    expect(find.text('今月は'), findsOneWidget);
    expect(find.text('本を読み終えました。'), findsOneWidget);
    expect(find.text('蔵書 '), findsOneWidget);
    expect(find.text('読みたい'), findsOneWidget);
    expect(find.text('積読'), findsOneWidget);
    expect(find.text('読了'), findsOneWidget);

    await tester.ensureVisible(find.text('読了にする').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('読了にする').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('を読了にしました'), findsOneWidget);
    expect(find.text('取り消す'), findsOneWidget);
  });

  testWidgets('tapping ledger cell navigates to bookshelf filtered by status', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(const ReadingLogApp());

    await tester.ensureVisible(find.text('積読'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('積読'));
    await tester.pumpAndSettle();

    expect(find.text('MY LIBRARY'), findsOneWidget);
    expect(find.text('成瀬は天下を取りにいく'), findsWidgets);
  });

  testWidgets(
    'bookshelf supports sort, grid/list toggle, and HON-NO-URA links',
    (tester) async {
      _usePhoneViewport(tester);
      Uri? opened;
      await tester.pumpWidget(
        ReadingLogApp(
          onOpenUrl: (uri) async {
            opened = uri;
          },
        ),
      );

      await tester.tap(find.byIcon(Icons.auto_stories_outlined));
      await tester.pumpAndSettle();

      expect(find.text('MY LIBRARY'), findsOneWidget);
      expect(find.text('タイトル・著者・ISBNで検索'), findsOneWidget);
      expect(find.text('すべて 8'), findsOneWidget);
      expect(find.text('裏話あり ↗'), findsWidgets);

      await tester.tap(find.byIcon(Icons.view_agenda_outlined));
      await tester.pumpAndSettle();
      expect(find.text('成瀬は天下を取りにいく'), findsWidgets);

      await tester.ensureVisible(find.text('裏話あり ↗').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('裏話あり ↗').first);
      await tester.pumpAndSettle();
      expect(opened?.host, 'hon-no-ura.pages.dev');
    },
  );

  testWidgets('reading calendar supports month/year switch and day filtering', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(const ReadingLogApp());

    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
    await tester.pumpAndSettle();

    expect(find.text('READING CALENDAR'), findsOneWidget);
    expect(find.text('月'), findsWidgets);
    expect(find.text('年'), findsOneWidget);

    await tester.tap(find.text('年'));
    await tester.pumpAndSettle();
    expect(find.textContaining('年間 '), findsOneWidget);

    await tester.tap(find.text('月').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('月に読んだ本'), findsOneWidget);
  });

  testWidgets('book search handles missing books cleanly', (tester) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(const ReadingLogApp());

    await tester.tap(find.byTooltip('本を追加'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '存在しない本');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('該当する本はありません。手入力で登録できます。'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(AddBookSheet),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('該当する本はありません。手入力で登録できます。'), findsOneWidget);
    expect(find.text('博士の愛した数式'), findsNothing);
  });

  testWidgets('pre-selected status adds search result in one tap', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(const ReadingLogApp());

    await tester.tap(find.byTooltip('本を追加'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AddBookSheet),
        matching: find.text('読書中'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '博士の愛した数式');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('＋ 読書中に追加'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(AddBookSheet),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('＋ 読書中に追加'));
    await tester.pumpAndSettle();

    expect(find.text('追加済み'), findsOneWidget);
    expect(find.textContaining('読書中で追加しました'), findsOneWidget);
  });

  testWidgets('already registered book shows 追加済み without duplicating', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    await tester.pumpWidget(const ReadingLogApp());

    await tester.tap(find.byTooltip('本を追加'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '夜は短し歩けよ乙女');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('追加済み'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(AddBookSheet),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('追加済み'), findsOneWidget);
  });

  testWidgets(
    'book detail shows 1-tap segment, timeline, note, and HON-NO-URA card',
    (tester) async {
      _usePhoneViewport(tester);
      await tester.pumpWidget(const ReadingLogApp());

      await tester.tap(find.byIcon(Icons.auto_stories_outlined));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('成瀬は天下を取りにいく').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('成瀬は天下を取りにいく').first);
      await tester.pumpAndSettle();

      expect(find.text('賞と裏話の本棚 · 執筆の裏話'), findsOneWidget);
      expect(find.text('執筆の裏話をWebで読む ↗'), findsOneWidget);

      final detailScrollable = find
          .descendant(
            of: find.byType(BookDetailSheet),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('読書のあゆみ'),
        200,
        scrollable: detailScrollable,
      );
      expect(find.text('読書のあゆみ'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('ひとことメモ'),
        200,
        scrollable: detailScrollable,
      );
      expect(find.text('ひとことメモ'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.descendant(
          of: find.byType(BookDetailSheet),
          matching: find.text('読了'),
        ),
        -200,
        scrollable: detailScrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(BookDetailSheet),
          matching: find.text('読了'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('もう一度読む（再読を開始）'), findsOneWidget);
    },
  );

  testWidgets('settings supports CSV backup/restore and HON-NO-URA toggle', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    const csvSample =
        'book_id,title,author,isbn,publisher,cover_image_url,status,registered_at,started_at,completed_dates,note\n'
        'csv-new-1,火花,又吉直樹,9784163902302,文藝春秋,,unread,2026-10-01T00:00:00.000,,,名作';

    await tester.pumpWidget(
      ReadingLogApp(onPickCsvContent: () async => csvSample),
    );
    await tester.tap(find.byIcon(Icons.tune_outlined));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('CSVバックアップを書き出す'));
    await tester.pumpAndSettle();
    expect(find.text('CSVバックアップを書き出す'), findsOneWidget);
    expect(find.text('CSVバックアップから復元'), findsOneWidget);

    await tester.ensureVisible(find.text('CSVバックアップから復元'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CSVバックアップから復元'));
    await tester.pumpAndSettle();
    expect(find.textContaining('新規1冊'), findsOneWidget);
    ScaffoldMessenger.of(
      tester.element(find.byType(NavigationBar)),
    ).clearSnackBars();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('書き出し先'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('書き出し先'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Google Drive'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Google Drive'), findsWidgets);

    final settingsScrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('賞と裏話の本棚（HON-NO-URA）'),
      200,
      scrollable: settingsScrollable,
    );
    expect(find.text('賞と裏話の本棚（HON-NO-URA）'), findsOneWidget);
    expect(find.text('受賞作の裏話リンクを表示'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('本ごよみ'),
      200,
      scrollable: settingsScrollable,
    );
    await tester.ensureVisible(find.text('本ごよみ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('本ごよみ'));
    await tester.pumpAndSettle();
    expect(find.text('0.6.0'), findsOneWidget);
  });

  testWidgets('plus sheet, yearly summary card gating, paper theme, and widget guide', (
    tester,
  ) async {
    _usePhoneViewport(tester);
    final repo = MemoryReadingRepository(demoBooks());
    final plus = PlusController(repository: repo, enableStoreListener: false);
    addTearDown(plus.dispose);

    await tester.pumpWidget(
      ReadingLogApp(repository: repo, plusController: plus),
    );

    // Calendar Year view -> Yearly Summary Card preview gated for free users.
    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('年'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('まとめカード'));
    await tester.pumpAndSettle();
    expect(find.byType(YearlySummarySheet), findsOneWidget);
    expect(find.text('まとめ画像を保存・共有（Plusで解放）'), findsOneWidget);

    await tester.ensureVisible(find.text('まとめ画像を保存・共有（Plusで解放）'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('まとめ画像を保存・共有（Plusで解放）'));
    await tester.pumpAndSettle();
    expect(find.byType(PlusSheet), findsOneWidget);

    // Unlock Plus and verify button updates immediately.
    await plus.setPlusForTesting(true);
    await tester.pumpAndSettle();
    expect(find.text('閉じる'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(find.text('まとめ画像を保存・共有（PNG）'), findsOneWidget);
    Navigator.of(tester.element(find.byType(YearlySummarySheet))).pop();
    await tester.pumpAndSettle();

    // Settings -> Paper Theme switching & Widget Guide sheet.
    await tester.tap(find.byIcon(Icons.tune_outlined));
    await tester.pumpAndSettle();

    final settingsScrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('紙の質感テーマ'),
      200,
      scrollable: settingsScrollable,
    );
    await tester.ensureVisible(find.text('紙の質感テーマ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('紙の質感テーマ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('生成り文庫'));
    await tester.pumpAndSettle();
    expect(find.text('生成り文庫'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('ホーム画面ウィジェット'),
      200,
      scrollable: settingsScrollable,
    );
    await tester.ensureVisible(find.text('ホーム画面ウィジェット'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ホーム画面ウィジェット'));
    await tester.pumpAndSettle();
    expect(find.byType(WidgetGuideSheet), findsOneWidget);
    expect(find.text('小サイズ（2×2）プレビュー'), findsOneWidget);
    expect(find.text('中サイズ（4×2）プレビュー'), findsOneWidget);
  });

  testWidgets('book status enum labels remain accessible', (tester) async {
    expect(ReadingStatus.wantToRead.label, '読みたい');
    expect(ReadingStatus.unread.label, '積読');
    expect(ReadingStatus.reading.label, '読書中');
    expect(ReadingStatus.completed.label, '読了');
  });
}
