#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONFIG_DIR="${ANTIGRAVITY_CONFIG_DIR:-$HOME/.gemini/antigravity-cli}"
PLUGINS_DIR="${AGY_PLUGINS_DIR:-$HOME/.gemini/config/plugins}"
AGENTS_SKILLS_DIR="${AGY_AGENTS_SKILLS_DIR:-$HOME/.agents/skills}"
WITH_SUPERVISOR_SKILLS="${AGY_WITH_SUPERVISOR_SKILLS:-0}"

for arg in "$@"; do
  case "$arg" in
    --with-supervisor-skills)
      WITH_SUPERVISOR_SKILLS=1
      ;;
    -h|--help)
      cat <<'HELP'
Usage: ./install.sh [options]

Installs agyX (live interactive sidebar, hook telemetry, compact HUD, title/notify,
and fast-io rules) into Antigravity CLI.

Options:
  --with-supervisor-skills  Also install the optional HKUST DIAL supervisor-skills
                            research plugin and link skills to ~/.agents/skills.
  -h, --help                Show this help message.

Environment variables:
  AGY_WITH_SUPERVISOR_SKILLS=1  Same as --with-supervisor-skills
  AGY_SKIP_SHELL_RC=1           Skip updating ~/.bashrc (or AGY_SHELL_RC)
  AGY_SKIP_TMUX_CONF=1          Skip updating ~/.tmux.conf (or AGY_TMUX_CONF)
HELP
      exit 0
      ;;
    *)
      echo "Error: unknown option '$arg' (use --help for usage)." >&2
      exit 1
      ;;
  esac
done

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
  git -C "$HUD_DIR" clean -fd src tests scripts bin
  rm -f "$HUD_DIR/hooks.json"
fi

git -C "$HUD_DIR" apply --check "$SCRIPT_DIR/agy-hud/agy-hud-diy.patch"
git -C "$HUD_DIR" apply "$SCRIPT_DIR/agy-hud/agy-hud-diy.patch"

echo "==> Building agy-hud..."
(cd "$HUD_DIR" && npm ci && npm run build)

echo "==> Installing agy-hud statusline wrapper..."
ANTIGRAVITY_CONFIG_DIR="$CONFIG_DIR" node "$HUD_DIR/scripts/install-statusline.mjs"

echo "==> Installing agy-hud title wrapper, hooks and sidebar launchers..."
chmod +x "$HUD_DIR/scripts/hook-event.sh" "$HUD_DIR/bin/agy-side" "$HUD_DIR/bin/agyx" 2>/dev/null || true
ANTIGRAVITY_CONFIG_DIR="$CONFIG_DIR" node "$HUD_DIR/scripts/install-title.mjs"
LOCAL_BIN="${AGY_LOCAL_BIN:-$HOME/.local/bin}"
mkdir -p "$LOCAL_BIN"
ln -sfn "$HUD_DIR/bin/agy-side" "$LOCAL_BIN/agy-side"
ln -sfn "$HUD_DIR/bin/agyx" "$LOCAL_BIN/agyx"

# agy-side / agyx are real scripts (symlinked into $LOCAL_BIN), not aliases.
# Make sure $LOCAL_BIN is on PATH via an idempotent, marked block in the shell rc.
SHELL_RC="${AGY_SHELL_RC:-$HOME/.bashrc}"
if [ "${AGY_SKIP_SHELL_RC:-0}" != "1" ]; then
  echo "==> Updating $SHELL_RC (agyX PATH block)..."
  touch "$SHELL_RC"
  RC_BLOCK_TMP="$(mktemp)"
  cat > "$RC_BLOCK_TMP" <<RCEOF
# >>> agy-x >>>
# Managed by agyX/install.sh (re-run safe; uncommented alias/width lines are kept).
case ":\$PATH:" in
  *":$LOCAL_BIN:"*) ;;
  *) export PATH="$LOCAL_BIN:\$PATH" ;;
esac
# agyx = agy + live sidebar (tmux). Uncomment to make it the default:
# alias agy='agyx'
# export AGY_SIDE_WIDTH=52   # sidebar width in tmux (columns)
# <<< agy-x <<<
RCEOF
  node - "$SHELL_RC" "$RC_BLOCK_TMP" <<'NODEEOF'
