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

鍵は1Passwordの`release-secrets` Vaultに集約してある。`op`と`gh`を使えば、値を画面に出さずに登録できる。

```shell
R=hikuzawa/hongoyomi
op read "op://release-secrets/app-store-connect-api-key/private_key" | gh secret set APPSTORE_API_PRIVATE_KEY  --repo $R
op read "op://release-secrets/app-store-connect-api-key/key_id"      | gh secret set APPSTORE_API_KEY_ID      --repo $R
op read "op://release-secrets/app-store-connect-api-key/issuer_id"   | gh secret set APPSTORE_ISSUER_ID       --repo $R
op read "op://release-secrets/ios-distribution-certificate/p12_base64" | gh secret set IOS_DIST_CERT_P12_BASE64 --repo $R
op read "op://release-secrets/ios-distribution-certificate/password"   | gh secret set IOS_DIST_CERT_PASSWORD   --repo $R
```

登録できたかは値を出さずに確認できる。

```shell
gh secret list --repo hikuzawa/hongoyomi
```

| 名前 | 取得元 |
|---|---|
| `APPSTORE_ISSUER_ID` | `op://release-secrets/app-store-connect-api-key/issuer_id` |
| `APPSTORE_API_KEY_ID` | `op://release-secrets/app-store-connect-api-key/key_id` |
| `APPSTORE_API_PRIVATE_KEY` | `op://release-secrets/app-store-connect-api-key/private_key` |
| `IOS_DIST_CERT_P12_BASE64` | `op://release-secrets/ios-distribution-certificate/p12_base64`（変換済み） |
| `IOS_DIST_CERT_PASSWORD` | `op://release-secrets/ios-distribution-certificate/password` |
| `GOOGLE_BOOKS_API_KEY` | 未登録。下の「Google Books APIキー」を参照 |

プロビジョニングプロファイルはシークレットにしない。App Store Connect APIキーを使ってビルドのたびに取得するので、期限切れで固まることがない。

## App Store Connect APIキーは用途で2本ある

**交換できない。** 用途を取り違えると、本番のエンドポイントを叩くまで気づけない。

| 用途 | キーID | 使う場所 |
|---|---|---|
| ビルド・配信 | `RQCLN4L44P` | このリポジトリのワークフロー |
| 売上・インストール数（Finance権限） | `B45992L675` | 未登録。数字を取るときに別途必要 |

ビルド用キーで売上レポートを叩くと403になる。`/v1/apps` はどちらのキーでも200を返すため、疎通確認だけでは判別できない。

公開後の数字を取る用事ができたら、Finance側のキーを別のシークレット名（例：`APPSTORE_FINANCE_*`）で登録すること。ビルド用を流用しない。

キーIDとIssuer IDは識別子であって秘密ではない。秘密なのは`.p8`の中身だけ。

## Google Books APIキー

現在の値の出どころはCodemagicの環境グループ`hongoyomi`。Codemagicの`Environment variables`で該当グループを開いて取り出す。secureとして登録されていて読み出せない場合は、Google Cloud Consoleで作り直す。

- Google Cloud Console → `APIとサービス` → `認証情報`
- Drive連携で使うOAuthクライアントと同じプロジェクトにある
- 作り直す場合は、`Books API`のみに用途を絞り、iOSアプリのバンドルID`com.hikuzawa.hongoyomi`で制限をかける（アプリは`X-Ios-Bundle-Identifier`ヘッダーを送っている）

このキーは**必須ではない**。未設定でもGoogle Books検索は動く（未認証リクエストになり、レート制限が厳しくなる）。

## 署名の渡し方

署名設定は`xcodebuild`のコマンドライン引数では渡さない。引数で渡すとアプリ本体だけでなく依存のSwift Packageにも適用され、パッケージ側が「プロビジョニングプロファイルに対応していない」と言って落ちる。

このプロジェクトは`FlutterGeneratedPluginSwiftPackage`（`ios/Runner.xcodeproj`の`XCLocalSwiftPackageReference`）経由でSPMを使っているため、この問題に必ず当たる。

ただし**SPMの有無で方式を分けない**こと。FlutterのSPM対応は`enable-swift-package-manager`というフラグで、現行のstableでは既定で有効だが、`flutter config --no-enable-swift-package-manager`や環境変数`FLUTTER_SWIFT_PACKAGE_MANAGER`で切り替わる。既定で有効になる前に生成され、未移行のプロジェクトには`XCLocalSwiftPackageReference`が入っていない。

xcconfig方式はSPMの有無に関係なく正しく動くので、常にこちらを使う。「SPMがあるときだけ」と条件付けると、フラグが変わった時点で落ちる。

現在の状態を確認したいときは次で分かる。

```shell
grep XCLocalSwiftPackageReference ios/Runner.xcodeproj/project.pbxproj
```

代わりに、ワークフローが`ios/Flutter/Signing.xcconfig`を書き出す。

```
CODE_SIGN_STYLE = Manual
DEVELOPMENT_TEAM = <プロファイルから読む>
PROVISIONING_PROFILE_SPECIFIER = <プロファイルから読む>
CODE_SIGN_IDENTITY = Apple Distribution
```

`ios/Flutter/Release.xcconfig`が`#include?`（任意インクルード）で読む。

- xcconfigはRunnerターゲットにだけ効くので、Swift Packageは巻き込まない
- Release構成にしか効かないので、手元でXcodeを開いたときの挙動は変わらない
- `Signing.xcconfig`は`ios/.gitignore`に入れてあり、リポジトリには入らない

## ビルド番号について

ビルド番号は、手動実行時に空欄なら**ワークフローの実行番号**（`github.run_number`）を使う。バージョン名は`pubspec.yaml`の`version:`から自動で読む。

App Store Connectは同じバージョン名の中でビルド番号の重複を受け付けない。Codemagicと併用していて番号がぶつかった場合は、実行時の `ビルド番号` 欄に使っていない番号を直接入れる。

## Codemagicとの関係

`codemagic.yaml` はそのまま残してある。GitHub Actions側での配信が実機で確認できるまでは、動く経路を1つ確保しておくため。両方から同じバージョンを上げるとビルド番号がぶつかるので、**どちらか一方だけを使う**こと。

GitHub Actions側が安定したら `codemagic.yaml` を削除してよい。

## ランナーのイメージについて

`macos-15`（Xcode 16.4）に固定している。`macos-latest` は2026年7月に `macos-26`（Xcode 26.4.1）へ切り替わっており、Xcodeが上がると署名やビルドの挙動が変わることがあるため、まずは固定した組み合わせで通してから上げる。

上げるときは `.github/workflows/ios-testflight.yml` の `runs-on` を変えるだけでよい。
