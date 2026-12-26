#!/usr/bin/env bash
# Install opencode, Cline CLI, Bun, the Tailwind CSS standalone CLI and the MongoDB server built for old x86-64
# CPUs (Core 2, Pentium Dual-Core, Celeron, Athlon 64 X2, Phenom II, ...), and make Claude Code, the
# Antigravity CLI and OpenAI Codex CLI usable on them.
#
#   curl -fsSL https://raw.githubusercontent.com/abderrahmane-harouat/no-avx/main/install.sh | bash
#   curl -fsSL .../install.sh | bash -s -- opencode cline      # only some of: bun opencode cline agy claude codex
#   curl -fsSL .../install.sh | bash -s -- tailwindcss         # Tailwind CSS: installed only when named
#   curl -fsSL .../install.sh | bash -s -- mongodb             # MongoDB (mongod, mongos): only when named
#
# Installs into ~/.local/bin (override with LEGACY_BIN_DIR). Any x86_64 Linux: Debian/Ubuntu/Mint, Arch, Fedora
# and openSUSE (glibc); on musl systems (Alpine) only opencode, claude and codex are supported (see musl_gate).
# QEMU (for agy, claude and codex) comes from the distro's package manager when it is needed.
set -euo pipefail

REPO=abderrahmane-harouat/no-avx
BIN=${LEGACY_BIN_DIR:-$HOME/.local/bin}
SHARE=${LEGACY_SHARE_DIR:-$HOME/.local/share/legacy-cpu-agents}
tools=("$@")
explicit=0
if [ ${#tools[@]} -gt 0 ]; then explicit=1; else tools=(bun opencode cline agy claude codex); fi

# Everything the user sees. On a terminal: colours, a progress bar for each download and a spinner with the seconds
# so far for each slow step, so it never looks stuck. In a pipe or a log: the same lines, plain.
tty=0; [ -t 1 ] && [ -t 2 ] && [ "${TERM:-dumb}" != dumb ] && tty=1
if [ $tty = 1 ] && [ -z "${NO_COLOR:-}" ]; then B=$'\033[1m' D=$'\033[2m' G=$'\033[32m' Y=$'\033[33m' R=$'\033[31m' N=$'\033[0m'
else B='' D='' G='' Y='' R='' N=''
fi
case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in *[Uu][Tt][Ff]-8* | *[Uu][Tt][Ff]8*) OK=✓ ;; *) OK=ok ;; esac
start=$SECONDS

say() { printf '%s==>%s %s\n' "$B" "$N" "$*"; }
info() { printf '    %s\n' "$*"; }
ok() { printf '    %s%s%s %s\n' "$G" "$OK" "$N" "$*"; }
warn() { printf '%swarning:%s %s\n' "$Y" "$N" "$*" >&2; }
die() { printf '%serror:%s %s\n' "$R" "$N" "$*" >&2; exit 1; }
# short <path>: the path as the user would type it (~/.local/bin).
short() { case "$1" in "$HOME"/*) printf '~%s' "${1#"$HOME"}" ;; *) printf '%s' "$1" ;; esac; }
# step <title>: heading of the next tool, numbered: [2/4] opencode
step_n=0
step() { step_n=$((step_n + 1)); printf '\n%s[%d/%d] %s%s\n' "$B" "$step_n" "${#tools[@]}" "$*" "$N"; }

# spin <message> <command...>: run the command while showing the message, a spinner and the seconds so far.
# Its output goes to $tmp/out; the caller shows it if the command fails (see fail).
spin() {
  local msg=$1 rc; shift
  if [ $tty = 0 ]; then
    info "$msg..."
    "$@" >"$tmp/out" 2>&1 </dev/null && return
    rc=$?; echo "(exit status $rc)" >>"$tmp/out"; return $rc
  fi
  "$@" >"$tmp/out" 2>&1 </dev/null &
  local pid=$! i=0 t0=$SECONDS frames='|/-\'
  while kill -0 "$pid" 2>/dev/null; do
    printf '\r    %s%s%s %s %s(%ds)%s ' "$B" "${frames:i++%4:1}" "$N" "$msg" "$D" $((SECONDS - t0)) "$N"
    sleep 0.2
  done
  printf '\r\033[K'
  wait "$pid" && return
  rc=$?; echo "(exit status $rc)" >>"$tmp/out"; return $rc
}
# fail <message>: show what the last spin command printed, then stop.
fail() { sed 's/^/    | /' "$tmp/out" >&2 || true; die "$*"; }

# get <url> <file>: download, with curl's progress bar on a terminal.
get() {
  if [ $tty = 1 ]; then curl -fL --retry 3 --progress-bar -o "$2" "$1"
  else curl -fsSL --retry 3 -o "$2" "$1"
  fi
}
# asset_mb <releases json> <tag> <asset>: " (48 MB)", or nothing if the size isn't there.
asset_mb() {
  awk -v tag="\"$2\"" -v name="\"$3\"" '
    /"tag_name":/ { rel = index($0, tag) > 0 }
    rel && /"name":/ && index($0, name) { want = 1 }
    want && /"size":/ { gsub(/[^0-9]/, ""); printf " (%.0f MB)", $0 / 1048576; exit }' "$1" 2>/dev/null || true
}

is_musl() { [ -f /lib/libc.musl-x86_64.so.1 ] || { ldd /bin/ls 2>&1 || true; } | grep -q musl; }

# Install packages with whichever package manager this distro has. <pacman names> <apt names> <dnf names>
# <zypper names> <apk names>: each one argument, the names in it separated by spaces.
pkg_install() {
  local su=""
  [ "$(id -u)" = 0 ] || { command -v sudo >/dev/null && su=sudo; }
  if command -v pacman >/dev/null; then
    # A stale package database names versions the mirrors have already deleted (404s). pacman still
    # succeeds if one mirror has the file, so hide that noise; if none has it, sync and upgrade
    # (Arch doesn't support -Sy without -u: a partial upgrade can break the system).
    $su pacman -S --needed --noconfirm $1 2>/dev/null || {
      info "pacman's package database is out of date; running a full system upgrade (pacman -Syu) to get $1"
      $su pacman -Syu --needed --noconfirm $1
    }
  elif command -v apt-get >/dev/null; then $su apt-get update && $su apt-get install -y $2
  elif command -v dnf >/dev/null; then $su dnf install -y $3
  elif command -v zypper >/dev/null; then $su zypper --non-interactive install $4
  elif command -v apk >/dev/null; then $su apk add --no-cache $5
  else return 1
  fi
}

# On musl systems only opencode (musl build), claude (upstream musl build) and codex (upstream musl package)
# are supported. The other tools here are glibc-only, and gcompat cannot run them: on Alpine 3.22 it rejects
# symbols the Bun runtime needs, and even with a shim providing those, the runtime's spawned server process
# crashes while plain commands work. Naming a glibc-only tool on musl is an error; the default set skips them.
musl_gate() {
  is_musl || return 0
  local kept=() skipped=() t
  for t in "${tools[@]}"; do
    case "$t" in opencode|claude|codex) kept+=("$t") ;; *) skipped+=("$t") ;; esac
  done
  [ ${#skipped[@]} -eq 0 ] && return 0
  [ $explicit = 1 ] && die "no musl build for: ${skipped[*]} (glibc-only builds; gcompat cannot run them). On musl, choose from: opencode claude codex"
  warn "skipping ${skipped[*]} on this musl-based system (glibc-only builds); installing ${kept[*]}"
  tools=("${kept[@]}")
}

[ "$(uname -s)" = Linux ] || die "this installer is for Linux"
[ "$(uname -m)" = x86_64 ] || die "needs a 64-bit x86 CPU and a 64-bit (amd64) Linux; found $(uname -m)"
command -v curl >/dev/null || die "install curl first (Arch: sudo pacman -S curl; Debian/Ubuntu: sudo apt-get install curl; Alpine: apk add curl)"
command -v tar >/dev/null || die "install tar first"

flags=$(grep -m1 '^flags' /proc/cpuinfo || true)
model=$(grep -m1 '^model name' /proc/cpuinfo | cut -d: -f2- | sed 's/^ *//' || true)
missing=""
for f in ssse3 sse4_1 sse4_2 popcnt avx avx2; do grep -qw "$f" <<<"$flags" || missing="$missing $f"; done
for i in "${!tools[@]}"; do
  case "${tools[$i]}" in
    antigravity) tools[i]=agy ;;
    claude-code) tools[i]=claude ;;
    codex-cli) tools[i]=codex ;;
    tailwind) tools[i]=tailwindcss ;;
    mongo | mongod) tools[i]=mongodb ;;
    bun | opencode | cline | agy | claude | codex | tailwindcss | mongodb) ;;
    *) die "unknown tool '${tools[$i]}' (choose from: bun opencode cline agy claude codex tailwindcss mongodb)" ;;
  esac
