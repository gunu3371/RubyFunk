# rubyfunk on NixOS / Nix

The repo's `flake.nix` builds the host and the Linux client reproducibly, ships a NixOS module that
wires up everything the RPM and deb do, and carries a dev shell with the pinned toolchain.

Using it — adding the cache, importing the module, enabling the host — is
[the docs site](https://github.com/gunu3371/RubyFunk/blob/main/docs-site/content/docs/(guide)/(install)/nixos.mdx)'s job, and every option is declared with
its own `description` in [`nixos-module.nix`](nixos-module.nix). This file is what neither of those
can hold: how the packages are built, and the traps.

> **Platform:** `x86_64-linux` only, NixOS 24.11+ for `hardware.graphics`.

## What the flake provides

| Output | Contents |
| --- | --- |
| `packages.…rubyfunk-host` | `rubyfunk-host` + `rubyfunk-tray`, built with `nvenc` + `vulkan-encode` like CI |
| `packages.…rubyfunk-client` | `rubyfunk-client` (GTK4 shell) + `rubyfunk-session` (without the Skia OSD — see below) |
| `packages.…rubyfunk-web` | the management console (bun-built Nitro SSR bundle) |
| `packages.…rubyfunk-scripting` | the plugin/script runner (bun-bundled Effect SDK) |
| `packages.…rubyfunk-seats` | the seat supervisor, the door's helper, their units, tmpfiles rules and polkit rule, rewritten to the store path. The module points the door's host and console units at its own packages |
| `nixosModules.default` | `services.rubyfunk.host` / `.client` / `.web` / `.scripting` / `.seats` |
| `devShells.…default` | pinned Rust from `rust-toolchain.toml` + every system library |
| `checks.…nixos-module` | evaluates the module against real nixpkgs and asserts on the rendered units |
| `checks.…nixos-vm` | boots the module with the real packages in a VM: the user units run, the runner keeps its sandbox. Builds the host; CI runs it under the `ci:nix-rust` label |

One binary covers every GPU vendor: NVENC/CUDA entry points are `dlopen`'d at runtime, so the same
host runs on NVIDIA, AMD/Intel or software.

## Binary cache

A RubyFunk binary cache can supply the project's own store paths. Without one, Nix builds
RubyFunk and gamescope from source. Dependencies from nixpkgs can use cache.nixos.org.

The version carries `+g<rev>`, so every commit is its own store path and the cache holds only the
commits CI published. Each channel is a branch that CI moves only after a publish succeeds, so
`nix flake update` never lands on an uncached commit:

| Flake input | Moves on |
| --- | --- |
| `git+https://github.com/gunu3371/RubyFunk?ref=nix-stable` | each `v*` release tag |
| `git+https://github.com/gunu3371/RubyFunk?ref=nix-canary` | nightly when `main` moved, or a dispatch of `nix.yml` on `main` |
| `…?ref=v<x.y.z>` | never; the tag is published too |

A bare URL follows `main`, which is almost never the published commit.

Use the public signing key supplied by your RubyFunk cache operator.

**The module builds the host, client and gamescope from your nixpkgs.** They dlopen Mesa from
`/run/opengl-driver`, which loads only on the glibc it was built for or newer; a pinned nixpkgs
older than yours leaves AMD and Intel with no EGL, Vulkan or VA-API. The cache holds them only for
the nixpkgs in our `flake.lock`, so they hit it when your system's nixpkgs follows ours:

```nix
inputs.nixpkgs.follows = "rubyfunk/nixpkgs";
```

The canary nightly bumps that nixpkgs to the newest nixos-unstable and pushes the lock to `main` once
it built; a release carries the lock it was tagged with. Overlays or config that change Mesa,
PipeWire or another dependency still miss. The web console and runner load no driver and come from
the cache either way. `packages.…` stay pinned for `nix build` and `nix run`.

**`rubyfunk.inputs.nixpkgs.follows` turns the rest of the cache off.** Every store path is keyed by
the exact inputs it was built from, so pointing rubyfunk's nixpkgs at yours makes every path miss.
It buys one shared nixpkgs in the closure instead of two.

**Why not cachix.** RubyFunk self-hosts every other channel, and a Nix cache is static files behind
a web server, so it rides the same box and deploy key as the rest. It speaks plain binary-cache
protocol, so any nix client works with it.

## Development

```sh
nix develop        # pinned toolchain + all system libs
cargo build --release -p rubyfunk-host -p rubyfunk-client-linux -p rubyfunk-client-session
cargo build --release -p rubyfunk-tray     # its OWN invocation — see below
```

The shell exports an `LD_LIBRARY_PATH` including `/run/opengl-driver/lib` so `cargo run` finds the
GPU driver. `nix fmt` formats the `.nix` files.

## Traps

- **The tray builds in its own derivation, on purpose.** `rubyfunk-tray` uses `ksni`'s `async-io`
  zbus executor with no tokio runtime. Cargo unifies features across one `cargo build`, so
  co-building it with the host pulls the host's `ashpd → zbus/tokio` onto the tray's shared `zbus`,
  and the tray then panics at startup: *there is no reactor running*. A separate
  `-p rubyfunk-tray` invocation keeps its `zbus` on async-io; the host package copies the binary
  into its `$out`. The rpm and Arch builds split it the same way — and the `.deb` did **not**,
  despite comments claiming otherwise, so this shipped as a real crash-at-launch on Debian/Ubuntu
  until 2026-07-27.

- **Build tool is [crane](https://github.com/ipetkov/crane).** The lockfile carries `windows 0.62.2`
  from both crates.io *and* a pinned `microsoft/windows-rs` git rev, which
  `rustPlatform.importCargoLock` cannot vendor (colliding `name-version`). Crane vendors per-source
  and fetches the git rev via `builtins.fetchGit`, so there is no output hash to maintain. Those
  crates are `cfg(windows)`-gated — vendored, never compiled on Linux.

- **First build compiles from scratch.** There is no split dep cache: `pyrowave-sys` builds a CMake
  tree in its `build.rs` that a crane "dummy" source would drop. `nix develop` gives incremental
  rebuilds.

- **`bun.nix` drifts, and the devDependency hook is not the guarantee.** The bun packages use
  [bun2nix](https://github.com/nix-community/bun2nix), fetching `node_modules` one `fetchurl` per
  package straight from the lockfile's integrity hashes via a generated-and-committed `bun.nix`.
  There is no aggregate deps hash to bump. But the regeneration hook fires only on a local
  `bun install` that runs lifecycle scripts — never under `--ignore-scripts` (which is every CI bun
  install), and never on a **merge or rebase**, where git carries someone else's `bun.lock` change
  past a `bun.nix` generated before it and reports no conflict. That is how `web/bun.nix` shipped on
  main holding `brace-expansion@5.0.7` against a lockfile saying `5.0.8` for **553 commits**, with
  `nix build .#rubyfunk-web` broken the whole time, until an unrelated bump happened to close it by
  accident.

  The enforcement point is **`scripts/ci/check-bun-nix.sh`** (the `bun-nix` job in `ci.yml`,
  unfiltered so it sees the innocuous-looking commits drift arrives through). Fix any report with
  `scripts/ci/check-bun-nix.sh --fix`. **Never regenerate with a bare `bunx bun2nix`:** `bun.nix`
  has no schema stability across bun2nix versions, and an unpinned `bunx` uses whatever is newest.
  The flake input and the npm devDependency in `web/package.json` and `sdk/package.json` must name
  the same exact version — the script checks that too. Move all three together, then `--fix`.

- **`nix flake check` does NOT check the NixOS module.** For `nixosModules`, nix forces the value,
  asserts it is a lambda taking an open attribute set, and stops (its source still carries
  `// FIXME: if we have a 'nixpkgs' input, use it to check the module.`). Measured: a module setting
  a nonexistent option, referencing a nonexistent `pkgs` attribute **and** calling a nonexistent
  `lib` function passes clean, printing *all checks passed!*. So that line means nothing.
  [`module-check.nix`](module-check.nix) closes the gap by evaluating against real nixpkgs in a set
  of scenarios and asserting on what the module renders: the drop-ins over the packaged user units,
  and the system wiring. What the shipped unit itself declares is
  [`vm-test.nix`](vm-test.nix)'s to check. Two rules if you edit it: **keep every
  assertion pure Nix** (instantiating the derivation is what runs them, which is what lets the cheap
  `--no-build` CI leg cover it), and **assert list-valued unit fields on the evaluated lists**, not
  the rendered text — systemd renders `After=` as one space-separated line, so an `hasInfix` on it
  silently depends on ordering.

- **The session's Skia OSD is off under Nix.** `skia-safe`'s build *downloads* a prebuilt Skia,
  which the network-less build sandbox forbids, and a from-source build pulls the whole
  gn/ninja/python toolchain. The feature is explicitly droppable, so the Nix build compiles the
  session `--no-default-features --features pyrowave`. Everything streams; only the optional
  on-glass stats overlay and the console are absent. The GTK shell builds without its `console`
  feature too, so it shows no Console button, and this build does **not** install
  `io.github.gunu3371.rubyfunk.console.desktop`.

- **Commit `flake.lock`.** It pins nixpkgs, crane, rust-overlay and bun2nix.

CI runs three tiers (`nix.yml`): `nix flake check --no-build` evaluates every output including the
module check; the two bun packages are built for real on every PR; and a `v*` tag, the nightly or a
dispatch on `main` builds the Rust packages and `rubyfunk-gamescope` and publishes them to the
cache. A `flake.lock` bump that breaks the gamescope patches therefore goes red within a day rather
than in an operator's rebuild.

## Cache infrastructure

The Caddy container in [server/](server/) serves the Nix binary cache. Publish the signed
store paths, their narinfo files, and nix-cache-info at the cache root. Route the RubyFunk
HTTPS endpoint to Caddy. Missing store paths return HTTP 404 so Nix can build them locally.

### Operational notes

- Only rubyfunk's own store paths are published. The publish asserts every built output matches
  that filter, so a future `pname` change fails the build instead of silently dropping a package.
- `rsync` runs **without** `--delete` so a client mid-download is never pulled out from under, and
  NARs upload *before* narinfos — a narinfo whose NAR has not landed is a hard failure for whoever
  fetches it in that window, while an unreferenced NAR is merely invisible.
- Growth is bounded by [`server/prune.sh`](server/prune.sh): it evicts narinfos untouched for 30
  days except the latest stable release's (`stable.narinfos`, written by the tag publish), then
  sweeps unreferenced NARs older than a day. Publishes can overlap, so a younger orphan may belong
  to one in flight. Self-check with `--self-test`.
- A user on a pinned rev older than the eviction window falls back to building from source, which is
  the pre-cache status quo.
