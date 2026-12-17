#!/usr/bin/env bash
# Publish work/gh-routine-planner to GitHub Pages and verify the live URL.
# Usage: bash work/gh-routine-planner/publish.sh
set -u
OWNER=juyoen9004-arch
REPO=daily-routine-planner
DIR=/workspace/work/gh-routine-planner
URL="https://${OWNER}.github.io/${REPO}/"

echo "== 1. repo check =="
if ! gh api "repos/${OWNER}/${REPO}" --jq '.full_name' 2>/dev/null; then
  echo "REPO_MISSING: ${OWNER}/${REPO} not found or not accessible to this connection"
  exit 10
fi

echo "== 2. push main =="
cd "$DIR" || exit 1
git remote get-url origin >/dev/null 2>&1 || git remote add origin "https://github.com/${OWNER}/${REPO}.git"
git remote set-url origin "https://github.com/${OWNER}/${REPO}.git"
if ! git push -u origin main 2>&1 | tail -5; then
  echo "PUSH_FAILED"
  exit 11
fi

echo "== 3. enable Pages =="
gh api -X POST "repos/${OWNER}/${REPO}/pages" \
  -f build_type=legacy \
  -f 'source[branch]=main' \
  -f 'source[path]=/' 2>&1 | tail -5
# if it already exists, fall back to PUT
if ! gh api "repos/${OWNER}/${REPO}/pages" --jq '.status' 2>/dev/null; then
  gh api -X PUT "repos/${OWNER}/${REPO}/pages" -f build_type=legacy -f 'source[branch]=main' -f 'source[path]=/' 2>&1 | tail -5
fi

echo "== 4. wait for build =="
for i in $(seq 1 40); do
  OUT=$(gh api "repos/${OWNER}/${REPO}/pages" --jq '{status: .status, html_url: .html_url}' 2>/dev/null)
  echo "  [$i] $OUT"
  CODE=$(curl -s -o /dev/null -w '%{http_code}' "$URL")
  echo "  [$i] GET $URL -> $CODE"
  if [ "$CODE" = "200" ]; then
    echo "LIVE: $URL"
    exit 0
  fi
  sleep 15
done
echo "TIMEOUT waiting for $URL"
exit 12
