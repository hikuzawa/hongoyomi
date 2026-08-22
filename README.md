# 本ごよみ

端末内に読書履歴を保存する、Flutter製の読書管理アプリです。iOSを先行対象とし、Web・Androidでも同じデータモデルと画面を利用します。

## 実装済み

- openBD・Google Booksによるタイトル／著者／ISBN検索
- ISBNバーコード読み取り
- 本の手入力登録、編集、削除
- 登録日、開始日、読了日の記録と編集
- 再読を別の読書セッションとして保存
- 登録冊数、積読、読書中、読了数の集計
- 直近6か月の読了グラフと月別読了カレンダー
- 端末内データベースへのオフライン保存
- 本棚CSV、読書セッションCSV、復元用JSONの書き出し

## データ書き出し

設定の「データを書き出す」から、3ファイルをまとめて共有します。iOSでは共有画面の「“ファイル”に保存」やGoogle Driveアプリを選択できます。アプリ自身はGoogle OAuthやGoogle Drive APIを使用しません。

## 開発時の確認

```shell
flutter pub get
flutter test
flutter run -d chrome --web-port 8080
```

Androidの確認用APKは次のコマンドで生成できます。

```shell
flutter build apk --debug
```

iOSのビルド・署名はmacOSが必要です。Windowsからはホスト型macOS CIまたはリモートMacを利用します。
