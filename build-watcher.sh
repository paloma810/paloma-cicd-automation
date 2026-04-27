#!/bin/bash
source "$(dirname "$0")/lib/common.sh"
log "=== Build Watcher 開始 ==="

# claude-pr-created ラベル付き・クローズ済み Issue を取得（マージ後）
ISSUES=$(gh issue list \
  --repo "$REPO" \
  --label "claude-pr-created" \
  --state closed \
  --json number,title \
  --jq '.[]')

if [ -z "$ISSUES" ]; then
  log "監視対象 Issue なし"
  exit 0
fi

echo "$ISSUES" | jq -c '.' | while read -r ISSUE; do
  NUMBER=$(echo "$ISSUE" | jq -r '.number')
  log "Issue #$NUMBER の Cloud Build ステータスを確認"

  # マージ済み PR のコミット SHA を取得
  MERGE_SHA=$(gh pr list \
    --repo "$REPO" \
    --state merged \
    --json number,mergeCommit,title \
    --jq ".[] | select(.title | contains(\"#${NUMBER}\")) | .mergeCommit.oid // \"\"" \
    | head -1)

  if [ -z "$MERGE_SHA" ]; then
    log "Issue #$NUMBER: マージ済み PR が見つからない → スキップ"
    continue
  fi

  SHORT_SHA="${MERGE_SHA:0:7}"
  log "Issue #$NUMBER: マージ SHA = $SHORT_SHA"

  # Cloud Build ステータスを確認
  BUILD_JSON=$(gcloud builds list \
    --project "$GCP_PROJECT" \
    --filter "substitutions.SHORT_SHA=${SHORT_SHA}" \
    --format "json" \
    --limit 1 2>/dev/null)

  STATUS=$(echo "$BUILD_JSON" | jq -r '.[0].status // "NOT_FOUND"')
  log "Issue #$NUMBER: Build status = $STATUS"

  case "$STATUS" in
    SUCCESS)
      comment_issue "$NUMBER" "✅ Cloud Build 成功。GKE へのデプロイが完了しました。"
      gh issue edit "$NUMBER" --repo "$REPO" \
        --remove-label "claude-pr-created" --add-label "claude-done" 2>/dev/null
      log "Issue #$NUMBER: デプロイ完了"
      ;;

    FAILURE|CANCELLED)
      BUILD_ID=$(echo "$BUILD_JSON" | jq -r '.[0].id // ""')
      LOG_URL=$(echo "$BUILD_JSON" | jq -r '.[0].logUrl // ""')
      log "Issue #$NUMBER: Build FAILURE (id=$BUILD_ID)"

      BUILD_LOG=""
      if [ -n "$BUILD_ID" ]; then
        BUILD_LOG=$(gcloud builds log "$BUILD_ID" --project "$GCP_PROJECT" 2>&1 | tail -50)
      fi

      comment_issue "$NUMBER" "❌ Cloud Build が失敗しました。ログ: ${LOG_URL}

バグ修正 PR を自動作成します..."

      cd "$REPO_DIR" || continue
      git fetch origin main 2>/dev/null
      git checkout main 2>/dev/null
      git pull origin main 2>/dev/null

      FIX_BRANCH="claude/fix-build-issue-${NUMBER}"
      git checkout -b "$FIX_BRANCH" 2>/dev/null || git checkout "$FIX_BRANCH" 2>/dev/null

      claude -p "Cloud Build が失敗しました。以下のビルドログを分析してバグを修正し PR を作成してください。

## ビルドログ（末尾 50 行）
${BUILD_LOG}

## 作業手順
1. CLAUDE.md を読んでコードベースを把握する
2. エラー原因を特定して修正する
3. cd src/frontend && npm run test:unit でテストを実行する
4. cd src/frontend && npm run build でビルドを確認する
5. git add -A && git commit -m 'fix: Cloud Build failure for issue #${NUMBER}'
6. git push origin ${FIX_BRANCH}
7. gh pr create --repo ${REPO} --title 'fix: Cloud Build failure (issue #${NUMBER})' --body 'Cloud Build 失敗のバグ修正 PR です。\n\nRelated: #${NUMBER}' --head ${FIX_BRANCH} --base main
8. gh issue comment ${NUMBER} --repo ${REPO} --body 'バグ修正 PR を作成しました。'

## 制約
- CLAUDE.md の絶対に変更してはいけないファイルは変更禁止
- cloudbuild.yaml、Dockerfile_front、*.yaml マニフェストは変更禁止" \
        --allowedTools "Read,Write,Edit,Bash" \
        2>&1 | tee -a "$LOG_DIR/fix-issue-${NUMBER}.log"

      log "Issue #$NUMBER: バグ修正 claude -p 完了"
      ;;

    WORKING|QUEUED)
      log "Issue #$NUMBER: ビルド進行中 ($STATUS) → 次回確認"
      ;;

    NOT_FOUND)
      log "Issue #$NUMBER: ビルドが見つからない (SHA: $SHORT_SHA) → スキップ"
      ;;
  esac
done

log "=== Build Watcher 終了 ==="
