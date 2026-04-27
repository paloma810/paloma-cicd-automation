#!/bin/bash
# 共有設定・共有関数（macOS / Windows WSL 両対応）

REPO="paloma810/paloma-cicd-gitops-gke-frontend"
GCP_PROJECT="paloma-cicd"
LOG_DIR="$HOME/logs/claude-automation"

# OS 判定
if [[ "$(uname -s)" == "Darwin" ]]; then
  OS_TYPE="mac"
  export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"
else
  OS_TYPE="wsl"
  export PATH="/usr/local/bin:/usr/bin:/bin:$PATH"
fi

# リポジトリパス（環境変数で上書き可能）
if [ -n "$CLAUDE_REPO_DIR" ]; then
  REPO_DIR="$CLAUDE_REPO_DIR"
else
  REPO_DIR="$HOME/work/projects/docker/gke/cicd/paloma-cicd-gitops-gke-frontend"
fi

mkdir -p "$LOG_DIR"

log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_DIR/automation.log"
}

comment_issue() {
  local number="$1"
  local body="$2"
  gh issue comment "$number" --repo "$REPO" --body "$body"
}
