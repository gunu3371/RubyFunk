# rubyfunk client — Flatpak (Steam Deck / SteamOS, and any flatpak distro)

CI builds the Linux client Flatpak from the [RubyFunk repository](https://github.com/gunu3371/RubyFunk).
The workflow exports a single-file bundle for each target architecture. It can also publish a
signed OSTree remote for updates or upload standalone bundles to a configured package registry.
On version tags, configure RUBYFUNK_RELEASE_TOKEN to attach the bundle to the GitHub release.

## Why flatpak for the Steam Deck

SteamOS `/usr` is read-only and image-based, and the system is **missing `libadwaita` and
`libSDL3`** — so a bare `rubyfunk-client` binary dropped into `~/.local/bin` won't run. Flatpak
is the Deck's native, update-survivable app path (the user already runs Moonlight and chiaki-ng
as flatpaks), and the bundle carries libadwaita (from `org.gnome.Platform//50`) + a bundled SDL3.
It carries no FFmpeg: since M10 the client decodes on the user's own GPU drivers (Vulkan Video,
VAAPI) with openh264 + rav1d as the CPU floor, so the runtime's `codecs-extra` extension — and the
encumbered-codec question it answered — no longer enter into it.

App id: **`io.github.gunu3371.rubyfunk`**, the same string as the Apple bundle id and the Android
application id. The old `io.github.gunu3371.RubyFunk` refs stay published, end-of-life with a rebase onto
it, so `flatpak update` moves an existing install.

## Install

Set RUBYFUNK_FLATPAK_REPO_URL to the RubyFunk OSTree server and install the stable client:

```sh
flatpak install --user "$RUBYFUNK_FLATPAK_REPO_URL/io.github.gunu3371.rubyfunk.flatpakref"
```

The canary descriptor is io.github.gunu3371.rubyfunk.canary.flatpakref. For an offline
install, download the architecture's .flatpak bundle from the workflow and pass it to
flatpak install --user. Install a newer bundle to update an offline install.

## Build locally / the CI fallback

CI builds this in a **`--privileged`** Fedora container, because `flatpak-builder` runs
`bubblewrap`, which needs user namespaces the default Docker executor denies. **If the Gitea
runner can't grant `--privileged`** (the job fails at `flatpak-builder` with
*"Creating new namespace failed: Operation not permitted"*), build it out-of-band and upload
by hand. The easiest place is **on the Deck itself** (it can run `org.flatpak.Builder`
user-scope, no root):

```sh
# On the Deck (or any flatpak box), one-time:
flatpak install --user -y flathub org.flatpak.Builder

# build-flatpak.sh auto-detects org.flatpak.Builder, generates cargo-sources.json (or reuses an
# existing one — see below), builds, and exports dist/rubyfunk-client-<version>.flatpak:
bash packaging/flatpak/build-flatpak.sh

```

> `cargo-sources.json` generation needs `python3` + `aiohttp` + `tomlkit`, which the Deck lacks.
> Generate it on a dev box (`build-flatpak.sh` does it, or run the upstream
> `flatpak-cargo-generator.py Cargo.lock -o packaging/flatpak/cargo-sources.json`), rsync it next
> to the manifest, and `build-flatpak.sh` reuses it (it only regenerates when the file is absent
> or `FORCE_GEN=1`).

> The Mac build host **cannot** build a Linux flatpak (no flatpak-builder for macOS), and
> home-worker-2 has no flatpak and no passwordless sudo to install it — so the Deck or the
> privileged CI container are the only two viable build sites.

### aarch64

The manifest builds for aarch64 as well as x86_64. Two things are architecture-specific, and both
are now expressed properly rather than hardcoded:

* **`PKG_CONFIG_PATH`** contains the runtime's multiarch directory. flatpak-builder does *not*
  shell-expand `env` values, so `${FLATPAK_ARCH}` would be taken literally — a `build-options.arch`
  override supplies the aarch64 string instead, inheriting everything else.
* **The prebuilt Skia archive** is per-target and pinned by sha256. There are now two `type: file`
  sources discriminated by `only-arches`, both landing on the same `dest-filename`, so
  `SKIA_BINARIES_URL` stays one literal path. Upstream publishes the aarch64 archive under the
  same skia commit hash and the same resolved-feature key (at 0.153:
  `ganesh-jpegd-jpege-pdf-textlayout-vulkan`), so on a skia-safe bump update both URLs and both
  hashes together. The feature key is **not** stable across bumps — 0.87 was
  `pdf-textlayout-vulkan`, `jpeg` entering skia-safe's defaults at 0.99 renamed it, and the
  `ganesh` engine feature joining it at 0.153 renamed it again.

```sh
ARCH=aarch64 bash packaging/flatpak/build-flatpak.sh
# -> dist/rubyfunk-client-<version>-aarch64.flatpak
```

`ARCH` defaults to this machine's, and the bundle name now carries the architecture so an x86_64
and an aarch64 build can coexist in `dist/`. This is **not** a cross-compile: flatpak-builder runs
the build in a sandbox for the target arch, so building aarch64 anywhere but an arm64 machine
needs qemu binfmt and is very slow.

