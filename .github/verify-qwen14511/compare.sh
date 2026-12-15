#!/usr/bin/env bash
set -euo pipefail
case "$1" in
  baseline) repo=QwenLM/qwen-code; root="$GITHUB_WORKSPACE/baseline"; sha="$BASE_COMMIT"; tree="$BASE_TREE";;
  candidate) repo=GoldArowana/qwen-code; root="$GITHUB_WORKSPACE/source"; sha="$SOURCE_COMMIT"; tree="$SOURCE_TREE";;
  *) exit 2;;
esac
cd "$root"
test "$(git rev-parse HEAD)" = "$sha"
test "$(git rev-parse HEAD^{tree})" = "$tree"
git diff HEAD --exit-code
test -z "$(git status --porcelain=v1 --untracked-files=all)"
f=packages/cli/src/serve/hosted-harness-command-operations.test.ts
if [ "$1" = baseline ]; then
  test ! -e "$f"
  cp "$GITHUB_WORKSPACE/source/$f" "$f"
  trap 'rm -f "$root/$f"' EXIT
fi
test "$(sha256sum "$f" | cut -d ' ' -f1)" = "$FIXTURE_HASH"
cd packages/cli
log="$OUT/$1.log"
printf 'quality_source QwenLM/qwen-code %s %s\n' "$sha" "$tree" | tee "$log"
printf 'checked out %s, fixture %s\n' "$repo" "$FIXTURE_HASH" | tee -a "$log"
code=0
npx --no-install vitest run src/serve/hosted-harness-command-operations.test.ts --reporter=json --outputFile="$OUT/$1.json" 2>&1 | tee -a "$log" || code=$?
printf '%s\n' "$code" > "$OUT/$1.exit"
python3 - "$1" "$code" <<'PY' | tee -a "$log"
import sys, json, os, pathlib, re
mode,rc=sys.argv[1:]
r=json.loads((pathlib.Path(os.environ['OUT'])/(mode+'.json')).read_text())
rows=[a for t in r['testResults'] for a in t['assertionResults']]
bad=[a for a in rows if a['status']!='passed']
for a in rows:
    print(a['title'],a['status'])
for a in bad:
    print(a['failureMessages'][:1])
print('HTTP tests',len(rows),'passed',len(rows)-len(bad),'failed',len(bad))
print('quality_exit',rc)
assert len(rows)==18, len(rows)
assert all(a['status'] in ('passed','failed') for a in rows)
assert any(a['title'].startswith('commits the exact reply once') and a['status']=='passed' for a in rows)
assert len([a for a in rows if a['title'].startswith('rejects malformed reply') and a['status']=='passed'])==6
assert len(bad)==r['numFailedTests']
if mode=='baseline':
    assert rc=='1' and {a['title'] for a in bad}=={
        'classifies a missing command record as a record conflict',
        'classifies an invalid persisted command through the real parser'}
    for a in bad:
        msg=re.sub(r'\x1b\[[;\d]*m','',str(a['failureMessages'][0]))
        assert 'expected 400 to be 409' in msg, msg[:300]
else:
    assert rc=='0' and not bad
PY
