#!/usr/bin/env bash
# rubyfunk — Steam Deck HOST update: rebuild from the current source + restart the services.
# Run on the Deck after pulling/rsyncing new source. Pairings, config, and the web login persist.
#
#   bash scripts/steamdeck/update.sh           # rebuild host (+web if installed) and restart
#   bash scripts/steamdeck/update.sh --pull    # `git pull` first (if the source is a git checkout)
#
# The branch the checkout follows is its channel: `stable` moves at each release, `main` is canary.
# Switch with the guided installer's --channel, or `git switch <branch>` then --pull. This script
# has no --channel of its own.
#
set -euo pipefail
# shellcheck source-path=SCRIPTDIR source=lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
SWITCH="  git -C $SRC fetch && git -C $SRC switch stable   # releases
  git -C $SRC fetch && git -C $SRC switch main     # canary"
# An ignored word would rebuild the same tree and report it as an update.
case "$*" in
    ""|--pull) ;;
    *) die "update.sh takes --pull or nothing, not '$*'. Nothing was rebuilt.
  To change channel, switch the branch, then run update.sh --pull:
$SWITCH" ;;
esac
[ -d "$SRC/crates/host/rubyfunk-host" ] || die "no rubyfunk source at $SRC (set RUBYFUNK_SRC)"
WEB=0; [ -f "$HOME/.config/systemd/user/rubyfunk-web.service" ] && WEB=1

# Once across the exec below, so a refused password isn't asked for again after the pull.
SUDO_OK=${PF_SUDO_OK:-}
[ -n "$SUDO_OK" ] || acquire_sudo "sudo needs your password to (re)apply the gamepad udev rule, vhci-hcd, input group, UDP buffers, and seats:"
# The version the console shows, in the same scheme as this channel's feed (build-version.sh).
PF_BUILD_VERSION="$(bash "$SRC/scripts/steamdeck/build-version.sh" "$SRC")"
# The door's seats run a copy only sudo moves, so a new build without it updates nothing they run.
if [ "$SUDO_OK" = 0 ] && door_on && { [ "${1:-}" = --pull ] || [ "$(door_version)" != "$PF_BUILD_VERSION" ]; }; then
    die "With Reachable without logging in on, an update needs your password. Nothing was pulled or rebuilt.
  Run this in Konsole and enter your password when asked:
  bash $SRC/scripts/steamdeck/update.sh --pull"
fi

if [ "${1:-}" = "--pull" ]; then
    [ -e "$SRC/.git" ] || die "$SRC is not a git checkout — rsync new source then run without --pull"
    check_source_origin
    BRANCH="$(git -C "$SRC" symbolic-ref -q --short HEAD)" \
        || die "$SRC isn't on a branch, so there is nothing to pull. Pick a channel, then re-run:
$SWITCH"
    # These committed files are bun2nix output. If a build left one modified, a pull that touches
    # it aborts. Restoring derived paths is lossless. Not `reset --hard`: this is the operator's
    # own checkout.
    git -C "$SRC" checkout -- web/bun.nix sdk/bun.nix 2>/dev/null || true
    log "git pull"
    git -C "$SRC" pull --ff-only origin "$BRANCH" \
        || die "git pull --ff-only failed in $SRC. If it named locally-modified files, this checkout
  has local changes: review them with 'git -C $SRC status', then commit or stash them (or discard
  one with 'git -C $SRC checkout -- <file>') and re-run. Nothing was rebuilt or restarted."
    ok "pulled"
    # Bash keeps running the text it read before the pull. Build with the pulled tree's recipe.
    PF_SUDO_OK="$SUDO_OK" RUBYFUNK_SRC="$SRC" RUBYFUNK_BOX="$BOX" exec bash "$SRC/scripts/steamdeck/update.sh"
fi

