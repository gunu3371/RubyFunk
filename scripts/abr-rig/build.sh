#!/usr/bin/env bash
# Build the two rig binaries inside the container: the same two cargo builds rig.sh runs at its
# head.
set -euo pipefail

export CARGO_TARGET_DIR=/target
export CARGO_HOME=${CARGO_HOME:-/cargohome}

cd /w
cargo build --release -p rubyfunk-host --bin rubyfunk-host
cargo build --release -p rubyfunk-probe --bin rubyfunk-probe
ls -l /target/release/rubyfunk-host /target/release/rubyfunk-probe
