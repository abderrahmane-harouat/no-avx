#!/usr/bin/env bash
# Use the Tailwind CSS standalone CLI the way a project does, so that every native part it embeds runs: the class
# scanner (Oxide, Rust), Lightning CSS (--minify), the file watcher (--watch), and the bundled plugins and JS config
# loader on the Bun runtime.
#
#   tailwind-test.sh <tailwindcss binary> [command to run it with...]
#   tailwind-test.sh dist/tailwindcss-linux-x64 qemu-x86_64 -cpu Conroe
#
# LIMIT=<seconds> for each wait, default 300.
set -uo pipefail
bin=$(readlink -f "$1"); shift
tw=("$@" "$bin")
LIMIT=${LIMIT:-300}
failed=0
check() {   # check <what> <command...>
  local what=$1 rc=0; shift
  "$@" || rc=$?
  if [ $rc -eq 0 ]; then echo "PASS  $what"; else echo "FAIL  $what (exit $rc)"; failed=1; fi
}
# has <file> <text>: the built CSS contains the text.
has() { grep -qF -- "$2" "$1" || { echo "  $1 lacks: $2"; return 1; }; }

work=$(mktemp -d) && cd "$work" || exit 1
cat > input.css <<'EOF'
@import "tailwindcss";
@plugin "@tailwindcss/typography";
@plugin "@tailwindcss/forms";
@config "./tailwind.config.js";
@theme {
  --color-legacy: #c0ffee;
}
EOF
cat > tailwind.config.js <<'EOF'
const plugin = require('tailwindcss/plugin')
module.exports = {
  theme: { extend: { colors: { brand: '#123456' } } },
  plugins: [plugin(({ addUtilities }) => addUtilities({ '.from-config-plugin': { outline: '1px solid red' } }))],
}
EOF
cat > index.html <<'EOF'
<div class="flex md:grid-cols-3 text-brand bg-legacy prose form-input from-config-plugin hover:underline">x</div>
EOF

# NO_COLOR: it colours its output whenever CI is set, terminal or not.
check "--help" bash -c 'NO_COLOR=1 "$@" --help | grep -m1 "tailwindcss v[0-9]"' _ "${tw[@]}"

built() {   # built <file>: every source of classes reached the output
  has "$1" grid-cols-3 && has "$1" 123456 && has "$1" c0ffee && has "$1" .prose && has "$1" .form-input &&
    has "$1" from-config-plugin && has "$1" 'hover\:underline'
}
check "build" timeout -k 10 "$LIMIT" "${tw[@]}" -i input.css -o out.css
check "build: classes, theme, plugins and JS config are in the CSS" built out.css
check "build --minify (Lightning CSS)" timeout -k 10 "$LIMIT" "${tw[@]}" -i input.css -o min.css --minify
check "build --minify: same content" built min.css
check "build --minify: smaller" test "$(wc -c <min.css)" -lt "$(wc -c <out.css)"

# --watch=always keeps running without a terminal. A new file with a new class must reach the CSS.
watch() {
  local pid i ok=1
  "${tw[@]}" -i input.css -o watch.css --watch=always >watch.log 2>&1 &
  pid=$!
  for i in $(seq 1 "$LIMIT"); do
    grep -qsF grid-cols-3 watch.css && break
    kill -0 $pid 2>/dev/null || break
    sleep 1
  done
  if grep -qsF grid-cols-3 watch.css; then
    sleep 3
    echo '<p class="tracking-widest">y</p>' > extra.html
    for i in $(seq 1 "$LIMIT"); do
      grep -qsF tracking-widest watch.css && { ok=0; break; }
      kill -0 $pid 2>/dev/null || break
      sleep 1
    done
  fi
  kill $pid 2>/dev/null; sleep 2; kill -9 $pid 2>/dev/null; wait $pid 2>/dev/null
  [ $ok -eq 0 ] || tail -20 watch.log
  return $ok
}
check "watch: a new class in a new file is rebuilt" watch

if grep -qsE 'Illegal instruction|SIGILL' watch.log; then echo "FAIL  an illegal instruction ran"; failed=1; fi
cd / && rm -rf "$work"
exit $failed
