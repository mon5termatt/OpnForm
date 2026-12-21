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
| Workspace **Domains** settings on self-hosted | Shown for workspace admins; upstream hides the tab when `self_hosted` |
| Custom-domain serving stays Caddy-gated | Do not default `custom-domains.enabled` on for self-hosted: Docker `NUXT_PUBLIC_APP_URL=/` plus that flag redirect-loops the main site. Override with `CUSTOM_DOMAINS_ENABLED` only when the public app URL is a real host |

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
# CUSTOM_DOMAINS_ENABLED=true               # only with a real NUXT_PUBLIC_APP_URL and custom-domain proxy headers
# CADDY_SECRET=... CADDY_AUTHORIZED_IPS=... # enables custom-domain serving / on-demand TLS
```

## Syncing upstream

Daily Action: **Sync Upstream Releases**.

- Merges the latest OpnForm release tag into `license-bypass`
- Runs `scripts/resolve-fork-conflicts.sh` so recurring fork conflicts do not halt the sync
- Auto-rebuilds `README.md` (fork letter on top, upstream README below)
- Opens a GitHub issue only for **remaining** conflicts the script cannot resolve
- Dispatches **Fix Upstream Sync Conflicts**, which retries the merge, asks a coding agent to resolve leftover files, checks fork invariants, runs tests, then pushes
- Triggers **Publish GHCR Images** after a successful push

**Fix Upstream Sync Conflicts** also runs 30 minutes after the daily sync, when a sync-conflict issue is opened, and on manual dispatch. It auto-fixes only upstream sync / leftover conflict issues. Other open issues stay for a human. The agent needs repository secret `XAI_API_KEY` (Grok Build CLI) or `CURSOR_API_KEY` (legacy Cursor CLI).

### Auto-resolved conflict strategies

| Path | Strategy |
| --- | --- |
| `README.md` | Layered merge (`scripts/merge-fork-readme.sh`) |
| `LicenseService.php`, `License.vue`, `UpstreamUpdates*`, `telemetry.php`, `ci-cd.yml`, `nginx.conf`, `docker-compose.yml`, `FormExportModal.vue`, `workspaces/settings/Modal.vue`, `custom-domains.php`, fork workflows/scripts, `FORK.md` | Keep **ours** |
| `api/.env.example` | Take upstream, then re-assert telemetry off, `EXPORT_SYNC_THRESHOLD`, Cursor OAuth domain, `CUSTOM_DOMAINS_ENABLED` note |
| `docker/Dockerfile.client` | Take upstream, ensure `NUXT_PUBLIC_GITHUB_REPO_URL` |
| `users/settings/Modal.vue` | Take upstream, restore Updates tab if missing |
| `useFormIntegrations.js` | Take upstream, restore fork `can()` integration gating |
| Env/docker docs | Prefer upstream, re-add short fork notes when needed |

Anything else (for example novel MCP route/test refactors) still opens an issue, then **Fix Upstream Sync Conflicts** tries an agent pass. If that pass cannot keep the fork invariants, the issue stays open.

Manual:

```bash
gh workflow run "Sync Upstream Releases" --ref license-bypass
# or with a tag:
gh workflow run "Sync Upstream Releases" --ref license-bypass -f tag=v2.8.8

# local dry-run after a conflicted merge:
./scripts/resolve-fork-conflicts.sh v2.8.8
./scripts/verify-fork-invariants.sh

# retry a full tagged merge + auto-resolve:
./scripts/merge-upstream-release.sh v2.9.0
```

Add the agent secret once:

```bash
gh secret set XAI_API_KEY --repo mon5termatt/OpnForm
gh workflow run "Fix Upstream Sync Conflicts" --ref license-bypass
```

## Upstream “not planned” decisions this fork reverses

These are public upstream issues closed as **not planned** (or paired PRs withdrawn) where the stated reason is keeping a self-hosted capability metered, opt-out, or undocumented rather than shipping the FOSS-friendly default. Other `not_planned` closures (e.g. unreproducible bug reports) are omitted.

| Upstream | Closed | What they refused | What this fork does |
| --- | --- | --- | --- |
| [#1502](https://github.com/OpnForm/OpnForm/issues/1502) Domains UI missing on self-hosted; paired [#1503](https://github.com/OpnForm/OpnForm/pull/1503) (enable Domains) closed unmerged | 2026-12-08 | Maintainer: workspace custom domains stay **unavailable in the self-hosted UI** “for now,” even with `CADDY_*` set and even when operators bring their own TLS. A ready PR that showed Domains to self-hosted admins was closed the same day. | Domains tab for workspace admins; serving stays off unless Caddy/`CUSTOM_DOMAINS_ENABLED` |
| [#1398](https://github.com/OpnForm/OpnForm/issues/1398) Make instance telemetry opt-in (hostname phone-home) | 2026-11-06 | Maintainer: keep **opt-out** telemetry, including sending the instance hostname by default for “visibility into self-hosted installations.” | Telemetry **off by default** (`OPNFORM_TELEMETRY_DISABLED=true`) |

### Related: completed, but paywalled for self-hosters

Not every lockout uses the “not planned” button. Some features ship and are then sold back to people already hosting the code:

| Upstream | Notes |
| --- | --- |
| [#370](https://github.com/OpnForm/OpnForm/issues/370) SSO / OIDC | Marked completed when OIDC landed; self-hosted access is gated behind a paid license. Community replies cite [sso.tax](https://sso.tax/) and non-profits; maintainer response frames SSO as how they “identify” larger businesses with budget. This fork’s license bypass unlocks licensed feature gates locally (Enterprise code under `api/app/Enterprise/` still has its own terms if you use it). |

Snapshot checked against `OpnForm/OpnForm` closed issues with `state_reason=not_planned` (2026-12-11). Re-run:

```bash
gh api --paginate 'repos/OpnForm/OpnForm/issues?state=closed&per_page=100' \
  --jq '[.[] | select(.state_reason=="not_planned") | {number, title, html_url, closed_at}]'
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
