#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONFIG_DIR="${ANTIGRAVITY_CONFIG_DIR:-$HOME/.gemini/antigravity-cli}"
PLUGINS_DIR="${AGY_PLUGINS_DIR:-$HOME/.gemini/config/plugins}"
AGENTS_SKILLS_DIR="${AGY_AGENTS_SKILLS_DIR:-$HOME/.agents/skills}"

for cmd in git node npm; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Error: required command '$cmd' not found in PATH." >&2
    exit 1
  fi
done

NODE_MAJOR="$(node -p "process.versions.node.split('.')[0]")"
if [ "$NODE_MAJOR" -lt 18 ]; then
  echo "Error: Node.js >= 18 is required (found $(node -v))." >&2
  exit 1
fi

# shellcheck source=/dev/null
. "$SCRIPT_DIR/agy-hud/UPSTREAM"
HUD_REPO="${AGY_HUD_REPO_OVERRIDE:-$REPO}"
HUD_DIR="$PLUGINS_DIR/agy-hud"

echo "==> Step A: Installing and patching agy-hud into $HUD_DIR..."
if [ ! -d "$HUD_DIR/.git" ]; then
  mkdir -p "$HUD_DIR"
  if ! (
    git -C "$HUD_DIR" init -b main \
    && git -C "$HUD_DIR" remote add origin "$HUD_REPO" \
    && git -C "$HUD_DIR" fetch --depth 1 origin "$BASE_COMMIT" \
    && git -C "$HUD_DIR" checkout -B main FETCH_HEAD
  ); then
    rm -rf "$HUD_DIR"
    git clone "$HUD_REPO" "$HUD_DIR"
    git -C "$HUD_DIR" checkout -B main "$BASE_COMMIT"
  fi
else
  if ! git -C "$HUD_DIR" cat-file -e "${BASE_COMMIT}^{commit}" 2>/dev/null; then
    git -C "$HUD_DIR" fetch --depth 1 origin "$BASE_COMMIT" || git -C "$HUD_DIR" fetch origin
  fi
  git -C "$HUD_DIR" reset --hard "$BASE_COMMIT"
  git -C "$HUD_DIR" clean -fd src tests
fi

git -C "$HUD_DIR" apply --check "$SCRIPT_DIR/agy-hud/agy-hud-diy.patch"
git -C "$HUD_DIR" apply "$SCRIPT_DIR/agy-hud/agy-hud-diy.patch"

echo "==> Building agy-hud..."
(cd "$HUD_DIR" && npm ci && npm run build)

echo "==> Installing agy-hud statusline wrapper..."
ANTIGRAVITY_CONFIG_DIR="$CONFIG_DIR" node "$HUD_DIR/scripts/install-statusline.mjs"

echo "==> Step B: Copying agy-hud config.json..."
mkdir -p "$CONFIG_DIR/plugins/agy-hud"
cp "$SCRIPT_DIR/agy-hud/config.json" "$CONFIG_DIR/plugins/agy-hud/config.json"

echo "==> Step C: Installing fast-io plugin..."
mkdir -p "$PLUGINS_DIR/fast-io/rules"
cp "$SCRIPT_DIR/plugins/fast-io/plugin.json" "$PLUGINS_DIR/fast-io/plugin.json"
cp "$SCRIPT_DIR/plugins/fast-io/rules/AGENTS.md" "$PLUGINS_DIR/fast-io/rules/AGENTS.md"

echo "==> Step C2: Installing supervisor-skills plugin & linking to $AGENTS_SKILLS_DIR..."
eval "$(
  # shellcheck source=/dev/null
  . "$SCRIPT_DIR/plugins/supervisor-skills/UPSTREAM"
  printf 'SUP_REPO=%q\nSUP_HTTPS_REPO=%q\nSUP_COMMIT=%q\nSUP_SPARSE_PATHS=%q\n' \
    "$REPO" "$HTTPS_REPO" "$BASE_COMMIT" "$SPARSE_PATHS"
)"
SUP_PRIMARY_URL="${SUPERVISOR_SKILLS_REPO_OVERRIDE:-$SUP_REPO}"
SUP_DIR="$PLUGINS_DIR/supervisor-skills"

fetch_sparse_commit() {
  local dir="$1"
  local commit="$2"
  git -C "$dir" fetch --depth 1 --filter=blob:none origin "$commit" 2>/dev/null \
    || git -C "$dir" fetch --depth 1 origin "$commit" 2>/dev/null
}

