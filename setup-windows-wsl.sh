#!/bin/bash
# Windows WSL セットアップスクリプト
# cron を使って 5 分ごとに自動実行する

set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LOG_DIR="$HOME/logs/claude-automation"

echo "=== Claude Automation セットアップ (Windows WSL) ==="

mkdir -p "$LOG_DIR"

# スクリプトに実行権限付与
chmod +x "$SCRIPT_DIR/issue-watcher.sh"
chmod +x "$SCRIPT_DIR/claude-tdd-task.sh"
chmod +x "$SCRIPT_DIR/build-watcher.sh"
chmod +x "$SCRIPT_DIR/lib/common.sh"
echo "✓ 実行権限を付与しました"

# cron のインストール確認
if ! command -v cron &>/dev/null && ! command -v crond &>/dev/null; then
  echo "cron をインストールします..."
  sudo apt-get update -qq && sudo apt-get install -y cron
fi

# cron サービス起動
sudo service cron start 2>/dev/null || sudo service cron restart 2>/dev/null || true
echo "✓ cron サービスを起動しました"

# WSL 起動時に cron を自動起動する設定
WSL_CONF="/etc/wsl.conf"
if ! grep -q "command = service cron start" "$WSL_CONF" 2>/dev/null; then
  echo "" | sudo tee -a "$WSL_CONF" > /dev/null
  echo "[boot]" | sudo tee -a "$WSL_CONF" > /dev/null
  echo "command = service cron start" | sudo tee -a "$WSL_CONF" > /dev/null
  echo "✓ WSL 起動時に cron が自動起動するよう設定しました (/etc/wsl.conf)"
fi

# crontab に登録（重複を避ける）
ISSUE_CRON="*/5 * * * * /bin/bash $SCRIPT_DIR/issue-watcher.sh >> $LOG_DIR/issue-watcher-cron.log 2>&1"
BUILD_CRON="*/5 * * * * /bin/bash $SCRIPT_DIR/build-watcher.sh >> $LOG_DIR/build-watcher-cron.log 2>&1"

CURRENT_CRONTAB=$(crontab -l 2>/dev/null || echo "")
NEW_CRONTAB="$CURRENT_CRONTAB"

if ! echo "$CURRENT_CRONTAB" | grep -q "issue-watcher.sh"; then
  NEW_CRONTAB="$NEW_CRONTAB
$ISSUE_CRON"
  echo "✓ issue-watcher を crontab に登録しました"
else
  echo "- issue-watcher はすでに登録済みです"
fi

if ! echo "$CURRENT_CRONTAB" | grep -q "build-watcher.sh"; then
  NEW_CRONTAB="$NEW_CRONTAB
$BUILD_CRON"
  echo "✓ build-watcher を crontab に登録しました"
else
  echo "- build-watcher はすでに登録済みです"
fi

echo "$NEW_CRONTAB" | crontab -

echo ""
echo "=== セットアップ完了 ==="
echo "crontab 確認: crontab -l"
echo "ログ確認:     tail -f $LOG_DIR/automation.log"
echo ""
echo "※ リポジトリパスが異なる場合は CLAUDE_REPO_DIR 環境変数を設定してください:"
echo "   export CLAUDE_REPO_DIR=/path/to/paloma-cicd-gitops-gke-frontend"