done
say "Installing old-CPU builds of: ${tools[*]}"
info "CPU:        ${model:-unknown}"
info "CPU lacks: ${missing:- nothing relevant (the official builds would work here too)}"
info "into:       $(short "$BIN")"
grep -qw cx16 <<<"$flags" || warn "this CPU has no CMPXCHG16B; the legacy builds need it (every Core 2 / Athlon 64 X2 has it)"

mkdir -p "$BIN" "$SHARE"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Newest release whose tag starts with $1 (the API lists releases newest first).
# The list is fetched once (prepare) and shared by every tool.
latest_tag() {
  grep -o "\"tag_name\": *\"$1[^\"]*\"" "$tmp/releases.json" | head -1 | cut -d'"' -f4
}

# fetch <tag> <asset> <sums asset>: download into $tmp and check its sha256 against the release's sums file.
fetch() {
  local base="https://github.com/$REPO/releases/download/$1"
  info "downloading $2$(asset_mb "$tmp/releases.json" "$1" "$2")"
  get "$base/$2" "$tmp/$2" || die "could not download $2; check the connection and run this again"
  if curl -fsSL -o "$tmp/$3" "$base/$3" 2>/dev/null; then
    (cd "$tmp" && grep " $2\$" "$3" | sha256sum -c - >/dev/null) || die "checksum mismatch for $2; run this again"
    ok "downloaded, checksum verified"
  else
    ok "downloaded"
  fi
}
# started <tool> <command...>: start the installed tool once, which proves it runs on this CPU, and note its version
# for the summary at the end.
installed=()
started() {
  local t=$1; shift
  spin "starting $t once to check it runs on this CPU" "$@" || fail "$t was installed but did not start"
  local v; v=$(grep -m1 . "$tmp/out" || true)
  ok "$t works${v:+: $v}"
  installed+=("$(printf '%-9s %s' "$t" "$v")")
}

# Each tool has a download_<tool> (run for all tools at once, see below) and an install_<tool> that uses the file.
download_bun() {
  local tag; tag=$(latest_tag bun-v) || true
  [ -n "$tag" ] || die "no legacy bun release found in $REPO"
  step "bun  ${D}$tag$N"
  fetch "$tag" bun-linux-x64-legacy.tgz SHA256SUMS
}
install_bun() {
  spin "unpacking" tar -xzf "$tmp/bun-linux-x64-legacy.tgz" -C "$tmp" || fail "could not unpack bun"
  install -m755 "$tmp/package/bin/bun" "$BIN/bun"
  ln -sf bun "$BIN/bunx"
  ok "installed $(short "$BIN/bun") and bunx"
  started bun "$BIN/bun" --version
}

