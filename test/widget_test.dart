import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:reading_log_app/main.dart';

void main() {
  testWidgets('dashboard shows core reading metrics', (tester) async {
    await tester.pumpWidget(const ReadingLogApp());

    expect(find.text('本ごよみ'), findsOneWidget);
    expect(find.text('今月は'), findsOneWidget);
    expect(find.text('積読'), findsOneWidget);
    expect(find.text('読了した本'), findsOneWidget);
  });

  testWidgets('bookshelf is reachable from bottom navigation', (tester) async {
    await tester.pumpWidget(const ReadingLogApp());

    await tester.tap(find.byIcon(Icons.auto_stories_outlined));
    await tester.pumpAndSettle();

    expect(find.text('MY LIBRARY'), findsOneWidget);
    expect(find.text('タイトル・著者・ISBNで検索'), findsOneWidget);
    expect(find.text('すべて  8'), findsOneWidget);
  });

  testWidgets('reading calendar has its own navigation destination', (
    tester,
  ) async {
    await tester.pumpWidget(const ReadingLogApp());

    await tester.tap(find.byIcon(Icons.calendar_month_outlined));
    await tester.pumpAndSettle();

    expect(find.text('READING CALENDAR'), findsOneWidget);
    expect(find.text('8月に読んだ本'), findsOneWidget);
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
    expect(find.text('書き出すたびに選択'), findsOneWidget);
    expect(find.text('APIアクセス'), findsNothing);
  });
}
