---
title: Install a Client
description: Install, update and remove the RubyFunk app on the device you stream to — Linux, Steam Deck, Windows, macOS, iPhone, iPad, Apple TV, Vision Pro, Android or an LG TV.
---

Install the RubyFunk app on the device you stream *to*, then [pair](/docs/pairing) it with your
host once. To pick between the apps, see [Clients](/docs/clients).

These links are the **stable** channel. For builds of `main`, see [Release Channels](/docs/channels).

## Pick your device

| Device | Install |
|--------|---------|
| Linux desktop or laptop | [Flatpak](#linux-desktop-flatpak), or the apt, dnf or pacman package |
| Steam Deck | [Decky plugin and Flatpak](/docs/steam-deck) |
| Windows 10 or 11 (x64, Arm64) | [Installer or winget](#windows) |
| Mac (macOS 14+) | [`.dmg`](#macos) |
| iPhone, iPad, Apple TV (17+), Apple Vision Pro | [App Store](#ios-ipados-apple-tv) |
| Android 9+ phone or TV | [Google Play or APK](#android) |
| LG webOS TV (webOS 5+) | [Homebrew Channel](#lg-webos-tv-community) |
| Samsung TV (2024+) | [Samsung TV](/docs/samsung-tv) (preview) |
| A browser | [Browser client](/docs/browser-client) (preview) |
| Anything else | [Moonlight](/docs/moonlight) |

## Linux desktop (Flatpak)

Works on any distro with Flatpak:

```sh
flatpak install --user https://flatpak.unom.io/io.github.gunu3371.rubyfunk.flatpakref
flatpak run io.github.gunu3371.rubyfunk
```

To use your package manager instead, add the RubyFunk repo from your distro's guide, then:

| Distro | Install |
|--------|---------|
| Ubuntu 26.04 or newer | `sudo apt install rubyfunk-client` ([packaging/debian](https://github.com/gunu3371/RubyFunk/blob/main/packaging/debian/README.md)) |
| Fedora 43 or newer | `sudo dnf install rubyfunk-client` ([Fedora](/docs/fedora)) |
| Arch | `sudo pacman -Syu rubyfunk-client` ([Arch Linux](/docs/arch)) |
| Bazzite, Fedora Atomic | Use the Flatpak. Layering with `rpm-ostree install rubyfunk-client` slows every OS update ([Bazzite](/docs/bazzite)). |

On Ubuntu 24.04, Debian and older distros the client package can't install: use the Flatpak.

Open **RubyFunk** from your app menu, or **RubyFunk Console** for the controller interface. Every
package, the Flatpak included, also installs the [`rubyfunk` command](/docs/clients#scripting-the-rubyfunk-cli)
for scripts.

## Windows

1. Download the installer. In PowerShell:

   ```powershell
   curl.exe -LO https://git.unom.io/api/packages/unom/generic/rubyfunk-client-windows/latest/punktfunk-client-setup_x64.exe
   ```

   On an Arm device, use `_arm64` in place of `_x64`. The file is also on every
   [release](https://github.com/gunu3371/RubyFunk/releases).
2. Run it. No admin prompt: it installs to `%LOCALAPPDATA%\Programs\RubyFunk`, registers
   `rubyfunk://` links, puts `rubyfunk` on your PATH and fetches the Windows App Runtime if it's
   missing.
3. Open **RubyFunk** from the Start menu, or **RubyFunk Console** for the controller interface
   (x64 only: the Arm64 build has no console yet).

**winget.** Add RubyFunk's source once, from an **elevated** PowerShell, then install. The install
needs no administrator rights, and on an Arm device winget picks the Arm64 build:

```powershell
winget source add -n rubyfunk https://winget.punktfunk.unom.io -t Microsoft.Rest
winget install gunu3371.RubyFunkClient
```

winget carries stable releases only. It's the same source as the
[host's](/docs/windows-host#winget).

**Steam overlay and Big Picture.** In Steam, **Add a Non-Steam Game** and browse to
`%LOCALAPPDATA%\Programs\RubyFunk\rubyfunk-client.exe` (or `rubyfunk-console.exe`).

**Portable zip and MSIX.** The same build ships as
`…/latest/rubyfunk-client-windows_x64-portable.zip` (unzip and run `rubyfunk-client.exe`; no
links, no PATH entry) and `…/latest/rubyfunk-client-windows_x64.msix`
(`Add-AppxPackage .\rubyfunk-client-windows_x64.msix`). Both need the
[Windows App Runtime 2.x](https://learn.microsoft.com/windows/apps/windows-app-sdk/downloads). The
MSIX can't be added to Steam.

## macOS

1. Download `RubyFunk-<version>.dmg` from the [releases page](https://github.com/gunu3371/RubyFunk/releases).
2. Open it and drag **RubyFunk** to **Applications**.

The Mac app is also in the [TestFlight beta](https://testflight.apple.com/join/Qr7uSemk).

## iOS, iPadOS, Apple TV

**[Get RubyFunk on the App Store](https://apps.apple.com/app/id6779991756)**. One app covers
iPhone, iPad, Apple TV and Apple Vision Pro.

For beta builds, install Apple's [TestFlight](https://apps.apple.com/app/testflight/id899247664)
app, then [join the RubyFunk beta](https://testflight.apple.com/join/Qr7uSemk).

Each [release](https://github.com/gunu3371/RubyFunk/releases) also carries `RubyFunk-<version>.ipa`
for sideloading with AltStore, SideStore or Sideloadly. For Apple TV, sideload
`RubyFunk-tvOS-<version>.ipa` with Sideloadly. Wake-on-LAN and the widget's host list need the App
Store build.

## Android

**[Get RubyFunk on Google Play](https://play.google.com/store/apps/details?id=io.github.gunu3371.rubyfunk)**.
The same app runs on phones, tablets and Android TV.

To skip Play, install the signed APK:

```text
https://git.unom.io/api/packages/unom/generic/rubyfunk-android/latest/punktfunk-android.apk
```

For canary builds, join the beta from the app's Play listing (open testing, anyone can join), or
use `canary` in place of `latest` in the APK link.

## LG webOS TV [#lg-webos-tv-community]

1. Turn on Developer Mode on the TV and install the [Homebrew Channel](https://www.webosbrew.org/)
   ([guide](https://www.webosbrew.org/guide/getting-started.html)).
2. In the Homebrew Channel, pick **RubyFunk** and install it. Or download the latest `.ipk` from
   the [client-webos releases](https://github.com/punktfunk/client-webos/releases/latest) and
   install it with `ares-install`.
3. Open **RubyFunk** from the TV's launcher.

## Keeping a client up to date

A client and a host don't need the same version. To update the host, see [Updating](/docs/updating).

| Client | Update |
|---|---|
| Flatpak | `flatpak update`, without `sudo`: `sudo` skips this install |
| apt, dnf, pacman | Your normal system upgrade, or [`rubyfunk-client --apply-update`](#the-linux-client-can-update-itself) |
| Fedora Atomic, layered | See below |
| Windows installer | Run the newer installer, or `winget upgrade gunu3371.RubyFunkClient`. Hosts and pairing are kept. |
| Windows MSIX or portable | Add the newer `.msix`, or unzip the newer build over the old one. An MSIX named `gunu3371.RubyFunk` is the older package and doesn't upgrade: remove it as below first. |
| macOS `.dmg` | Drag the newer app over the old one |
| iPhone, iPad, Apple TV | App Store, or TestFlight for the beta |
| Android | Google Play. For the APK, install the newer one over it. |
| Steam Deck (Decky) | The panel's update button: [Steam Deck → Updating](/docs/steam-deck#updating) |
| LG webOS | The Homebrew Channel, or install the newer `.ipk` |

**Fedora Atomic with a layered client.** `rpm-ostree upgrade` doesn't pick up a newer client while
the base image is unchanged. Run this, then reboot:

```sh
sudo rpm-ostree refresh-md --force
sudo rpm-ostree update --uninstall rubyfunk-client --install rubyfunk-client
```

**Moving from the MSIX to the installer.** Remove the MSIX first, then run the installer. The MSIX
takes its saved hosts and pairing with it, so pair again once:

```powershell
Get-AppxPackage *gunu3371.rubyfunk | Remove-AppxPackage
```

### The Linux client can update itself

```sh
rubyfunk-client --check-update    # installed vs available on this box's channel
rubyfunk-client --apply-update    # install it
```

`--check-update` exits **0** when up to date, **10** when an update is available, and **1** when it
couldn't tell. Add `--json` for machine-readable output. `--apply-update` needs you in the
`rubyfunk-update` group (no re-login needed):

```sh
sudo usermod -aG rubyfunk-update $USER
```

## Removing a client

See [Uninstalling → Clients](/docs/uninstall-client): the command for each client, and what stays
behind on the device and the host.
