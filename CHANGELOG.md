# Changes

## 2026-12-26

- **opencode 2.6.7 for Alpine (musl)**: a native build on a musl legacy Bun 1.5.0 and WebKit, added to
  `opencode-v2.6.7-legacy`. Tested on emulated old CPUs and through `install.sh` on a clean Alpine; not yet on
  physical old hardware. `install.sh` now adds `libstdc++` and `libgcc` on musl when missing.

## 2026-12-23

- Tested on a **real old PC** again: the 2026-12-22 builds (**Bun 1.5.0**, **opencode 2.6.7** — including the
  embedded Rune web bundle served over HTTP by `serve` — and **Cline CLI 3.0.77**) plus the newest upstream
  **Claude Code 2.1.357**, **Antigravity CLI 1.6.3** and **Codex CLI 0.180.0** were installed with
  `install.sh` and run on the physical Pentium Dual-Core E5700 (no SSE4.1/SSE4.2/POPCNT/AVX) — all passed,
  with no illegal instruction. MongoDB 9.0.9 and Tailwind CSS 4.3.5 were unchanged. Details in
  [docs/testing.md](docs/testing.md#on-a-real-old-pc-physical-hardware).

## 2026-12-22

- Bun 1.4.5 → 1.5.0, opencode 2.5.1 → 2.6.7 (1.19.6 remains the newest 1.x) and Cline CLI 3.0.76 → 3.0.77.
  Bun 1.5.0 pins a new WebKit (`autobuild-98ba5155…`), so workflow `1. WebKit` runs first; the workflows now
  strip the `autobuild-` prefix Bun writes. The Bun patch is regenerated for 1.5.0: its libspng dependency is
  gone (PNG is now Highway-dispatched in Bun's own source), and upstream's new `webkit.sha256` pin would reject
  our legacy WebKit tarball, so the patch skips that pin when `BUN_WEBKIT_RELEASE_BASE` is set. The WebKit
  rounding patches needed two adaptations: upstream turned `supportsFloatingPointRounding()` into a
  policy-feature query, so the Wasm patch now passes `m_proc.policy().targetFeatures`; and the build now runs
  the TypeScript port of offlineasm, so the IPInt rounding lowering moved from `x86.rb` to `x86.ts` (verified by
  running the generator on all eight rounding opcodes). The Cline auto-update patch applies unchanged, plus a
  second patch teaches its license-notice script where Bun 1.5 moved the Node.js pin (`pins.nodejs.version` in
  `ci-images/spec.ts`). opencode 2.6.x now embeds the Rune web bundle from a separate desktop build, so workflow
  `3. Apps` gained a `web` job mirroring upstream's release `build-web` job (Rust wasm32 + wasm-bindgen-cli +
  `pwsh scripts/web.ps1 -NoServe`, fed to the CLI build via `OPENCODE_WEB_DIR`) instead of a headless build.
- Antigravity probe workflow `4.` default 1.4.7 → 1.6.2 (the installer already took the newest release).
- Tailwind CSS 4.3.5 and MongoDB 9.0.9 were still the newest upstream releases.

## 2026-12-17

- Tested on a **real old PC**, not only on emulators: a physical Pentium Dual-Core E5700 (no
  SSE4.1/SSE4.2/POPCNT/AVX) ran Bun, opencode, Cline CLI, Tailwind CSS, Claude Code and Antigravity
  CLI on 2026-12-13, and MongoDB 9.0.9 and Codex CLI 0.178.0 were installed with `install.sh` and run
  end to end on the same machine on 2026-12-17. The official Bun and Tailwind builds die with
  `Illegal instruction` on it as a control. Details in [docs/testing.md](docs/testing.md#on-a-real-old-pc-physical-hardware).
- New: **OpenAI Codex CLI**, installed with `install.sh codex` (and by default), tested by workflow
  `9. Codex`, by `5. Installer` and inside the emulated Core 2 VM (`6. Whole system`, `tests` = `codex`).
  Codex is open source but is not rebuilt here: upstream fixed the AVX-in-OpenSSL regression of 0.176/0.177 in
  0.176.1/0.177.1 (musl bundles built with `-march=x86-64`), so the installer takes the same official musl
  package its own installer fetches, checks its SHA-256 sums, probes a real start-up (`codex exec`, which
  initialises OpenSSL) and turns its update checks off. If a future release regresses, it falls back to QEMU.
  Like Claude Code, there is no release in this repo for it: the installer always takes the newest upstream.

## 2026-12-13

- New: the **MongoDB** server (9.0.9), built by the new workflow `8. MongoDB`, installed with
  `install.sh mongodb` (only when named), tested by `ci/mongodb-test.sh` under the emulated CPUs, by
  `5. Installer` and inside the emulated Core 2 VM.
- The README is now a short front page; the details moved to `docs/` and this file.
- New: the **Tailwind CSS standalone CLI** (4.3.5), built by `3. Apps`, installed with `install.sh tailwindcss`
  (only when named), tested by `ci/tailwind-test.sh` under the emulated CPUs, by `5. Installer` and inside the
  emulated Core 2 VM (`6. Whole system`, which can now run with `tests` = `tailwindcss` alone).

## 2026-12-11

- Renamed from `legacy-cpu-agents` to `no-avx`, now at `abderrahmane-harouat/no-avx` (old addresses redirect).
- New: **Claude Code**, the official binary through QEMU on CPUs it crashes on, and workflow `7. Claude Code`.
- opencode 2.4.2 → 2.5.1. Bun 1.4.5, Cline CLI 3.0.76 and opencode 1.19.6 were still the newest.
- `install.sh` shows progress for every step and installs one tool after another; workflow `5. Installer` also
  runs it inside a terminal.
- `3. Apps` no longer replaces an existing release. Cline 3.0.76 was rebuilt and replaced once by mistake on this
  day: its checksum changed, the version did not.

## 2026-11-28

- The repository moved to a new address (the old one redirects).
- Bun 1.4.4 → 1.4.5, Cline CLI 3.0.73 → 3.0.76, opencode 1.19.4 → 1.19.6 and, new, opencode 2.4.2. The Bun and
  Cline patches applied unchanged.
- `3. Apps` builds opencode 2.x, scans its prebuilt native parts and runs `opencode-pty` on the emulated CPUs.
- `2. Bun` no longer depends on oven-sh's toolchain image still existing.
- Cline: its Bun license notices are regenerated for the Bun it is built with.
- `install.sh` downloads everything at the same time, lists the releases once, and uses `GITHUB_TOKEN` when set.
- New workflows `5. Installer` and `6. Whole system`, and `ci/vm-tests.sh`.

What is still open is listed in [docs/testing.md](docs/testing.md#still-open).
