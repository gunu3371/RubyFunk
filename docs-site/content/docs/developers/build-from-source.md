---
title: Build from source
description: Compile the host, a client, the web console or the Windows drivers from a clone, with the packages and commands each one needs.
---

Build any part of RubyFunk from a clone. Rust comes from [rustup](https://rustup.rs);
`rust-toolchain.toml` pins the version, and rustup installs it on the first build:

```sh
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
```

| To build | On | Go to |
|---|---|---|
| Everything in the Cargo workspace, to work on it | Ubuntu 26.04 | [Workspace prerequisites](#workspace-prerequisites) |
| A host to run, where no package fits | Linux | [Linux host](#linux-host) |
| The desktop client | Linux, Windows | [Linux client](#linux-client), [Windows host and client](#windows-host-and-client) |
| The host | Windows, macOS | [Windows host and client](#windows-host-and-client), [macOS host](#macos-host) |
| The drivers | Windows | [Windows drivers](#windows-drivers) |
| A phone, TV or Mac client | macOS, any | [Apple client](#apple-client), [Android client](#android-client) |
| The console, the plugin runner, this site | Any | [Web console, runner and docs site](#web-console-runner-and-docs-site) |

## Workspace prerequisites

The whole Cargo workspace, clients and tools included, builds on Ubuntu 26.04 with the packages CI
installs (`ci/rust-ci.Dockerfile`):

```sh
sudo apt install build-essential clang libclang-dev pkg-config cmake git curl \
  libpipewire-0.3-dev libopus-dev libwayland-dev libxkbcommon-dev \
  libgl-dev libegl-dev libgbm-dev libgtk-4-dev libadwaita-1-dev libsdl3-dev
git clone https://github.com/gunu3371/RubyFunk.git && cd rubyfunk
cargo build --workspace --locked
```

The first build downloads a prebuilt Skia (about 19 MB) for the console UI. Then enable the
[git hooks](/docs/developers/contributing#git-hooks).

## Linux host

The package repos are the supported way to run a host ([Install the host](/docs/install)). A
source build gets no packaged service and no updates.

Build with the `nvenc` and `vulkan-encode` features, as the packages do. Without `nvenc` an NVIDIA
box has no hardware encoder; without `vulkan-encode` AMD and Intel fall back to VAAPI, which needs a
keyframe to recover from every lost frame.

### Ubuntu / Debian

```sh
sudo apt install build-essential clang libclang-dev pkg-config cmake git curl \
  libpipewire-0.3-dev libopus-dev libwayland-dev libxkbcommon-dev libdrm-dev \
  libgl-dev libegl-dev libgbm-dev
git clone https://github.com/gunu3371/RubyFunk.git && cd rubyfunk
cargo build --release --locked -p rubyfunk-host -p rubyfunk-encode-worker \
  --features rubyfunk-host/nvenc,rubyfunk-host/vulkan-encode
```

### Fedora

```sh
sudo dnf install gcc gcc-c++ clang clang-devel cmake nasm git pkgconf-pkg-config \
  pipewire-devel wayland-devel libxkbcommon-devel opus-devel \
  mesa-libGL-devel mesa-libgbm-devel
git clone https://github.com/gunu3371/RubyFunk.git && cd rubyfunk
cargo build --release --locked -p rubyfunk-host -p rubyfunk-encode-worker \
  --features rubyfunk-host/nvenc,rubyfunk-host/vulkan-encode
```

Without `mesa-libGL-devel` the link fails with `cannot find -lGL`. To build an RPM instead, use the
CI toolchain: `docker build --build-arg FEDORA_VERSION=NN -f ci/fedora-rpm.Dockerfile -t pf-rpm ci`,
then run `packaging/rpm/build-rpm.sh` inside it.

### Arch (PKGBUILD)

The split `PKGBUILD` in `packaging/arch/` builds `rubyfunk-host`, `rubyfunk-client` and
`rubyfunk-seats`. Set `PF_WITH_WEB=1` to also build `rubyfunk-web` and `PF_WITH_SCRIPTING=1` for
`rubyfunk-scripting` (both need `bun`):

```sh
git clone https://github.com/gunu3371/RubyFunk.git && cd rubyfunk/packaging/arch
PF_SRCDIR="$(git rev-parse --show-toplevel)" makepkg -f --holdver   # builds the working tree
sudo pacman -U rubyfunk-host-*.pkg.tar.zst
```

NVENC and EGL come from `nvidia-utils`. On a builder without a GPU, link the CUDA stub first (the
`PKGBUILD` header says how). Packager notes:
[packaging/arch](https://github.com/gunu3371/RubyFunk/blob/main/packaging/arch/README.md). For
a SteamOS host use the [on-device installer](/docs/steamos-host) instead; it builds against the
running OS.

### Running what you built

The box also needs what [Requirements](/docs/requirements) lists for your GPU. Run the host from
inside your desktop session; it detects the compositor:

```sh
target/release/rubyfunk-host serve              # native clients only
target/release/rubyfunk-host serve --gamestream # plus Moonlight (trusted LAN only)
```

The host finds `rubyfunk-encode-worker` beside itself. Grant it the capability the packages
grant, so it can raise its GPU priority:
`sudo setcap cap_sys_nice=ep target/release/rubyfunk-encode-worker`.

To run the host as a user service from a clone at `~/rubyfunk`, copy
`scripts/rubyfunk-host.service` to `~/.config/systemd/user/`, then:

```sh
systemctl --user daemon-reload && systemctl --user enable --now rubyfunk-host
```

[Running as a service](/docs/running-as-a-service) covers the rest.

## Linux client

```sh
cargo build --release -p rubyfunk-client-linux -p rubyfunk-client-session -p rubyfunk-cli
target/release/rubyfunk-client
```

It needs GTK 4.20+, libadwaita 1.8+ and SDL3. The app starts `rubyfunk-session` from beside
itself, so build both. More:
[clients/linux](https://github.com/gunu3371/RubyFunk/blob/main/clients/linux/README.md).

## Windows host and client

Install the MSVC toolchain, CMake and LLVM (libclang). In PowerShell, keep the target path short:

```powershell
$env:CARGO_TARGET_DIR = 'C:\t'
cargo build --release -p rubyfunk-host --features nvenc,qsv
cargo build --release -p rubyfunk-tray
cargo build --release -p rubyfunk-capture-worker
cargo build --release --manifest-path crates/host/pf-seat-keeper/Cargo.toml
cargo build --release -p rubyfunk-client-windows -p rubyfunk-client-session -p rubyfunk-cli
```

`CARGO_HOME` must be an ASCII path; SDL3's build breaks otherwise. Pack the host installer, which
needs the tray, capture worker and seat keeper beside the host, with
`pwsh -File packaging\windows\pack-host-installer.ps1 -Version 0.0.0-dev -TargetDir C:\t\release`
(`-NoDriver` skips the driver build). More:
[packaging/windows](https://github.com/gunu3371/RubyFunk/blob/main/packaging/windows/README.md),
[clients/windows](https://github.com/gunu3371/RubyFunk/blob/main/clients/windows/README.md).

## Windows drivers

The drivers are a separate workspace that needs the WDK. `scripts/ci/ensure-windows-toolchain.ps1`
installs it. From an MSVC developer shell:

```powershell
cd packaging\windows\drivers
$env:Version_Number = '10.0.26100.0'
..\drivers-cargo.ps1 'build --release --locked'
```

`drivers-cargo.ps1` runs cargo through a short drive letter, because the CMake builds inside
overflow `MAX_PATH`. To install a build on a test box, run `deploy-dev.ps1 -Install` from an
elevated shell after stopping the host (`rubyfunk-host service stop`). Signing and the dev loop:
[packaging/windows](https://github.com/gunu3371/RubyFunk/blob/main/packaging/windows/README.md).

## macOS host

On a Mac with Apple silicon and Xcode:

```sh
cargo build --release --locked -p rubyfunk-host
```

macOS ties screen recording, input and virtual gamepads to a signed app, so a host that streams
the Mac's screen runs from `RubyFunk Host.app`, not as a bare binary. The scripts in
`packaging/macos/` assemble and sign that bundle; an ad-hoc signature works on your own Mac,
without virtual gamepads. Steps and signing modes:
[packaging/macos](https://github.com/gunu3371/RubyFunk/blob/main/packaging/macos/README.md).

## Apple client

On a Mac with Xcode 26.5:

```sh
rustup target add aarch64-apple-darwin x86_64-apple-darwin
bash scripts/build-xcframework.sh     # BUILD_IOS=1 / BUILD_TVOS=1 / BUILD_VISIONOS=1 add those slices
cd clients/apple && open RubyFunk.xcodeproj
```

tvOS and visionOS slices build on a pinned nightly with `rust-src`; the script names it. More:
[clients/apple](https://github.com/gunu3371/RubyFunk/blob/main/clients/apple/README.md).

## Android client

Install the Android SDK with NDK r30 (`30.0.14904198`), `cmake;3.22.1`, JDK 21 and
[cargo-ndk](https://github.com/bbqsrc/cargo-ndk):

```sh
cargo install cargo-ndk
rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
cd clients/android && ./gradlew :app:assembleDebug
```

The APK lands in `app/build/outputs/apk/debug/`. More:
[clients/android](https://github.com/gunu3371/RubyFunk/blob/main/clients/android/README.md).

## Steam Deck plugin

```sh
cd clients/decky
pnpm install && pnpm run package                # → out/rubyfunk-v<ver>.zip
DECK=deck@<deck-ip> pnpm run deploy              # install on a Deck and restart the loader
```

More: [clients/decky](https://github.com/gunu3371/RubyFunk/blob/main/clients/decky/README.md).

## Web console, runner and docs site

All three run on [Bun](https://bun.sh). Run `bun install` in the directory first.

| In | Run | You get |
|---|---|---|
| `web/` | `bun run dev` | The console on `http://localhost:47992`, talking to the host on `127.0.0.1:47990` |
| `web/` | `bun run build`, then `bun run start` | The production server from `.output/` |
| `sdk/` | `bun src/runner-cli.ts` | The runner with your scripts and installed plugins (`--list` shows them) |
| `docs-site/` | `bun run dev` | This site on `http://localhost:3001/docs` |

The console's dev server sends every API call with `RUBYFUNK_MGMT_TOKEN`: set it to the token in
the host's `mgmt-token` file, or every call fails. `RUBYFUNK_MGMT_URL` points it at another host.
More:
[web](https://github.com/gunu3371/RubyFunk/blob/main/web/README.md),
[sdk](https://github.com/gunu3371/RubyFunk/blob/main/sdk/README.md),
[docs-site](https://github.com/gunu3371/RubyFunk/blob/main/docs-site/README.md).

## Client builds on 32-bit ARM

A client that embeds `rubyfunk-core` can add the `chacha-aws-lc-rs` feature to cut streaming CPU
on 32-bit ARM devices such as webOS TVs. The client still has to ask for ChaCha20 when it connects;
hosts need no change.