download_opencode() {
  local tag asset=opencode-linux-x64-legacy.tar.gz; tag=$(latest_tag opencode-v) || true
  [ -n "$tag" ] || die "no legacy opencode release found in $REPO"
  is_musl && asset=opencode-linux-x64-musl-legacy.tar.gz
  step "opencode  ${D}$tag$N"
  fetch "$tag" "$asset" opencode-SHA256SUMS
}
install_opencode() {
  local asset=opencode-linux-x64-legacy.tar.gz
  is_musl && asset=opencode-linux-x64-musl-legacy.tar.gz
  spin "unpacking" tar -xzf "$tmp/$asset" -C "$tmp" || fail "could not unpack opencode"
  # The musl build links the C++ runtime dynamically, which a fresh Alpine doesn't have.
  if is_musl && { [ ! -e /usr/lib/libstdc++.so.6 ] || [ ! -e /usr/lib/libgcc_s.so.1 ]; }; then
    spin "installing libstdc++ and libgcc" pkg_install "" "" "" "" "libstdc++ libgcc" ||
      fail "opencode needs libstdc++ and libgcc; install them (Alpine: apk add libstdc++ libgcc) and run this again"
  fi
  install -m755 "$tmp/opencode" "$BIN/opencode"
  ok "installed $(short "$BIN/opencode")"
  started opencode "$BIN/opencode" --version
}

download_cline() {
  local tag; tag=$(latest_tag cline-v) || true
  [ -n "$tag" ] || die "no legacy cline release found in $REPO"
  step "cline  ${D}$tag$N"
  fetch "$tag" cline-linux-x64-legacy.tar.gz cline-SHA256SUMS
}
install_cline() {
  rm -rf "$SHARE/cline" && mkdir -p "$SHARE/cline"
  spin "unpacking" tar -xzf "$tmp/cline-linux-x64-legacy.tar.gz" -C "$SHARE/cline" || fail "could not unpack cline"
  ln -sf "$SHARE/cline/cli-linux-x64/bin/cline" "$BIN/cline"
  ok "installed $(short "$BIN/cline")"
  started cline "$BIN/cline" --version
}

# The Tailwind CSS standalone CLI: one file, named tailwindcss-linux-x64 like the official one it replaces.
download_tailwindcss() {
  local tag; tag=$(latest_tag tailwindcss-v) || true
  [ -n "$tag" ] || die "no legacy tailwindcss release found in $REPO"
  step "tailwindcss  ${D}$tag$N"
  fetch "$tag" tailwindcss-linux-x64-legacy.tar.gz tailwindcss-SHA256SUMS
}
install_tailwindcss() {
  spin "unpacking" tar -xzf "$tmp/tailwindcss-linux-x64-legacy.tar.gz" -C "$tmp" || fail "could not unpack tailwindcss"
  install -m755 "$tmp/tailwindcss-linux-x64" "$BIN/tailwindcss"
  rm -f "$tmp/tailwindcss-linux-x64" "$tmp/tailwindcss-linux-x64-legacy.tar.gz"
  ok "installed $(short "$BIN/tailwindcss")"
  # It has no --version; the first line of its help is "≈ tailwindcss v4.3.5" (coloured, unless NO_COLOR is set).
  started tailwindcss env NO_COLOR=1 "$BIN/tailwindcss" --help
}

# The MongoDB server: mongod and mongos, with MongoDB's license files beside them. They use the system's C library
# (glibc 2.39 or newer: Ubuntu 24.04, Debian 13, Fedora 40, Arch), libcurl, OpenSSL 3 and liblzma.
download_mongodb() {
  local tag glibc; tag=$(latest_tag mongodb-v) || true
  [ -n "$tag" ] || die "no legacy mongodb release found in $REPO"
  step "mongodb  ${D}$tag$N"
  glibc=$(getconf GNU_LIBC_VERSION 2>/dev/null | awk '{print $2}') || true
  case "$glibc" in
    "")
      if is_musl; then
        die "MongoDB needs glibc 2.39 or newer (Ubuntu 24.04, Debian 13, Fedora 40, Arch); this musl-based system cannot run this glibc-linked build"
      fi
      die "MongoDB needs the GNU C library (glibc) 2.39 or newer; this system uses another C library"
      ;;
    2.[0-9] | 2.[0-2][0-9] | 2.3[0-8]) die "MongoDB needs glibc 2.39 or newer (Ubuntu 24.04, Debian 13, Fedora 40, Arch); this system has $glibc" ;;
  esac
  fetch "$tag" mongodb-linux-x64-legacy.tar.gz mongodb-SHA256SUMS
}
install_mongodb() {
  local dir=$SHARE/mongodb lost
  rm -rf "$dir" && mkdir -p "$dir"
  spin "unpacking" tar -xzf "$tmp/mongodb-linux-x64-legacy.tar.gz" -C "$dir" --strip-components=1 || fail "could not unpack mongodb"
  rm -f "$tmp/mongodb-linux-x64-legacy.tar.gz"
  ln -sf "$dir/bin/mongod" "$BIN/mongod"
  ln -sf "$dir/bin/mongos" "$BIN/mongos"
  ok "installed $(short "$BIN/mongod") and mongos"
  lost=$(ldd "$dir/bin/mongod" 2>/dev/null | awk '/not found/ {print $1}' | tr '\n' ' ')
  if [ -n "$lost" ]; then
    info "mongod needs system libraries that are missing: $lost"
    info "installing them with your package manager (sudo may ask for your password)"
    pkg_install "curl openssl xz gcc-libs" "libcurl4 libssl3 liblzma5 libatomic1" "libcurl openssl-libs xz-libs libatomic" "libcurl4 libopenssl3 liblzma5 libatomic1" "curl openssl xz-libs libgcc gcompat" ||
      warn "could not install them; install libcurl, OpenSSL 3, liblzma and libatomic with your package manager"
  fi
  started mongod "$BIN/mongod" --version
  info "start a server with:  mkdir -p ~/mongodb-data && mongod --dbpath ~/mongodb-data"
  info "the shell (mongosh) is a separate download from MongoDB"
}

