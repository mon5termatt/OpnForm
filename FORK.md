# Fork changes (`license-bypass`)

This document lists what [mon5termatt/OpnForm](https://github.com/mon5termatt/OpnForm) changes relative to upstream [OpnForm/OpnForm](https://github.com/OpnForm/OpnForm).

Branch of record: **`license-bypass`** (default). Images: `ghcr.io/mon5termatt/opnform-api` and `ghcr.io/mon5termatt/opnform-client`.

This is not affiliated with or endorsed by the OpnForm authors. Enterprise code under `api/app/Enterprise/` remains under upstream’s proprietary terms if you use it.

## Philosophy

Self-hosted OpnForm should stay usable as free software: run it, study it, fix it, and keep control of your data without a license server deciding which basics you may use. This fork bypasses local phone-home entitlement checks, defaults telemetry off, syncs upstream releases, and ships operational fixes found in production.

## License & features

| Change | Where |
| --- | --- |
| Local license-server validation always succeeds (`local-bypass`) | `api/app/Service/License/LicenseService.php` |
| Feature gates treat the instance as licensed (`hasFeature` / `hasAppFeature` / `hasPaidLicense`) | same |
| Slack/Discord and other self-hosted integrations unlocked without cloud activation | license bypass + client tier ordering |
| License settings UI rewritten for the FOSS bypass | `client/components/users/settings/License.vue` |
| Footer note + feature-flag markers when bypass is active | footer / feature flags |
| “Updates” settings tab for upstream release checking | `UpstreamUpdates.vue`, `useUpstreamUpdateCheck.js` |

## Telemetry

| Change | Where |
| --- | --- |
| Anonymous / instance telemetry **off by default** | `OPNFORM_TELEMETRY_DISABLED=true` in `api/.env.example` / compose |
| Opt in only by setting the env var to `false` | docs + env example |

## Docker / self-host ingress

| Change | Where |
| --- | --- |
| GHCR publish for this fork’s images | `.github/workflows/publish-ghcr.yml` |
| Scheduled upstream release sync into `license-bypass` | `.github/workflows/sync-upstream.yml` |
| README conflicts auto-resolved (fork letter kept; upstream README appended) | `scripts/merge-fork-readme.sh` |
| Official Amplify/Vapor/Docker Hub CI deploy disabled | `.github/workflows/ci-cd.yml` |
| MCP `/mcp`, `/oauth/*`, and `/.well-known/oauth-*` routed to the API | `docker/nginx.conf` |
| Trailing-dot upstreams + `dns_search: [.]` against Proxmox/wildcard DNS hijacks | `docker/nginx.conf`, `docker-compose.yml` |
| Cursor OAuth redirect origins allowed | `api/config/mcp.php`, `MCP_OAUTH_REDIRECT_DOMAINS` |

## Production fixes kept here

| Change | Notes |
| --- | --- |
| CSV export with IP tracking | Allow `ip_address` column; avoid opaque 422s in the export modal |
| Large export downloads | Local `/local/temp` responses use `Content-Length` / file download (avoids 0-byte “Server problem” behind reverse proxies) |
| Sync export threshold | Default `EXPORT_SYNC_THRESHOLD=5000` so ~1–5k submission forms download in-request |
| Softened self-hosted OIDC alert copy | Less “buy a license” tone |
| Dynamic “report issues” / version from git tags | Footer + GHCR `APP_VERSION` |

Upstream has absorbed some of these over time (MCP OAuth challenges, IP export validation, signed URL hardening). This fork still carries the self-host defaults and Docker ingress pieces above.

## Operator quick start

```bash
# images
ghcr.io/mon5termatt/opnform-api:latest
ghcr.io/mon5termatt/opnform-client:latest

# or build from this branch
git clone https://github.com/mon5termatt/OpnForm.git
git checkout license-bypass
```

After upgrading images, run any new migrations when the release notes say so. Recreate containers after `.env` changes (`docker compose up -d --force-recreate`), not only `restart`.

Useful env knobs for this fork:

```bash
OPNFORM_TELEMETRY_DISABLED=true
EXPORT_SYNC_THRESHOLD=5000
MCP_OAUTH_REDIRECT_DOMAINS=...,https://www.cursor.com,...
TRUSTED_PROXIES=<your reverse-proxy CIDR>   # if Zoraxy/Caddy/Traefik sits in front
```

## Syncing upstream

Daily Action: **Sync Upstream Releases**.

- Merges the latest OpnForm release tag into `license-bypass`
- Runs `scripts/resolve-fork-conflicts.sh` so recurring fork conflicts do not halt the sync
- Auto-rebuilds `README.md` (fork letter on top, upstream README below)
- Opens a GitHub issue only for **remaining** conflicts the script cannot resolve
- Triggers **Publish GHCR Images** after a successful push

### Auto-resolved conflict strategies

| Path | Strategy |
| --- | --- |
| `README.md` | Layered merge (`scripts/merge-fork-readme.sh`) |
| `LicenseService.php`, `License.vue`, `UpstreamUpdates*`, `telemetry.php`, `ci-cd.yml`, `nginx.conf`, `docker-compose.yml`, `FormExportModal.vue`, fork workflows/scripts, `FORK.md` | Keep **ours** |
| `api/.env.example` | Take upstream, then re-assert telemetry off, `EXPORT_SYNC_THRESHOLD`, Cursor OAuth domain |
| `docker/Dockerfile.client` | Take upstream, ensure `NUXT_PUBLIC_GITHUB_REPO_URL` |
| `users/settings/Modal.vue` | Take upstream, restore Updates tab if missing |
| Env/docker docs | Prefer upstream, re-add short fork notes when needed |

Anything else (for example novel MCP route/test refactors) still opens an issue for a human pass.

Manual:

```bash
gh workflow run "Sync Upstream Releases" --ref license-bypass
# or with a tag:
gh workflow run "Sync Upstream Releases" --ref license-bypass -f tag=v2.8.8

# local dry-run after a conflicted merge:
./scripts/resolve-fork-conflicts.sh v2.8.8
```

## What we intentionally do not do

- We do not strip or relicense `api/app/Enterprise/` proprietary files.
- We do not open upstream issues/PRs for fork production fixes until upstream restores a FOSS-respecting self-hosted model (see the open letter in `README.md`).
- We do not run upstream’s cloud Amplify/Vapor deploy pipeline on this repo.

## Related docs

- Operator letter / overview: [`README.md`](./README.md)
- Docker deployment: [`docs/deployment/docker.mdx`](./docs/deployment/docker.mdx)
- MCP: [`docs/integrations/mcp.mdx`](./docs/integrations/mcp.mdx)
- Env vars: [`docs/configuration/environment-variables.mdx`](./docs/configuration/environment-variables.mdx)
