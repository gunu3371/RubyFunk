---
title: Uninstalling a SteamOS Host
description: Remove the host you built on a Steam Deck or another SteamOS box — the services, the build container, the files under your home and the root-owned tuning.
---

Remove a RubyFunk host you built on a Steam Deck or another SteamOS box, including the files that
would otherwise survive every SteamOS update.

## SteamOS / Steam Deck host (on-device build)

There is no uninstall script. `sh install.sh --uninstall` only stops the services; do the rest by
hand, in this order.

1. Stop and remove the user services:

   ```sh
   systemctl --user disable --now rubyfunk-host rubyfunk-web \
     rubyfunk-scripting rubyfunk-rebuild-check
   rm -f ~/.config/systemd/user/rubyfunk-*.service
   rm -rf ~/.config/systemd/user/rubyfunk-*.service.d
   systemctl --user daemon-reload
   sudo loginctl disable-linger "$USER"      # only if nothing else on the Deck needs it
   ```

2. Remove the build container and the files under your home:

   ```sh
   distrobox rm -f pf2                       # the build container (~1 GB)
   rm -f  ~/.local/bin/rubyfunk-scripting ~/.local/bin/rubyfunk-gamescope
   rm -rf ~/.local/lib/rubyfunk-scripting ~/.local/share/rubyfunk-scripting
   rm -f  ~/.local/share/rubyfunk/gamescope.stamp
   rm -f  ~/.local/share/applications/io.github.gunu3371.rubyfunk.host.desktop
   rm -f  ~/.local/bin/rubyfunk-tray ~/.config/autostart/io.github.gunu3371.rubyfunk.tray.desktop
   rm -f  ~/.local/share/applications/io.github.gunu3371.rubyfunk.starthost.desktop
   rm -f  ~/.local/share/icons/hicolor/*/apps/rubyfunk-tray*.png
   rm -rf ~/rubyfunk                        # the source checkout and its build
   ```

   The container shares your home, so `~/.cargo`, `~/.rustup` and `~/.bun` are there too. Delete
   them only if nothing else of yours uses Rust or bun.

3. If you set up [Reachable without logging in](/docs/profiles#on-linux), turn it off under
   **Profiles** first, then remove it. The last line deletes every seat's home and the shared
   games folder:

   ```sh
   sudo systemctl disable --now rubyfunk-web-door rubyfunk-door rubyfunk-seats \
     var-lib-rubyfunk.mount 'var-lib-rubyfunk\x2dseats.mount'
   sudo rm -rf /opt/rubyfunk /etc/systemd/system/rubyfunk-seat@.service.d
   sudo rm -f /etc/systemd/system/rubyfunk-{seats,seat@,door,web-door,door-on@,door-off@}.service \
     /etc/systemd/system/var-lib-rubyfunk*.mount \
     /etc/systemd/system/user@.service.d/50-rubyfunk-seats.conf \
     /etc/systemd/user/rubyfunk-scripting.service /etc/pam.d/rubyfunk-seat \
     /etc/polkit-1/rules.d/49-rubyfunk-door.rules \
     /etc/udev/rules.d/65-rubyfunk-seats.rules /etc/tmpfiles.d/rubyfunk-seats.conf
   sudo rm -rf /home/.steamos/offload/var/lib/rubyfunk /home/.steamos/offload/var/lib/rubyfunk-seats
   ```

   Each seat's account stays: `getent passwd | grep rubyfunk-seat=` lists them for
   `sudo userdel`, and `sudo userdel rubyfunk` removes the door's. Then drop the groups it used:
   `sudo groupdel rubyfunk-door; sudo groupdel rubyfunk-update; sudo groupdel rubyfunk-games`.

4. Remove the root-owned tuning. Don't skip it: the keep-list entry carries these files through
   every SteamOS update.

   ```sh
   sudo rm -f /etc/atomic-update.conf.d/rubyfunk.conf \
              /etc/udev/rules.d/60-rubyfunk.rules \
              /etc/modules-load.d/rubyfunk.conf \
              /etc/sysctl.d/99-rubyfunk-net.conf \
              /etc/NetworkManager/dispatcher.d/90-rubyfunk-frame-adapter \
              /etc/systemd/system/user@.service.d/50-rubyfunk-nice.conf
   sudo udevadm control --reload-rules
   sudo systemctl daemon-reload
   ```

5. Optional: `rm -rf ~/.config/rubyfunk` for a clean slate, and
   `sudo gpasswd -d "$USER" rubyfunk; sudo groupdel rubyfunk`. If you had no KDE RemoteDesktop
   grant before, the installer seeded `~/.local/share/flatpak/db/kde-authorized`; delete it if
   nothing else relies on it. Your `input` group membership is harmless to keep.