bash "$SRC/scripts/steamdeck/heal-box.sh" "$BOX"
log "Rebuilding host (release)"
# nvenc,vulkan-encode matches the packaged builds (deb/arch/rpm) — see install.sh.
# rubyfunk-encode-worker rides along: host and worker version-check each other over their socket
# and fall back to the in-process encoder on any mismatch, so an update must never move one
# without the other. rubyfunk-seats is the door's supervisor (door.sh).
distrobox enter "$BOX" -- bash -lc "set -e
export PATH=\$HOME/.cargo/bin:\$PATH CARGO_TARGET_DIR='$TARGET_DIR' RUBYFUNK_BUILD_VERSION='$PF_BUILD_VERSION'
cd '$SRC' && cargo build -r -p rubyfunk-host -p rubyfunk-encode-worker -p rubyfunk-seats --features rubyfunk-host/nvenc,rubyfunk-host/vulkan-encode"
MISSING="$({ ldd "$BIN" 2>/dev/null || true; } | awk '/not found/ {print $1}' | sort -u | tr '\n' ' ')"
[ -z "$MISSING" ] || die "the host rebuilt, but SteamOS still cannot load it. Missing: $MISSING
     Another rebuild will not help, and the services were left as they are. Report it:
     https://github.com/gunu3371/RubyFunk/issues"
ok "host rebuilt"
if [ "$WEB" = 1 ]; then
    log "Rebuilding web console"
    # --ignore-scripts, then `bun run codegen` explicitly: web has TWO install lifecycle scripts and
    # we want exactly one of them. `prepare` (= codegen: orval + paraglide + the i18n check) is
    # REQUIRED — src/api/gen, src/paraglide and src/routeTree.gen.ts are gitignored, and `prebuild`
    # only re-runs orval, so dropping codegen leaves the build without its i18n messages. But
    # `postinstall` (`bun2nix -o bun.nix`) writes a COMMITTED file, and an updater must never dirty
    # the tree it just pulled into, or the next `--pull` aborts. The SDK install below passes
    # --ignore-scripts too.
    distrobox enter "$BOX" -- bash -lc "set -e; export PATH=\$HOME/.bun/bin:\$PATH; cd '$SRC/web' && bun install --frozen-lockfile --ignore-scripts && bun run codegen && bun run build"
    ok "web rebuilt"
fi

# Plugin runner (scripting): rebuild the user-scoped runner payload (install.sh §2b) — also
# RETROFITS it onto older installs that predate it (the "plugin runner isn't installed" console
# state on SteamOS).
log "Rebuilding plugin runner (scripting)"
mkdir -p "$HOME/.local/bin" "$HOME/.local/lib/rubyfunk-scripting" "$HOME/.local/share/rubyfunk-scripting"
distrobox enter "$BOX" -- bash -lc "set -e; export PATH=\$HOME/.bun/bin:\$PATH; cd '$SRC/sdk' && bun install --frozen-lockfile --ignore-scripts && bun build src/runner-cli.ts --target=bun --outfile \"\$HOME/.local/share/rubyfunk-scripting/runner-cli.js\" && install -m0755 \"\$(command -v bun)\" \"\$HOME/.local/lib/rubyfunk-scripting/bun\""
grep -q 'attempt=' "$HOME/.local/share/rubyfunk-scripting/runner-cli.js" \
    || die "runner bundle missing the dynamic plugin import — wrong build"
cat > "$HOME/.local/bin/rubyfunk-scripting" <<'WRAP'
#!/bin/sh
# Generated by scripts/steamdeck/update.sh — user-scoped rubyfunk-scripting (see install.sh §2b).
exec "$HOME/.local/lib/rubyfunk-scripting/bun" "$HOME/.local/share/rubyfunk-scripting/runner-cli.js" "$@"
WRAP
chmod 0755 "$HOME/.local/bin/rubyfunk-scripting"
sed 's|^ExecStart=.*|ExecStart=%h/.local/bin/rubyfunk-scripting|' \
    "$SRC/scripts/rubyfunk-scripting.service" > "$HOME/.config/systemd/user/rubyfunk-scripting.service"
systemctl --user daemon-reload
ok "plugin runner rebuilt (on or off as you left it; turn it on: systemctl --user enable --now rubyfunk-scripting)"

# Status tray: rebuilt with the host, and retrofitted onto installs that predate it.
log "Rebuilding the status tray"
RUBYFUNK_SRC="$SRC" RUBYFUNK_BOX="$BOX" bash "$SRC/scripts/steamdeck/install-tray.sh"

