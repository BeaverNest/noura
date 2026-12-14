# Grimoire — internal fork

Internal engineering workspace for BeaverNest. Fork of
[lobbystack/noura](https://github.com/lobbystack/noura) at tag `v0.4.8`
(MIT). Upstream keeps the copyright; see `LICENSE` and
`THIRD_PARTY_NOTICES.md`.

Branch model:

- `internal` — this line. Our builds come from here only.
- `upstream` remote, `main` branch — reference and rebase source.

## What this fork changes against v0.4.8

Identity:

- Product name `Grimoire`; binary `grimoire`; bundle id
  `id.co.beavernest.grimoire`; publisher `BeaverNest`.
- Window title, macOS menu title, tray tooltip, Windows toast name and AUMID,
  Linux portal name, single-instance name.
- App data / config folder: `id/beavernest/Grimoire` (was `org/noura/Noura`).
  A machine that ran upstream Noura keeps its old folder untouched.
- Updater feed points at this fork's releases, still verified with the
  upstream minisign key, so nothing upstream-signed can be installed by
  accident until we publish our own feed and key.

Findings from the audit, fixed here:

- `deny.toml`: the advisory ignore list went from 21 exceptions to 1
  (`RUSTSEC-2026-0459`), verified by emptying the list and re-running
  `cargo-deny check`. The rest were informational advisories or crates no
  target builds.
- `docs/security/dependency-audit.md`: review date and pinned Rust version
  corrected (1.91 was stale; the toolchain pins 1.99.1), plus the `lru`
  advisory that cannot move until `glyphon` widens its bound.

## Deliberately not done yet

- Icons and DMG artwork still carry upstream branding (`apps/desktop/icons`,
  `apps/desktop/packaging`).
- Windows installer is unsigned: no Authenticode certificate. Distribute
  internally or add signing before any external use.
- Sync stays off. `crates/sync-server` builds need a full Perl (the provided
  vendored OpenSSL cannot configure with Git Bash's perl) and the hosted
  service is upstream's. Local-only use needs neither.
- Upstream CI matrix (macOS, scale/soak) is not trimmed yet; runners and
  backlog are upstream's problem.

## Build on Windows

```
rustup toolchain install 1.99.1-x86_64-pc-windows-gnu
rustup target add --toolchain 1.99.1-x86_64-pc-windows-gnu wasm32-wasip2
cargo +1.99.1-x86_64-pc-windows-gnu build -p desktop
```

NASM 2.14+ must be on `PATH` (AVIF decoder). Run `sync-server` builds from
PowerShell/cmd, not from Git Bash.

## Run it in a container

`deploy/docker/` holds a Dockerfile and a compose file that run this same
binary on a server, with no GPU and no monitor: Xvfb draws on a virtual
screen, Mesa's lavapipe provides the Vulkan device wgpu needs, x11vnc reads
that screen and noVNC serves it to a browser. No UI code is rewritten; the
container runs the desktop app.

```
docker build -f deploy/docker/Dockerfile -t grimoire:0.1.0 .
docker compose -f deploy/docker/docker-compose.yml up -d
```

A container has no file dialog, so `--workspace <folder>` opens the mounted
folder at launch. That flag is a fork addition (`apps/desktop/src/main.rs`);
it calls `App::open_folder` before the first frame.

Read `deploy/docker/README.md` before relying on it: tray icon, global
shortcuts, notifications, native file dialogs, drag-out and speech are absent
or degraded in a container, and rendering is CPU-only.

Note: the `P:` share (`[Projects]` on beavernest) vetoes `.config`, so this
repository cannot be checked out over Samba. Work on a local clone or
server-side; see `~/projects/grimoire` on beavernest.

## Syncing with upstream

```
git fetch upstream --tags
git rebase v0.x.y        # or merge, this branch is ours
cargo +1.99.1-x86_64-pc-windows-gnu check -p desktop --all-targets --locked
cargo deny check
```

Rebase at least monthly, sooner when upstream ships a Wasmtime patch
advisory.
