#!/bin/bash
set -e

yt-dlp -U >/dev/null 2>&1 || true
echo "[start] yt-dlp version: $(yt-dlp --version)"

# 1. Start PO Token provider
node /opt/bgutil-ytdlp-pot-provider/server/build/main.js --port 4416 &
POT_PID=$!
sleep 2
if kill -0 "$POT_PID" 2>/dev/null; then
  echo "[start] PO Token provider: ready on port 4416"
else
  echo "[start] PO Token provider: unavailable, continuing with yt-dlp fallback"
fi

# 2. Setup Cloudflare WARP SOCKS5 proxy via wgcf + wireproxy
if command -v wireproxy >/dev/null 2>&1 && command -v wgcf >/dev/null 2>&1; then
  echo "[start] Initializing Cloudflare WARP..."
  mkdir -p /root/.warp
  cd /root/.warp
  if [ ! -f "wgcf-profile.conf" ]; then
    wgcf register --accept-tos >/dev/null 2>&1 || true
    wgcf generate >/dev/null 2>&1 || true
    if [ -f "wgcf-profile.conf" ]; then
      cat >> wgcf-profile.conf << 'EOF'

[Socks5]
BindAddress = 127.0.0.1:1080
EOF
    fi
  fi
  if [ -f "wgcf-profile.conf" ]; then
    wireproxy -c wgcf-profile.conf >/dev/null 2>&1 &
    WARP_PID=$!
    sleep 3
    if kill -0 "$WARP_PID" 2>/dev/null && curl --socks5 127.0.0.1:1080 -fsS --max-time 4 https://cloudflare.com/cdn-cgi/trace >/dev/null 2>&1; then
      echo "[start] Cloudflare WARP SOCKS5 proxy: tested & active on 127.0.0.1:1080"
      export YTDLP_PROXY="socks5://127.0.0.1:1080"
    else
      echo "[start] Cloudflare WARP failed connectivity test; using direct connection (no proxy)"
      kill -9 "$WARP_PID" 2>/dev/null || true
    fi
  fi
  cd /srv/backend
fi

echo "[start] Starting backend..."
exec node index.js
