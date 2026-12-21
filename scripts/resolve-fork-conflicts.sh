#!/usr/bin/env bash
# Auto-resolve known license-bypass merge conflicts during upstream sync.
# Prefer fork-owned behavior for license/CI/telemetry/ingress; keep upstream
# additions where we can safely re-apply fork markers afterward.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

TARGET_TAG="${1:-}"
if [ -z "$TARGET_TAG" ]; then
  echo "usage: $0 <upstream-ref>" >&2
  exit 1
fi

conflicted() {
  git diff --name-only --diff-filter=U | grep -qx "$1"
}

resolve_ours() {
  local file="$1"
  if conflicted "$file"; then
    git checkout --ours -- "$file"
    git add -- "$file"
    echo "auto-resolve ours: $file"
  fi
}

ensure_line_in_file() {
  local file="$1"
  local needle="$2"
  local line="$3"
  if [ ! -f "$file" ]; then
    return 0
  fi
  if ! grep -Fq "$needle" "$file"; then
    printf '\n%s\n' "$line" >> "$file"
    echo "ensured in $file: $needle"
  fi
}

ensure_env_block() {
  local file="api/.env.example"
  [ -f "$file" ] || return 0

  # Cursor redirect allowlist (MCP OAuth).
  if grep -q '^MCP_OAUTH_REDIRECT_DOMAINS=' "$file"; then
    if ! grep -E '^MCP_OAUTH_REDIRECT_DOMAINS=.*www\.cursor\.com' "$file" >/dev/null; then
      sed -i -E 's|^(MCP_OAUTH_REDIRECT_DOMAINS=.*)(https://claude\.ai)|\1\2,https://www.cursor.com|' "$file" || true
    fi
  fi

  if ! grep -q '^EXPORT_SYNC_THRESHOLD=' "$file"; then
    printf '\n# Sync CSV download for forms at or below this submission count.\nEXPORT_SYNC_THRESHOLD=5000\n' >> "$file"
  fi

  if ! grep -q 'CUSTOM_DOMAINS_ENABLED' "$file"; then
    # Prefer inserting above CADDY_* when present.
    if grep -q '^CADDY_SECRET=' "$file"; then
      sed -i '/^CADDY_SECRET=/i\
# Workspace/form custom-domain serving. On only with CADDY_* unless overridden.\
# CUSTOM_DOMAINS_ENABLED=\
' "$file"
    else
      printf '\n# Workspace/form custom-domain serving. On only with CADDY_* unless overridden.\n# CUSTOM_DOMAINS_ENABLED=\n' >> "$file"
    fi
  fi

  if ! grep -qE '^OPNFORM_TELEMETRY_DISABLED=|^OPNFORM_ANONYMOUS_TELEMETRY_DISABLED=' "$file"; then
    cat >> "$file" <<'EOF'

# This fork defaults telemetry OFF. Set either variable to false only to opt in.
# OPNFORM_TELEMETRY_DISABLED takes precedence when set.
OPNFORM_TELEMETRY_DISABLED=true
EOF
  elif grep -qE '^OPNFORM_TELEMETRY_DISABLED=' "$file"; then
    sed -i -E 's/^OPNFORM_TELEMETRY_DISABLED=.*/OPNFORM_TELEMETRY_DISABLED=true/' "$file"
  elif grep -qE '^OPNFORM_ANONYMOUS_TELEMETRY_DISABLED=' "$file"; then
    sed -i -E 's/^OPNFORM_ANONYMOUS_TELEMETRY_DISABLED=.*/OPNFORM_ANONYMOUS_TELEMETRY_DISABLED=true/' "$file"
  fi
}

ensure_dockerfile_repo_url() {
  local file="docker/Dockerfile.client"
  [ -f "$file" ] || return 0
  if grep -q 'NUXT_PUBLIC_GITHUB_REPO_URL' "$file"; then
    return 0
  fi
  # Insert builder-stage ARG/ENV before NODE_ENV if missing.
  if grep -q '^ENV NODE_ENV=production' "$file"; then
    sed -i '/^ENV NODE_ENV=production/i\
ARG NUXT_PUBLIC_GITHUB_REPO_URL=https://github.com/OpnForm/OpnForm\
ENV NUXT_PUBLIC_GITHUB_REPO_URL=$NUXT_PUBLIC_GITHUB_REPO_URL\
' "$file"
    echo "ensured NUXT_PUBLIC_GITHUB_REPO_URL in $file"
  fi
}

