# GitHub Actions セットアップ

本ごよみのCIとTestFlight配信をGitHub Actionsで動かすための設定手順。

## ワークフロー

| ファイル | 実行タイミング | ランナー | 内容 |
|---|---|---|---|
| `.github/workflows/ci.yml` | プルリクエストと`main`へのpush | `ubuntu-latest` | 整形の確認、`flutter analyze`、`flutter test` |
| `.github/workflows/ios-testflight.yml` | 手動実行のみ | `macos-15` | IPAをビルドしてTestFlightへ送る |

### macOSランナーは分数を10倍消費する

GitHub Actionsの実行時間はアカウント単位で計算され、**macOSランナーはUbuntuの10倍**の係数で引かれる。そのためこのリポジトリでは、

- 静的解析とテストはUbuntuランナーに寄せている
- TestFlight配信はpushでは走らせず、手動実行（`workflow_dispatch`）だけにしている

配信したいときは、GitHubの `Actions` タブ → `iOS TestFlight` → `Run workflow` から実行する。

## 必要なシークレット

`Settings` → `Secrets and variables` → `Actions` → `New repository secret` から登録する。

| 名前 | 内容 |
|---|---|
| `APPSTORE_ISSUER_ID` | App Store Connect APIキーのIssuer ID |
| `APPSTORE_API_KEY_ID` | 同じくKey ID |
| `APPSTORE_API_PRIVATE_KEY` | ダウンロードした`.p8`ファイルの中身をそのまま貼る |
| `IOS_DIST_CERT_P12_BASE64` | 配布用証明書の`.p12`をBase64にした文字列 |
| `IOS_DIST_CERT_PASSWORD` | その`.p12`に設定したパスワード |
| `GOOGLE_BOOKS_API_KEY` | Google Books APIキー（Codemagicの環境グループ`hongoyomi`にあるものと同じ） |

プロビジョニングプロファイルはシークレットにしない。App Store Connect APIキーを使ってビルドのたびに取得するので、期限切れで固まることがない。

### App Store Connect APIキーの作り方

1. [App Store Connect](https://appstoreconnect.apple.com/) → `ユーザとアクセス` → `統合` → `App Store Connect API`
2. `チームキー` タブで `+` を押し、アクセス権に `App Manager` を選んでキーを作る
3. 表示された **Issuer ID** を `APPSTORE_ISSUER_ID` に、**キーID** を `APPSTORE_API_KEY_ID` に登録する
4. `APIキーをダウンロード` で `AuthKey_XXXXXXXXXX.p8` を保存する（**再ダウンロードできない**）
5. `.p8` をテキストエディタで開き、`-----BEGIN PRIVATE KEY-----` から `-----END PRIVATE KEY-----` までを丸ごと `APPSTORE_API_PRIVATE_KEY` に貼る

### 配布証明書の書き出し方

Xcodeで署名済みのMacがある場合。

1. `キーチェーンアクセス` を開き、`Apple Distribution: ...` の証明書を秘密鍵ごと選ぶ
2. 右クリック → `2項目を書き出す` → フォーマット `個人情報交換 (.p12)` で保存し、パスワードを付ける
3. そのパスワードを `IOS_DIST_CERT_PASSWORD` に登録する
4. `.p12` をBase64にして `IOS_DIST_CERT_P12_BASE64` に登録する

```shell
base64 -i Certificates.p12 | pbcopy
```

Windowsの場合はPowerShellで次のようにする。

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("Certificates.p12")) | Set-Clipboard
```

## ビルド番号について

ビルド番号は、手動実行時に空欄なら**ワークフローの実行番号**（`github.run_number`）を使う。バージョン名は`pubspec.yaml`の`version:`から自動で読む。

App Store Connectは同じバージョン名の中でビルド番号の重複を受け付けない。Codemagicと併用していて番号がぶつかった場合は、実行時の `ビルド番号` 欄に使っていない番号を直接入れる。

## Codemagicとの関係

`codemagic.yaml` はそのまま残してある。GitHub Actions側での配信が実機で確認できるまでは、動く経路を1つ確保しておくため。両方から同じバージョンを上げるとビルド番号がぶつかるので、**どちらか一方だけを使う**こと。

GitHub Actions側が安定したら `codemagic.yaml` を削除してよい。

## ランナーのイメージについて

`macos-15`（Xcode 16.4）に固定している。`macos-latest` は2026年7月に `macos-26`（Xcode 26.4.1）へ切り替わっており、Xcodeが上がると署名やビルドの挙動が変わることがあるため、まずは固定した組み合わせで通してから上げる。

上げるときは `.github/workflows/ios-testflight.yml` の `runs-on` を変えるだけでよい。
