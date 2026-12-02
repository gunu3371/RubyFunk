//! Shared update-check core for the host and the Linux client.
//!
//! Both products ask whether a newer build exists for this box's channel,
//! from one Ed25519-signed per-channel manifest. Being wrong here is a
//! security bug, so the check lives once:
//!
//! * [`sig`] — detached signatures against pinned keys.
//! * [`floor`] — the per-channel serial that refuses a replayed older manifest.
//! * [`manifest`] — schema and fail-closed validation.
//! * [`feed`] — fetch; verify the post-redirect bytes.
//! * [`version`] — channel and "newer" across packaging formats.
//! * [`detect`] — install-kind ladder, parameterised by [`detect::Product`].
//!
//! No apply code. Apply is privileged and per-product (`rubyfunk-host::update`,
//! `pf-client-core::update`, the root helper in `pf-update`).

// Signed network bytes. A bounds bug in the parser would void the signature check.
#![forbid(unsafe_code)]

/// Provision RubyFunk release signing keys here before enabling signed updates.
pub const OFFICIAL_UPDATE_KEYS: &[&str] = &[];

/// Parse provisioned manifest keys. Verification rejects manifests when the list is empty.
#[cfg(feature = "verify")]
pub fn pinned_keys() -> Vec<PublicKey> {
    OFFICIAL_UPDATE_KEYS
        .iter()
        .filter(|k| !k.is_empty())
        .filter_map(|k| PublicKey::parse(k).ok())
        .collect()
}

pub mod detect;
#[cfg(feature = "verify")]
pub mod feed;
pub mod floor;
#[cfg(feature = "verify")]
pub mod manifest;
#[cfg(feature = "verify")]
pub mod sig;
pub mod version;

pub use detect::{InstallKind, Product};
#[cfg(feature = "verify")]
pub use feed::FeedError;
#[cfg(feature = "verify")]
pub use manifest::{Manifest, MAX_MANIFEST_BYTES, SCHEMA};
#[cfg(feature = "verify")]
pub use sig::{verify_signature, PublicKey};
pub use version::{canary_run, is_newer, triple, Channel};
