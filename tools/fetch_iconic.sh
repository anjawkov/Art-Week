#!/bin/bash
# Downloads famous public-domain works from Wikimedia Commons at build time.
# Missing files are skipped: the app hides artworks whose image is not in the bundle.
set -u
cd "$(dirname "$0")/.."
OUT=ArtWeek/Resources/Artworks
mkdir -p "$OUT"
python3 - <<'PY'
import json, urllib.parse
items = json.load(open("tools/iconic.json"))
counts = {}
with open("/tmp/iconic_list.txt", "w") as f:
    for it in items:
        counts[it["artist"]] = counts.get(it["artist"], 0) + 1
        name = f'{it["artist"]}-icon-{counts[it["artist"]]}.jpg'
        url = "https://commons.wikimedia.org/wiki/Special:FilePath/" + urllib.parse.quote(it["commons"].replace(" ", "_")) + "?width=1100"
        f.write(f"{name}\t{url}\n")
PY
ok=0; fail=0
while IFS=$'\t' read -r name url; do
  if curl -fsSL --max-time 60 -A "ArtWeekAppBuild/1.0 (https://github.com/anjawkov/Art-Week)" -o "$OUT/$name" "$url"; then
    if command -v sips >/dev/null; then sips -Z 1100 -s formatOptions 78 "$OUT/$name" >/dev/null 2>&1; fi
    ok=$((ok+1))
  else
    echo "skip: $name"; rm -f "$OUT/$name"; fail=$((fail+1))
  fi
  sleep 1
done < /tmp/iconic_list.txt
echo "iconic images: $ok downloaded, $fail skipped"
