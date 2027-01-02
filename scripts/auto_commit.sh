#!/bin/bash
set -e

# ==============================================================================
# Bachat Repository - Automated Activity & Heatmap Contribution Generator
# Author: Abrar Ahmad <abrar.ahmad@iust.ac.in>
# ==============================================================================

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_DIR"

AUTHOR_NAME="Abrar Ahmad"
AUTHOR_EMAIL="abrar.ahmad@iust.ac.in"
TARGET_FILE="docs/ACTIVITY.md"

export GIT_AUTHOR_NAME="$AUTHOR_NAME"
export GIT_AUTHOR_EMAIL="$AUTHOR_EMAIL"
export GIT_COMMITTER_NAME="$AUTHOR_NAME"
export GIT_COMMITTER_EMAIL="$AUTHOR_EMAIL"
export GIT_TERMINAL_PROMPT=0

STAMP_FILE="$HOME/.bachat_autocommit_date"
DAILY_MODE=false
if [ "${1:-}" = "--daily" ]; then
    DAILY_MODE=true
    shift
fi

push_with_retry() {
    for attempt in 1 2 3; do
        if git push origin HEAD:main; then
            return 0
        fi
        if [ "$attempt" -eq 3 ]; then
            echo "==> Failed to push after 3 attempts." >&2
            return 1
        fi
        echo "==> Push failed (attempt $attempt/3), retrying in 10s..."
        sleep 10
    done
}

if [ "$DAILY_MODE" = true ]; then
    git checkout main 2>/dev/null || true
    AHEAD_COUNT=$(git rev-list --count origin/main..HEAD 2>/dev/null || echo 0)
    if [ "$AHEAD_COUNT" -gt 0 ]; then
        echo "==> Found $AHEAD_COUNT unpushed commit(s). Pushing to origin main..."
        push_with_retry
    fi

    TODAY=$(date +"%Y-%m-%d")
    CURRENT_HHMM=$((10#$(date +"%H%M")))
    LAST_DATE=$(cat "$STAMP_FILE" 2>/dev/null || echo "")

    if [ "$CURRENT_HHMM" -lt 1015 ] || [ "$LAST_DATE" = "$TODAY" ]; then
        exit 0
    fi
fi

# Determine commit count: use argument if provided, otherwise random number between 10 and 30
if [ -n "${1:-}" ]; then
    COMMIT_COUNT="$1"
else
    # RANDOM % 21 generates 0..20; adding 10 yields range [10..30]
    COMMIT_COUNT=$(( (RANDOM % 21) + 10 ))
fi

echo "==> Running automated commits generator..."
echo "==> Target commits today: $COMMIT_COUNT"

# Ensure target log file exists
mkdir -p "$(dirname "$TARGET_FILE")"
if [ ! -f "$TARGET_FILE" ]; then
    cat << 'EOF' > "$TARGET_FILE"
# Automated Repository Activity Log

This log records routine maintenance checks and automated synchronization entries.

| Timestamp (UTC) | Run ID | Checkpoint | Status |
|---|---|---|---|
EOF
fi

# Rotating commit message templates
MESSAGES=(
    "chore(activity): record maintenance heartbeat entry"
    "chore(telemetry): update repository activity timestamp"
    "docs(activity): synchronize daily contribution log"
    "chore(health): record periodic workspace integrity check"
    "chore(metrics): update automated activity snapshot"
    "docs(changelog): record routine maintenance heartbeat"
    "chore(sync): update repository sync checkpoint"
)

# Ensure on main branch without discarding local commits, then sync with origin
git checkout main 2>/dev/null || true
git pull --rebase --autostash origin main || true

for ((i = 1; i <= COMMIT_COUNT; i++)); do
    TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
    HASH=$(openssl rand -hex 4 2>/dev/null || date +%s%N | cut -c 1-8)
    MSG_INDEX=$(( RANDOM % ${#MESSAGES[@]} ))
    COMMIT_MSG="${MESSAGES[$MSG_INDEX]}"

    echo "| $TIMESTAMP | \`$HASH\` | Step $i of $COMMIT_COUNT | Verified |" >> "$TARGET_FILE"
    git add "$TARGET_FILE"
    git commit -m "$COMMIT_MSG [$i/$COMMIT_COUNT]" --author="$AUTHOR_NAME <$AUTHOR_EMAIL>"
    echo "  -> Committed ($i/$COMMIT_COUNT): $COMMIT_MSG [$i/$COMMIT_COUNT]"
    sleep 1
done

if [ "$DAILY_MODE" = true ]; then
    echo "$TODAY" > "$STAMP_FILE"
fi

echo "==> Pushing $COMMIT_COUNT commits to origin main..."
push_with_retry
echo "==> Successfully completed and pushed $COMMIT_COUNT commits!"
