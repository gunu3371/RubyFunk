#!/bin/sh
# rubyfunk guided installer — PREVIEW.
#
#   curl -fsSL https://github.com/gunu3371/RubyFunk/raw/main/scripts/install.sh | sh
#   curl -fsSLO https://github.com/gunu3371/RubyFunk/raw/main/scripts/install.sh && sh install.sh --help   # read it first
#
# This is a stub. It checks that this is a Linux box it has a build for, downloads the
# `rubyfunk-setup` binary, verifies its sha256 and execs it with every argument and every
# RUBYFUNK_INSTALL_* variable untouched. The installer itself — distro detection, the guided
# screen, the plan it runs, uninstall, channel switching — lives in that binary
# (crates/install/rubyfunk-setup, design/installer-v2.md).
#
# THE STUB NEVER GROWS A FLAG. The binary owns the interface, so a copy of this file cached
# years ago keeps working against a newer installer. Anything that looks like a new option
# belongs in the binary, which is what parses it.
#
# The download and checksum share the HTTPS release origin.
#
# Exit codes: 0 done · 1 unsupported system / a step failed · 2 bad usage.
set -u

REPO_URL=${RUBYFUNK_REPO_URL:-https://github.com/gunu3371/RubyFunk}
REPO_URL=${REPO_URL%/}
REPO_URL=${REPO_URL%.git}
DOCS="$REPO_URL/blob/main/docs-site/content/docs"
INSTALL_DOC="$DOCS/(guide)/(install)/install.mdx"
CHANNEL_DIR=${RUBYFUNK_SETUP_VERSION:-latest}

die() { printf '\033[1;31m  xx\033[0m %s\n' "$*" >&2; exit 1; }

# --help is answered here so that "download it and read it first" stays meaningful: you can see
# what this file does without running it. The option list is the binary's and is printed by the
# binary, because only it knows what it accepts.
for arg in "$@"; do
    case "$arg" in
        -h|--help)
            cat <<EOF
rubyfunk guided installer (preview)

  curl -fsSL https://github.com/gunu3371/RubyFunk/raw/main/scripts/install.sh | sh

This script downloads the rubyfunk-setup binary, checks its sha256 and runs it. It takes no
options of its own — everything you pass is handed to the installer untouched, as is every
RUBYFUNK_INSTALL_* variable in the environment.

  sh install.sh --yes            install unattended, taking every default
  sh install.sh --dry-run        print every command it would run, change nothing
  sh install.sh --uninstall      remove the packages and the repo
  sh install.sh --demo PRESET    walk the whole flow against a canned box, changing nothing

Those four are the ones worth knowing before you start. The installer accepts more — component
and channel selection, the per-option environment twins, the Omarchy hand-off — and prints the
authoritative list itself: $INSTALL_DOC, or "rubyfunk-setup --help" once it is on the box.

Override the download for local work or CI:

  RUBYFUNK_SETUP_BIN=/path/to/rubyfunk-setup sh install.sh …

Docs: $INSTALL_DOC
EOF
            exit 0
            ;;
    esac
done

cat <<EOF

  rubyfunk guided installer — PREVIEW
  The per-distro pages stay the documented path; this automates them. Docs: $INSTALL_DOC

EOF

case "$(uname -s)" in
    Linux) ;;
    Darwin) die "this installer is for Linux hosts — macOS: $DOCS/(guide)/(install)/macos-host.mdx" ;;
    *) die "this installer is for Linux hosts — Windows: $DOCS/(guide)/(install)/windows-host.mdx" ;;
esac

case "$(uname -m)" in
    x86_64|amd64)   ARCH=x86_64 ;;
    aarch64|arm64)  ARCH=aarch64 ;;
    *) die "no rubyfunk-setup build for $(uname -m) — build from source: $DOCS/developers/build-from-source.md" ;;
esac

# RUBYFUNK_SETUP_BIN skips the download entirely. installer-smoke points it at the binary built
# from the pull request's own tree, so CI tests the checked-out code and never the published one.
if [ -n "${RUBYFUNK_SETUP_BIN:-}" ]; then
    [ -x "$RUBYFUNK_SETUP_BIN" ] || die "RUBYFUNK_SETUP_BIN=$RUBYFUNK_SETUP_BIN is not executable"
    exec "$RUBYFUNK_SETUP_BIN" "$@"
fi

command -v curl >/dev/null 2>&1 || die "curl is required (install it with your package manager first)"

TMP=$(mktemp -d) || die "Couldn't create a temporary directory"
trap 'rm -rf "$TMP"' EXIT INT TERM

NAME=rubyfunk-setup_$ARCH
if [ -n "${RUBYFUNK_SETUP_REGISTRY:-}" ]; then
    URL=${RUBYFUNK_SETUP_REGISTRY%/}/$CHANNEL_DIR/$NAME
else
    URL=$REPO_URL/releases/download/setup-$CHANNEL_DIR/$NAME
fi

curl -fsSL -o "$TMP/$NAME" "$URL" \
    || die "Couldn't download the installer from $URL — check your connection, or follow the page for your distro: $INSTALL_DOC"
curl -fsSL -o "$TMP/$NAME.sha256" "$URL.sha256" \
    || die "Couldn't download the installer's checksum from $URL.sha256 — $INSTALL_DOC"

# No checksum tool means the download cannot be verified, and an unverified binary does not get
# executed. Every distro this installer supports ships coreutils.
want=$(tr -d ' \t\n\r' < "$TMP/$NAME.sha256")
if command -v sha256sum >/dev/null 2>&1; then
    got=$(sha256sum "$TMP/$NAME" | awk '{print $1}')
elif command -v shasum >/dev/null 2>&1; then
    got=$(shasum -a 256 "$TMP/$NAME" | awk '{print $1}')
elif command -v openssl >/dev/null 2>&1; then
    got=$(openssl dgst -sha256 "$TMP/$NAME" | awk '{print $NF}')
else
    die "no sha256 tool (sha256sum, shasum or openssl) — can't verify the download: $INSTALL_DOC"
fi
[ -n "$want" ] || die "the published checksum for $NAME is empty — $INSTALL_DOC"
[ "$got" = "$want" ] || die "checksum mismatch for $NAME (got $got, expected $want) — the download is corrupt; retry, or follow $INSTALL_DOC"

chmod +x "$TMP/$NAME" || die "Couldn't make the installer executable"

# The trap cannot fire across exec, so the temporary directory outlives this shell, and the
# installer runs from it.
exec "$TMP/$NAME" "$@"
