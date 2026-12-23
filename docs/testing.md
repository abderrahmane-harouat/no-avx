# How it is tested

[← Back to the README](../README.md)

## On emulated old CPUs

Every binary is run under QEMU user-mode emulation of **Conroe** (Core 2 / Pentium Dual-Core), **Opteron_G2**
(Athlon 64 X2) and a bare **SSE2 floor** model; QEMU raises SIGILL for any instruction the model lacks, as real
hardware does. A control run of the official binary on the same model must SIGILL, proving the check bites.

- `ci/jit-smoke.js` drives JSC through LLInt → Baseline → DFG → FTL on rounding/clz/typed-array/string/BigInt/wasm
  code, plus Intl (ICU).
- `ci/bun-smoke.ts` covers BoringSSL (AES-GCM, RSA, ECDH, Ed25519, TLS fetch), simdutf, highway JSON, hashing,
  argon2/bcrypt, zlib/brotli/zstd, sqlite+FTS5, the bundler and CSS parser, Bun.Image codecs, the shell, workers,
  Bun.serve/WebSocket.
- `ci/same-runtime.sh` proves each app embeds the legacy runtime byte-for-byte (`.text`).
- opencode: CLI commands, `serve` HTTP API (1.x), and the full TUI in a pseudo-terminal; Cline: CLI, hub, full TUI.
- Tailwind CSS: `ci/tailwind-test.sh` builds a project that uses the bundled typography and forms plugins and a
  JS config, again with `--minify` (Lightning CSS), and in `--watch` mode, where a new class in a new file must
  reach the stylesheet. The official `tailwindcss-linux-x64` is the control: it must die on the same models.
- Codex CLI: workflow `9. Codex` runs the official package on Conroe, Opteron_G2 and the SSE2 floor — `--version`,
  `features list`, `codex exec` to its offline login check (the path that initialises OpenSSL, where 0.176/0.177
  crashed), the sandbox, the bundled ripgrep/bubblewrap/`codex-code-mode-host`/`codex-exec-server`/voice host,
  and the full-screen interface — then runs `install.sh` natively (including with GitHub's API refusing, and
  with no python3/jq for the settings edit) and down its QEMU fallback path, tracing the programs started to
  prove the main binary only runs through QEMU there. It has no rebuilt control build: unlike the tools above,
  the current official package is expected to pass on the old CPUs, which is what makes the fallback a guard
  against a future regression rather than the normal path.
- MongoDB: [`ci/mongodb-test.sh`](../ci/mongodb-test.sh) uses the server through a driver as a one-member replica
  set: text, geo and compound indexes, Decimal128 sums, regular expressions, `$lookup`, server-side JavaScript
  (`$where`, `$function`), collections compressed with snappy, zstd and zlib, a transaction, a change stream, a
  new user (password hashing) and a full validation; then it stops the server and starts it again on the same
  files. The workflow first runs that test on the official build on the runner's own CPU (the test must pass
  before it judges anything), checks that the official build dies on the emulated CPUs, and then runs it on this
  build on Conroe, Opteron_G2 and the SSE2 floor.

## The whole-system test

QEMU's user-mode emulation does not follow a program into the programs it starts: opencode's `opencode-pty` daemon
and background service, and Cline's hub, ran on the CI machine's own modern CPU. Workflow `6. Whole system` closes
that gap. It boots an Ubuntu VM under QEMU system emulation without KVM as a Core 2 (`-cpu Conroe,+cx16`; QEMU's
model leaves out CMPXCHG16B, which the real chips have), checks that the official Bun dies there with an illegal
instruction, runs `install.sh`, then uses each tool (`ci/vm-tests.sh`): Bun scripts, package installs and bundling,
opencode's models, file finder, terminal service, background service and both TUI modes, Cline's hub and TUI.
Afterwards the VM's kernel log must hold no `invalid opcode` from any process.

Results so far, over seven runs:

- **No illegal instruction** from any of these builds, in any process.
- **Time limits are tight on a very slow machine.** opencode 2.x's TUI once gave up with `ECONNREFUSED` because the
  background service it had just started was not ready; with the service already running it was fine. `cline hub
  start` sometimes hits its 15-second limit. The emulator is far slower than a real Core 2, so this may not happen on
  real hardware; if it does, run the command again.
- **Multi-threaded emulation crashes JIT programs by itself.** With four emulated cores (`thread=multi`), about
  1 start in 30 died with a segmentation fault or `Unexpected code block in DFG->FTL tier-up`. The same happened on
  an emulated modern CPU (`cpu=max`), with the previous builds, and with the **official, unmodified opencode**
  (3 of 60 starts), so it is not caused by these builds. The test now uses one core and `thread=single`, and showed no
  such crash. The `stress` input repeats the starts and counts failures, with the official builds included when the
  emulated CPU can run them.

