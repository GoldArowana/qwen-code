#!/usr/bin/env bash
set -euo pipefail
mkdir -p "$OUT"
printf 'event %s/%s target %s\n' "$GITHUB_REPOSITORY" "$GITHUB_SHA" "$GITHUB_REF"
test "$GITHUB_REPOSITORY" = GoldArowana/qwen-code
test "$(git -C "$GITHUB_WORKSPACE/harness" rev-parse HEAD)" = "$GITHUB_SHA"
check(){
  local target="$1" repo="$2" commit="$3" tree="$4"
  cd "$GITHUB_WORKSPACE/$target"
  url=$(git remote get-url origin)
  test "${url%.git}" = "https://github.com/$repo"
  test "$(git rev-parse HEAD)" = "$commit"
  test "$(git rev-parse HEAD^{tree})" = "$tree"
  git diff HEAD --exit-code
  git status --porcelain=v1 --untracked-files=all > "$OUT/$target-$PHASE.status"
  test ! -s "$OUT/$target-$PHASE.status"
  printf 'clean %s %s %s %s\n' "$PHASE" "$repo" "$commit" "$tree" | tee "$OUT/$target-$PHASE.identity"
}
check source GoldArowana/qwen-code "$SOURCE_COMMIT" "$SOURCE_TREE"
test "$(git rev-parse HEAD^1)" = "$PUBLIC_HEAD"
test "$(git rev-parse HEAD^2)" = "$BASE_COMMIT"
test "$(git rev-parse HEAD^2^{tree})" = "$BASE_TREE"
if [ "$1" = both ]; then
  check baseline QwenLM/qwen-code "$BASE_COMMIT" "$BASE_TREE"
  cmp pnpm-lock.yaml ../source/pnpm-lock.yaml
  cmp package.json ../source/package.json
fi
