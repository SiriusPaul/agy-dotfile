<div align="center">

<img src="assets/hero.jpg" alt="agyX — Live Interactive Sidebar for Antigravity CLI" width="100%" />

# agyX

**The live interactive sidebar & cockpit for Antigravity CLI (`agy`).**

[![Node](https://img.shields.io/badge/Node.js-%3E%3D18-339933?style=flat-square&logo=node.js&logoColor=white)](https://nodejs.org)
[![tmux & VS Code](https://img.shields.io/badge/tmux%20%7C%20VS%20Code-TUI%20Sidebar-06b6d4?style=flat-square&logo=tmux&logoColor=white)](#usage)
[![Mouse + Hover](https://img.shields.io/badge/SGR%20Mouse-Click%20%2B%20Hover-a855f7?style=flat-square)](#controls)

**English** | [简体中文](README.zh-CN.md)

[Features](#features) · [Quick Start](#quick-start) · [Usage](#usage) · [Controls](#controls) · [Credits](#credits)

</div>

---

Keep your `agy` conversation clean while watching real-time speed, context, cache hit rate, quota, git diffs, and subagent replies in a clickable, collapsible side pane.

<p align="center">
  <img src="assets/sidebar-views.jpg" alt="agyX Sidebar Views: Overview, Files & Diff, Subagents, 8-col Live Rail" width="100%" />
</p>

## Features

- **Live 3-Tab Sidebar (`agyx` / `agy-side`)**
  - **Overview** — live state timer, model, context bar, session cache hit rate, 5h/7d quota (active pool highlighted), `tok/s` sparkline, `gen / tool / idle` time split, running subagents & background tasks, and recent steps.
  - **Files & Diff** — agent-touched files + repo changes grouped by directory with git status (`M`/`A`/`?`/`D`) and `+/-` stats; click any file for a colorized inline diff or source view.
  - **Subagents & Tasks** — live subagent & background task tracker; click a subagent for full task prompt, **complete untruncated return replies**, and **click-to-expand work steps** (tokens, thinking, tool args & outputs), or click a background task to inspect its live log.
- **8-Col Live Rail** — collapse without quitting (`prefix + b`, `c`, or click `»`) into an 8-column live strip showing status, timer, `⚡tok/s`, `ctx%`, `cache%`, `5h`/`7d` quota, and active subagents/tasks (`🤖`/`◷`).
- **Full Mouse & Hover Support** — click tabs, files, subagents, and footer buttons; scroll with wheel; right-click to go back; instant visual hover highlights on buttons, tabs, and rows.
- **Adaptive Compact HUD** — main `agy` status line automatically slims down to model / context / mode while the sidebar is expanded, and restores when collapsed.
- **Title, Alerts & `fast-io`** — dynamic terminal tab titles, bell/tmux/webhook alerts on long turns or confirmations, plus bundled `fast-io` rules for faster tool calls.

## Quick Start

Requires `git`, `node >= 18`, `npm` (and optionally `tmux`, `rg`).

```bash
git clone git@github.com:SiriusPaul/agy-dotfile.git agyX
cd agyX
./install.sh
```

> **Optional research skills**: [`supervisor-skills`](https://github.com/HKUSTDial/Supervisor-Skills) is **not** installed by default. Pass `--with-supervisor-skills` (or `AGY_WITH_SUPERVISOR_SKILLS=1`) to include it.

Restart running `agy` sessions once so hooks and title config take effect.

## Usage

```bash
# tmux: launch agy + live sidebar side-by-side (auto-closes on exit)
# forwards all native agy flags; consumes only --side-* options
agyx
agyx --dangerously-skip-permissions -c
agyx --side-width 56 --side-collapsed

# Attach to an existing session (tmux: press prefix + b, or run in a split pane)
agy-side
```

## Controls

| Input | Action |
| :--- | :--- |
| **`prefix + b`** (tmux) | Open / collapse / expand sidebar |
| **`1` / `2` / `3`** · **`Tab`** · Click tab | Switch `Overview` / `Files` / `Agents` |
| **`c`** · Click `»` / `«` | Toggle 8-col Live Rail |
| **`j` / `k`** · **`↑` / `↓`** · Wheel | Move selection / scroll preview |
| **`Enter`** · Click row | Open file diff / subagent detail / background task log |
| **`e`** · Click step `▸`/`▾` | Expand or collapse subagent step details |
| **`d`** / **`w`** · Click footer button | Toggle diff/source · toggle line wrap |
| **`Esc`** · Right-click · Click `←` | Back |
| **`r`** / **`q`** | Refresh session / quit sidebar |

> Tip: Hold `Shift` while dragging to select text in the sidebar. Pass `--no-mouse` (or `AGY_SIDE_MOUSE=0`) to disable mouse capture.

<details>
<summary><b>VS Code Setup & Optional Env Flags</b></summary>

- **One-key sidebar split** (`keybindings.json`):
  ```json
  {
    "key": "ctrl+alt+h",
    "when": "terminalFocus",
    "command": "runCommands",
    "args": {
      "commands": [
        "workbench.action.terminal.split",
        { "command": "workbench.action.terminal.sendSequence", "args": { "text": "agy-side\r" } }
      ]
    }
  }
  ```
- **Dynamic tab titles & line height** (`settings.json`):
  ```json
  "terminal.integrated.tabs.title": "${process}${separator}${sequence}",
  "terminal.integrated.lineHeight": 1.25
  ```
- **Installer env vars**: `AGY_SHELL_RC=~/.zshrc`, `AGY_SKIP_SHELL_RC=1`, `AGY_SKIP_TMUX_CONF=1`, `AGY_WITH_SUPERVISOR_SKILLS=1`.
- **Sync local tweaks back to repo**: run `./sync.sh` inside `agyX`.

</details>

## Credits

- Built on top of [lllopic/agy-hud](https://github.com/lllopic/agy-hud)
- Optional research skills from [HKUSTDial/Supervisor-Skills](https://github.com/HKUSTDial/Supervisor-Skills)