CI builds aarch64 as a second leg of `flatpak.yml`, on a runner labelled `linux-arm64`, in the
image `rubyfunk-flatpak-ci-arm64` (a `docker.yml` `builders` row that runs on that runner). Both legs publish
into the same OSTree repo, so the `.flatpakref` installs the right arch on its own. The bundle is
`rubyfunk-client-<version>-aarch64.flatpak`, and the alias is `<channel>/rubyfunk-client-aarch64.flatpak`.
The leg is `continue-on-error` and never holds back x86_64.

The ARM runner pulls its builder image from the same registry as the x86_64 runner.

## Manifest

[`io.github.gunu3371.rubyfunk.yml`](io.github.gunu3371.rubyfunk.yml). Runtime `org.gnome.Platform//50`
(GTK 4.20 + libadwaita 1.8 ≥ the crate floors of v4_16 / v1_5), built on freedesktop-sdk 25.08,
with two build-time SDK extensions: `org.freedesktop.Sdk.Extension.rust-stable` (→ //25.08,
**rustc 1.96** — the GTK4 dep chain, e.g. pango-sys 0.22, needs ≥ 1.92, which the EOL GNOME-48 /
24.08 rust-stable at 1.89 could not provide) and `org.freedesktop.Sdk.Extension.llvm20` (libclang,
needed by bindgen in sdl3-sys / pyrowave-sys). **No libavcodec at any layer** — the client links no
FFmpeg since M10, so neither the SDK's stripped build nor the runtime's `codecs-extra` shadow of it
is involved; HEVC decodes on the GPU's own driver, and there is deliberately no software HEVC
rung (see the manifest header). A bundled
**SDL3 3.4.18** module (pinned to match `sdl3-sys 0.7.2+SDL-3.4.18`), and finish-args for Wayland +
`--device=all` (GPU/VAAPI render node + evdev + the hidraw char-devices SDL3 needs for DualSense)
+ the native `pipewire-0` socket (playback + mic) + `--share=network`. Alongside it:
`io.github.gunu3371.rubyfunk.desktop`, `io.github.gunu3371.rubyfunk.metainfo.xml`, `io.github.gunu3371.rubyfunk.svg` (all
installed by the manifest). No `vulkan-headers` module: it existed for `pf-ffvk`'s bindgen over
FFmpeg's `hwcontext_vulkan.h`, and ash generates its own bindings and dlopens the loader.
`cargo-sources.json` (the offline crate cache) is a pure function of
`Cargo.lock`; CI regenerates it each build and it is **gitignored** — generate it on any box with
network + `python3`/`aiohttp`/`tomlkit` (`build-flatpak.sh` does this automatically) and, for a
build host that lacks those (the Deck), rsync the generated file in alongside the manifest.

**Offline Skia:** the session binary's Skia console UI (`pf-console-ui` → `skia-safe`) normally
downloads prebuilt `libskia` binaries at build time, which is dead in the offline sandbox — so the
manifest pins a `skia-binaries-….tar.gz` source and points the build at it with
`SKIA_BINARIES_URL: file://…`. When bumping the `skia-safe`/`skia-bindings` crate version, update
that pinned tarball (URL + sha256) to the matching `skia-binaries` release **in the same commit**,
or the build breaks offline.

The failure is not a download error, because `file://` always succeeds — skia-bindings unpacks the
stale archive verbatim, *including the `bindings.rs` it was generated with*, so the new crate's
`src/defaults.rs` compiles against old bindings and the leg dies on missing associated consts
(`SkPathFillType::Default`, `SkPathDirection::Default` — they live in the generated `bindings.rs`,
so they travel with the archive, not the crate). Everything else in the offline chain is derived
from `Cargo.lock` and self-corrects; this tarball is the only hand-maintained pin, and the
0.87 → 0.99 bump (#193) left it behind.

## Configure publishing

Set the workflow variable RUBYFUNK_FLATPAK_REPO_URL to the public HTTPS origin of the
RubyFunk OSTree deployment. Set the following repository secrets:

- RUBYFUNK_FLATPAK_GPG_PRIVATE_KEY holds the base64-encoded armored private key.
  CI exports the corresponding public key into the install descriptors.
- RUBYFUNK_FLATPAK_DEPLOY_HOST, RUBYFUNK_FLATPAK_DEPLOY_USER,
  RUBYFUNK_FLATPAK_DEPLOY_SSH_KEY, and RUBYFUNK_FLATPAK_DEPLOY_KNOWN_HOSTS configure SSH.
  Set RUBYFUNK_FLATPAK_DEPLOY_PORT when the server uses a port other than 22.

The workflow deploys to ~/rubyfunk-flatpak on the SSH host. The Caddy container in server/
serves the repository and install descriptors on port 3230. Route the public HTTPS origin to it.

To also publish standalone bundles, set RUBYFUNK_FLATPAK_PACKAGE_URL to the generic package
endpoint for rubyfunk-client-flatpak. Set RUBYFUNK_FLATPAK_PACKAGE_USER and
RUBYFUNK_FLATPAK_PACKAGE_TOKEN to the package registry credentials.