const fs = require('node:fs');
const [rcPath, blockPath] = process.argv.slice(2);
const block = fs.readFileSync(blockPath, 'utf8').trimEnd();
const rc = fs.readFileSync(rcPath, 'utf8');
const re = /# >>> agy-(?:dotfiles|x) >>>[\s\S]*?# <<< agy-(?:dotfiles|x) <<<\n?/;
let next;
if (re.test(rc)) {
  // Keep user-uncommented lines (alias / width) from the previous block.
  const prev = rc.match(re)[0];
  let merged = block;
  for (const line of ["alias agy='agyx'", 'export AGY_SIDE_WIDTH=']) {
    const kept = prev.split('\n').find((l) => l.startsWith(line));
    if (kept) merged = merged.split('\n').map((l) => (l.replace(/^# /, '').startsWith(line) ? kept : l)).join('\n');
  }
  next = rc.replace(re, `${merged}\n`);
} else {
  next = `${rc.replace(/\n*$/, '')}${rc.trim() ? '\n\n' : ''}${block}\n`;
}
if (next !== rc) fs.writeFileSync(rcPath, next);
NODEEOF
  rm -f "$RC_BLOCK_TMP"
  echo "    (open a new shell or run: source $SHELL_RC)"
else
  case ":$PATH:" in *":$LOCAL_BIN:"*) ;; *) echo "Note: add $LOCAL_BIN to PATH to use agy-side / agyx." ;; esac
fi

# tmux: prefix+b opens the sidebar for the current pane, or collapses/expands it.
TMUX_CONF="${AGY_TMUX_CONF:-$HOME/.tmux.conf}"
TMUX_BIND_CMD="$LOCAL_BIN/agy-side --toggle -t '#{pane_id}'"
if [ "${AGY_SKIP_TMUX_CONF:-0}" != "1" ] && command -v tmux >/dev/null 2>&1; then
  echo "==> Updating $TMUX_CONF (agyX block: prefix+b toggles the sidebar)..."
  touch "$TMUX_CONF"
  node - "$TMUX_CONF" "$TMUX_BIND_CMD" <<'NODEEOF'
const fs = require('node:fs');
const [confPath, cmd] = process.argv.slice(2);
const block = [
  '# >>> agy-x >>>',
  '# Managed by agyX/install.sh: prefix+b opens / collapses / expands the agyX sidebar.',
  `bind-key b run-shell "${cmd}"`,
  '# <<< agy-x <<<',
].join('\n');
const conf = fs.readFileSync(confPath, 'utf8');
const re = /# >>> agy-(?:dotfiles|x) >>>[\s\S]*?# <<< agy-(?:dotfiles|x) <<<\n?/;
const next = re.test(conf)
  ? conf.replace(re, `${block}\n`)
  : `${conf.replace(/\n*$/, '')}${conf.trim() ? '\n\n' : ''}${block}\n`;
if (next !== conf) fs.writeFileSync(confPath, next);
NODEEOF
  # Apply to a running tmux server without re-sourcing the whole config.
  tmux bind-key b run-shell "$TMUX_BIND_CMD" 2>/dev/null || true
fi

echo "==> Step B: Copying agy-hud config.json..."
mkdir -p "$CONFIG_DIR/plugins/agy-hud"
cp "$SCRIPT_DIR/agy-hud/config.json" "$CONFIG_DIR/plugins/agy-hud/config.json"

echo "==> Step C: Installing fast-io plugin..."
mkdir -p "$PLUGINS_DIR/fast-io/rules"
cp "$SCRIPT_DIR/plugins/fast-io/plugin.json" "$PLUGINS_DIR/fast-io/plugin.json"
cp "$SCRIPT_DIR/plugins/fast-io/rules/AGENTS.md" "$PLUGINS_DIR/fast-io/rules/AGENTS.md"

if [ "$WITH_SUPERVISOR_SKILLS" = "1" ]; then
  echo "==> Step C2 (optional): Installing supervisor-skills plugin & linking to $AGENTS_SKILLS_DIR..."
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
else
  echo "==> Step C2: Skipping optional supervisor-skills plugin (pass --with-supervisor-skills to install)."
fi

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

const PRESERVE_LOCAL_KEYS = new Set(['statusLine', 'title', 'trustedWorkspaces', 'gcp']);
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
  if [ "$WITH_SUPERVISOR_SKILLS" = "1" ] || [ -d "$PLUGINS_DIR/supervisor-skills" ]; then
    agy plugin validate "$PLUGINS_DIR/supervisor-skills" || echo "Warning: agy plugin validate failed for supervisor-skills (ignoring on older CLI)" >&2
  fi
fi

if ! command -v rg >/dev/null 2>&1; then
  echo "Note: 'rg' (ripgrep) not found on PATH. fast-io prefers rg; install ripgrep for best performance."
fi

echo "Note: agy-hud hooks load when agy starts: restart running agy sessions."
echo "Note: VS Code terminal tab titles need (local VS Code settings.json):"
echo '  "terminal.integrated.tabs.title": "${process}${separator}${sequence}"'
echo "Note: VS Code one-key sidebar (keybindings.json):"
echo '  { "key": "ctrl+alt+h", "when": "terminalFocus", "command": "runCommands", "args": { "commands": ["workbench.action.terminal.split", { "command": "workbench.action.terminal.sendSequence", "args": { "text": "agy-side\r" } }] } }'
echo "Note: For comfortable line spacing in VS Code integrated terminal, add:"
echo '  "terminal.integrated.lineHeight": 1.25'
echo "to your local VS Code User settings.json."
echo "==> agyX installation complete!"