# The tools shipped as official binaries (Antigravity CLI, Claude Code, OpenAI Codex CLI): if the official binary
# runs here, it is used directly; if it dies with an illegal instruction, it is run through QEMU's user-mode
# emulator, which provides the missing instructions in software. The binaries are the official, unmodified ones.
# (Codex CLI is open source, but its official package currently runs on old CPUs at full speed; the QEMU fallback
# guards against a future release regressing.)

# probe_rc <cmd...>: run it with no output and print its exit status (132 = SIGILL). On old CPUs the official binary
# is expected to crash here, and bash reports a crashed child ("Illegal instruction (core dumped)") on its own
# stderr, sometimes only after the command's redirections are gone. Run it in a subshell whose stderr is /dev/null
# for good: the report goes there, and the subshell itself exits normally, so this shell has nothing to report.
# LEGACY_FORCE_QEMU=1 answers 132 without running it: the tests use that to take the QEMU path on a modern CPU.
probe_rc() {
  if [ -n "${LEGACY_FORCE_QEMU:-}" ]; then echo 132; return; fi
  (exec 2>/dev/null; "$@" >/dev/null </dev/null && echo 0 || echo $?)
}

# ensure_qemu: install QEMU's user-mode emulator if it is not here yet.
ensure_qemu() {
  command -v qemu-x86_64 >/dev/null && return
  info "installing QEMU with your package manager (sudo may ask for your password)"
  pkg_install qemu-user qemu-user qemu-user qemu-linux-user qemu-x86_64 ||
    die "could not install QEMU; install your distro's qemu-user package (it provides qemu-x86_64) and run this again"
  ok "QEMU installed"
}

# official <name> <binary> [VAR=value...]: make $BIN/<name> run the official binary: a link to it if it starts on
# this CPU, else a script that runs it through QEMU with those settings. Then start it once.
official() {
  local name=$1 bin=$2 rc v; shift 2
  rc=$(probe_rc "$bin" --version)
  rm -f "$BIN/$name" # it may be a link: writing the script below would go through it, into another program
  if [ "$rc" -eq 0 ]; then
    ln -s "$bin" "$BIN/$name"
    ok "installed $(short "$BIN/$name"); the official build runs natively on this CPU"
    v=$("$BIN/$name" --version 2>/dev/null | grep -m1 . || true)
    installed+=("$(printf '%-9s %s' "$name" "$v")")
    return
  fi
  # 132 = SIGILL, the expected result on old CPUs; anything else is unusual, so show it.
  if [ "$rc" -eq 132 ]; then info "$name will run through QEMU (normal on this CPU: the official build needs SSE4.1/SSE4.2)"
  else info "$name did not start natively (exit $rc); setting it up to run through QEMU"
  fi
  ensure_qemu
  {
    echo '#!/bin/sh'
    echo "# $name through QEMU: the official binary needs SSE4.1/SSE4.2/POPCNT, which this CPU lacks."
    for v in "$@"; do echo "export $v"; done
    echo "exec qemu-x86_64 -cpu max \"$bin\" \"\$@\""
  } >"$BIN/$name"
  chmod +x "$BIN/$name"
  ok "installed $(short "$BIN/$name") (through QEMU; expect it to be slower than the others)"
  spin "starting $name once through QEMU (this one can take a minute)" "$BIN/$name" --version ||
    fail "$name did not start even under QEMU; please open an issue at https://github.com/$REPO"
  v=$(grep -m1 . "$tmp/out" || true)
  ok "$name works${v:+: $v}"
  installed+=("$(printf '%-9s %s' "$name" "$v")")
}

download_agy() {
  local ver
  step "agy  ${D}Antigravity CLI, official build$N"
  spin "looking up the newest Antigravity CLI" curl -fsSL --retry 3 -o "$tmp/agy.json" \
    "https://api.github.com/repos/google-antigravity/antigravity-cli/releases/latest" ||
    spin "looking up the newest Antigravity CLI another way" feed_tags google-antigravity/antigravity-cli "$tmp/agy.json" ||
    fail "could not find the latest Antigravity CLI release; check the connection and run this again"
  ver=$(grep -o '"tag_name": *"[^"]*"' "$tmp/agy.json" | head -1 | cut -d'"' -f4)
  [ -n "$ver" ] || die "could not find the latest Antigravity CLI release"
  info "downloading agy_cli_linux_x64.tar.gz $ver$(asset_mb "$tmp/agy.json" "$ver" agy_cli_linux_x64.tar.gz)"
  get "https://github.com/google-antigravity/antigravity-cli/releases/download/$ver/agy_cli_linux_x64.tar.gz" \
    "$tmp/agy.tar.gz" || die "could not download the Antigravity CLI; check the connection and run this again"
  ok "downloaded"
}
install_agy() {
  local dir=$SHARE/agy
  rm -rf "$dir" && mkdir -p "$dir"
  spin "unpacking" tar -xzf "$tmp/agy.tar.gz" -C "$dir" || fail "could not unpack the Antigravity CLI"
  [ -x "$dir/antigravity" ] || die "unexpected Antigravity archive layout"
  [ -e "$BIN/agy" ] && [ ! -e "$BIN/agy.official-backup" ] && mv "$BIN/agy" "$BIN/agy.official-backup"
  official agy "$dir/antigravity"
}