# HDR gamescope (rubyfunk-gamescope): rebuild when the packaging tree changed or the installed
# binary stopped working — also RETROFITS it onto older installs that predate it (fast no-op
# otherwise). Best-effort; on failure the host streams SDR (see build-gamescope.sh).
log "HDR gamescope (rubyfunk-gamescope)"
RUBYFUNK_SRC="$SRC" RUBYFUNK_BOX="$BOX" bash "$SRC/scripts/steamdeck/build-gamescope.sh"

# Retrofit the post-OS-update rebuild check (install.sh §5) onto older installs: probes the host
# binary with ldd at session start and re-runs this script when a SteamOS update broke its links.
if [ ! -f "$HOME/.config/systemd/user/rubyfunk-rebuild-check.service" ]; then
    cat > "$HOME/.config/systemd/user/rubyfunk-rebuild-check.service" <<EOF
# Generated by scripts/steamdeck/update.sh — rebuild the host if a SteamOS update broke its libs.
[Unit]
Description=rubyfunk SteamOS post-update rebuild check
Before=rubyfunk-host.service

[Service]
Type=oneshot
ExecStart=$SRC/scripts/steamdeck/rebuild-check.sh
TimeoutStartSec=1800

[Install]
WantedBy=default.target
EOF
    chmod +x "$SRC/scripts/steamdeck/rebuild-check.sh" 2>/dev/null || true
    systemctl --user daemon-reload
    systemctl --user enable rubyfunk-rebuild-check.service 2>/dev/null || true
    ok "rubyfunk-rebuild-check.service installed (auto-rebuild after SteamOS updates)"
fi

CONFIG="$HOME/.config/rubyfunk"

# Secret hygiene, on update too. install.sh §3 sets these modes on a fresh install; a Deck that is
# only ever updated would keep older modes. This directory holds web.env (console login password +
# session secret), the mgmt token and the host key. Both chmods are idempotent.
[ -d "$CONFIG" ] && chmod 700 "$CONFIG" 2>/dev/null || true
if [ -f "$CONFIG/web.env" ] && find "$CONFIG/web.env" -maxdepth 0 -perm /0077 2>/dev/null | grep -q .; then
    chmod 600 "$CONFIG/web.env"
    warn "web.env was group/world-readable — an older install wrote it at the default umask."
    warn "Tightened to 0600, but that does NOT un-expose the password it already leaked to every"
    warn "local account. Reset it: put a RUBYFUNK_UI_PASSWORD line in $CONFIG/web.env, then"
    warn "  systemctl --user restart rubyfunk-web"
fi

# The console's certificate is a trusted peer, never a CA, in the user's NSS store. SteamOS runs
# no web-init.sh, so these lines are its copy (see there).
NSSDB="$HOME/.pki/nssdb"
if command -v certutil >/dev/null 2>&1 && [ -f "$NSSDB/cert9.db" ] &&
    certutil -L -d "sql:$NSSDB" 2>/dev/null | grep -E '^rubyfunk-console +[^ ]*C' >/dev/null; then
    pem=
    certutil -L -d "sql:$NSSDB" -n rubyfunk-console -a 2>/dev/null | while IFS= read -r line; do
        pem="$pem$line
"
        case "$line" in *'END CERTIFICATE'*)
            printf '%s' "$pem" | certutil -A -d "sql:$NSSDB" -n rubyfunk-console -t P,, -a || true
            pem= ;;
        esac
    done || true
fi

# Retrofit config that install.sh now writes but older installs predate (both idempotent):
# RADV_PERFTEST — Van Gogh RADV still gates VK_KHR_video_encode_* behind it; without it the
# Vulkan backend can't open and sessions silently fall back to VAAPI. The KWin .desktop —
# KWin only grants the restricted capture/input globals to the exe a .desktop authorizes.
HOST_ENV="$CONFIG/host.env"
if [ -f "$HOST_ENV" ] && ! grep -q '^RADV_PERFTEST=' "$HOST_ENV"; then
    printf '\n# Van Gogh RADV gates VK_KHR_video_encode_* behind this (Vulkan Video encode).\nRADV_PERFTEST=video_encode\n' >> "$HOST_ENV"
    ok "host.env: added RADV_PERFTEST=video_encode"
