# 0004 — RubyFunk application identity

RubyFunk uses `io.github.gunu3371.rubyfunk` across platform package identities, with
`group.io.github.gunu3371.rubyfunk` for Apple shared storage. Executables, modules, services,
configuration paths, environment variables and deep links use the RubyFunk name.

This is a separate install. Apple and Android data stay with their original app identities.
Windows uninstall GUIDs also differ. Pair devices again and rebuild the host, workers, drivers
and clients from the same source revision. Renamed C symbols and generated enum constants
require C ABI 79 and matching headers.

Wire version labels `punktfunk/1` and `punktfunk/2` and ALPN values `pkf1` and `pkf2` retain
their definitions. Pairing proofs, device authentication, `punktfunk-seat-unlock-v1` and
`punktfunk-profile-unlock-v1` retain their signing contexts. WebTransport certificate
attestation keeps the exact prefix `punktfunk-wt-cert-v1:`.

Keep original license notices, release history and third-party attribution. Update downloads
use the fork's repository. Signed channel manifests and platform distribution credentials
must be provisioned before publishing releases.