ensure_settings_updates_tab() {
  local file="client/components/users/settings/Modal.vue"
  [ -f "$file" ] || return 0
  if grep -q 'upstream-updates\|UpstreamUpdates' "$file"; then
    return 0
  fi
  # Restore the Updates tab before the MCP settings page when upstream drops it.
  if grep -q 'id="mcp"' "$file"; then
    python3 - "$file" <<'PY'
from pathlib import Path
import sys
path = Path(sys.argv[1])
text = path.read_text()
needle = '''    <SettingsModalPage
      v-if="canViewMcpSettings"
      id="mcp"'''
# tolerate canManageInstanceSettings too
import re
m = re.search(r'(\n\s*<SettingsModalPage\n\s*v-if="can(?:ViewMcpSettings|ManageInstanceSettings)"\n\s*id="mcp")', text)
if not m:
    sys.exit(0)
insert = '''
    <SettingsModalPage
      v-if="canManageLicense && isLicenseBypass"
      id="upstream-updates"
      label="Updates"
      icon="i-heroicons-arrow-path"
    >
      <LazyUsersSettingsUpstreamUpdates />
    </SettingsModalPage>
'''
text = text[:m.start()] + insert + text[m.start():]
if 'isLicenseBypass' not in text or 'useInstanceLicense' not in text:
    text = text.replace(
        "const canManageLicense = canManageInstanceSettings\n",
        "const canManageLicense = canManageInstanceSettings\nconst { isLicenseBypass } = useInstanceLicense()\n",
    )
path.write_text(text)
print(f"restored Updates tab in {path}")
PY
  fi
}

echo "Resolving known fork conflicts against ${TARGET_TAG}..."

# Pure fork-owned behavior: never take upstream on these paths.
resolve_ours "api/app/Service/License/LicenseService.php"
resolve_ours "api/config/telemetry.php"
resolve_ours "client/components/users/settings/License.vue"
resolve_ours "client/components/users/settings/UpstreamUpdates.vue"
resolve_ours "client/composables/useUpstreamUpdateCheck.js"
resolve_ours ".github/workflows/ci-cd.yml"
resolve_ours ".github/workflows/publish-ghcr.yml"
resolve_ours ".github/workflows/sync-upstream.yml"
resolve_ours ".github/workflows/fix-upstream-conflicts.yml"
resolve_ours ".github/fork-sync-agent-prompt.md"
resolve_ours "scripts/merge-fork-readme.sh"
resolve_ours "scripts/resolve-fork-conflicts.sh"
resolve_ours "scripts/merge-upstream-release.sh"
resolve_ours "scripts/verify-fork-invariants.sh"
resolve_ours "FORK.md"
resolve_ours "docker/nginx.conf"
resolve_ours "docker-compose.yml"
resolve_ours "client/components/open/forms/FormExportModal.vue"
resolve_ours "client/components/workspaces/settings/Modal.vue"
resolve_ours "api/config/custom-domains.php"
resolve_ours "client/data/forms/integrations.json"
resolve_ours "client/test/nuxt/form-integration-catalog.spec.ts"
resolve_ours "client/test/nuxt/user-settings-modal.spec.ts"

# Keep fork license-bypass integration gating, but take upstream workspaceTier support.
if conflicted "client/composables/query/forms/useFormIntegrations.js"; then
  git checkout --theirs -- "client/composables/query/forms/useFormIntegrations.js"
  python3 - <<'PY'
from pathlib import Path
path = Path("client/composables/query/forms/useFormIntegrations.js")
text = path.read_text()
text = text.replace(
    "const { currentWorkspaceTier, tierMeetsRequirement } = useWorkspaceAbilities()",
    "const { currentWorkspaceTier, tierMeetsRequirement, can } = useWorkspaceAbilities()",
)
old = """        const requiredTier = integration.required_tier || 'free'
        enrichedIntegrations.set(key, {
          ...integration,
          id: key,
          requires_upgrade: !tierMeetsRequirement(toValue(workspaceTier) ?? currentWorkspaceTier.value, requiredTier),
        })"""
