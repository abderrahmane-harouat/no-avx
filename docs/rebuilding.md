# Rebuilding for a new upstream release

[← Back to the README](../README.md)

Run the workflows in order from the Actions tab with the new versions: `1. WebKit` (Bun version) →
`2. Bun` (Bun version) → `3. Apps` (Bun, opencode, Cline and Tailwind CSS versions) → `6. Whole system`.

- MongoDB is separate from that chain: run `8. MongoDB` with the new version, then `6. Whole system` with
  `tests` = `mongodb`. If upstream moved one of the three places it patches, the patch step stops and says which.
- Codex CLI is not rebuilt (see [How it works](how-it-works.md#codex-cli)): `install.sh` fetches the newest
  official package at install time. Just re-run `9. Codex` (and `6. Whole system` with `tests` = `codex`) to
  check a new upstream release still starts on the emulated CPUs.
- `1. WebKit` is only needed when the Bun release pins a new WebKit commit (Bun 1.5.0 pins a new one,
  written `autobuild-<sha>`; the workflows strip that prefix. 1.4.5 used the same commit as 1.4.4).
- For opencode, look at the release list for the newest 2.x (and the newest 1.x, if that line is still published).
- `3. Apps` never replaces a release that already exists (anything that pins its checksum would break). An input left empty
  takes its default: type `none` to skip a tool.
- oven-sh deletes old toolchain images from ghcr.io. `2. Bun` then uses this repo's copy
  on ghcr.io, or builds the `base` stage of oven-sh/WebKit's Dockerfile at the
  pinned commit and keeps a copy.
