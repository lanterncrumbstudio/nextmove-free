#!/usr/bin/env bash
# ============================================================
# Deployment smoke test v2 — NEXTMOVE guided tool.
# Checks: (1) structural markers  (2) script-tag balance
#         (3) every inline JS block parses (node --check)
#         (4) no nested </script> premature-close trap
#         (5) no analytics trackers (privacy policy says none)
# Usage: ./smoke-test.sh [url]   (default: https://app.lanterncrumbstudio.com/)
# ============================================================
set -u
URL="${1:-https://app.lanterncrumbstudio.com/}"
TMP=$(mktemp -d); B="$TMP/page.html"
curl -fsSL -A 'Mozilla/5.0 (compatible; lantern-smoke-test/2.0)' --max-time 30 "$URL" -o "$B" || {
  echo "SMOKE TEST FAIL — could not fetch $URL"; exit 1; }
fail=0

for marker in '<!DOCTYPE' '<title' 'name="viewport"' 'id="situations"' 'Pick a situation'; do
  grep -qF "$marker" "$B" || { echo "MISSING MARKER: $marker"; fail=1; }
done
if head -c 200 "$B" | grep -qF 'application/ld+json' && ! grep -qF 'Pick a situation' "$B"; then
  echo "SUSPECTED FRAGMENT: page begins with JSON-LD and has no guided tool"; fail=1
fi

python3 - "$B" <<'PYEOF' || fail=1
import re, sys, json, subprocess, tempfile, os
h = open(sys.argv[1], encoding='utf-8', errors='replace').read()
opens, closes = len(re.findall(r'<script', h)), len(re.findall(r'</script', h))
if opens != closes:
    print(f"SCRIPT TAGS UNBALANCED: {opens} open / {closes} close"); sys.exit(1)
blocks = re.findall(r'<script\b([^>]*)>([\s\S]*?)</script>', h)
for i, (attrs, body) in enumerate(blocks):
    if 'ld+json' in attrs:
        try: json.loads(body)
        except Exception as e:
            print(f"BLOCK {i} JSON-LD INVALID: {e}"); sys.exit(1)
        continue
    if 'src=' in attrs: continue
    if '</script' in body:
        print(f"BLOCK {i} has nested </script> — premature-close trap (the Dec-18 bug)"); sys.exit(1)
    with tempfile.NamedTemporaryFile('w', suffix='.js', delete=False) as f:
        f.write(body); p = f.name
    r = subprocess.run(['node', '--check', p], capture_output=True, text=True)
    os.unlink(p)
    if r.returncode != 0:
        print(f"BLOCK {i} JS SYNTAX ERROR:\n{r.stderr[:800]}"); sys.exit(1)
print(f"JS OK: {len(blocks)} script blocks parse")
PYEOF

grep -qE 'cloudflareinsights|data-cf-beacon|google-analytics|gtag\(' "$B" && {
  echo "TRACKERS FOUND — privacy policy says the tool loads none"; fail=1; }

if [ "$fail" -eq 0 ]; then
  echo "SMOKE TEST PASS — tool present, JS parses, no trackers at $URL"
else
  echo "SMOKE TEST FAIL — $URL is not deployable"; exit 1
fi
