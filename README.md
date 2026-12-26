<div align="center">

# 🕰️ no-avx

### Modern developer tools on old PCs

Run **opencode**, **Cline**, **Claude Code**, **Codex CLI**, **Antigravity**, **Bun**, **Tailwind CSS** and **MongoDB** on<br />
Core 2, Pentium Dual-Core, Athlon 64 X2, Phenom II and other CPUs without SSE4.2 or AVX.

<br />

<img src="https://img.shields.io/badge/-Bun-000000?style=for-the-badge&logo=bun&logoColor=white" alt="Bun" />
<img src="https://img.shields.io/badge/-opencode-211E1E?style=for-the-badge" alt="opencode" />
<img src="https://img.shields.io/badge/-Cline-5B4FE9?style=for-the-badge" alt="Cline" />
<br />
<img src="https://img.shields.io/badge/-Claude%20Code-D97706?style=for-the-badge&logo=anthropic&logoColor=white" alt="Claude Code" />
<img src="https://img.shields.io/badge/-Codex%20CLI-000000?style=for-the-badge&logo=openai&logoColor=white" alt="Codex CLI" />
<img src="https://img.shields.io/badge/-Antigravity-4285F4?style=for-the-badge&logo=google&logoColor=white" alt="Antigravity" />
<img src="https://img.shields.io/badge/-Tailwind%20CSS-06B6D4?style=for-the-badge&logo=tailwindcss&logoColor=white" alt="Tailwind CSS" />
<img src="https://img.shields.io/badge/-MongoDB-47A248?style=for-the-badge&logo=mongodb&logoColor=white" alt="MongoDB" />

<br />

<img src="https://img.shields.io/badge/Linux-x86__64-FCC624?logo=linux&logoColor=black" alt="Linux x86_64" />
<img src="https://img.shields.io/github/stars/abderrahmane-harouat/no-avx?logo=github" alt="GitHub stars" />
<img src="https://img.shields.io/github/license/abderrahmane-harouat/no-avx" alt="License" />
<img src="https://img.shields.io/github/actions/workflow/status/abderrahmane-harouat/no-avx/installer.yml?label=installer%20test" alt="Installer test" />

</div>

## 📋 <a name="table">Table of Contents</a>

