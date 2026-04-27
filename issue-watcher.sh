#!/bin/bash
source "$(dirname "$0")/lib/common.sh"
log "=== Issue Watcher 開始 ==="

# claude-task ラベル付きで、claude-processing/claude-pr-created が付いていない Issue を取得
ISSUES=$(gh issue list \
  --repo "$REPO" \
  --label "claude-task" \
  --json number,title,body,labels \
  --jq '.[] | select(.labels | map(.name) | (contains(["claude-processing"]) or contains(["claude-pr-created"])) | not)')

if [ -z "$ISSUES" ]; then
  log "処理対象 Issue なし"
  exit 0
fi

echo "$ISSUES" | jq -c '.' | while read -r ISSUE; do
  NUMBER=$(echo "$ISSUE" | jq -r '.number')
  log "Issue #$NUMBER を処理開始"

  # 重複防止: 既存 PR チェック
  EXISTING=$(gh pr list --repo "$REPO" \
    --head "claude/issue-$NUMBER" --json number --jq '.[0].number // ""')
  if [ -n "$EXISTING" ]; then
    log "Issue #$NUMBER: PR #$EXISTING が既に存在 → スキップ"
    continue
  fi

  # claude-processing ラベルを付与
  gh issue edit "$NUMBER" --repo "$REPO" --add-label "claude-processing" 2>/dev/null

  # TDD タスクを実行
  bash "$(dirname "$0")/claude-tdd-task.sh" "$ISSUE"

  log "Issue #$NUMBER の処理完了"
done

log "=== Issue Watcher 終了 ==="