# Claude Code: the official binary from Anthropic's download server (the one https://claude.ai/install.sh fetches),
# checked against the sha256 in that release's manifest.
CLAUDE_URL=https://downloads.claude.ai/claude-code-releases
download_claude() {
  local ver platform=linux-x64 flat sum size
  step "claude  ${D}Claude Code, official build$N"
  # Same test as the official installer: a musl system (Alpine, Void musl) needs the musl build.
  if is_musl; then platform=linux-x64-musl; fi
  spin "looking up the newest Claude Code" curl -fsSL --retry 3 -o "$tmp/claude.ver" "$CLAUDE_URL/latest" ||
    fail "could not reach downloads.claude.ai (it is not available in every country: https://www.anthropic.com/supported-countries)"
  ver=$(head -c 40 "$tmp/claude.ver" | tr -d '[:space:]')
  case "$ver" in [0-9]*.[0-9]*.[0-9]*) ;; *) die "downloads.claude.ai did not answer with a version" ;; esac
  curl -fsSL --retry 3 -o "$tmp/claude.json" "$CLAUDE_URL/$ver/manifest.json" || die "could not download the Claude Code $ver manifest"
  flat=$(tr -d ' \n\r\t' <"$tmp/claude.json")
  sum=$(sed -n 's/.*"'"$platform"'":{[^{}]*"checksum":"\([a-f0-9]\{64\}\)".*/\1/p' <<<"$flat")
  size=$(sed -n 's/.*"'"$platform"'":{[^{}]*"size":\([0-9]*\).*/\1/p' <<<"$flat")
  [ -n "$sum" ] || die "Claude Code $ver has no $platform build in its manifest"
  info "downloading claude $ver${size:+ ($((size / 1048576)) MB)}"
  get "$CLAUDE_URL/$ver/$platform/claude" "$tmp/claude" || die "could not download Claude Code; check the connection and run this again"
  echo "$sum  $tmp/claude" | sha256sum -c - >/dev/null || die "checksum mismatch for Claude Code $ver; run this again"
  ok "downloaded, checksum verified"
}
install_claude() {
  local dir=$SHARE/claude
  rm -rf "$dir" && mkdir -p "$dir"
  install -m755 "$tmp/claude" "$dir/claude"
  rm -f "$tmp/claude"
  # Settings for the QEMU case only (official ignores them when the binary runs natively):
  # - Claude Code searches files with the ripgrep inside its own binary, which it starts as a separate program:
  #   that copy would run outside QEMU and crash. USE_BUILTIN_RIPGREP=0 makes it use the system's rg.
  # - Its updater would replace this script with a link to the new official binary, which crashes here.
  #   Run this installer again to update.
  official claude "$dir/claude" USE_BUILTIN_RIPGREP=0 DISABLE_AUTOUPDATER=1
  if [ ! -L "$BIN/claude" ] && ! command -v rg >/dev/null; then
    info "installing ripgrep, which Claude Code searches files with (sudo may ask for your password)"
    if pkg_install ripgrep ripgrep ripgrep ripgrep ripgrep; then ok "ripgrep installed"
    else warn "could not install ripgrep; install your distro's ripgrep package, or Claude Code cannot search files"
    fi
  fi
}

# probe_codex <binary>: print 0 if the binary starts on this CPU, else its exit status (132 = SIGILL).
# `codex --version` alone is not enough: it exits before OpenSSL is initialised, and that is where 0.176/0.177
# crashed on CPUs without AVX -- so, like upstream's own release smoke test, run `codex exec` in an empty
# CODEX_HOME: reaching the expected "Not logged in" (exit 1) proves startup got through OpenSSL initialisation.
# LEGACY_FORCE_QEMU=1 answers 132 without running it: the tests use that to take the QEMU path on a modern CPU.
probe_codex() {
  if [ -n "${LEGACY_FORCE_QEMU:-}" ]; then echo 132; return; fi
  local home=$tmp/codex-probe-home rc=0
  mkdir -p "$home"
  ( exec 2>/dev/null
    if command -v timeout >/dev/null; then
      CODEX_HOME=$home timeout 180 "$1" -c check_for_update_on_startup=false -c features.daemon_auto_start=false \
        exec --skip-git-repo-check smoke >"$tmp/codex-probe.out" 2>&1 </dev/null
    else
      CODEX_HOME=$home "$1" -c check_for_update_on_startup=false -c features.daemon_auto_start=false \
        exec --skip-git-repo-check smoke >"$tmp/codex-probe.out" 2>&1 </dev/null
    fi ) || rc=$?
  if [ $rc -eq 1 ] && grep -qi 'not logged in' "$tmp/codex-probe.out"; then echo 0; else echo $rc; fi
}

