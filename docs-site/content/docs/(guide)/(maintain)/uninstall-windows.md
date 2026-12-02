---
title: Uninstalling the Windows Host
description: Remove the RubyFunk host from a Windows PC, clear what the uninstaller keeps on purpose, and clean up a display or gamepad an older build left behind.
---

Remove the RubyFunk host from a Windows PC and clear what the uninstaller leaves behind.

## Windows host

Uninstall **RubyFunk Host** from **Settings → Apps → Installed apps**, or run
`winget uninstall gunu3371.RubyFunkHost`. Both remove the service, the drivers, the scheduled tasks and
the firewall rules ([full list](/docs/windows-host#uninstalling)). Left behind on purpose:

- **`%ProgramData%\rubyfunk`**, your config and pairings:
  `Remove-Item -Recurse -Force "$env:ProgramData\rubyfunk"`.
- **The winget source**, if you added it: `winget source remove -n rubyfunk` (admin PowerShell).
- **Seat accounts**, `pf_seat1` to `pf_seat4`, if you used [seats](/docs/windows-seats). Remove
  their profiles under **Profiles** before you uninstall, or delete the accounts in **Computer
  Management** → **Local Users and Groups** afterwards.
- **VB-CABLE**, if an older RubyFunk installed it. Other apps may use it; remove it with its own
  uninstaller (**VB-Audio Virtual Cable** in Installed apps).
- **The old unom certificate**, if you imported it by hand for release 0.28.1 or earlier. Current
  releases don't need it: in `certlm.msc`, delete the certificate issued to **unom** (thumbprint
  `CD1EFDEEEC9743AFC38F56C5AF30C5A3009BE941`) from **Trusted Publishers** and **Trusted Root
  Certification Authorities**.

### A RubyFunk display or gamepad stays in Device Manager

An older build could leave one behind. While the host is still installed, run from an elevated
prompt:

```powershell
rubyfunk-host driver uninstall
rubyfunk-host driver uninstall --gamepad
rubyfunk-host driver uninstall --audio
```

Already uninstalled? Install the current version and uninstall it again; its uninstaller runs all
three.
