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
    # Control: POPCNT must fault, which proves the emulator enforces the CPU model. (The official Bun is no
    # control: it checks CPUID and exits before running anything unsupported.)
    apk add --no-cache gcc musl-dev >/dev/null
    printf 'int main(void){unsigned long r;__asm__ volatile("popcnt %%1,%%0":"=r"(r):"r"(7UL));return (int)r-3;}\n' >/tmp/p.c
    gcc -O2 -static -o /tmp/popcnt /tmp/p.c
    CPUS="Conroe Opteron_G2 floor" bash ci/old-cpus.sh --expect-sigill /tmp/popcnt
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
