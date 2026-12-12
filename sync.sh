#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONFIG_DIR="${ANTIGRAVITY_CONFIG_DIR:-$HOME/.gemini/antigravity-cli}"
PLUGINS_DIR="${AGY_PLUGINS_DIR:-$HOME/.gemini/config/plugins}"
HUD_DIR="$PLUGINS_DIR/agy-hud"
FAST_IO_DIR="$PLUGINS_DIR/fast-io"

echo "==> Syncing agy-hud upstream & DIY patch..."
if [ ! -d "$HUD_DIR/.git" ]; then
  echo "Error: agy-hud git repo not found at $HUD_DIR" >&2
  exit 1
fi
REPO_URL="$(git -C "$HUD_DIR" remote get-url origin)"
BASE_COMMIT="$(git -C "$HUD_DIR" rev-parse HEAD)"
mkdir -p "$SCRIPT_DIR/agy-hud"
printf 'REPO=%s\nBASE_COMMIT=%s\n' "$REPO_URL" "$BASE_COMMIT" > "$SCRIPT_DIR/agy-hud/UPSTREAM"
HUD_PATCH_PATHS="src tests scripts bin hooks.json"
# Tracked changes + brand-new (untracked) files, so new modules/scripts travel too.
{
  # shellcheck disable=SC2086
  git -C "$HUD_DIR" diff -- $HUD_PATCH_PATHS
  # shellcheck disable=SC2086
  git -C "$HUD_DIR" ls-files --others --exclude-standard -- $HUD_PATCH_PATHS | LC_ALL=C sort | while IFS= read -r f; do
    git -C "$HUD_DIR" diff --no-index -- /dev/null "$f" || true
  done
} > "$SCRIPT_DIR/agy-hud/agy-hud-diy.patch"

echo "==> Syncing agy-hud config.json..."
cp "$CONFIG_DIR/plugins/agy-hud/config.json" "$SCRIPT_DIR/agy-hud/config.json"

echo "==> Syncing fast-io plugin..."
mkdir -p "$SCRIPT_DIR/plugins/fast-io/rules"
cp "$FAST_IO_DIR/plugin.json" "$SCRIPT_DIR/plugins/fast-io/plugin.json"
cp "$FAST_IO_DIR/rules/AGENTS.md" "$SCRIPT_DIR/plugins/fast-io/rules/AGENTS.md"

if [ -d "$PLUGINS_DIR/supervisor-skills/.git" ]; then
  echo "==> Syncing supervisor-skills upstream & plugin.json..."
  SUP_DIR="$PLUGINS_DIR/supervisor-skills"
  SUP_REPO="git@github.com:HKUSTDial/Supervisor-Skills.git"
  SUP_HTTPS_REPO="https://github.com/HKUSTDial/Supervisor-Skills.git"
  SUP_SPARSE_PATHS="skills others"
  if [ -f "$SCRIPT_DIR/plugins/supervisor-skills/UPSTREAM" ]; then
    eval "$(
      # shellcheck source=/dev/null
      . "$SCRIPT_DIR/plugins/supervisor-skills/UPSTREAM"
      printf 'SUP_REPO=%q\nSUP_HTTPS_REPO=%q\nSUP_SPARSE_PATHS=%q\n' \
        "${REPO:-$SUP_REPO}" "${HTTPS_REPO:-$SUP_HTTPS_REPO}" "${SPARSE_PATHS:-$SUP_SPARSE_PATHS}"
    )"
  fi
  SUP_COMMIT="$(git -C "$SUP_DIR" rev-parse HEAD)"
  mkdir -p "$SCRIPT_DIR/plugins/supervisor-skills"
  printf 'REPO=%s\nHTTPS_REPO=%s\nBASE_COMMIT=%s\nSPARSE_PATHS="%s"\n' \
    "$SUP_REPO" "$SUP_HTTPS_REPO" "$SUP_COMMIT" "$SUP_SPARSE_PATHS" \
    > "$SCRIPT_DIR/plugins/supervisor-skills/UPSTREAM"
  cp "$SUP_DIR/plugin.json" "$SCRIPT_DIR/plugins/supervisor-skills/plugin.json"
fi

echo "==> Syncing sanitized settings.template.json..."
node - "$CONFIG_DIR/settings.json" "$SCRIPT_DIR/settings.template.json" <<'EOF'
const fs = require('node:fs');
const os = require('node:os');

const [srcPath, dstPath] = process.argv.slice(2);
const raw = JSON.parse(fs.readFileSync(srcPath, 'utf8'));

const DROP_KEYS = new Set(['statusLine', 'title', 'trustedWorkspaces', 'gcp']);
const homeDir = os.homedir();
const isLocalPathRule = (rule) => {
  if (typeof rule !== 'string') return false;
  return (
    rule.includes('/home/')
    || rule.includes('/Users/')
    || /[A-Za-z]:\\/.test(rule)
    || (homeDir && rule.includes(homeDir))
  );
};

const out = {};
for (const [key, val] of Object.entries(raw)) {
  if (DROP_KEYS.has(key)) continue;
  if (key === 'permissions' && val && typeof val === 'object' && !Array.isArray(val)) {
    const perms = {};
    for (const bucket of ['allow', 'ask', 'deny']) {
      if (Array.isArray(val[bucket])) {
        const filtered = val[bucket].filter((item) => !isLocalPathRule(item));
        if (filtered.length > 0) perms[bucket] = filtered;
      }
    }
    if (Object.keys(perms).length > 0) out.permissions = perms;
    continue;
  }
  out[key] = val;
}

fs.writeFileSync(dstPath, `${JSON.stringify(out, null, 2)}\n`, 'utf8');
EOF

echo "==> Sync complete. Review changes before committing:"
git -C "$SCRIPT_DIR" status -s || true
