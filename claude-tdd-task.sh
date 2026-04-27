#!/bin/bash
source "$(dirname "$0")/lib/common.sh"

ISSUE="$1"
NUMBER=$(echo "$ISSUE" | jq -r '.number')
TITLE=$(echo "$ISSUE"  | jq -r '.title')
BODY=$(echo "$ISSUE"   | jq -r '.body')

log "claude -p 起動: Issue #$NUMBER - $TITLE"

cd "$REPO_DIR" || { log "ERROR: リポジトリディレクトリに移動できません: $REPO_DIR"; exit 1; }

# main を最新に更新
git fetch origin main 2>/dev/null
git checkout main 2>/dev/null
git pull origin main 2>/dev/null

BRANCH="claude/issue-${NUMBER}"
git checkout -b "$BRANCH" 2>/dev/null || git checkout "$BRANCH" 2>/dev/null

PROMPT=$(cat <<PROMPT_EOF
# タスク: Issue #${NUMBER} の TDD 実装

## Issue 情報
タイトル: ${TITLE}
本文:
${BODY}

## 必須手順（この順序を厳守すること）

### Step 1: 準備・理解
- CLAUDE.md を読んでプロジェクトのコードベースを理解する
- 関連する既存ファイルを読んで変更対象を特定する

### Step 2: TDD サイクル（tdd-workflow スキルに従う）
1. 要件を満たすテストファイルを src/frontend/tests/unit/ に作成（失敗するテスト）
2. cd src/frontend && npm run test:unit を実行してテストが失敗することを確認（RED）
3. 最小限の実装コードを src/frontend/src/ に書く
4. cd src/frontend && npm run test:unit を実行してテストが成功することを確認（GREEN）
5. コードをリファクタリングしつつテストが通ることを確認（IMPROVE）
6. cd src/frontend && npm run test:unit -- --coverage でカバレッジ 80%以上を確認

### Step 3: 検証（verification-loop スキルに従う）
- cd src/frontend && npm run build でビルド確認
- cd src/frontend && npm run lint でリント確認（コマンドが存在する場合）

### Step 4: コミット & PR 作成
- git add -A
- git commit -m "feat: resolve issue #${NUMBER} - ${TITLE}"
- git push origin ${BRANCH}
- gh pr create --repo ${REPO} --title "feat: ${TITLE} (closes #${NUMBER})" --body "Closes #${NUMBER}

## 変更内容
（変更したファイルと理由を記載）

## テスト
（追加したテストの概要を記載）

---
> ⚠️ AI により自動生成された PR です。必ずレビューしてからマージしてください。" --head ${BRANCH} --base main
- gh issue comment ${NUMBER} --repo ${REPO} --body "PR を作成しました。レビューをお願いします。"
- gh issue edit ${NUMBER} --repo ${REPO} --remove-label "claude-processing" --add-label "claude-pr-created"

## 制約（必ず守ること）
- CLAUDE.md の「絶対に変更してはいけないファイル」は変更禁止
- Options API を維持すること（Composition API に書き換えない）
- cloudbuild.yaml、Dockerfile_front、*.yaml マニフェストは変更禁止
- package.json への依存追加が必要な場合は Issue にコメントして停止する
PROMPT_EOF
)

claude -p "$PROMPT" \
  --allowedTools "Read,Write,Edit,Bash" \
  2>&1 | tee -a "$LOG_DIR/issue-${NUMBER}.log"

log "Issue #$NUMBER: claude -p 完了（終了コード: $?）"
