#!/usr/bin/env bash
# Publish a RubyFunk sysext image or re-sign a verified feed with --seal.
# RUBYFUNK_SYSEXT_FEED_URL ends in /rubyfunk-sysext. Set RUBYFUNK_SYSEXT_FEED_USER and
# RUBYFUNK_SYSEXT_FEED_TOKEN for registry write access. Supply the armored private key in
# RUBYFUNK_SYSEXT_SIGNING_KEY and the public keyring in RUBYFUNK_SYSEXT_PUBLIC_KEY_FILE.
# KEEP controls how many images to retain. Zero retains all images.
set -euo pipefail

SEAL=0
if [ "${1:-}" = --seal ]; then
  SEAL=1; FEED="${2:?usage: publish-sysext-feed.sh --seal <feed>}"; RAW=""
else
  FEED="${1:?usage: publish-sysext-feed.sh <feed> <image.raw>}"
  RAW="${2:?usage: publish-sysext-feed.sh <feed> <image.raw>}"
  [ -f "$RAW" ] || { echo "no such image: $RAW" >&2; exit 1; }
fi
FEED_URL="${RUBYFUNK_SYSEXT_FEED_URL:?Set RUBYFUNK_SYSEXT_FEED_URL}"
FEED_URL="${FEED_URL%/}"
case "$FEED_URL" in
  https://git.unom.io/*|https://*.unom.io/*) echo "Set a RubyFunk feed URL." >&2; exit 1 ;;
  https://*/rubyfunk-sysext) ;;
  *) echo "Set an HTTPS feed URL ending in /rubyfunk-sysext." >&2; exit 1 ;;
esac
[[ "$FEED" =~ ^f[0-9]+(-canary)?$ ]] || { echo "Invalid sysext feed: $FEED" >&2; exit 1; }
KEEP="${KEEP:-0}"
AUTH=(--user "${RUBYFUNK_SYSEXT_FEED_USER:?Set RUBYFUNK_SYSEXT_FEED_USER}:${RUBYFUNK_SYSEXT_FEED_TOKEN:?Set RUBYFUNK_SYSEXT_FEED_TOKEN}")
BASE="$FEED_URL/$FEED"
PUBLIC_KEY="${RUBYFUNK_SYSEXT_PUBLIC_KEY_FILE:?Set RUBYFUNK_SYSEXT_PUBLIC_KEY_FILE}"
: "${RUBYFUNK_SYSEXT_SIGNING_KEY:?Set RUBYFUNK_SYSEXT_SIGNING_KEY}"

WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT
SUMS="$WORK/SHA256SUMS"
SIG="$WORK/SHA256SUMS.asc"
FETCHED="$WORK/SHA256SUMS.fetched"   # exactly what the registry served, before normalization

mkdir -m 700 "$WORK/public"
# The first trusted key signs new releases. Later keys verify older releases.
SIGNER="$(GNUPGHOME="$WORK/public" gpg --batch --quiet --with-colons --import-options show-only \
  --import "$PUBLIC_KEY" 2>/dev/null | awk -F: '/^fpr:/ && !seen++ {print $10}')"
[ -n "$SIGNER" ] || { echo "Read the RubyFunk sysext public key." >&2; exit 1; }

