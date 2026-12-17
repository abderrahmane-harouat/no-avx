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

## Still open

- Not yet run on a real old PC since this update; the start-up time limits above are unproven there.
- Bun's own JIT stress fixtures (`scripts/verify-baseline.ts --jit-stress`) are not run under the emulator yet.
- A second, independent check with Intel SDE's chip-check mode (`-mrm`) is not set up.
- opencode 2.x's prebuilt native parts are trusted to dispatch at run time; they are tested, not rebuilt.