# Codex CLI: the official package from openai/codex (the same codex-package archive its own installer fetches),
# checked against the SHA-256 sums file of that release. The whole package layout is kept: Codex looks for its
# bundled ripgrep, bubblewrap and helper programs next to bin/codex.
download_codex() {
  local tag= asset=codex-package-x86_64-unknown-linux-musl.tar.gz mb=
  step "codex  ${D}OpenAI Codex CLI, official build$N"
  if spin "looking up the newest Codex CLI release" curl -fsSL --retry 3 ${auth[@]+"${auth[@]}"} \
    -o "$tmp/codex-release.json" "https://api.github.com/repos/openai/codex/releases/latest"; then
    tag=$(grep -o '"tag_name": *"[^"]*"' "$tmp/codex-release.json" | head -1 | cut -d'"' -f4)
    grep -Eq '^rust-v[0-9]+\.[0-9]+\.[0-9]+$' <<<"$tag" || tag=
  fi
  if [ -z "$tag" ]; then
    rm -f "$tmp/codex-release.json"
    spin "looking up the newest Codex CLI release another way" curl -fsSL --retry 3 \
      -o "$tmp/codex-release.atom" "https://github.com/openai/codex/releases.atom" ||
      fail "could not find the latest Codex CLI release; check the connection and run this again"
    tag=$(grep -o '/releases/tag/[^"]*' "$tmp/codex-release.atom" | sed 's|.*/||' |
      grep -E '^rust-v[0-9]+\.[0-9]+\.[0-9]+$' | head -1 || true)
    if [ -z "$tag" ] && command -v git >/dev/null; then
      # The atom feed's first page is flooded with alpha pre-releases upstream (no stable in it any more);
      # list the tags directly and take the newest stable rust-vX.Y.Z.
      info "looking up the newest stable Codex release from the git tags..."
      local ver
      ver=$(git ls-remote --tags https://github.com/openai/codex 'refs/tags/rust-v*' 2>/dev/null |
        sed 's|.*/||; s/\^{}.*//; s/^rust-v//' | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' |
        awk -F. '{ printf "%06d.%06d.%06d %s\n", $1, $2, $3, $0 }' | sort | tail -1 | awk '{print $2}') || true
      [ -n "$ver" ] && tag=rust-v$ver
    fi
    [ -n "$tag" ] || die "could not find the latest stable Codex CLI release"
  fi
  if [ -s "$tmp/codex-release.json" ]; then mb=$(asset_mb "$tmp/codex-release.json" "$tag" "$asset"); fi
  info "downloading $asset  $tag$mb"
  get "https://github.com/openai/codex/releases/download/$tag/$asset" "$tmp/$asset" ||
    die "could not download the Codex CLI package; check the connection and run this again"
  curl -fsSL --retry 3 -o "$tmp/codex-package_SHA256SUMS" \
    "https://github.com/openai/codex/releases/download/$tag/codex-package_SHA256SUMS" ||
    die "could not download the Codex CLI checksums"
  (cd "$tmp" && grep " $asset\$" codex-package_SHA256SUMS | sha256sum -c - >/dev/null) ||
    die "checksum mismatch for $asset; run this again"
  ok "downloaded, checksum verified"
}