# Carry forward only entries from a verified manifest bound to this feed.
read_manifest() {
  local sums_code sig_code home status
  : > "$SUMS"; : > "$FETCHED"; LIVE_SIGNER=
  sums_code="$(curl -sSL "${AUTH[@]}" -o "$FETCHED" -w '%{http_code}' "$BASE/SHA256SUMS")" \
    || { echo "fetch $BASE/SHA256SUMS" >&2; exit 1; }
  sig_code="$(curl -sSL "${AUTH[@]}" -o "$WORK/live.asc" -w '%{http_code}' "$BASE/SHA256SUMS.asc")" \
    || { echo "fetch $BASE/SHA256SUMS.asc" >&2; exit 1; }
  case "$sums_code $sig_code" in
    "404 404") : > "$FETCHED"; return 1 ;;
    "200 200"|"200 404"|"404 200") ;;
    *) echo "$BASE answers SHA256SUMS $sums_code, SHA256SUMS.asc $sig_code — refusing to publish over a feed it can't read" >&2
       exit 1 ;;
  esac
  if [ "$sums_code $sig_code" = "200 200" ]; then
    home="$(mktemp -d)"; chmod 700 "$home"
    GNUPGHOME="$home" gpg --batch --quiet --import "$PUBLIC_KEY" 2>/dev/null || :
    status="$(GNUPGHOME="$home" gpg --batch --quiet --status-fd 1 --verify "$WORK/live.asc" \
      "$FETCHED" 2>/dev/null || :)"
    rm -rf "$home"
    LIVE_SIGNER="$(printf '%s\n' "$status" | awk '$2 == "VALIDSIG" {print $NF; exit}')"
  fi
  if [ -z "$LIVE_SIGNER" ] || [ "$(sed -n 's/^# FEED //p' "$FETCHED" | head -n1)" != "$FEED" ]; then
    echo "::warning::$BASE holds no manifest signed by the configured key for $FEED (an upload cut short, or not ours); nothing of it is carried or signed"
    : > "$FETCHED"; LIVE_SIGNER=; return 1
  fi
  grep -E '^[0-9a-f]{64}  [^ ]+$' "$FETCHED" > "$SUMS" || :
}

# bind_manifest — stamp the feed name and a publish serial INTO the bytes about to be signed.
#
# A bare checksum list binds nothing: the signature proves "we signed these bytes", never "…for the
# stable feed, this month". So anyone who can WRITE the registry without holding the key — a leaked
# write:package token — can copy this feed's manifest, signature and images into another
# channel's path, or put an old pair back, and every box verifies them happily and merges the
# result over /usr. rubyfunk-sysext(8) refuses a manifest whose FEED is not the feed it fetched
# and one whose SERIAL is below the highest it has accepted, which is the same channel-binding
# + monotonic-serial pair the Rust updater enforces on its own manifest
# (crates/core/pf-update-check/src/{manifest,floor}.rs). Comment lines, so a `#`-skipping checksum
# reader and the clients' image-line parsers are both unaffected by them.
bind_manifest() {
  local serial prev
  serial="$(date +%s)"
  # Monotonic per feed, and never below what the feed already claims. Clients keep the highest
  # serial they have accepted and refuse anything lower, so one runner with a fast clock would
  # otherwise lock every box out of this feed until wall-clock caught up.
  prev="$(sed -n 's/^# SERIAL //p' "$FETCHED" | head -n1)"
  case "$prev" in ''|*[!0-9]*) prev=0 ;; esac
  [ "$serial" -gt "$prev" ] || serial=$((prev + 1))
  { printf '# FEED %s\n# SERIAL %s\n' "$FEED" "$serial"; cat "$SUMS"; } > "$WORK/bound"
  mv -f "$WORK/bound" "$SUMS"
  echo "bound manifest to feed $FEED, serial $serial"
}

# Check that the private key matches the current published key before signing.
sign_manifest() {
  local home="$WORK/signing" keyid
  mkdir -m 700 "$home"
  printf 'pinentry-mode loopback\n' > "$home/gpg.conf"
  printf '%s' "$RUBYFUNK_SYSEXT_SIGNING_KEY" | GNUPGHOME="$home" gpg --batch --quiet --import
  keyid="$(GNUPGHOME="$home" gpg --list-secret-keys --with-colons | awk -F: '/^fpr:/ && !seen++ {print $10}')"
  if [ "$keyid" != "$SIGNER" ]; then
    echo "The sysext private key does not match the configured public key." >&2
    return 1
  fi
  GNUPGHOME="$home" gpg --batch --yes --armor --detach-sign --local-user "$keyid" \
    --output "$SIG" "$SUMS"
}

