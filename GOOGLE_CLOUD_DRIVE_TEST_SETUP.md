# 本ごよみ Google Drive連携 — Google Cloudテスト設定手順書

最終確認日: 2026年8月23日  
対象: 「本ごよみ」を自分のiPhoneでTestFlight検証するための設定

## 0. 最初に確認する重要事項

この手順書は、開発者本人がGoogle Driveへの直接書き出しを検証する場合に必要となるGoogle Cloud設定を整理したものです。

Googleの現行ポリシーでは、**開発元アプリのユーザーデータまたはアプリデータをGoogle Driveへバックアップする用途は、Drive APIで許可されない用途**に含まれています。この制限は一般公開版だけを対象にした記述ではありません。そのため、現在実装中の「読書データをGoogle Driveへ自動バックアップする機能」は、実データでの接続試験を含め、Googleへ用途を確認するまでは保留するのが安全です。

- テスト準備: 手順8までのCloud設定とアプリ設定を準備する
- 実データの書き出し試験: Googleへ用途を確認してから行う
- 一般公開段階: Googleへ用途確認を行うか、iOS共有画面からユーザーが手動保存する方式へ戻す
- `drive.file` が非機密スコープであることと、用途がGoogleのポリシーで認められることは別問題

参照:

- [Google Workspace API User Data and Developer Policy](https://developers.google.com/workspace/workspace-api-user-data-developer-policy?hl=ja)
- [Google Drive APIのスコープ](https://developers.google.com/workspace/drive/api/guides/api-specific-auth)

## 1. 今回使用する設定値

| 項目 | 設定値 |
|---|---|
| Google Cloudプロジェクト名 | `Hongoyomi Books API` |
| Google CloudプロジェクトID | `trans-campus-506407-s0` |
| OAuthアプリ名 | `本ごよみ` |
| OAuth公開範囲 | `External（外部）` |
| 公開ステータス | `Testing（テスト）` |
| iOS Bundle ID | `com.hikuzawa.hongoyomi` |
| OAuthクライアント名 | `本ごよみ iOS Testing` |
| App Store ID | `6804348315`（入力欄がある場合。任意） |
| 使用する権限 | `https://www.googleapis.com/auth/drive.file` |
| Drive APIサービス名 | `drive.googleapis.com` |

## 2. Google Cloudプロジェクトを選択する

1. [Google Cloud Console](https://console.cloud.google.com/)を開く。
2. 画面上部のプロジェクト選択を押す。
3. `Hongoyomi Books API` を選ぶ。
4. プロジェクトIDが `trans-campus-506407-s0` であることを確認する。

別のプロジェクトを選んだまま進めないでください。Google Books APIとOAuthクライアントを同じプロジェクトで管理します。

## 3. Google Drive APIを有効にする

1. [Google Drive APIのライブラリ画面](https://console.cloud.google.com/apis/library/drive.googleapis.com?project=trans-campus-506407-s0)を開く。
2. プロジェクト名が `Hongoyomi Books API` であることを確認する。
3. `有効にする` を押す。
4. ボタンが `管理` または `APIを無効にする` に変われば完了。

すでに有効なら操作は不要です。

## 4. Google Auth Platformを初期設定する

1. [Google Auth Platform](https://console.cloud.google.com/auth/overview?project=trans-campus-506407-s0)を開く。
2. `開始` または `Get started` が表示された場合は押す。
3. 次の内容を入力する。

| 入力欄 | 入力内容 |
|---|---|
| アプリ名 | `本ごよみ` |
| ユーザーサポートメール | 普段確認できる自分のメールアドレス |
| 対象 | `外部` / `External` |
| デベロッパーの連絡先情報 | 普段確認できる自分のメールアドレス |

4. Google APIサービスのユーザーデータポリシーへの同意欄を確認する。
5. `作成` を押す。

テスト段階では、ホームページ、プライバシーポリシー、ロゴの登録は後回しにできます。一般公開時には別途必要です。

## 5. テストユーザーを登録する

1. 左側の `対象` / `Audience` を開く。
2. ユーザータイプが `External` になっていることを確認する。
3. 公開ステータスが `Testing` になっていることを確認する。
4. `テストユーザーを追加` / `Add users` を押す。
5. TestFlightを入れたiPhoneで使用する自分のGoogleアカウントを入力する。
6. `保存` を押す。

注意:

- Testingでは、ここに登録したGoogleアカウントだけが接続できます。
- テストユーザーは最大100件です。
- Drive権限を含む認証は7日後に失効します。テスト中に再接続が必要になるのは正常な動作です。

参照: [Google Auth Platformの対象と公開ステータス](https://support.google.com/cloud/answer/15549945?hl=ja)

## 6. Driveの権限を登録する

1. 左側の `データアクセス` / `Data Access` を開く。
2. `スコープを追加または削除` / `Add or remove scopes` を押す。
3. 次のスコープを検索する。

```text
https://www.googleapis.com/auth/drive.file
```

4. `Google Drive API` の `.../auth/drive.file` にチェックを入れる。
5. `更新` / `Update` を押す。
6. データアクセス画面で `保存` を押す。

`drive` や `drive.readonly` は選ばないでください。本ごよみが作成したファイルだけを扱う、最小権限の `drive.file` を使用します。

## 7. iOS用OAuthクライアントを作成する

OAuthクライアントの作成は、Googleアカウントへの永続的な接続設定を作る操作です。Bundle IDを間違えないように確認してから作成してください。

1. 左側の `クライアント` / `Clients` を開く。
2. `クライアントを作成` / `Create client` を押す。
3. アプリケーションの種類で `iOS` を選ぶ。
4. 次の内容を入力する。

| 入力欄 | 入力内容 |
|---|---|
| 名前 | `本ごよみ iOS Testing` |
| Bundle ID | `com.hikuzawa.hongoyomi` |
| App Store ID | `6804348315`（欄があれば任意で入力） |
| Team ID | App Checkを有効にする場合のみ入力。最初の接続試験では省略可 |

5. `作成` を押す。
6. 表示されたクライアントIDを控える。

クライアントIDは次のような形式です。

```text
1234567890-xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx.apps.googleusercontent.com
```

iOSアプリでは、次の逆順URLスキームも使用します。

```text
com.googleusercontent.apps.1234567890-xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
```

クライアントIDはアプリ識別子でありパスワードではありません。iOSのネイティブアプリは公開クライアントなので、クライアントシークレットをアプリへ埋め込みません。

参照: [iOS用OAuth 2.0クライアントの作成](https://developers.google.com/identity/protocols/oauth2/native-app)

## 8. 作成後にCodexへ伝える内容

クライアントを作成したら、次の2点をCodexへ伝えてください。

1. iOSクライアントID
2. Google Drive APIを有効化し、テストユーザーを追加したこと

パスワード、Googleアカウントのログイン情報、確認コードは伝えないでください。

Codex側では、受け取ったクライアントIDを使って次を設定します。

- `ios/Runner/Info.plist` の `GIDClientID`
- `CFBundleURLTypes` の逆順クライアントID
- Codemagicで新しいTestFlightビルドを作成

## 9. iPhoneで動作確認する

新しいTestFlightビルドが配信された後に確認します。

1. iPhoneのTestFlightで「本ごよみ」を更新する。
2. 「本ごよみ」→ `設定` を開く。
3. `書き出し先` → `Google Drive` を選ぶ。
4. `Google Drive接続` を押す。
5. 手順5で登録したGoogleアカウントを選ぶ。
6. Googleの権限確認画面を読み、許可する。
7. `データを書き出す` を押す。
8. 共有画面が出ず、完了メッセージが表示されることを確認する。
9. Google Driveを開き、`本ごよみ` フォルダに次の3ファイルがあることを確認する。

```text
hongoyomi-books.csv
hongoyomi-reading-sessions.csv
hongoyomi-backup.json
```

10. 書き出しタイミングを `自動` に変更する。
11. 本の追加またはステータス変更後に、Drive上のファイルの更新日時が変わることを確認する。

## 10. よくあるエラー

### 「アクセスがブロックされました」または `access_denied`

- iPhoneで選んだGoogleアカウントがテストユーザーに登録されているか確認する。
- 別のGoogleアカウントを選んでいないか確認する。

### `Error 10`、`DEVELOPER_ERROR`、またはOAuth設定エラー

- OAuthクライアントのBundle IDが `com.hikuzawa.hongoyomi` と完全一致しているか確認する。
- TestFlightのアプリがOAuth設定反映後の新しいビルドか確認する。

### アプリへ戻れない、またはリダイレクトエラー

- `Info.plist` の逆順クライアントIDが正しいか確認する。
- `apps.googleusercontent.com` の並びをそのまま使わず、`com.googleusercontent.apps...` の形式になっているか確認する。

### `403`、`Drive API has not been used`、`API disabled`

- 手順3に戻り、同じプロジェクトでGoogle Drive APIが有効か確認する。
- APIを有効にした直後は、数分待ってから再試行する。

### 7日ほどで再接続を求められた

- Testing状態では正常です。
- 一般公開のために安易に `In production` へ切り替えず、先にGoogle Drive APIの用途ポリシーを再確認してください。

## 11. 一般公開前のチェックポイント

現時点では、一般公開版のGoogle Drive自動バックアップは保留です。

- [ ] Googleへ「本ごよみの読書記録CSV／JSON書き出し」が許可される用途か確認した
- [ ] 許可されない場合は、Drive APIを公開版から外した
- [ ] 代替としてiOS共有画面によるユーザー操作の書き出しを残した
- [ ] アプリ内に、Googleデータの利用目的を同意直前に表示した
- [ ] プライバシーポリシーにGoogleユーザーデータの取得・利用・保存・共有方法を記載した
- [ ] ホームページとプライバシーポリシーを所有ドメインで公開した
- [ ] OAuthブランド確認を完了した
- [ ] 公開版とテスト版でGoogle Cloudプロジェクトを分けるか決定した

Googleはポリシーを更新することがあります。一般公開へ進む時点で、必ず最新の公式文書を再確認してください。
