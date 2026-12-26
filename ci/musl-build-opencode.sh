#!/bin/sh
# Build opencode 2.x on Alpine with the legacy musl Bun as the runtime it embeds.
# Mounts: /w (workspace with legacy/, opencode/, web/, bun.zip)
set -eux
: "${OPENCODE_VERSION:?}"
apk add --no-cache bash git curl unzip python3 py3-setuptools make g++ nodejs npm binutils libstdc++ libgcc
mkdir -p /root/.bun/bin
unzip -oq /w/bun.zip -d /tmp/bun
install -m755 /tmp/bun/bun-linux-x64-musl-legacy/bun /root/.bun/bin/bun
export PATH="/root/.bun/bin:$PATH"
git config --global --add safe.directory '*'
cd /w/opencode
bun install --frozen-lockfile
bun packages/core/script/update-models-snapshot.ts .cache/models-catalog/api.json
cd packages/cli
# Not --single: it skips every musl target, even when run on Alpine.
OPENCODE_CHANNEL=latest OPENCODE_MODELS_SNAPSHOT=/w/opencode/.cache/models-catalog/api.json OPENCODE_WEB_DIR=/w/web \
  OPENCODE_TARGET=linux-x64-musl bun run script/build.ts
out=$(find dist -type f -path '*musl*/bin/opencode' | head -1)
[ -n "$out" ] || { find dist -maxdepth 3; echo "no musl opencode binary" >&2; exit 1; }
bash /w/legacy/ci/same-runtime.sh /root/.bun/bin/bun "$out"
cp "$out" /w/opencode-bin
