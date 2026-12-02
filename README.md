# RubyFunk

An independent fork of Punktfunk, bringing Rubylight-inspired packed 4:4:4 streaming to AMD GPUs across multiple client platforms.

Based on [Punktfunk](https://git.unom.io/unom/punktfunk). The initial packed path targets a
Windows AMD host and macOS client, using the existing **Full chroma** preference. Other clients
keep their existing stream format. See the [format and license review](docs/adr/0003-packed444.md)
and [validation status](docs/packed444-validation.md) before deploying this experimental path.

RubyFunk keeps the original Punktfunk logo geometry and lettering in Rubylight colors.
Source builds include the recolored app icons. See [brand assets](docs/branding.md) for the
palette, platform sources and regeneration commands.

The upstream project information follows.

<p align="center">
  <img src="assets/rubyfunk-logo.svg" alt="RubyFunk" width="320" />
</p>

<p align="center"><b>Low-latency desktop and game streaming with first-class Linux and Windows hosts.</b></p>

Run the host on a Linux or Windows PC or a Mac and stream your desktop or games to a Mac, PC,
phone, tablet or TV. Each client gets **its own virtual display at its own native resolution and refresh rate**,
so a laptop at 1080p60 and a TV at 4K can stream from one box at once without rearranging your real
monitors.

📖 **[Upstream documentation](https://docs.punktfunk.unom.io)** —
[How it works](https://docs.punktfunk.unom.io/docs/how-it-works) ·
[Quick start](https://docs.punktfunk.unom.io/docs/quickstart) ·
[Support matrix](https://docs.punktfunk.unom.io/docs/support-matrix) (what works where) ·
[Roadmap](https://improve.unom.io/p/punktfunk/roadmap)

[RubyFunk issues](https://github.com/gunu3371/RubyFunk/issues) · Upstream community on
[Discord](https://discord.gg/wzEGg9y45z) and [r/Punktfunk](https://www.reddit.com/r/Punktfunk/).

🔒 Vulnerabilities go privately to **security@punktfunk.com**, not to an issue — [SECURITY.md](SECURITY.md).

## What makes it different

- **Displays you configure, not just create.** Keep a game's display alive across disconnects so a
  reconnect drops straight back in; make the stream your sole desktop or extend alongside your
  monitors; turn several devices into monitors of one desktop. Presets in the console —
  [Virtual displays](https://docs.punktfunk.unom.io/docs/virtual-displays).
- **A real virtual display on Windows, too.** Linux uses per-compositor virtual outputs; Windows
  gets the same on-the-fly display from RubyFunk's own signed IddCx driver (`pf-vdisplay`) — no
  dummy HDMI plug, no Desktop Duplication or WGC screen-scraping, and it survives the secure desktop
  (UAC, lock screen).
- **GPU end to end.** Frames reach the encoder with no CPU copies (dmabuf → CUDA/Vulkan → NVENC on
  Linux; NVENC/AMF/QSV/Media Foundation on Windows). On a wired link,
  [PyroWave](https://docs.punktfunk.unom.io/docs/pyrowave) — an intra-only wavelet codec run as
  Vulkan compute — spends bandwidth to cut codec latency by an order of magnitude, and every frame
  is a keyframe, so loss costs one frame instead of a recovery round-trip.
- **Two protocols, one process.** `punktfunk/2` is the native plane: QUIC on one UDP port, with a
  GF(2¹⁶) Leopard-RS FEC + AES-GCM media plane that breaks the ~1 Gbps FEC wall, mid-stream mode
  renegotiation. `serve --gamestream` additionally serves any
  [Moonlight](https://moonlight-stream.org/) client — opt-in, trusted-LAN only, because GameStream
  has inherent on-path weaknesses.
- **A library that fills itself.** Steam and non-Steam titles appear as a grid on every client, and
  [plugins](https://docs.punktfunk.unom.io/docs/plugins) add their own sources — ROM Manager,
  Playnite, Ubisoft Connect, Battle.net, itch.io, Flatpak and more.
- **Secure by default.** One-time SPAKE2 **PIN pairing**, then pinned-identity reconnects. No
  accounts, no cloud. Hosts advertise over mDNS, so clients find them without typing an IP.

## Install RubyFunk

Download the host and client for your platform from [RubyFunk releases](https://github.com/gunu3371/RubyFunk/releases).
On Windows, run the matching `rubyfunk-host-setup-*.exe` from the release.

To build the host from source, clone RubyFunk.

```sh
git clone https://github.com/gunu3371/RubyFunk.git
cd RubyFunk
```

Follow the [build guide](docs-site/content/docs/developers/build-from-source.md) or the packaging instructions
for [Windows](packaging/windows/README.md), [macOS](packaging/macos/README.md) and
[Linux](packaging/README.md). Use the same revision for the host and client. The native
[Apple](clients/apple/README.md), [Android](clients/android/README.md), [Windows](clients/windows/README.md) and
[Linux](clients/linux/README.md) clients each have their own build instructions.

See [install compatibility](docs/identifiers.md#install-compatibility) for the identities that
change when moving from Punktfunk. Native clients discover RubyFunk hosts over mDNS and pair
with a one-time PIN. Moonlight clients connect through the optional GameStream plane.

## Develop

Building, testing and contributing are in the
**[developer docs](https://docs.punktfunk.unom.io/docs/developers)**:
[Architecture](https://docs.punktfunk.unom.io/docs/developers/architecture) ·
[How a session works](https://docs.punktfunk.unom.io/docs/developers/sessions) ·
[Code map](https://docs.punktfunk.unom.io/docs/developers/code-map) ·
[Build from source](https://docs.punktfunk.unom.io/docs/developers/build-from-source) ·
[Testing](https://docs.punktfunk.unom.io/docs/developers/testing) ·
[Contributing](https://docs.punktfunk.unom.io/docs/developers/contributing).

## Use of AI

This project uses AI for writing code. The rules the agents follow are in [AGENTS.md](AGENTS.md).

## License

Licensed under either of

- Apache License, Version 2.0 ([LICENSE-APACHE](LICENSE-APACHE) or
  <https://www.apache.org/licenses/LICENSE-2.0>)
- MIT license ([LICENSE-MIT](LICENSE-MIT) or <https://opensource.org/licenses/MIT>)

at your option — `SPDX-License-Identifier: MIT OR Apache-2.0`.

### Contribution

Unless you explicitly state otherwise, any contribution intentionally submitted for inclusion in
the work by you, as defined in the Apache-2.0 license, shall be dual licensed as above, without any
additional terms or conditions. See [CONTRIBUTING.md](CONTRIBUTING.md).

### Third-party components

RubyFunk's own source is MIT/Apache-2.0. Shipped binaries additionally link third-party components
under their own (permissive) licenses — see [`THIRD-PARTY-NOTICES.txt`](THIRD-PARTY-NOTICES.txt)
(regenerate with `scripts/gen-third-party-notices.sh`). Nothing links FFmpeg any more: host encode
went native in 2026-09, and the clients decode natively.

### Trademarks

RubyFunk is an independent project and is **not affiliated with, endorsed by, or sponsored by**
NVIDIA, Microsoft, Sony, Valve, or the Moonlight project. "GameStream", "Moonlight", "Xbox",
"DualSense", "DualShock", and "PlayStation" are trademarks of their respective owners and are used
here only to describe interoperability.