new = """        const requiredTier = integration.required_tier || 'free'
        // Prefer feature entitlements (self-hosted license) over raw tier labels.
        const hasIntegrationFeature = can(`integrations.${key}`)
        const meetsTier = tierMeetsRequirement(toValue(workspaceTier) ?? currentWorkspaceTier.value, requiredTier)
        enrichedIntegrations.set(key, {
          ...integration,
          id: key,
          requires_upgrade: requiredTier !== 'free' && !hasIntegrationFeature && !meetsTier,
        })"""
if old not in text:
    raise SystemExit("useFormIntegrations.js upstream shape changed; resolve manually")
path.write_text(text.replace(old, new, 1))
print(f"restored fork integration gating in {path}")
PY
  git add -- "client/composables/query/forms/useFormIntegrations.js"
  echo "auto-resolve theirs+fork-gating: client/composables/query/forms/useFormIntegrations.js"
fi

# Layered README: fork letter on top, upstream docs below.
if conflicted "README.md" || [ -f README.md ]; then
  chmod +x scripts/merge-fork-readme.sh
  scripts/merge-fork-readme.sh "$TARGET_TAG"
  git add -- README.md
  echo "auto-resolve layered: README.md"
fi

# Take upstream env/docs/client Dockerfile, then re-apply fork markers.
if conflicted "api/.env.example"; then
  git checkout --theirs -- "api/.env.example"
  ensure_env_block
  git add -- "api/.env.example"
  echo "auto-resolve theirs+fork-keys: api/.env.example"
elif [ -f api/.env.example ]; then
  ensure_env_block
  git add -- "api/.env.example" 2>/dev/null || true
fi

if conflicted "docker/Dockerfile.client"; then
  git checkout --theirs -- "docker/Dockerfile.client"
  ensure_dockerfile_repo_url
  git add -- "docker/Dockerfile.client"
  echo "auto-resolve theirs+repo-url: docker/Dockerfile.client"
fi

if conflicted "client/components/users/settings/Modal.vue"; then
  git checkout --theirs -- "client/components/users/settings/Modal.vue"
  ensure_settings_updates_tab
  git add -- "client/components/users/settings/Modal.vue"
  echo "auto-resolve theirs+Updates-tab: client/components/users/settings/Modal.vue"
fi

# Docs: prefer upstream wording, keep fork telemetry/export notes when present in ours.
for doc in docs/configuration/environment-variables.mdx docs/deployment/docker.mdx; do
  if conflicted "$doc"; then
    git checkout --theirs -- "$doc"
    # Prefer keeping our dns_search / EXPORT_SYNC / telemetry notes if they existed on ours.
    if git show HEAD:"$doc" >/tmp/fork-doc.mdx 2>/dev/null; then
      if grep -q 'dns_search' /tmp/fork-doc.mdx && ! grep -q 'dns_search' "$doc"; then
        echo "" >> "$doc"
        echo "<!-- fork note restored after sync; see FORK.md / docker-compose dns_search -->" >> "$doc"
      fi
      if grep -q 'EXPORT_SYNC_THRESHOLD' /tmp/fork-doc.mdx && ! grep -q 'EXPORT_SYNC_THRESHOLD' "$doc"; then
        # Insert a short row-ish note; Mintlify tables vary, append a callout.
        cat >> "$doc" <<'EOF'

<Note>
This fork defaults `EXPORT_SYNC_THRESHOLD=5000` and `OPNFORM_TELEMETRY_DISABLED=true`. See [FORK.md](/FORK.md).
</Note>
EOF
      fi
    fi
    git add -- "$doc"
    echo "auto-resolve theirs(+fork notes): $doc"
  fi
done

REMAINING="$(git diff --name-only --diff-filter=U || true)"
if [ -n "$REMAINING" ]; then
  echo "Remaining conflicts after auto-resolve:"
  printf '%s\n' "$REMAINING"
  exit 2
fi

echo "All known fork conflicts resolved (or none remained)."
