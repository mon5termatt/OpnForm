#!/usr/bin/env bash
# Fail if a merge/agent pass dropped license-bypass fork behavior.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail() {
  echo "fork invariant failed: $*" >&2
  exit 1
}

require_file() {
  [ -e "$1" ] || fail "missing $1"
}

require_grep() {
  local file="$1" pattern="$2" message="$3"
  grep -Eq "$pattern" "$file" || fail "$message"
}

require_absent() {
  local file="$1" pattern="$2" message="$3"
  if grep -Eq "$pattern" "$file"; then
    fail "$message"
  fi
}

if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  if git diff --name-only --diff-filter=U | grep -q .; then
    git diff --name-only --diff-filter=U
    fail "unmerged paths remain"
  fi
  if git grep -n -E '^(<<<<<<<|=======|>>>>>>>)' -- ':!*.lock' >/dev/null 2>&1; then
    git grep -n -E '^(<<<<<<<|=======|>>>>>>>)' -- ':!*.lock' || true
    fail "conflict markers remain in the tree"
  fi
fi

require_file "api/app/Service/License/LicenseService.php"
require_grep "api/app/Service/License/LicenseService.php" "local-bypass" \
  "LicenseService.php lost the local-bypass activation"
require_grep "api/app/Service/License/LicenseService.php" "function hasPaidLicense\\(\\): bool" \
  "LicenseService.php lost hasPaidLicense()"
PYTHON_BIN=""
if command -v python3 >/dev/null 2>&1 && python3 -c "import sys" >/dev/null 2>&1; then
  PYTHON_BIN="python3"
elif command -v python >/dev/null 2>&1 && python -c "import sys" >/dev/null 2>&1; then
  PYTHON_BIN="python"
fi
[ -n "$PYTHON_BIN" ] || fail "python is required to verify license bypass methods"
"$PYTHON_BIN" - <<'PY'
from pathlib import Path
text = Path("api/app/Service/License/LicenseService.php").read_text()
for needle in (
    "public function hasFeature(string $licenseFeatureKey): bool",
    "public function hasAppFeature(string $appFeature): bool",
    "public function hasPaidLicense(): bool",
):
    start = text.find(needle)
    if start < 0:
        raise SystemExit(f"missing {needle}")
    chunk = text[start:start + 180]
    if "return true;" not in chunk:
        raise SystemExit(f"{needle} no longer returns true")
print("license bypass methods still return true")
PY

require_file "api/config/telemetry.php"
require_grep "api/config/telemetry.php" "OPNFORM_TELEMETRY_DISABLED" \
  "telemetry.php lost the fork disable switch"
require_file "api/.env.example"
require_grep "api/.env.example" "^OPNFORM_TELEMETRY_DISABLED=true" \
  "api/.env.example no longer defaults telemetry off"

require_file "api/config/custom-domains.php"
require_grep "api/config/custom-domains.php" "CADDY_SECRET" \
  "custom-domains.php lost Caddy gating"
require_grep "api/config/custom-domains.php" "CUSTOM_DOMAINS_ENABLED" \
  "custom-domains.php lost CUSTOM_DOMAINS_ENABLED override"
require_absent "api/config/custom-domains.php" "self_hosted.*=.*true|'enabled'[[:space:]]*=>[[:space:]]*true" \
  "custom-domains.php must not default serving on"

require_file "client/components/workspaces/settings/Modal.vue"
require_grep "client/components/workspaces/settings/Modal.vue" "showDomainsSettings" \
  "workspaces settings Modal.vue lost Domains gating"
"$PYTHON_BIN" - <<'PY'
from pathlib import Path
text = Path("client/components/workspaces/settings/Modal.vue").read_text()
start = text.find("const showDomainsSettings")
if start < 0:
    raise SystemExit("showDomainsSettings missing")
chunk = text[start:start + 250]
if "self_hosted" in chunk or "selfHosted" in chunk:
    raise SystemExit("Domains tab is hidden behind self_hosted again")
print("Domains UI still available to workspace admins")
PY

require_file "client/lib/utils.js"
require_grep "client/lib/utils.js" "hasCanonicalAppUrl" \
  "client/lib/utils.js lost the Docker custom-domain redirect guard"

require_file "docker/nginx.conf"
require_grep "docker/nginx.conf" "location = /mcp" \
  "docker/nginx.conf lost MCP ingress routing"
require_file "docker-compose.yml"
require_file "api/app/Enterprise"
require_file "FORK.md"
require_file "client/data/forms/integrations.json"

echo "Fork invariants hold."
