#!/bin/bash
set -e

yt-dlp -U >/dev/null 2>&1 || true
echo "[start] yt-dlp version: $(yt-dlp --version)"

# bgutil PO Token provider (HTTP server on 4416)
node /opt/bgutil-ytdlp-pot-provider/server/build/main.js --port 4416 &
POT_PID=$!

POT_READY=0
for i in $(seq 1 20); do
  if curl -fsS --max-time 2 http://127.0.0.1:4416/ping >/dev/null 2>&1; then
    POT_READY=1
    break
  fi
  sleep 1
done

if [ "$POT_READY" = "1" ] && kill -0 "$POT_PID" 2>/dev/null; then
  echo "[start] PO Token provider: ready on 127.0.0.1:4416"
  export YOUTUBE_POT_PROVIDER_URL=http://127.0.0.1:4416
  export YT_DLP_POT_PROVIDER_URL=http://127.0.0.1:4416
else
  echo "[start] PO Token provider: unavailable, continuing with yt-dlp fallback"
fi

echo "[start] Starting backend..."
exec node index.js