# --seal: re-sign the feed's verified manifest, no image, no pruning. A manifest the current key
# signed stays as it is, so a canary run never rewrites the stable feed it can't publish to.
if [ "$SEAL" = 1 ]; then
  read_manifest || { echo "no manifest signed by the configured key at $BASE — nothing to seal" >&2; exit 1; }
  if [ "$LIVE_SIGNER" = "$SIGNER" ]; then
    echo "$BASE is signed with the current key — nothing to seal"
    exit 0
  fi
  # An empty result means the manifest was ALL junk. Signing that would hand clients a feed that
  # verifies and offers no images, so `rubyfunk-sysext update` stops at "no image in the feed".
  if [ ! -s "$SUMS" ]; then
    echo "$BASE/SHA256SUMS lists no images — refusing to seal it (feed needs a republish)" >&2
    exit 1
  fi
  IMAGES="$(grep -c '' <"$SUMS")"
  cmp -s "$SUMS" "$FETCHED" \
    || echo "normalizing $BASE/SHA256SUMS: $(grep -c '' <"$FETCHED") line(s) served, $IMAGES kept"
  bind_manifest
  sign_manifest
  # The signature must cover the bytes a client actually downloads, and bind_manifest has just
  # rewritten the header, so the manifest ALWAYS goes back up with its new signature — an .asc
  # describing a file the registry does not have is the very failure this mode repairs. Manifest
  # first, signature second: a client caught in the window sees an unsigned feed and refuses.
  curl -fsS -o /dev/null "${AUTH[@]}" -X DELETE "$BASE/SHA256SUMS" || true
  curl -fsS -o /dev/null "${AUTH[@]}" --upload-file "$SUMS" "$BASE/SHA256SUMS"
  curl -fsS -o /dev/null "${AUTH[@]}" -X DELETE "$BASE/SHA256SUMS.asc" || true
  curl -fsS -o /dev/null "${AUTH[@]}" --upload-file "$SIG" "$BASE/SHA256SUMS.asc"
  echo "sealed $BASE ($IMAGES image(s))"
  exit 0
fi

FNAME="$(basename "$RAW")"
SHA="$(sha256sum "$RAW" | cut -d' ' -f1)"

# Merge into the existing manifest: drop any prior line for this filename, append ours.
if read_manifest; then
  sed -i "\| $FNAME\$|d" "$SUMS"
  # Said out loud on purpose: a manifest that silently shrinks loses the feed's rollback history.
  echo "carrying forward $(grep -c '' <"$SUMS") image(s) from the existing manifest"
else
  echo "no signed manifest at $BASE — starting the feed with this image alone"
fi
printf '%s  %s\n' "$SHA" "$FNAME" >> "$SUMS"

# Prune: keep only the newest $KEEP images (by version sort) in manifest + registry.
PRUNE=()
if [ "$KEEP" -gt 0 ]; then
  mapfile -t PRUNE < <(awk '{print $2}' "$SUMS" | sort -V | head -n -"$KEEP")
  for f in "${PRUNE[@]:-}"; do
    [ -n "$f" ] && sed -i "\| $f\$|d" "$SUMS"
  done
fi

IMAGES="$(grep -c '' <"$SUMS")"

# Sign the finished manifest BEFORE anything is uploaded — a signing failure on a release must
# abort while the live feed is still whole, not halfway through being replaced.
bind_manifest
sign_manifest

# Upload order keeps consumers consistent: image first, then the manifest referencing it, then its
# signature, then prune deletions (already absent from the manifest). A client that catches the
# window between the manifest and its signature sees an unsigned feed and refuses — it does not see
# a manifest vouched for by a stale signature, which is why the .asc goes last and never first.
# Delete-before-put makes workflow re-runs idempotent (the registry 409s on duplicate filenames;
# first-publish 404s are fine).
curl -fsS -o /dev/null "${AUTH[@]}" -X DELETE "$BASE/$FNAME" || true
curl -fsS -o /dev/null "${AUTH[@]}" --upload-file "$RAW" "$BASE/$FNAME"
curl -fsS -o /dev/null "${AUTH[@]}" -X DELETE "$BASE/SHA256SUMS" || true
curl -fsS -o /dev/null "${AUTH[@]}" --upload-file "$SUMS" "$BASE/SHA256SUMS"
if [ -f "$SIG" ]; then
  curl -fsS -o /dev/null "${AUTH[@]}" -X DELETE "$BASE/SHA256SUMS.asc" || true
  curl -fsS -o /dev/null "${AUTH[@]}" --upload-file "$SIG" "$BASE/SHA256SUMS.asc"
fi
for f in "${PRUNE[@]:-}"; do
  [ -n "$f" ] && { echo "pruning $f"; curl -fsS -o /dev/null "${AUTH[@]}" -X DELETE "$BASE/$f" || true; }
done
echo "published $FNAME -> $BASE ($IMAGES image(s) in the feed)"
