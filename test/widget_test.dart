import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:reading_log_app/main.dart';

void main() {
  testWidgets('dashboard shows core reading metrics', (tester) async {
    await tester.pumpWidget(const ReadingLogApp());

    expect(find.text('本ごよみ'), findsOneWidget);
    expect(find.text('今月は'), findsOneWidget);
    expect(find.text('積読'), findsOneWidget);
    expect(find.text('読みたい'), findsOneWidget);
    expect(find.text('読了した本'), findsOneWidget);
    expect(find.text('本を読み終えました。'), findsOneWidget);
  });

  testWidgets('bookshelf is reachable from bottom navigation', (tester) async {
    await tester.pumpWidget(const ReadingLogApp());

    await tester.tap(find.byIcon(Icons.auto_stories_outlined));
    await tester.pumpAndSettle();

    expect(find.text('本棚'), findsWidgets);
    expect(find.text('読んだ本も、これから読む本も。'), findsOneWidget);
    expect(find.text('タイトル・著者・ISBNで検索'), findsOneWidget);
    expect(find.widgetWithText(FilterButton, 'すべて'), findsOneWidget);
    expect(find.widgetWithText(FilterButton, '読了'), findsOneWidget);
    expect(find.text('著者別'), findsOneWidget);
    expect(find.text('出版社別'), findsOneWidget);
  });

  testWidgets('reading calendar has its own navigation destination', (
    tester,
  ) async {
    await tester.pumpWidget(const ReadingLogApp());

    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
    await tester.pumpAndSettle();

    expect(find.text('読み終えた日を、月ごとに。'), findsOneWidget);
    expect(find.text('8月に読んだ本'), findsOneWidget);
  });

  testWidgets('calendar and bookshelf fit an iPhone 11 Pro width', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const ReadingLogApp());

    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
    await tester.pumpAndSettle();
    final title = tester.widget<Text>(find.text('読書カレンダー'));
    expect(title.maxLines, 1);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.auto_stories_outlined));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilterButton, '読了'), findsOneWidget);
    expect(find.text('出版社別'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the bookshelf groups by author and by publisher', (
    tester,
  ) async {
    await tester.pumpWidget(const ReadingLogApp());
    await tester.tap(find.byIcon(Icons.auto_stories_outlined));
    await tester.pumpAndSettle();

    await tester.tap(find.text('著者別'));
    await tester.pumpAndSettle();
    expect(find.byType(BookshelfGroup), findsWidgets);
    expect(find.byType(ShelfBook), findsNothing);

    await tester.tap(find.text('出版社別'));
    await tester.pumpAndSettle();
    expect(find.byType(BookshelfGroup), findsWidgets);

    await tester.tap(find.text('本別'));
    await tester.pumpAndSettle();
    expect(find.byType(BookshelfGroup), findsNothing);
    expect(find.byType(ShelfBook), findsWidgets);

    // まとまりの見出しは著者名になる。畳まれた先まで送って確かめる。
    await tester.tap(find.text('著者別'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('森見 登美彦'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('森見 登美彦'), findsWidgets);
  });

  testWidgets('automatic export needs Google Drive as the destination', (
    tester,
  ) async {
    await tester.pumpWidget(const ReadingLogApp());
    await tester.tap(find.byIcon(Icons.tune_outlined));
    await tester.pumpAndSettle();

    await tester.tap(find.text('書き出しタイミング'));
    await tester.pumpAndSettle();

    expect(find.text('Google Driveを書き出し先に選ぶと使えます'), findsOneWidget);
  });

  testWidgets('book search does not return an unrelated fixed result', (
    tester,
  ) async {
    await tester.pumpWidget(const ReadingLogApp());

    await tester.tap(find.byTooltip('本を追加'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '存在しない本');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('該当する本はありません。手入力で登録できます。'), findsOneWidget);
    expect(find.text('博士の愛した数式'), findsNothing);
  });

  testWidgets('settings offers file export without an app API', (tester) async {
    await tester.pumpWidget(const ReadingLogApp());

    await tester.tap(find.byIcon(Icons.tune_outlined));
    await tester.pumpAndSettle();

    expect(find.text('データを書き出す'), findsOneWidget);
    expect(find.text('書き出し先'), findsOneWidget);
    expect(find.text('毎回選ぶ'), findsOneWidget);
    expect(find.text('APIアクセス'), findsNothing);
  });

  testWidgets(
    'settings explains the booklog CSV import before picking a file',
    (tester) async {
      await tester.pumpWidget(const ReadingLogApp());

      await tester.tap(find.byIcon(Icons.tune_outlined));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('ブクログから取り込む'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ブクログから取り込む'));
      await tester.pumpAndSettle();

      expect(find.text('CSVの書き出し方'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'CSVを選ぶ'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'キャンセル'));
      await tester.pumpAndSettle();

      expect(find.text('CSVの書き出し方'), findsNothing);
    },
  );

  testWidgets('book status is selected before adding a search result', (
    tester,
  ) async {
    await tester.pumpWidget(const ReadingLogApp());

    await tester.tap(find.byTooltip('本を追加'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '博士の愛した数式');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('本棚に追加'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('本棚に追加'));
    await tester.pumpAndSettle();

    expect(find.text('ステータスを選択'), findsOneWidget);
    expect(find.text('積読'), findsWidgets);
    expect(find.text('読書中'), findsWidgets);
    expect(find.text('読了'), findsWidgets);
    expect(find.text('読みたい'), findsWidgets);

    await tester.tap(find.widgetWithText(ChoiceChip, '読書中'));
    await tester.tap(find.widgetWithText(FilledButton, '本棚に追加'));
    await tester.pumpAndSettle();

    expect(find.textContaining('読書中で追加しました'), findsOneWidget);
  });

  testWidgets('an ISBN already on the shelf is not added twice', (
    tester,
  ) async {
    await tester.pumpWidget(const ReadingLogApp());

    await tester.tap(find.byTooltip('本を追加'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '夜は短し歩けよ乙女');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('本棚に追加'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('本棚に追加'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '本棚に追加'));
    await tester.pumpAndSettle();

    expect(find.textContaining('すでに本棚にあります'), findsOneWidget);
  });

  testWidgets('book status is changed from a status list', (tester) async {
    await tester.pumpWidget(const ReadingLogApp());

    await tester.tap(find.byIcon(Icons.auto_stories_outlined));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('夜は短し歩けよ乙女').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('夜は短し歩けよ乙女').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('ステータスを変更'));
    await tester.pumpAndSettle();

    expect(find.text('読みたい'), findsOneWidget);
    expect(find.text('積読'), findsWidgets);
    expect(find.text('読書中'), findsWidgets);
    expect(find.text('読了'), findsWidgets);
  });

  testWidgets('settings rows open and update their selections', (tester) async {
    await tester.pumpWidget(const ReadingLogApp());
    await tester.tap(find.byIcon(Icons.tune_outlined));
    await tester.pumpAndSettle();

    await tester.tap(find.text('書き出し先'));
    await tester.pumpAndSettle();
    expect(find.text('Google Drive'), findsOneWidget);
    await tester.tap(find.text('Google Drive'));
    await tester.pumpAndSettle();
    expect(find.text('Google Driveへ・CSV／JSON'), findsOneWidget);
    expect(find.text('書き出しタイミング'), findsOneWidget);
    expect(find.text('Google Drive接続'), findsOneWidget);

    await tester.ensureVisible(find.text('週の始まり'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('週の始まり'));
    await tester.pumpAndSettle();
    expect(find.text('日曜日'), findsOneWidget);
    await tester.tap(find.text('日曜日'));
    await tester.pumpAndSettle();
    expect(find.text('日曜日'), findsOneWidget);

    await tester.ensureVisible(find.text('タイムゾーン'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('タイムゾーン'));
    await tester.pumpAndSettle();
    expect(find.text('端末の設定'), findsOneWidget);
    await tester.tap(find.text('端末の設定'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('本ごよみ').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('本ごよみ').last);
    await tester.pumpAndSettle();
    expect(find.text('バージョン 0.5.0'), findsOneWidget);
  });
}