1. 🚨 [The problem](#problem)
2. 🚀 [Install](#install)
3. 🖥️ [Is this for my PC?](#my-pc)
4. 📦 [What you get](#what-you-get)
5. 💡 [Good to know](#good-to-know)
6. 🧪 [How well is it tested?](#tested)
7. 📚 [More](#more)
8. 📄 [License](#license)

## <a name="problem">🚨 The problem</a>

On an old CPU, the official builds of these tools die as soon as they start:

```
Illegal instruction (core dumped)
```

<details>
<summary>Other forms of the same crash</summary>

```
zsh: illegal hardware instruction  opencode
panic(main thread): Illegal instruction at address 0x...
CPU lacks AVX support, strange crashes may occur
```

</details>

**no-avx** gives you builds that start and work on those CPUs.

## <a name="install">🚀 Install</a>

Works on any x86_64 Linux: Debian, Ubuntu, Mint, Arch Linux, Fedora, openSUSE, Alpine (musl: `opencode`, `claude` and `codex` only — the other tools need glibc)...

On Alpine, `opencode` is a native musl build for old CPUs (not gcompat, not QEMU). It needs `libstdc++` and
`libgcc`; the installer adds them if they are missing.

```sh
apk add bash curl
curl -fsSL https://raw.githubusercontent.com/abderrahmane-harouat/no-avx/main/install.sh | bash -s -- opencode
```

**1. Run the command for the tool you want**

**opencode**

```sh
curl -fsSL https://raw.githubusercontent.com/abderrahmane-harouat/no-avx/main/install.sh | bash -s -- opencode
```

**Cline CLI**

```sh
curl -fsSL https://raw.githubusercontent.com/abderrahmane-harouat/no-avx/main/install.sh | bash -s -- cline
```

**Claude Code**

```sh
curl -fsSL https://raw.githubusercontent.com/abderrahmane-harouat/no-avx/main/install.sh | bash -s -- claude
```

**Antigravity CLI**

```sh
curl -fsSL https://raw.githubusercontent.com/abderrahmane-harouat/no-avx/main/install.sh | bash -s -- agy
```

**Codex CLI**

```sh
curl -fsSL https://raw.githubusercontent.com/abderrahmane-harouat/no-avx/main/install.sh | bash -s -- codex
```

**Bun**

```sh
curl -fsSL https://raw.githubusercontent.com/abderrahmane-harouat/no-avx/main/install.sh | bash -s -- bun
```

**Tailwind CSS standalone CLI**

```sh
curl -fsSL https://raw.githubusercontent.com/abderrahmane-harouat/no-avx/main/install.sh | bash -s -- tailwindcss
```

**MongoDB server** (`mongod` and `mongos`; needs Ubuntu 24.04, Debian 13, Mint 22, Fedora 40 or newer, or Arch)

```sh
curl -fsSL https://raw.githubusercontent.com/abderrahmane-harouat/no-avx/main/install.sh | bash -s -- mongodb
```

**Several at once**: put their names one after another at the end, for example `opencode` and `cline`:

```sh
curl -fsSL https://raw.githubusercontent.com/abderrahmane-harouat/no-avx/main/install.sh | bash -s -- opencode cline
```

**All of them except Tailwind CSS and MongoDB** (`bun`, `opencode`, `cline`, `agy`, `claude` and `codex`): no name at all.

```sh
curl -fsSL https://raw.githubusercontent.com/abderrahmane-harouat/no-avx/main/install.sh | bash
```

**2. Open a new terminal**, so it finds the new program.

**3. Check** that the first line is in `~/.local/bin`, then use the tool as usual. For example, for opencode:

```sh
which -a opencode
```

If an older copy still comes first, or anything else goes wrong, see
[Install: details and troubleshooting](docs/install.md).

## <a name="my-pc">🖥️ Is this for my PC?</a>

```sh
grep -o -w 'sse4_2\|cx16' /proc/cpuinfo | sort -u
```

- ❌ `sse4_2` missing: the official builds can't run on your CPU.
- ✅ `cx16` present: these builds can.

<details>
<summary>Typical CPUs</summary>

<br />

| | Models |
| --- | --- |
| **Intel** | Core 2 Duo / Core 2 Quad, Pentium Dual-Core (E2xxx/E5xxx/E6xxx), Celeron (E1xxx/E3xxx), Xeon 5100/5300/5400 |
| **AMD** | Athlon 64 X2, Athlon II, Phenom / Phenom II, Turion 64 X2, Opteron (before Bulldozer) |

Only the first single-core Athlon 64s and early 64-bit Pentium 4s lack `cx16`.

</details>

## <a name="what-you-get">📦 What you get</a>

| Tool | Version | How it runs on the old CPU |
| --- | --- | --- |
| **Bun** | 1.5.0 | ⚡ rebuilt from source |
| **opencode** | 2.6.7 (and 1.19.6) | ⚡ rebuilt from source |
| **Cline CLI** | 3.0.77 | ⚡ rebuilt from source |
| **Tailwind CSS standalone CLI** | 4.3.5 | ⚡ rebuilt from source |
| **MongoDB server** | 9.0.9 | ⚡ rebuilt from source |
| **Claude Code** | newest at install time | 🐢 official binary, through QEMU if it crashes |
| **Codex CLI** | newest at install time | ⚡ official package, runs natively (QEMU only if a future release regresses) |
| **Antigravity CLI** | newest at install time | 🐢 official binary, through QEMU if it crashes |

⚡ The rebuilt tools run at full speed and are published on the
[Releases](https://github.com/abderrahmane-harouat/no-avx/releases) page.

🐢 Claude Code and Antigravity are closed source, so they cannot be rebuilt: QEMU supplies the missing instructions
in software, which is slower, mostly at start.

Codex CLI is open source but is not rebuilt here either: upstream fixed the OpenSSL build that crashed on these
CPUs (0.176.1/0.177.1 and later), so the installer takes the same official package its own installer fetches,
checks it against its SHA-256 sums and probes a real start-up. It runs at full speed; if a future release
regresses, the installer falls back to QEMU like Claude Code.

## <a name="good-to-know">💡 Good to know</a>

👉 **Don't run `opencode upgrade`**: it would bring back the official build, which crashes. Cline's auto-update
and Codex's update checks are already off; run the installer again to update either.

👉 **To update**, run the installer again.

👉 **On a slow PC**, if `opencode` exits with `ECONNREFUSED` or `cline hub start` times out, run it again: the
background part was still starting.

👉 **No `sudo`** is needed, except to install QEMU for `agy` and `claude` (and for `codex` only if it ever falls
back to QEMU), and ripgrep for `claude`.

## <a name="tested">🧪 How well is it tested?</a>

Every build is run in GitHub Actions on emulated old CPUs (Core 2, Athlon 64 X2 and a bare SSE2 model), and inside
a whole Linux VM emulating a Core 2, where one illegal instruction from any process fails the test. The official
builds are run the same way and must crash, which proves the test works.

> [!NOTE]
> ✅ **Also tested on a real old PC, not only on emulators**: a physical Pentium Dual-Core E5700
> (no SSE4.1/SSE4.2/POPCNT/AVX) ran every tool above in December 2026 — details in
> [On a real old PC](docs/testing.md#on-a-real-old-pc-physical-hardware). If you try it on yours, please
> [open an issue](https://github.com/abderrahmane-harouat/no-avx/issues) with your CPU model and distribution,
> whether it worked or not.

The musl builds have their own workflow ([`musl.yml`](.github/workflows/musl.yml)): WebKit, then Bun, then
opencode, each tested on Alpine under emulated old CPUs, and finally `install.sh` on a clean Alpine.

## <a name="more">📚 More</a>

| | |
| --- | --- |
| 🛠️ [Install: details and troubleshooting](docs/install.md) | older copies, updates, pointing Phoenix or Rails at the Tailwind build, MongoDB's requirements |
| ⚙️ [How it works](docs/how-it-works.md) | why the official builds crash and what is changed |
| 🧪 [How it is tested](docs/testing.md) | the emulated CPUs, the whole-system VM, the real-hardware test, what is still open |
| 🔁 [Rebuilding for a new upstream release](docs/rebuilding.md) | for maintainers |
| 📝 [Changes](CHANGELOG.md) | what changed and when |

## <a name="license">📄 License</a>

The scripts, workflows and docs in this repo are [MIT](LICENSE). Each file in [`patches/`](patches) modifies an
upstream project and is under that project's license (WebKit: BSD/LGPL, Bun: MIT, Cline: Apache-2.0), and so are
the binaries the workflows build (opencode and Tailwind CSS: MIT; MongoDB: the Server Side Public License, whose
text is in the archive beside the programs). Codex CLI is OpenAI's official package, unmodified (Apache-2.0).