# disable_codex_updates: turn off the app-server daemon's automatic updater in Codex's settings file, keeping every
# other field (Codex preserves unknown fields when it rewrites the file itself). python3 or jq does the JSON when
# present; the awk fallback is a small JSON scanner so even a minimal system keeps the user's settings.
disable_codex_updates() {
  local file=${CODEX_HOME:-$HOME/.codex}/app-server-daemon/settings.json mode=
  mkdir -p "$(dirname "$file")" || return 1
  if [ ! -e "$file" ] || [ ! -s "$file" ] || [ -z "$(tr -d '[:space:]' < "$file" 2>/dev/null)" ]; then
    printf '{\n  "updater": {\n    "autoUpdateEnabled": false\n  }\n}\n' > "$file" || return 1
    return 0
  fi
  mode=$(stat -c %a "$file" 2>/dev/null || true)
  if command -v python3 >/dev/null 2>&1; then
    if python3 - "$file" <<'PY' 2>/dev/null
import json, os, sys
path = sys.argv[1]
with open(path, encoding="utf-8") as f:
    text = f.read()
mode = os.stat(path).st_mode & 0o777
data = json.loads(text) if text.strip() else {}
if not isinstance(data, dict):
    raise SystemExit("settings.json is not a JSON object")
if not isinstance(data.get("updater"), dict):
    data["updater"] = {}
data["updater"]["autoUpdateEnabled"] = False
tmp = path + ".tmp"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
os.chmod(tmp, mode)
os.replace(tmp, path)
PY
    then return 0; fi
    rm -f "$file.tmp"
    warn "could not update $file; set updater.autoUpdateEnabled to false in it"
    return 1
  fi
  if command -v jq >/dev/null 2>&1; then
    if jq -e 'type == "object"' "$file" >/dev/null 2>&1 &&
      jq '.updater = ((.updater | if type == "object" then . else {} end) | .autoUpdateEnabled = false)' \
        "$file" >"$file.tmp" 2>/dev/null; then
      [ -z "$mode" ] || chmod "$mode" "$file.tmp" 2>/dev/null || true
      mv "$file.tmp" "$file" && return 0
    fi
    rm -f "$file.tmp"
    warn "could not update $file; set updater.autoUpdateEnabled to false in it"
    return 1
  fi
  if awk '
    function skip_ws(p) {
      while (p <= n && substr(s, p, 1) ~ /[[:space:]]/) p++
      return p
    }
    function skip_string(p,   c) {
      p++
      while (p <= n) {
        c = substr(s, p, 1)
        if (c == "\\") { p += 2; continue }
        if (c == "\"") return p + 1
        p++
      }
      return 0
    }
    function skip_value(p,   c, d) {
      p = skip_ws(p)
      c = substr(s, p, 1)
      if (c == "\"") return skip_string(p)
      if (c == "{" || c == "[") {
        d = 0
        while (p <= n) {
          c = substr(s, p, 1)
          if (c == "\"") { p = skip_string(p); if (!p) return 0; continue }
          if (c == "{" || c == "[") d++
          else if (c == "}" || c == "]") { d--; if (d == 0) return p + 1 }
          p++
        }
        return 0
      }
      while (p <= n) {
        c = substr(s, p, 1)
        if (c == "," || c == "}" || c == "]" || c ~ /[[:space:]]/) break
        p++
      }
      return p
    }
    function bad(msg) { print msg > "/dev/stderr"; exit 1 }
    { s = s $0 "\n" }
    END {
      n = length(s)
      i = skip_ws(1)
      if (substr(s, i, 1) != "{") bad("settings.json is not a JSON object")
      i = skip_ws(i + 1)
      if (i > n) bad("settings.json is not valid JSON")
      top_close = 0
      members = 0
      upd_found = 0
      if (substr(s, i, 1) == "}") {
        top_close = i
      } else {
        while (1) {
          if (substr(s, i, 1) != "\"") bad("settings.json is not valid JSON")
          ks = i
          ke = skip_string(ks)
          if (!ke) bad("settings.json is not valid JSON")
          key = substr(s, ks, ke - ks)
          i = skip_ws(ke)
          if (substr(s, i, 1) != ":") bad("settings.json is not valid JSON")
          i = skip_ws(i + 1)
          vs = i
          ve = skip_value(vs)
          if (!ve) bad("settings.json is not valid JSON")
          members++
          if (key == "\"updater\"") { upd_found = 1; upd_start = vs; upd_end = ve }
          i = skip_ws(ve)
          c = substr(s, i, 1)
          if (c == ",") { i = skip_ws(i + 1); continue }
          if (c == "}") { top_close = i; break }
          bad("settings.json is not valid JSON")
        }
      }
      if (!top_close || skip_ws(top_close + 1) <= n) bad("settings.json is not valid JSON")
      if (!upd_found) {
        ins = "\n  \"updater\": {\n    \"autoUpdateEnabled\": false\n  }\n"
        if (members > 0) out = substr(s, 1, top_close - 1) "," ins substr(s, top_close)
        else out = substr(s, 1, top_close - 1) ins substr(s, top_close)
        printf "%s", out
        exit 0
      }
      if (substr(s, upd_start, 1) != "{") {
        printf "%s", substr(s, 1, upd_start - 1) "{\"autoUpdateEnabled\": false}" substr(s, upd_end)
        exit 0
      }
      j = skip_ws(upd_start + 1)
      count = 0
      obj_members = 0
      if (substr(s, j, 1) != "}") {
        while (1) {
          if (substr(s, j, 1) != "\"") bad("settings.json is not valid JSON")
          ks = j
          ke = skip_string(ks)
          if (!ke) bad("settings.json is not valid JSON")
          ikey = substr(s, ks, ke - ks)
          j = skip_ws(ke)
          if (substr(s, j, 1) != ":") bad("settings.json is not valid JSON")
          j = skip_ws(j + 1)
          vs = j
          ve = skip_value(vs)
          if (!ve) bad("settings.json is not valid JSON")
          obj_members++
          if (ikey == "\"autoUpdateEnabled\"") { count++; auto_s[count] = vs; auto_e[count] = ve }
          j = skip_ws(ve)
          c = substr(s, j, 1)
          if (c == ",") { j = skip_ws(j + 1); continue }
          if (c == "}") break
          bad("settings.json is not valid JSON")
        }
      }
      if (count > 0) {
        out = ""
        pos = 1
        for (k = 1; k <= count; k++) {
          out = out substr(s, pos, auto_s[k] - pos) "false"
          pos = auto_e[k]
        }
        printf "%s", out substr(s, pos)
        exit 0
      }
      ins = "\"autoUpdateEnabled\": false"
      if (obj_members > 0) ins = ins ","
      printf "%s", substr(s, 1, upd_start) ins substr(s, upd_start + 1)
    }
  ' "$file" >"$file.tmp" 2>/dev/null; then
    [ -z "$mode" ] || chmod "$mode" "$file.tmp" 2>/dev/null || true
    mv "$file.tmp" "$file" && return 0
  fi
  rm -f "$file.tmp"
  warn "could not update $file; set updater.autoUpdateEnabled to false in it"
  return 1
}
install_codex() {
  local dir=$SHARE/codex rc v qemu=0 updates_off=0
  rm -rf "$dir" && mkdir -p "$dir"
  spin "unpacking" tar -xzf "$tmp/codex-package-x86_64-unknown-linux-musl.tar.gz" -C "$dir" ||
    fail "could not unpack the Codex CLI"
  rm -f "$tmp/codex-package-x86_64-unknown-linux-musl.tar.gz" "$tmp/codex-package_SHA256SUMS" \
    "$tmp/codex-release.json" "$tmp/codex-release.atom"
  [ -x "$dir/bin/codex" ] || die "unexpected Codex package layout"
  if disable_codex_updates; then updates_off=1
  else
    updates_off=0
    warn "could not turn off Codex's background daemon auto-update (see above); the startup update check is still off"
  fi
  rc=$(probe_codex "$dir/bin/codex")
  rm -f "$BIN/codex" # it may be a link: writing the script below would go through it, into another program
  if [ "$rc" -eq 0 ]; then
    {
      echo '#!/bin/sh'
      echo "# Codex: the official package, with startup update checks and background daemon auto-start off."
      echo "exec \"$dir/bin/codex\" -c check_for_update_on_startup=false -c features.daemon_auto_start=false \"\$@\""
    } >"$BIN/codex"
    ok "installed $(short "$BIN/codex"); the official build runs natively on this CPU"
  else
    # 132 = SIGILL, the expected result on old CPUs; anything else is unusual, so show it.
    if [ "$rc" -eq 132 ]; then info "codex will run through QEMU (normal on this CPU: the official build needs newer instructions)"
    else
      info "codex did not start natively (exit $rc); setting it up to run through QEMU. Its startup check said:"
      sed 's/^/    | /' "$tmp/codex-probe.out" 2>/dev/null | tail -5 || true
    fi
    ensure_qemu
    {
      echo '#!/bin/sh'
      echo "# Codex through QEMU: the official package needs instructions this CPU lacks; its helpers are separate programs."
      echo "exec qemu-x86_64 -cpu max \"$dir/bin/codex\" -c check_for_update_on_startup=false -c features.daemon_auto_start=false \"\$@\""
    } >"$BIN/codex"
    ok "installed $(short "$BIN/codex") (through QEMU; expect it to be slower than the others)"
    qemu=1
  fi
  chmod +x "$BIN/codex"
  if [ "$qemu" = 1 ]; then
    spin "starting codex once through QEMU (this one can take a minute)" "$BIN/codex" --version ||
      fail "codex did not start even under QEMU; please open an issue at https://github.com/$REPO"
  else
    spin "starting codex once to check it runs on this CPU" "$BIN/codex" --version ||
      fail "codex did not start; please open an issue at https://github.com/$REPO"
  fi
  v=$(grep -m1 . "$tmp/out" || true)
  ok "codex works${v:+: $v}"
  installed+=("$(printf '%-9s %s' codex "$v")")
  [ "$updates_off" = 0 ] || info "Codex's own update checks and background daemon auto-update are off; run this installer again to update"
}

