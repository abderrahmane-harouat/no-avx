# Wanted: software people ask for

Software that keeps being requested for old x86-64 CPUs without AVX/SSE4.2,
besides what the installer already supports.

This is a demand list, not a roadmap. Ordered roughly from most to least asked
for, based on upstream issues and community workarounds.

## 1. Codebuff / Freebuff and other Bun-compiled agents (e.g. Xiaomi MiMo-Code)

- **Why:** Freebuff uses the same Bun standalone packaging as opencode, Cline
  and Claude Code. Upstream has said it does not support old CPUs; issues
  report AVX instructions even in the `linux-x64-baseline` build, and
  non-AVX2 crashes.
- **Status:** Open/closed-stale upstream reports; not supported upstream.
- **Possible approach:** Rebuild with this repo's legacy Bun if source is
  available, or wrap the official binary with QEMU like Claude Code. The same
  runtime applies to other Bun-compiled agents such as MiMo-Code.
- **Issues:**
  - https://github.com/CodebuffAI/freebuff/issues/797
  - https://github.com/CodebuffAI/freebuff/issues/637
  - https://github.com/CodebuffAI/freebuff/issues/1134

## 2. Self-hosted Bun apps (Pulsarr, Dockhand, CrowdSec Web UI, gitea-mirror)

- **Why:** Several popular self-hosted apps now ship a Bun binary, so they die
  at startup or on particular operations on CPUs without AVX. Pulsarr users
  asked for a Linux build without the AVX2 requirement (e.g. on Opteron NAS
  hardware); Dockhand crashes on a Celeron N3060 Synology NAS with
  `CPU lacks AVX support`.
- **Status:** Not supported upstream.
- **Possible approach:** Either build them against the legacy Bun or provide a
  generic recipe for compiling/running Bun-compiled apps on old CPUs.
- **Issues:**
  - https://github.com/jamcalli/Pulsarr/issues/1140
  - https://github.com/Finsys/dockhand/issues/59
  - https://github.com/TheDuffman85/crowdsec-web-ui/issues/106
  - https://github.com/RayLabsHQ/gitea-mirror/issues/213

## 3. LM Studio / Ollama / local LLM runners

- **Why:** LM Studio requires AVX2 and is a frequent request; a community fork
  of its backends for legacy CPUs has 100+ stars. Ollama's CPU fallback has
  improved since 0.1.21, but its no-AVX and GPU-runner requests were long-running.
- **Status:** LM Studio requires AVX2 (community backends exist); Ollama has
  CPU variants but GPU runners on non-AVX CPUs remain a known pain point.
- **Possible approach:** Build or package `llama.cpp`/Ollama backends with
  runtime CPU dispatch or a baseline x86-64 build; for LM Studio, ship
  compatible backend libraries or use QEMU.
- **Links:**
  - https://github.com/theIvanR/lmstudio-unlocked-backend
  - https://github.com/ollama/ollama/issues/2187
  - https://github.com/ollama/ollama/issues/1279
  - https://github.com/ollama/ollama/issues/644

## 4. TensorFlow and ML-powered apps (Frigate, Immich ML, ONNX/TFLite)

- **Why:** Official TensorFlow wheels require AVX, and that has been an open
  issue since 2018. Frigate has repeated old-CPU requests and relies on a
  community `frigate_oldcpu` add-on. Many unofficial no-AVX TensorFlow wheels
  and Docker images exist because of this demand.
- **Status:** Not supported by official TensorFlow builds; Frigate provides
  only community old-CPU builds.
- **Possible approach:** Publish baseline x86-64 TensorFlow/TFLite/ONNX Runtime
  wheels or containers, or package the existing community builds.
- **Links:**
  - https://github.com/tensorflow/tensorflow/issues/19584
  - https://github.com/blakeblackshear/frigate/issues/49
  - https://github.com/blakeblackshear/frigate/issues/2298
  - https://github.com/blakeblackshear/frigate/issues/2378
  - https://github.com/blakeblackshear/frigate/issues/2999
  - https://github.com/blakeblackshear/frigate/issues/14712

## 5. ClickHouse

- **Why:** Standard x86-64 ClickHouse builds require SSE4.2, and an AVX
  prerequisite briefly caused complaints from users with pre-2011/embedded
  hardware. Users asked for no-SSE4.2/SSE2 builds.
- **Status:** An SSE2-only CI build exists, but it is not the obvious default
  download.
- **Possible approach:** Publish the SSE2 build clearly (or a packaged
  no-SSE4.2 build) alongside the default binaries.
- **Issues:**
  - https://github.com/ClickHouse/ClickHouse/issues/40437
  - https://github.com/ClickHouse/ClickHouse/issues/40459

## Honourable mentions

- **Warp (`oz` SSH agent):** built for x86-64-v3; crashes with `SIGILL` on
  non-AVX hosts — https://github.com/warpdotdev/warp/issues/12630
- **Dovecot official Docker image 2.4.1:** required AVX and caused restart
  loops — https://github.com/dovecot/docker/issues/22
- **lz4-java 1.13+:** native library built for x86-64-v3, breaking Kafka
  clients on older CPUs — https://github.com/yawkat/lz4-java/issues/186

## Not much demand seen

- **GitHub Copilot CLI, Gemini CLI, Qwen Code, Aider, Crush, Goose:** no
  significant old-CPU problem reports found. Gemini CLI itself is reported to
  work on old CPUs; only the Gemini Code Assist extension had AVX2/AES-NI
  crashes, and it is being sunset in favour of Antigravity, which is already
  supported here.
