#!/bin/sh
# Build the legacy-floor musl Bun inside oven-sh/WebKit's Alpine toolchain image.
# env: BUN_SRC, BUN_VERSION, BUN_WEBKIT_RELEASE_BASE, CCACHE_DIR
set -eux
apk add --no-cache bash ccache go libtool make nasm perl pkgconf python3 ruby unzip git curl xz jq file autoconf automake rustup
cd "$BUN_SRC"
channel=$(sed -n 's/^channel = "\(.*\)"/\1/p' rust-toolchain.toml)
export RUSTUP_HOME=/opt/rustup CARGO_HOME=/opt/cargo RUSTUP_TOOLCHAIN="$channel"
curl -fsSL https://sh.rustup.rs | sh -s -- -y --no-modify-path --profile minimal --default-toolchain none
export PATH="/opt/cargo/bin:$PATH"
rustup toolchain install "$channel" --profile minimal -c rust-src -c llvm-tools -t x86_64-unknown-linux-musl
curl -fsSL -o /tmp/bun.zip "https://github.com/oven-sh/bun/releases/download/bun-v$BUN_VERSION/bun-linux-x64-musl.zip"
unzip -oq /tmp/bun.zip -d /tmp/bun
install -m755 /tmp/bun/bun-linux-x64-musl/bun /usr/local/bin/bun
export PATH="/usr/local/bin:$PATH"
bun --version
unset CC CXX AR RANLIB LD CFLAGS CXXFLAGS LDFLAGS
git config --global --add safe.directory '*'
export CCACHE_MAXSIZE=6G CCACHE_COMPRESS=1
bun scripts/build.ts --profile=release --lto=off --build-dir=build/release
build/release/bun --revision
