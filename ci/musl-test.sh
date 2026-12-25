#!/bin/sh
# Test a musl binary on Alpine, natively and on emulated old CPUs.
#   musl-test.sh <jsc|bun|opencode> <binary>      (run from the repository root)
set -eu
apk add --no-cache bash coreutils util-linux ncurses qemu-x86_64 libstdc++ libgcc ripgrep git curl unzip >/dev/null
kind=$1 bin=$(realpath "$2") root=$PWD
old() { bash "$root/ci/old-cpus.sh" "$bin" "$@"; }
case "$kind" in
  jsc) old "$root/ci/jit-smoke.js" ;;
  bun)
    # Control: the official build must crash, which proves the emulation enforces the CPU model.
    curl -fsSL -o /tmp/o.zip "https://github.com/oven-sh/bun/releases/download/bun-v$BUN_VERSION/bun-linux-x64-musl-baseline.zip"
    unzip -oq /tmp/o.zip -d /tmp/o
    CPUS=Conroe bash ci/old-cpus.sh --expect-sigill /tmp/o/bun-linux-x64-musl-baseline/bun -e 'console.log(1)'
    old --version
    old ci/bun-smoke.ts
    old ci/jit-smoke.js ;;
  opencode)
    export HOME=/tmp/home OPENCODE_DISABLE_AUTOUPDATE=1
    mkdir -p "$HOME" /tmp/proj && cd /tmp/proj
    "$bin" --version
    OPENCODE_DISABLE_MODELS_FETCH=1 old --version
    OPENCODE_DISABLE_MODELS_FETCH=1 old models --standalone
    OPENCODE_DISABLE_MODELS_FETCH=1 old debug config
    for cpu in Conroe Opteron_G2 floor; do bash "$root/ci/tui-probe.sh" $cpu 150 "$bin"; done ;;
esac
