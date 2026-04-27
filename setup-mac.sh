#!/bin/bash
# macOS セットアップスクリプト
# launchd デーモンを登録して 5 分ごとに自動実行する

set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PLIST_DIR="$HOME/Library/LaunchAgents"
LOG_DIR="$HOME/logs/claude-automation"

echo "=== Claude Automation セットアップ (macOS) ==="

mkdir -p "$PLIST_DIR" "$LOG_DIR"

# スクリプトに実行権限付与
chmod +x "$SCRIPT_DIR/issue-watcher.sh"
chmod +x "$SCRIPT_DIR/claude-tdd-task.sh"
chmod +x "$SCRIPT_DIR/build-watcher.sh"
chmod +x "$SCRIPT_DIR/lib/common.sh"
echo "✓ 実行権限を付与しました"

# plist をインストール（パスを実際の値に置換）
for WATCHER in issue build; do
  PLIST_NAME="com.paloma.claude-${WATCHER}-watcher"
  PLIST_SRC="$SCRIPT_DIR/launchd/${PLIST_NAME}.plist"
  PLIST_DST="$PLIST_DIR/${PLIST_NAME}.plist"

  sed "s|SCRIPT_DIR_PLACEHOLDER|$SCRIPT_DIR|g; s|LOG_DIR_PLACEHOLDER|$LOG_DIR|g" \
    "$PLIST_SRC" > "$PLIST_DST"

  launchctl unload "$PLIST_DST" 2>/dev/null || true
  launchctl load "$PLIST_DST"
  echo "✓ $PLIST_NAME を登録しました"
done

echo ""
echo "=== セットアップ完了 ==="
echo "ログ確認: tail -f $LOG_DIR/automation.log"
echo "停止方法: bash $SCRIPT_DIR/teardown-mac.sh"