if [ ! -d "$SUP_DIR/.git" ]; then
  mkdir -p "$SUP_DIR"
  git -C "$SUP_DIR" init -b main
  git -C "$SUP_DIR" remote add origin "$SUP_PRIMARY_URL"
  git -C "$SUP_DIR" sparse-checkout init --cone
  # shellcheck disable=SC2086
  git -C "$SUP_DIR" sparse-checkout set $SUP_SPARSE_PATHS
  if ! fetch_sparse_commit "$SUP_DIR" "$SUP_COMMIT"; then
    if [ -z "${SUPERVISOR_SKILLS_REPO_OVERRIDE:-}" ]; then
      git -C "$SUP_DIR" remote set-url origin "$SUP_HTTPS_REPO"
      fetch_sparse_commit "$SUP_DIR" "$SUP_COMMIT"
    else
      exit 1
    fi
  fi
  git -C "$SUP_DIR" checkout -B main FETCH_HEAD
else
  git -C "$SUP_DIR" sparse-checkout init --cone
  # shellcheck disable=SC2086
  git -C "$SUP_DIR" sparse-checkout set $SUP_SPARSE_PATHS
  if ! git -C "$SUP_DIR" cat-file -e "${SUP_COMMIT}^{commit}" 2>/dev/null; then
    if ! fetch_sparse_commit "$SUP_DIR" "$SUP_COMMIT"; then
      if [ -z "${SUPERVISOR_SKILLS_REPO_OVERRIDE:-}" ]; then
        git -C "$SUP_DIR" remote set-url origin "$SUP_HTTPS_REPO"
        fetch_sparse_commit "$SUP_DIR" "$SUP_COMMIT"
      else
        exit 1
      fi
    fi
  fi
  git -C "$SUP_DIR" reset --hard "$SUP_COMMIT"
fi

cp "$SCRIPT_DIR/plugins/supervisor-skills/plugin.json" "$SUP_DIR/plugin.json"

mkdir -p "$AGENTS_SKILLS_DIR"
for parent in $SUP_SPARSE_PATHS; do
  [ -d "$SUP_DIR/$parent" ] || continue
  for skill_dir in "$SUP_DIR/$parent"/*; do
    [ -f "$skill_dir/SKILL.md" ] || continue
    ln -sfn "$skill_dir" "$AGENTS_SKILLS_DIR/$(basename "$skill_dir")"
  done
done

echo "==> Step D: Merging settings.template.json into $CONFIG_DIR/settings.json..."
node - "$SCRIPT_DIR/settings.template.json" "$CONFIG_DIR/settings.json" <<'EOF'
const fs = require('node:fs');
const path = require('node:path');

const [tplPath, dstPath] = process.argv.slice(2);
const template = JSON.parse(fs.readFileSync(tplPath, 'utf8'));

let existing = {};
if (fs.existsSync(dstPath)) {
  existing = JSON.parse(fs.readFileSync(dstPath, 'utf8'));
  if (!existing || typeof existing !== 'object' || Array.isArray(existing)) {
    throw new Error(`Expected JSON object in ${dstPath}`);
  }
}

const PRESERVE_LOCAL_KEYS = new Set(['statusLine', 'trustedWorkspaces', 'gcp']);
const merged = { ...existing };

for (const [key, val] of Object.entries(template)) {
  if (PRESERVE_LOCAL_KEYS.has(key)) continue;
  if (key === 'permissions' && val && typeof val === 'object' && !Array.isArray(val)) {
    const prevPerms = existing.permissions && typeof existing.permissions === 'object' && !Array.isArray(existing.permissions)
      ? existing.permissions
      : {};
    const nextPerms = { ...prevPerms };
    for (const bucket of ['allow', 'ask', 'deny']) {
      const prevList = Array.isArray(prevPerms[bucket]) ? prevPerms[bucket] : [];
      const tplList = Array.isArray(val[bucket]) ? val[bucket] : [];
      if (prevList.length > 0 || tplList.length > 0) {
        nextPerms[bucket] = Array.from(new Set([...prevList, ...tplList]));
      }
    }
    merged.permissions = nextPerms;
    continue;
  }
  merged[key] = val;
}

fs.mkdirSync(path.dirname(dstPath), { recursive: true });
const tmpPath = `${dstPath}.${process.pid}.tmp`;
fs.writeFileSync(tmpPath, `${JSON.stringify(merged, null, 2)}\n`, { encoding: 'utf8', mode: 0o600 });
fs.renameSync(tmpPath, dstPath);
EOF

echo "==> Step E: Verification..."
if command -v agy >/dev/null 2>&1; then
  agy plugin validate "$PLUGINS_DIR/fast-io" || echo "Warning: agy plugin validate failed for fast-io (ignoring on older CLI)" >&2
  agy plugin validate "$PLUGINS_DIR/supervisor-skills" || echo "Warning: agy plugin validate failed for supervisor-skills (ignoring on older CLI)" >&2
fi

if ! command -v rg >/dev/null 2>&1; then
  echo "Note: 'rg' (ripgrep) not found on PATH. fast-io prefers rg; install ripgrep for best performance."
fi

echo "Note: For comfortable line spacing in VS Code integrated terminal, add:"
echo '  "terminal.integrated.lineHeight": 1.25'
echo "to your local VS Code User settings.json."
echo "==> agy-dotfiles installation complete!"