fi
mkdir -p "$HOME/.local/share/applications"
rm -f "$HOME/.local/share/applications/io.github.gunu3371.RubyFunk.Host.desktop"  # the CamelCase name
sed "s|^Exec=.*|Exec=$TARGET_DIR/release/rubyfunk-host|" "$SRC/packaging/linux/io.github.gunu3371.rubyfunk.host.desktop" \
    > "$HOME/.local/share/applications/io.github.gunu3371.rubyfunk.host.desktop"
ok "KWin desktop-capture authorization refreshed"

# The system tuning install.sh applies, from this checkout's files (lib.sh).
if [ "$SUDO_OK" = 1 ]; then
    apply_system_tuning
    [ "$WEB" = 0 ] || door_install
else
    warn "no usable sudo — SKIPPED gamepad/udev/vhci/UDP tuning (all root-only; no user-space alternative)."
    warn "A stock SteamOS 'deck' account has NO password — set one with 'passwd', then re-run. Gamepads stay"
    warn "Xbox-360 until this runs and you reboot."
    door_refresh
fi
echo
warn "If the controller still shows as an Xbox 360 pad, REBOOT the Deck once — the 'input' group and the"
warn "vhci-hcd module only become live for the host service after a reboot."
GRANT_SRC="$SRC/scripts/headless/kde-authorized"
GRANT_DST="$HOME/.local/share/flatpak/db/kde-authorized"
if [ ! -s "$GRANT_DST" ] && [ -s "$GRANT_SRC" ]; then
    mkdir -p "$(dirname "$GRANT_DST")"
    install -m644 "$GRANT_SRC" "$GRANT_DST"
    ok "seeded KDE RemoteDesktop grant (Desktop-mode input)"
fi

# The host unit follows scripts/rubyfunk-host.service; its ExecStart keeps this install's flags.
# GameStream is the console's setting and a unit flag locks its toggle, so an older install's
# --gamestream moves into the store and stays on.
HOST_UNIT="$UNITS/rubyfunk-host.service"
EXEC="$(sed -n 's/^ExecStart=//p' "$HOST_UNIT" 2>/dev/null | head -n1)"
case "$EXEC" in *" --gamestream"*)
    if "$BIN" settings set gamestream true >/dev/null; then
        EXEC="${EXEC/ --gamestream/}"
        ok "GameStream moved to the console's Host settings (still on)"
    else
        warn "GameStream stays pinned in $HOST_UNIT, so the console can't change it"
    fi ;;
esac
if [ -n "$EXEC" ]; then
    write_host_unit "$EXEC"
fi
# An older console unit pinned the port that unit flag held; it reads mgmt-endpoint, as install.sh's does.
[ "$WEB" = 0 ] || sed -i "s#set +a; export RUBYFUNK_MGMT_URL=https://127.0.0.1:[0-9]* #[ ! -f $CONFIG/mgmt-endpoint ] || . $CONFIG/mgmt-endpoint; set +a; export #" \
    "$UNITS/rubyfunk-web.service"
door_yield_web_unit
systemctl --user daemon-reload

log "Restarting services"
# --no-block: when this script runs INSIDE rubyfunk-rebuild-check.service (ordered
# Before=rubyfunk-host), a blocking restart would deadlock — the restart job waits for the
# check unit, which waits for this script, which waits for the restart. Enqueue and move on;
# systemd starts the service the moment the ordering allows.
systemctl --user restart --no-block rubyfunk-host.service
ok "rubyfunk-host restart queued"
if [ "$WEB" = 1 ]; then systemctl --user restart --no-block rubyfunk-web.service; ok "rubyfunk-web restart queued"; fi
# The runner was rebuilt above; try-restart leaves an opted-out runner off.
systemctl --user try-restart --no-block rubyfunk-scripting.service 2>/dev/null || true
echo
log "Updated. Status: systemctl --user status rubyfunk-host"
