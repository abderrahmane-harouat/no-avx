# no-avx

Run **opencode**, **Cline CLI**, **Claude Code**, **Antigravity CLI**, **Bun** and the **Tailwind CSS standalone
CLI** on old 64-bit Linux PCs: Core 2 Duo/Quad, Pentium Dual-Core, Celeron, Athlon 64 X2, Phenom II and any other
CPU without SSE4.2, POPCNT or AVX.

On these CPUs the official builds die as soon as they start, with one of:

```
Illegal instruction (core dumped)
zsh: illegal hardware instruction  opencode
panic(main thread): Illegal instruction at address 0x...
CPU lacks AVX support, strange crashes may occur
```

## Install

Any x86_64 Linux (Debian, Ubuntu, Mint, Arch Linux, Fedora, openSUSE...). No `sudo` needed for the rebuilt tools.

**1. Run the installer**

```sh
curl -fsSL https://raw.githubusercontent.com/abderrahmane-harouat/no-avx/main/install.sh | bash
```

That installs `bun`, `opencode`, `cline`, `agy` and `claude`. To install only some, name them at the end:

```sh
curl -fsSL https://raw.githubusercontent.com/abderrahmane-harouat/no-avx/main/install.sh | bash -s -- opencode cline
```

`tailwindcss` is installed only when you name it.

**2. Open a new terminal**, so it finds the new programs.

**3. Check** that the first line for each is in `~/.local/bin`, then use the tool as usual:

```sh
which -a opencode cline
```

If an older copy still comes first, or anything else goes wrong, see
[Install: details and troubleshooting](docs/install.md).

## Is this for my PC?

```sh
grep -o -w 'sse4_2\|cx16' /proc/cpuinfo | sort -u
```

- `sse4_2` missing: the official builds can't run on your CPU.
- `cx16` present: these builds can. (Only the first single-core Athlon 64s and early 64-bit Pentium 4s lack it.)

Typical CPUs: Intel Core 2 Duo / Core 2 Quad, Pentium Dual-Core (E2xxx/E5xxx/E6xxx), Celeron (E1xxx/E3xxx),
Xeon 5100/5300/5400; AMD Athlon 64 X2, Athlon II, Phenom / Phenom II, Turion 64 X2, Opteron (before Bulldozer).

## What you get

| Tool | Version | How it runs on the old CPU |
| --- | --- | --- |
| Bun | 1.4.5 | rebuilt from source |
| opencode | 2.5.1 (and 1.19.6) | rebuilt from source |
| Cline CLI | 3.0.76 | rebuilt from source |
| Tailwind CSS standalone CLI | 4.3.5 | rebuilt from source |
| Claude Code | newest at install time | official binary, through QEMU if it crashes |
| Antigravity CLI | newest at install time | official binary, through QEMU if it crashes |

The rebuilt tools run at full speed and are published on the [Releases](https://github.com/abderrahmane-harouat/no-avx/releases) page. Claude Code and
Antigravity are closed source, so they cannot be rebuilt: QEMU supplies the missing instructions in software, which
is slower, mostly at start.

## Good to know

- **Don't run `opencode upgrade`**: it would bring back the official build, which crashes. Cline's auto-update is
  already off.
- **To update**, run the installer again.
- On a slow PC, if `opencode` exits with `ECONNREFUSED` or `cline hub start` times out, run it again: the
  background part was still starting.

## How well is it tested?

Every build is run in GitHub Actions on emulated old CPUs (Core 2, Athlon 64 X2 and a bare SSE2 model), and inside
a whole Linux VM emulating a Core 2, where one illegal instruction from any process fails the test. The official
builds are run the same way and must crash, which proves the test works.

It has not been run on a real old PC since the last update. If you try it on one, please
[open an issue](https://github.com/abderrahmane-harouat/no-avx/issues) with your CPU model and distribution, whether it worked or not.

## More

- [Install: details and troubleshooting](docs/install.md)
- [How it works](docs/how-it-works.md): why the official builds crash and what is changed
- [How it is tested](docs/testing.md), and what is still open
- [Rebuilding for a new upstream release](docs/rebuilding.md)
- [Changes](CHANGELOG.md)

## License

The scripts, workflows and docs in this repo are [MIT](LICENSE). Each file in [`patches/`](patches) modifies an
upstream project and is under that project's license (WebKit: BSD/LGPL, Bun: MIT, Cline: Apache-2.0), and so are
the binaries the workflows build (opencode and Tailwind CSS: MIT).
