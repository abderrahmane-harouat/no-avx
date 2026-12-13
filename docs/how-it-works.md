# How it works

[← Back to the README](../README.md)

## Why the official builds crash

opencode, Cline and the Tailwind CSS standalone CLI are `bun build --compile` executables: the Bun runtime is inside them. Bun 1.4's only x64 build
is its "baseline", compiled with `-march=nehalem` (2008): SSE4.1, SSE4.2 and POPCNT are assumed everywhere, in Bun's
Rust and C++ code, its dependencies and JavaScriptCore. A Pentium Dual-Core / Core 2 has SSSE3 at most, so the very
first such instruction kills the process. (opencode's `-baseline` npm package even ships the same binary as the
regular one, AVX2 included.)

## What this repo does

Rebuilds the whole stack from upstream sources with one change of CPU floor — `-march=x86-64 -mcx16 -msahf`
(SSE2 + CMPXCHG16B + LAHF/SAHF, the Windows 10 floor) — and nothing assumed above it:

| Workflow | Builds | From |
| --- | --- | --- |
| `1. WebKit` | JavaScriptCore + ICU (Bun's `bun-webkit-linux-amd64`) | oven-sh/WebKit at the commit the Bun release pins, its own Dockerfile and toolchain image, `MARCH_FLAG` changed, plus [two patches](../patches/webkit): WebAssembly `floor`/`ceil`/`trunc`/`nearest` used `roundss`/`roundsd` (SSE4.1) without a CPU check in the interpreter (IPInt) and the BBQ/OMG JITs; both now fall back to SSE2 |
| `2. Bun` | `bun` 1.4.x | oven-sh/bun + [`patches/bun`](../patches/bun): the CPU floor (C/C++, Rust `target-cpu`/features), libspng's SSE4.1 filter level, the WebKit download URL, and bun's own static ISA verifier lowered to SSE2 |
| `3. Apps` | `opencode` (1.x and 2.x), `cline` | their own release build scripts, run by the legacy bun so `--compile` embeds it; opencode 2.x (`packages/cli`) is built as upstream's release workflow does, models catalog first; Cline gets [one patch](../patches/cline) that disables auto-update to the official AVX build, and the build step makes `node-machine-id` read `/proc/sys/kernel/hostname` instead of running `hostname`, which Arch lacks. Cline's build refuses to run when its bundled license notices are for another Bun version, so its own `update-bun-runtime.ts` rewrites them first |
| `3. Apps` | `tailwindcss` (the standalone CLI) | built as upstream's release workflow does (pnpm, turbo, then `packages/@tailwindcss-standalone/scripts/build.ts`), with that script run by the legacy bun and cut down to the Linux x64 target. Its class scanner (Oxide, Rust) is compiled from source; Lightning CSS and the file watcher are the prebuilt npm packages. No source patch |
| `5. Installer` | — | runs `install.sh` for real on every change to it and starts each tool |
| `6. Whole system` | — | a whole Linux VM on an emulated Core 2: see [How it is tested](testing.md#the-whole-system-test) |
| `7. Claude Code` | — | Claude Code is closed source, built on Anthropic's own Bun, so it cannot be rebuilt on the legacy one. The official binary runs from Nehalem (2008, SSE4.2) on and dies on a Core 2 at an SSE4.1 `ptest`. The installer runs it through `qemu-x86_64 -cpu max` when it detects that: see [Claude Code](#claude-code) |
| `4. Antigravity` | — | agy is closed source (Go + C++ built for x86-64-v2): it SIGILLs on a Core 2 at its first SSE4.1 `pmulld`. The installer runs the official binary through `qemu-x86_64 -cpu max` when it detects that |

JavaScriptCore's JIT already picks SSE4.1/POPCNT/AVX at run time from CPUID, and SIMD-heavy libraries (simdutf,
highway, BoringSSL, zlib-ng, zstd, libjpeg-turbo) dispatch at run time too, so lowering the compile-time floor is
enough: nothing is slower on a modern CPU except code the compiler would have auto-vectorized.

## Tailwind CSS's native parts

The standalone CLI embeds three native libraries besides Bun. Oxide, the class scanner, is compiled here from its
Rust source with Rust's default x86-64 target; Lightning CSS and the file watcher are the prebuilt npm packages.
`ci/isascan.sh` finds AVX, BMI1 and SSSE3 instructions in Oxide and Lightning CSS (none in the watcher). They sit
behind run-time CPU checks: the builds, `--minify` and `--watch` all ran on the three emulated CPUs without one
illegal instruction, while the official binary died on each at start.

## What opencode 2.x adds

opencode 2.x embeds prebuilt native parts besides Bun: OpenTUI, `opencode-pty` (a separate program it starts), the
file watcher, Iroh and the `fff` file finder. They are **not rebuilt here**. The 2.x job counts the instructions above
the floor in each (`ci/isascan.sh`); several contain AVX and SSE4.1 code. In every run so far they chose a path the old
CPU supports: no illegal instruction was ever raised. `opencode-pty` is also started on its own on the emulated CPUs.

## Claude Code

Claude Code ships as one closed binary, so the installer takes the official one from `downloads.claude.ai`
(the same file `https://claude.ai/install.sh` fetches), checks it against the SHA-256 in that release's manifest, and
starts it once. If it starts, it is linked as it is. If it dies with an illegal instruction, `claude` becomes a small
script that runs the unmodified binary through QEMU's user-mode emulator, with two of Claude Code's own
[documented settings](https://code.claude.com/docs/en/env-vars):

- `USE_BUILTIN_RIPGREP=0`: Claude Code searches files with a ripgrep stored inside its binary and started as a
  separate program. QEMU's user-mode emulation does not follow a program into the programs it starts, so that copy
  would run on the real CPU and crash. With this setting it uses the system's `rg`, which the installer installs.
- `DISABLE_AUTOUPDATER=1`: no background updates. Run the installer again to update.

Workflow `7. Claude Code` checks the official binary on emulated CPUs (illegal instruction on Conroe, Opteron_G2 and
Penryn; fine from Nehalem on), runs the installer's QEMU path, and traces every program started to prove the
official binary is never started outside QEMU. Workflow `6. Whole system` installs and uses it inside the emulated
Core 2 VM, where anything started outside QEMU would show up in the kernel log.
