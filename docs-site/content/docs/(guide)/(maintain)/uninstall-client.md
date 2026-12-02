---
title: Uninstalling a Client
description: Remove the RubyFunk app from the device you stream to, and clear what each client leaves behind.
---

Remove the RubyFunk app from any device you stream to, and see what each one leaves behind.

## Clients

Removing a client doesn't unpair it: unpair the device in the host's
[web console](/docs/web-console) too.

| Client | Remove | Left behind |
|---|---|---|
| Linux Flatpak | `flatpak uninstall --user --delete-data io.github.gunu3371.rubyfunk` | A `~/.config/rubyfunk` an older version used, if any; the Flatpak remote (`flatpak remotes --user`, then `flatpak remote-delete --user <name>`) |
| Linux packages | `sudo apt purge rubyfunk-client`, `sudo dnf remove rubyfunk-client` or `sudo pacman -Rns rubyfunk-client`; drop the repo [as for hosts](/docs/uninstall#linux-hosts) | `~/.config/rubyfunk` |
| Windows installer | **RubyFunk** in **Settings → Apps → Installed apps**, `winget uninstall gunu3371.RubyFunkClient`, or `& "$env:LOCALAPPDATA\Programs\RubyFunk\unins000.exe" /VERYSILENT`. Portable zip: delete the folder | `%APPDATA%\rubyfunk` |
| Windows MSIX | `Get-AppxPackage *gunu3371.rubyfunk \| Remove-AppxPackage` | `%APPDATA%\rubyfunk`, if present |
| macOS | Quit it and drag it from **Applications** to the Trash | — |
| iPhone, iPad, Apple TV | Delete the app; if you joined the beta, stop testing in **TestFlight** | — |
| Android, Android TV | Uninstall from Google Play or **Settings → Apps**; leave the testing program on the Play listing if you joined canary | — |
| Steam Deck (Decky) | Uninstall **RubyFunk** from Decky's plugin list ([Steam Deck → Uninstalling](/docs/steam-deck#uninstalling)) | The Steam shortcuts, the Steam Input template, the client and its settings: `~/.var/app/io.github.gunu3371.rubyfunk` for the Flatpak, `~/.config/rubyfunk` for a native client |
| LG webOS TV | Remove it from the TV's launcher | — |
