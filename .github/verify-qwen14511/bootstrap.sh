#!/usr/bin/env bash
set -euo pipefail
cd "$GITHUB_WORKSPACE/$1"
node --version
node -e "const p=require('./package.json'); if(!process.version.startsWith('v22.') || !p.packageManager.startsWith('pnpm@11.24.0+')) process.exit(1)"
npm --version
corepack enable
test "$(corepack pnpm --version)" = 11.24.0
corepack pnpm install --frozen-lockfile
git diff HEAD --exit-code
git status --porcelain=v1 --untracked-files=all > "$OUT/$1-bootstrap.status"
test ! -s "$OUT/$1-bootstrap.status"
