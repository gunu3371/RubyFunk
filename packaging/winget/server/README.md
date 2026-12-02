# RubyFunk winget REST source

The server offers the host and client packages from [RubyFunk releases](https://github.com/gunu3371/RubyFunk/releases).
Each release carries the manifests and the installers they pin. The catalogue includes every
published version that has manifests. Use the public HTTPS URL of your RubyFunk REST source.

```powershell
winget source add -n rubyfunk $env:RUBYFUNK_WINGET_URL -t Microsoft.Rest
winget install --id gunu3371.RubyFunkHost --source rubyfunk
```

## REST endpoints

| Endpoint | Response |
| --- | --- |
| `GET /information` | Source identifier, supported versions and capabilities. |
| `POST /manifestSearch` | Query, inclusion and filter results. Returns 204 when no packages match. |
| `GET /packageManifests/{id}` | Manifest with optional `?Version=` filter. Returns 204 for an unknown package or version. |
| `GET /healthz` | Catalogue readiness for the container health check. |

Package identifiers match case-insensitively. The source correlates installed packages by
`ProductCode` and declares `NormalizedPackageNameAndPublisher` unsupported.

## Build and test locally

```sh
npm ci
npm run build:local
npm test
npm start
```

`npm run build` generates the catalogue from GitHub releases. Set `GH_TOKEN` to authenticate
the GitHub API requests. The server listens on port 3240 and reads `data/data.json`.

## Deploy

Run `docker compose -f compose.production.yml up -d` on the RubyFunk deployment host and configure
an HTTPS reverse proxy to the server. Set `RUBYFUNK_WINGET_URL` to the public URL and
`RUBYFUNK_WINGET_DEPLOY_PATH` to the directory mounted as `/app/data`.
Set `RUBYFUNK_WINGET_SSH_HOST`, `RUBYFUNK_WINGET_SSH_USER`, `RUBYFUNK_WINGET_SSH_PORT`,
`RUBYFUNK_WINGET_SSH_KEY` and `RUBYFUNK_WINGET_SSH_FINGERPRINT` as Actions secrets.
The Windows host workflow builds, tests and uploads the catalogue. The server reloads the file
when it changes.

The Windows release jobs need `gh` on the runners and a `RUBYFUNK_RELEASE_TOKEN` secret with
Contents write access to `gunu3371/RubyFunk`. Push the version tag to GitHub before publishing.

Canary update publishing also uses the existing `update-canary` GitHub release when the workflow
has an `UPDATE_MANIFEST_KEY`.
