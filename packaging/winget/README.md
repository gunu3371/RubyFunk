# winget manifests — Windows host and client

The reviewed source of truth for the `gunu3371.RubyFunkHost` and `gunu3371.RubyFunkClient` winget
packages. Everything except `PackageVersion` / `InstallerUrl` / `InstallerSha256` /
`ReleaseNotesUrl` is edited **here**; `scripts/ci/winget-manifest.ps1` only substitutes those four
per release, so the switches, agreements and installation notes stay under normal code review.

| File | Purpose |
| --- | --- |
| `gunu3371.RubyFunkHost.yaml` | Version manifest — ties the others together. |
| `gunu3371.RubyFunkHost.installer.yaml` | Installer type, scope, silent switches, `ProductCode`, URL + hash. |
| `gunu3371.RubyFunkHost.locale.en-US.yaml` | User-facing metadata, `Agreements`, `InstallationNotes`. |
| `gunu3371.RubyFunkHost.locale.<locale>.yaml` | One language's descriptions and notes. No `Agreements` or `Moniker`: winget takes those from en-US. |

## The client package

`gunu3371.RubyFunkClient` has the same file set, `gunu3371.RubyFunkClient.*.yaml`, and the same script
(`-Package RubyFunkClient`). What differs:

- **`InstallerType: exe`, `Scope: user`, no elevation.** It lists the per-user `rubyfunk-client-setup`
  exe, the default download, not the MSIX: the installer's stable `%LOCALAPPDATA%\Programs\RubyFunk`
  path is what Steam's picker, the overlay and Big Picture need. It takes the same Inno silent
  switches as the host.
- **`ProductCode: {52464E61-…}_is1`.** It must track `CLIENT_ARP_KEY` in
  `crates/install/rubyfunk-setup/src/platform/windows/plan.rs`. Both architectures register it.
- **x64 and arm64 in one manifest.** The script takes `-Arm64InstallerPath` and fills each
  `Installers` entry with its own file's URL and hash. winget on an Arm device picks the arm64 entry.
- **The file name carries the 4-part build version** (`rubyfunk-client-setup-0.47.0.0_x64.exe`);
  `PackageVersion` stays the 3-part tag version. winget drops trailing zero parts, so the ARP
  `DisplayVersion` `0.47.0.0` equals it.
- **No `Agreements`.** The disclosures there belong to the host.

`windows-client.yml` emits them in a `winget` job after both legs attach their installers: a matrix
leg holds only its own file, and one manifest needs both hashes.

## Why these choices for the host

- **`InstallerType: exe`, `Scope: machine`, `ElevationRequirement: elevatesSelf`.** The installer
  is rubyfunk-setup-win (the self-contained engine exe), which speaks the Inno Setup silent
  dialect verbatim but is not an Inno binary. The host registers a SYSTEM service, installs
  drivers and opens firewall ports; the exe's `requireAdministrator` manifest raises its own UAC
  prompt. There is no per-user scope.
- **`ProductCode: {7C9E6A52-…}_is1`** — the ARP key keeps Inno's `<AppId>_is1` name forever. This
  is what correlates an installed host with the package for `winget list` / `winget upgrade`, and
  it is what lets an Inno-installed host upgrade onto the engine. **It must track `HOST_ARP_KEY` in
  `crates/install/rubyfunk-setup/src/platform/windows/mod.rs`** — if that GUID ever changes, change it
  here too or upgrades silently stop being detected.
- **`interactive` is in `InstallModes`.** `winget install gunu3371.RubyFunkHost --interactive` runs the
  full existing wizard: every task checkbox and the web-console password page.
  Nothing about the installer changes to support it.
- **No `/MERGETASKS` in the silent switches.** A silent install deliberately takes the *same* task
  defaults the wizard shows, so the product does not differ by install channel — a per-channel
  default is a support trap ("it works when I install it by hand"). The disclosures the wizard puts
  on screen are carried by `Agreements` instead, which winget shows *before* install and requires
  the user to accept.
- **`UpgradeBehavior: install`** — the engine upgrades in place (it follows `InstallLocation`).
  Uninstalling first would run the service + driver teardown between versions.

## Opting out of individual tasks

The Inno-dialect `/MERGETASKS` takes `!` prefixes to deselect a default-checked task. Use `--override`
(replaces winget's switches) rather than `--custom` (appends — you would end up with two
`/MERGETASKS` on one command line):

```powershell
winget install gunu3371.RubyFunkHost --override "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /MERGETASKS=!gamestream"
```

Task names: `installdriver`, `installgamepad`, `installhdrlayer`,
`gamestream`, `allowpublicfw`, `startservice`, `trayicon`.

## Three installer behaviours that exist for this path

All three live in `crates/install/rubyfunk-setup/src/platform/windows/` and also fix the plain
double-click upgrade path:

- **A competing host moves our port; it never aborts.** Sunshine/Apollo on the box means both want
  TCP 47990, so `coexist_steps` writes `RUBYFUNK_MGMT_BIND=0.0.0.0:47991` and carries on. The Inno
  installer put up a modal and failed the install instead, which under `/VERYSILENT` was an
  unattended run blocking on an invisible dialog.
- **The GameStream flag is fresh-install-only.** On an upgrade the flag is omitted entirely, which
  `service install` reads as "keep the stored setting". Passing an explicit on/off would overwrite
  it — so a silent upgrade, where no wizard carries the old choice forward, would flip a user's
  GameStream setting with nothing on screen.
- **The Public-firewall flag is fresh-install-only too**, and `--allow-public-network` is tri-state
  (`=on` / `=off` / absent → keep the recorded choice, resolved from the `fw-allow-public` marker in
  `windows/service.rs`). This task is default-*unchecked*, so without the change a silent upgrade
  would have silently **revoked** a Public-network opt-in the user made once. The bare
  `--allow-public-network` form still means `on` for existing scripts; a malformed value is a hard
  error rather than a fall-through, since a typo'd opt-*out* must never resolve to "keep Public
  open".

## Release flow

`.gitea/workflows/windows-host.yml` runs on stable `v*` tags only, **after** the installer is
attached to the Gitea release — winget validates the URL and hash, so a manifest must never be
published ahead of its artifact:

```powershell
scripts/ci/winget-manifest.ps1 -Version 0.19.2 `
  -InstallerPath C:\t\out\rubyfunk-host-setup-0.19.2.exe -OutDir C:\t\out\winget
```

The generated manifests are attached to the same release. Canary builds are excluded: winget pins one
immutable artifact per version, so the rolling `canary/` alias has nothing it could point at.

## Validating a change

```powershell
winget validate --manifest packaging\winget
winget install --manifest packaging\winget          # local install from the manifest
```

For a throwaway check, `winget-pkgs`' `Tools\SandboxTest.ps1` runs a manifest in Windows Sandbox.
Note the host needs a real GPU and installs drivers, so a Sandbox run exercises the *manifest*
(download, hash, switches, ARP correlation) rather than a working stream.

## Publishing

The Windows workflows upload their installers and manifests to [RubyFunk releases](https://github.com/gunu3371/RubyFunk/releases).
The host workflow deploys the [REST source catalogue](server/README.md) after both sets of manifests
are available. With a configured source, run this command once from an elevated shell.

```powershell
winget source add -n rubyfunk $env:RUBYFUNK_WINGET_URL -t Microsoft.Rest
winget install --id gunu3371.RubyFunkHost --source rubyfunk
```