# GitHub limits anonymous API calls per address (shared addresses run out); a token in GITHUB_TOKEN lifts that.
auth=()
[ -z "${GITHUB_TOKEN:-}" ] || auth=(-H "Authorization: Bearer $GITHUB_TOKEN")
echo
# The release feed is the fallback: it is not counted against that limit (it has the tags, not the sizes).
feed_tags() {
  curl -fsSL --retry 3 "https://github.com/$1/releases.atom" | grep -o '/releases/tag/[^"]*' |
    sed 's|.*/|"tag_name": "|; s|$|"|' > "$2" && [ -s "$2" ]
}
musl_gate

case " ${tools[*]} " in *" bun "*|*" opencode "*|*" cline "*|*" tailwindcss "*|*" mongodb "*)
  spin "looking up the newest builds" curl -fsSL --retry 3 ${auth[@]+"${auth[@]}"} -o "$tmp/releases.json" \
    "https://api.github.com/repos/$REPO/releases?per_page=100" ||
    spin "looking up the newest builds another way" feed_tags "$REPO" "$tmp/releases.json" ||
    fail "could not list the releases of $REPO; check the connection and run this again"
  ok "found the newest builds" ;;
esac

# One tool at a time, so each has its own progress bar and a failure names the tool it belongs to.
for t in "${tools[@]}"; do
  "download_$t"
  "install_$t"
done

# Official installers put their own directory in front of PATH from ~/.bashrc (opencode: ~/.opencode/bin, Bun:
# ~/.bun/bin, npm: its global bin), so an earlier opencode/cline/bun would still win over these. Re-append one line
# at the very end of each shell rc file on every run: the last line to prepend wins.
marker='# legacy-cpu-agents: keep the old-CPU builds first on PATH'
echo
say "Making new terminals find these builds first"
for rc in "$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.profile"; do
  # .bashrc is always created, .zshrc only when the user has one. .profile too, plus on musl systems even when
  # missing: Alpine's default login shell (ash) reads ~/.profile, not ~/.bashrc.
  [ -f "$rc" ] || [ "$rc" = "$HOME/.bashrc" ] || { [ "$rc" = "$HOME/.profile" ] && is_musl; } || continue
  touch "$rc"
  # Drop our previous marker line and the export after it, then append them again.
  awk -v m="$marker" '$0 == m { skip = 1; next } skip { skip = 0; next } { print }' "$rc" >"$tmp/rc" && cat "$tmp/rc" >"$rc"
  printf '%s\nexport PATH="%s:$PATH"\n' "$marker" "$BIN" >>"$rc"
  ok "$(short "$rc") puts $(short "$BIN") first on PATH"
done
# fish (the default shell of some desktops, e.g. illogical-impulse on Arch) doesn't read ~/.bashrc: same idea in
# its config.fish, with fish's own command for putting a directory first.
fish_rc=${XDG_CONFIG_HOME:-$HOME/.config}/fish/config.fish
if command -v fish >/dev/null || [ -f "$fish_rc" ]; then
  mkdir -p "$(dirname "$fish_rc")"
  touch "$fish_rc"
  awk -v m="$marker" '$0 == m { skip = 1; next } skip { skip = 0; next } { print }' "$fish_rc" >"$tmp/rc" && cat "$tmp/rc" >"$fish_rc"
  printf '%s\nfish_add_path --move --prepend "%s"\n' "$marker" "$BIN" >>"$fish_rc"
  ok "$(short "$fish_rc") puts $(short "$BIN") first on PATH"
fi

# Every other copy of the installed tools that PATH can reach, and how to remove it.
removal_hint() { # <tool> <path>
  local real; real=$(readlink -f "$2" 2>/dev/null || echo "$2")
  case "$real" in
    */node_modules/*) case "$1" in opencode) echo "npm uninstall -g opencode-ai" ;; codex) echo "npm uninstall -g @openai/codex" ;; tailwindcss) echo "npm uninstall -g @tailwindcss/cli" ;; *) echo "npm uninstall -g $1" ;; esac ;;
    "$HOME/.opencode/"*) echo "rm -rf ~/.opencode   (and delete the ~/.opencode/bin PATH line in ~/.bashrc)" ;;
    "$HOME/.bun/bin/"*) [ "$1" = bun ] && echo "rm ~/.bun/bin/bun ~/.bun/bin/bunx" || echo "bun remove -g ${1/opencode/opencode-ai}" ;;
    "$HOME"/*) echo "rm '$2'" ;;
    *) echo "sudo rm '$2'" ;;
  esac
}
found=0
for t in "${tools[@]}"; do
  [ "$t" = agy ] || [ "$t" = claude ] && continue # official builds: installed elsewhere, they don't crash-shadow
  while IFS= read -r p; do
    [ -n "$p" ] && [ "$p" != "$BIN/$t" ] || continue
    [ $found = 1 ] || warn "older copies are still installed (they crash on this CPU). New terminals use the old-CPU builds anyway, but you can remove them:"
    found=1
    printf '    %-34s remove with: %s\n' "$p" "$(removal_hint "$t" "$p")" >&2
  done < <(type -ap "$t" 2>/dev/null | awk '!seen[$0]++')
done

took=$((SECONDS - start))
echo
say "${G}Done$N in $((took / 60))m $((took % 60))s. Installed in $(short "$BIN"):"
for line in "${installed[@]}"; do ok "$line"; done
echo
say "Next: open a ${B}NEW$N terminal, then run one of: ${tools[*]/mongodb/mongod}"
info "(to keep using this terminal instead:  hash -r; export PATH=\"$BIN:\$PATH\")"
info "Check which copy runs with:  which -a ${tools[*]/mongodb/mongod}"
