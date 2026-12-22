#!/bin/bash
set -eu
cd "$(dirname "$0")"
d="$(mktemp -d)"
swiftc -module-cache-path /tmp/ani-modules AdFilter.swift CheckAds.swift -o "$d/test"
echo 'window.ad=true' > "$d/preroll.js"
echo 'window.main=true' > "$d/episode.js"
cat > "$d/index.html" <<'HTML'
<meta charset="utf-8"><video></video><button onclick="window.episodeSkipped=true">Skip intro</button>
<button onclick="document.body.dataset.result='ok'">Пропустить рекламу</button>
<script src="/preroll.js"></script><script src="/episode.js"></script>
HTML
python3 -u -c 'import sys,os,http.server as h
os.chdir(sys.argv[1])
s=h.HTTPServer(("127.0.0.1",0),h.SimpleHTTPRequestHandler)
print(s.server_port)
s.serve_forever()' "$d" > "$d/port" &
pid=$!
trap 'kill "$pid" 2>/dev/null || true' EXIT
for i in {1..30}; do test -s "$d/port" && break; sleep 0.1; done
"$d/test" "http://127.0.0.1:$(cat "$d/port")/"
