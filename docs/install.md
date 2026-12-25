# Install: details and troubleshooting

[← Back to the README](../README.md)

## Already had opencode, Cline or Codex installed?

If you installed the official opencode or Cline before, those copies are still on the PC. They are the ones that
crash with `Illegal instruction (core dumped)`, and they can **shadow** (hide) the new builds: typing `opencode`
runs whichever copy your PATH finds first.

The installer handles this for you:

- it adds a line at the **end** of `~/.bashrc` (and `~/.zshrc` and fish's `config.fish` if you use them) that
  puts `~/.local/bin` first;
- it lists every older copy it finds, each with the exact command that removes it.

Removing the old copies is optional once the new ones come first, but it avoids confusion. The usual places are:

| Old copy came from | Where it lives | Remove with |
| --- | --- | --- |
| npm (`npm i -g opencode-ai` / `npm i -g cline` / `npm i -g @openai/codex`) | npm's global folder | `npm uninstall -g opencode-ai cline @openai/codex` |
| opencode's own installer (`curl https://opencode.ai/install`) | `~/.opencode/bin` | `rm -rf ~/.opencode`, then delete its `PATH` line in `~/.bashrc` |
| Bun (`bun add -g ...`) | `~/.bun/bin` | `bun remove -g opencode-ai cline` |

If `which -a` still shows the old copy first in a new terminal, run `hash -r` (it clears the shell's memory of
where programs are) or run the installer again.

## Good to know

- On Alpine (musl), install `bash` and `curl` first: `apk add bash curl`. Only `opencode`, `claude` and `codex`
  have musl builds; the other tools are glibc-only (`gcompat` cannot run them), so the installer refuses them when
  named and skips them in the default set.
- **Don't run `opencode upgrade`.** It would replace this build with the official one, which crashes on old CPUs.
  Cline's auto-update is already turned off in this build, and so are Codex's update checks (both the start-up
  check and its background daemon's updater).
- To update later, just run the installer again: it always fetches the newest builds from this repo.
- If the installer says it could not list the releases, GitHub is limiting anonymous requests from your address
  (common on shared connections). Wait a few minutes, or set `GITHUB_TOKEN` to a GitHub token first.
- On a slow PC, if `opencode` exits with `ECONNREFUSED` or `cline hub start` times out, run it again: the background
  part was still starting.
- **Antigravity (`agy`) and Claude Code (`claude`)** are closed source, so they can't be rebuilt. If one crashes
  on your CPU, the installer runs the official binary through QEMU, which provides the missing instructions in
  software. That is slower than native: expect a pause when it starts. `agy` keeps working after Antigravity
  updates itself; Claude Code's background updates are off, so run the installer again to update it.
- **Codex CLI** is the official package from OpenAI, unmodified: since 0.176.1/0.177.1 upstream builds it without
  AVX (`-march=x86-64` for its OpenSSL and libcap), so it runs natively at full speed on these CPUs. The installer
  checks its SHA-256 sums, probes a real start-up (`codex exec`, which initialises OpenSSL; `--version` alone
  would miss a crash there), keeps the whole package layout its bundled ripgrep, bubblewrap and helpers live in,
  and turns its update checks off. If a future release ever crashes this way again, the installer falls back to
  QEMU, like `agy` and `claude`.
- Everything goes into `~/.local/bin` and `~/.local/share/legacy-cpu-agents`; nothing needs `sudo` except
  installing QEMU for `agy` and `claude` (and `codex` only on the fallback), and ripgrep for `claude`. On Arch, if pacman's package list is out of date, that runs a full `pacman -Syu`.

## MongoDB

`... | bash -s -- mongodb` installs the server programs, `mongod` and `mongos`, into `~/.local/bin`.

- It needs glibc 2.39 or newer: Ubuntu 24.04, Mint 22, Debian 13, Fedora 40, Arch. The installer checks and stops
  on an older system.
- This MongoDB build is glibc-linked, so it does not run on musl-based systems (such as Alpine).
- It uses the system's libcurl, OpenSSL 3 and libatomic. The installer installs the missing ones with
  your package manager, which asks for `sudo`.
- Start a server with `mkdir -p ~/mongodb-data && mongod --dbpath ~/mongodb-data`.
- The shell, `mongosh`, is a separate program from MongoDB and is not part of this.

## Tailwind CSS: pointing other tools at this build

Install it by naming it: `... | bash -s -- tailwindcss`. It becomes `~/.local/bin/tailwindcss`. Tools that download the official binary themselves can be pointed at it:
Phoenix's `tailwind` package with `config :tailwind, path: Path.expand("~/.local/bin/tailwindcss")`,
`tailwindcss-rails` with `TAILWINDCSS_INSTALL_DIR=~/.local/bin`.
