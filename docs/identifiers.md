# Identifiers

RubyFunk uses `io.github.gunu3371.rubyfunk` with lowercase dotted suffixes.
Punktfunk uses a separate set of application and installation identifiers.

| Platform | Identifiers |
| --- | --- |
| Apple client | Bundle `io.github.gunu3371.rubyfunk`, widget suffix `.widgets`, App Group `group.io.github.gunu3371.rubyfunk`, Keychain services `io.github.gunu3371.rubyfunk` and `io.github.gunu3371.rubyfunk.local` |
| macOS host | Bundle and LaunchAgent `io.github.gunu3371.rubyfunk.host`, app `RubyFunk Host.app` |
| Android | Application ID and Kotlin package `io.github.gunu3371.rubyfunk`, JNI prefix `Java_io_github_gunu3371_rubyfunk_` |
| Linux client | Flatpak, AppStream, GTK, Wayland and icon ID `io.github.gunu3371.rubyfunk`, console ID `io.github.gunu3371.rubyfunk.console` |
| Linux host | KWin grant `io.github.gunu3371.rubyfunk.host.desktop`, D-Bus `io.github.gunu3371.rubyfunk.shell`, polkit `io.github.gunu3371.rubyfunk.dm-helper` |
| GNOME Shell | `rubyfunk-windows@gunu3371.github.io` |
| Windows | MSIX `io.github.gunu3371.rubyfunk`, AUMIDs `io.github.gunu3371.rubyfunk.client` and `io.github.gunu3371.rubyfunk.tray` |
| Windows service and task | `RubyFunkHost` and `RubyFunkScripting` |
| Windows uninstall GUIDs | Host `83A06109-E816-5458-906C-CA987C55D3A4`, client `4A50073A-5798-51F0-8918-F3260AE0F3F5` |
| winget | `gunu3371.RubyFunkHost` and `gunu3371.RubyFunkClient` |

Executables, packages, configuration directories and systemd units use `rubyfunk`.
Windows registry product keys use `RubyFunk`. Plugin AppContainer names use
`rubyfunk.plugin.<id>`. Deep links use `rubyfunk://` and DNS-SD uses `_rubyfunk._udp`.
C symbols use `rubyfunk_`, Swift modules use `RubyFunk`, and environment variables use
`RUBYFUNK_`. The JavaScript packages are `@rubyfunk/host` and `@rubyfunk/plugin-kit`.

## Install compatibility

Install RubyFunk alongside Punktfunk with separate application data and credentials.
Pair devices again and configure the new install. Build the host, workers, drivers, clients
and native libraries from the same RubyFunk revision, with headers for C ABI 79.
The update feed points at the fork's release downloads. Publishing signed channel manifests
and provisioning distribution credentials are separate release tasks.

The wire versions `punktfunk/1` and `punktfunk/2`, ALPN `pkf1` and `pkf2`, pairing proof labels,
device-auth and unlock contexts, and WebTransport attestation prefix `punktfunk-wt-cert-v1:`
keep their existing values. GameStream discovery keeps `_nvstream._tcp`.

## Stable within the fork

Keep package IDs, App Groups, Windows uninstall GUIDs, winget product codes and
AppContainer names stable after release. They determine upgrades and access grants.
Keep the macOS host bundle ID stable for HID Virtual Device entitlements and privacy grants.
Keep the Windows emulator store identity `NT SERVICE\RubyFunkEmulators` stable for inherited
folder permissions. The systemd-sysext image name `rubyfunk` matches its extension-release file.
