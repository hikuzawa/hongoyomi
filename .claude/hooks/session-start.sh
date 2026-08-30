#!/bin/bash
# Claude Code on the web のコンテナにFlutter SDKを用意し、
# flutter analyze / flutter test がそのまま走る状態にする。
#
# SDKは$HOME以下（リポジトリの外）に置く。フックが終わった時点の
# コンテナ状態がキャッシュされるため、2回目以降のセッションでは
# clone とDart SDKのダウンロードを丸ごと省略できる。
set -euo pipefail

# 手元のmacOS・Windowsの環境には触らない。クラウドのセッションだけで動かす。
if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then
  exit 0
fi

# codemagic.yaml が `flutter: stable` を使っているので、こちらも stable に合わせる。
# クラウドで緑ならCIでも緑、という関係を保つため。
FLUTTER_CHANNEL="stable"
FLUTTER_HOME="${FLUTTER_HOME:-$HOME/flutter}"
LOG="/tmp/hongoyomi-session-start.log"

fail() {
  echo "セットアップに失敗しました。最後の40行:" >&2
  tail -40 "$LOG" >&2 || true
  exit 1
}
trap fail ERR

: >"$LOG"

if [ ! -x "$FLUTTER_HOME/bin/flutter" ]; then
  rm -rf "$FLUTTER_HOME"
  git clone --depth 1 --branch "$FLUTTER_CHANNEL" \
    https://github.com/flutter/flutter.git "$FLUTTER_HOME" >>"$LOG" 2>&1
fi

export PATH="$FLUTTER_HOME/bin:$PATH"
# rootで他人所有のcloneを触るときにgitが止まらないようにしておく。
git config --global --add safe.directory "$FLUTTER_HOME" >>"$LOG" 2>&1 || true

flutter config --no-analytics --no-cli-animations >>"$LOG" 2>&1 || true
# 初回はここでDart SDKを取得する。2回目以降はバージョンを表示するだけ。
flutter --version >>"$LOG" 2>&1

cd "${CLAUDE_PROJECT_DIR:-$(dirname "$(dirname "$(dirname "$(realpath "$0")")")")}"
flutter pub get >>"$LOG" 2>&1

# 以降のツール呼び出しでもflutterに通るようにする。
if [ -n "${CLAUDE_ENV_FILE:-}" ]; then
  echo "export PATH=\"$FLUTTER_HOME/bin:\$PATH\"" >>"$CLAUDE_ENV_FILE"
fi

trap - ERR
echo "$(flutter --version 2>/dev/null | head -1) を $FLUTTER_HOME に用意し、flutter pub get まで完了しました。flutter analyze / flutter test がそのまま実行できます。"