On 2026-12-11 the crashes came back in the VM (aborts with `Unexpected code block in DFG->FTL tier-up`,
segmentation faults at address `0x8`). They come from the runner's QEMU 8.2, not from the builds: others report
the same two crashes for the official Bun under QEMU 8.x and none on real hardware or QEMU 11
([oven-sh/bun#50394](https://github.com/oven-sh/bun/issues/50394),
[rcore-os/tgoskits#3199](https://github.com/rcore-os/tgoskits/issues/3199)). 100 starts each of opencode 2.5.1
and Cline 3.0.76 on the emulated Core 2:

| QEMU | settings | opencode failed | Cline failed |
| --- | --- | --- | --- |
| 8.2 (runner) | default | 2 | 12 |
| 8.2 (runner) | `BUN_JSC_usePollingTraps=1` | 0 | 3 |
| 8.2 (runner) | `BUN_JSC_useConcurrentJIT=0` | 0 | 0 |
| 11.1.4 | default | 0 | 0 |

`6. Whole system` now runs the VM with the latest QEMU (from Arch Linux, in a container).

Emulation proves which instructions run. It does not reproduce the timing of a real old PC: that is the final test.

## On a real old PC (physical hardware)

Every tool has also been run on a **real machine, not an emulator** — a physical
**Pentium Dual-Core E5700 @ 3.00 GHz** (2 cores, 3.8 GB RAM) with SSSE3 and `cx16`, but **no
SSE4.1, SSE4.2, POPCNT, AVX, AVX2 or BMI2**, running Ulmaria (an Arch-based rolling x86_64 Linux,
kernel 6.18.67-1-lts, glibc 2.44). QEMU appears below only where the installer itself uses it to run a
closed-source official binary; the CPU underneath is the physical E5700.

| Tool | How it ran | Tested on the real E5700 |
| --- | --- | --- |
| **Bun** 1.5.0 (1.4.5 and 1.4.4 earlier) | rebuilt, natively | 2026-12-23: `ci/bun-smoke.ts` all passed including the HTTPS-fetch test, `jit-smoke.js`, a `bun build --compile` binary that runs, 10/10 starts — ✅ (2026-12-13 on 1.4.5/1.4.4: the same smoke suite, 20 starts per build — ✅) |
| **opencode** 2.6.7 (2.5.1, 2.4.2, 1.19.6, 1.19.4 earlier) | rebuilt, natively | 2026-12-23: `models`, `debug paths/config`, `serve` answering HTTP 200 at `/` (the embedded Rune web bundle), `/config` and `/global/health`, the full TUI in standalone mode in a pty (alive after 25 s, no panic), 10/10 starts — ✅ (2026-12-13 on the earlier builds: CLI, serve API, background service and TUI in both modes — ✅) |
| **Cline CLI** 3.0.77 (3.0.76, 3.0.73 earlier) | rebuilt, natively | 2026-12-23: `--help`, `hub start/status/stop` (`"running":true`) — ✅ (2026-12-13: also the full TUI — ✅) |
| **Tailwind CSS** 4.3.5 | rebuilt, natively | 2026-12-13: a real project compile including `--minify` — ✅ |
| **Claude Code** 2.1.357 | official binary through the installer's QEMU wrapper | 2026-12-23: `--version`, `--help`, `mcp list` — ✅ (2.1.346 likewise on 2026-12-13 and 2026-12-17 — ✅) |
| **Antigravity CLI** 1.6.3 | official binary through the installer's QEMU wrapper | 2026-12-23: `--version`, `--help` — ✅ (1.5.30 on 2026-12-13 and the installed 1.5.29 on 2026-12-17 — ✅) |
| **MongoDB** 9.0.9 (`mongod` and `mongos`) | rebuilt, natively | 2026-12-17: `install.sh` end to end, `--version`, a real server started with `mongod --dbpath`, then ping, insert and find through a driver and a clean shutdown — ✅ |
| **Codex CLI** 0.180.0 | official package, natively (no QEMU) | 2026-12-23: `install.sh` end to end, `--version`, `--help`, `features list`, and `codex exec` reaching its login check (the OpenSSL-initialising path), plus `login status` and 10/10 starts — ✅ (0.178.0 likewise on 2026-12-17 — ✅) |

The 2026-12-13 runs also installed each tool with `install.sh` into isolated directories and verified
the installed copies start, and installed Claude Code into `~/.local/bin` for real. The installed
Bun 1.4.5, opencode 2.5.1 and Cline 3.0.76 were re-checked with `--version` on 2026-12-17.

On 2026-12-23 the updated builds in the table above were installed with `install.sh` end to end on the
same machine (Bun 1.5.0, opencode 2.6.7, Cline 3.0.77, Antigravity 1.6.3, Claude Code 2.1.357 and
Codex 0.180.0) and tested as shown; opencode ran in standalone mode, leaving the machine's already
running background service untouched. MongoDB 9.0.9 and Tailwind CSS 4.3.5 were still the newest
upstream releases and unchanged since their tests above.

As a control on the same physical machine (2026-12-13), the **official** Bun 1.4.5 and Tailwind CSS
4.3.5 binaries die natively with `Illegal instruction` (SIGILL, exit 132) — which proves the runs
above are on a CPU that really lacks the newer instructions, and that the tests would catch a
wrongly-built binary.

## Still open

- The strict start-up time limits used under emulation are not re-measured against real hardware yet;
  the real-PC runs above are functional tests (start-up included), not timings.
- Bun's own JIT stress fixtures (`scripts/verify-baseline.ts --jit-stress`) are not run under the emulator yet.
- A second, independent check with Intel SDE's chip-check mode (`-mrm`) is not set up.
- opencode 2.x's prebuilt native parts are trusted to dispatch at run time; they are tested, not rebuilt.
