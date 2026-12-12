<div align="center">

<img src="assets/hero.jpg" alt="agyX — Live Interactive Sidebar & Cockpit for Antigravity CLI" width="100%" />

# agyX

**Live Interactive Sidebar & Telemetry Cockpit for Antigravity CLI (`agy`)**

把终端里的 AI 编程体验升级为可视、可点、可折叠的实时驾驶舱

[![Node](https://img.shields.io/badge/Node.js-%3E%3D18-339933?style=flat-square&logo=node.js&logoColor=white)](https://nodejs.org)
[![Terminal](https://img.shields.io/badge/tmux%20%7C%20VS%20Code-Interactive%20TUI-06b6d4?style=flat-square&logo=tmux&logoColor=white)](#交互与快捷键)
[![Hooks](https://img.shields.io/badge/Hook%20Telemetry-~4ms%20POSIX%20sh-f59e0b?style=flat-square)](#架构原理)
[![Mouse](https://img.shields.io/badge/SGR%20Mouse-Click%20%2B%20Hover%20%2B%20Wheel-a855f7?style=flat-square)](#交互与快捷键)

</div>

---

## 为什么做 agyX？

在终端里用 `agy` 跑长任务或并行派出多个 Subagent 时，默认输出只看得到对话流——你很难一眼看清：

- 当前到底是卡在模型思考、还是在跑工具？生成速度是多少 `tok/s`？
- Prompt Cache 命中率高不高？上下文还剩多少、5h / 周额度还剩多少？
- Agent 改了哪些文件、diff 长什么样？后台几个 Subagent 跑到哪一步了、**最后返回了什么结论**？

**agyX** 为 `agy` 打造了一套独立的**实时交互侧栏（`agyx` / `agy-side`）**与毫秒级遥测体系：不侵入对话流、不抢占主屏空间，展开是全功能交互仪表盘，收起是 8 列极简实时状态条。

---

## 侧栏全景展示

<p align="center">
  <img src="assets/sidebar-views.jpg" alt="agyX Sidebar Modes: Overview, Files & Diff, Subagents, and 8-col Live Rail" width="100%" />
</p>

### 1. 三大核心视图，一屏掌控会话全貌

| 视图 | 核心能力 |
| :--- | :--- |
| **`1 概览` Overview** | 实时状态与计时、模型、上下文进度条（支持 `512k` 封顶缩放）、**5h / 7d 额度**（当前模型池高亮）、会话累计 **Prompt Cache 命中率**与最近 Miss 记录、**`tok/s` 速度折线（Sparkline）**、`gen / tool / idle` 时间拆分、本轮统计、最近步骤与改动文件速览。 |
| **`2 文件` Files & Diff** | 自动聚合 Agent 改过的文件与仓库其他变更（`M`/`A`/`?`/`D` 与 `+added -removed` 行数）；选中直接看**彩色行内 Git Diff**，一键切换 Diff / 原文（`d`）与软换行（`w`）。 |
| **`3 子代理` Subagents** | 实时追踪当前会话派出的所有 Subagent（运行中置顶、展示调用数 / 输出 tokens / 速度）；点开详情直接阅读**完整任务 Prompt**、**自动回源无截断的返回正文（`── 返回 ──`）**及倒序步骤时间线。 |

### 2. 一键折叠为 8 列 Live Rail（不退出、持续刷新）

在侧栏按 `c`、点击右上角 `»`，或在 tmux 任意窗格按 **`prefix + b`**，侧栏瞬间收缩为 **8 列宽的极简实时状态条**（VS Code 把终端分隔线拖窄到 ≤15 列也会自动切换）：

```text
  «        ← 悬停高亮，点击 / 按 c 立即展开
  ✅
  12s      ← 当前状态与持续计时

  ⚡87     ← 实时输出速度 (tok/s)

  ctx
  24%      ← 上下文占用
  cache
  94%      ← Prompt Cache 命中率
  5h
  82%      ← 5 小时剩余额度
  7d
  91%      ← 7 天剩余额度

  🤖2      ← 运行中的 Subagent 数
```

### 3. 全功能 SGR 鼠标 + 实时悬停高亮（Hover）

- **悬停反馈**：开启终端 any-event 鼠标追踪（`1003h`）与焦点事件（`1004h`），鼠标滑过右上角 `»`、窄栏 `«`、返回栏 `←`、预览底栏 `[d] diff/file` / `[w] wrap` / `[esc] back` 时以**青色反色胶囊**高亮，滑过非激活标签页与可点击列表行时呈现下划线高亮；**仅在悬停目标切换时重绘**，空白区移动零开销。
- **即点即用**：点标签切换、点文件看 Diff、点子代理看完整返回、右键或点 `←` 返回、滚轮上下翻页（按住 `Shift` 拖动照常复制文字；`--no-mouse` 或 `AGY_SIDE_MOUSE=0` 可关闭鼠标）。

### 4. 主侧自适应联动（Compact HUD）

侧栏展开期间，主窗格底部的 `agy` 状态栏自动切换为**极简 1 行模式**（仅保留模型、上下文与执行模式），避免与侧栏重复堆叠信息；一旦收起为 8 列窄栏或关闭侧栏，主状态栏即刻恢复完整展示（可在 `agy-hud/config.json` 中设置 `"sidebar": { "compactHud": false }` 关闭）。

### 5. 毫秒级 Hook 遥测、动态标题与完成通知

- **~4ms 极速埋点**：纯 POSIX `sh + awk`（`hooks.json` + `scripts/hook-event.sh`）捕获 6 个生命周期事件，通过 `PreInvocation.initialNumSteps == PLANNER_RESPONSE.step_index` 与 transcript 输出 tokens 精确 1:1 对齐，真实测算 `tok/s`（无 hook 数据时自动回退 transcript 时间差估算，带 `~` 标记）。
- **动态终端标题**：自动更新标签页 / tmux pane 标题（如 `⏳ agyX · 实现侧栏 hover 高亮`）。
- **异步完成通知**：单轮耗时 ≥ 30s 或弹出工具确认框时，异步触发终端响铃 + tmux 消息，支持通过 `notify.command` 接入飞书 / ntfy（环境变量 `AGY_NOTIFY_TITLE` / `AGY_NOTIFY_MSG`）。
- **内置 `fast-io` 规则插件**：默认启用工具合并、并行读取与精简回复规则（优先 `rg`）。

---

## 快速安装

环境要求：`git`、`node >= 18`、`npm`（建议安装 `rg` / ripgrep 与 `tmux`）。

### 默认安装（推荐：侧栏 + HUD + 遥测 + `fast-io`）

```bash
git clone https://github.com/SiriusPaul/agy-dotfile.git agyX
cd agyX
./install.sh
```

### 选装科研技能包（`supervisor-skills`）

默认安装**不包含**科研写作技能集。如果你需要 HKUST DIAL `supervisor-skills`（12 项科研方法论与论文写作技能，稀疏检出并自动软链至 `~/.agents/skills/` 供 Codex 等共用），安装时显式加上开关即可：

```bash
./install.sh --with-supervisor-skills
# 或通过环境变量：
AGY_WITH_SUPERVISOR_SKILLS=1 ./install.sh
```

> `install.sh` 完全幂等，可重复执行。它会安全合并全局设置模板至 `~/.gemini/antigravity-cli/settings.json`（保留本机已有的 `statusLine`、`title`、`trustedWorkspaces`、`gcp` 与权限规则），并在 `~/.bashrc` 与 `~/.tmux.conf` 中维护带 `# >>> agy-x >>>` 标记的受管配置块。
>
> 可用环境变量：`AGY_SHELL_RC=~/.zshrc`、`AGY_SKIP_SHELL_RC=1`、`AGY_SKIP_TMUX_CONF=1`。

安装完成后**重启正在运行的 `agy` 会话**以加载新版 `hooks.json` 与终端标题配置。

---

## 启动方式与快捷键

### 启动侧栏

```bash
# tmux：一键启动 agy + 右侧实时侧栏（退出 agy 时自动关闭侧栏）
# 所有 agy 原生参数原样透传，仅消费 --side-* 侧栏参数
agyx
agyx --dangerously-skip-permissions -c
agyx --side-width 56 --side-collapsed

# 已在运行的 agy 会话：tmux 内直接按 prefix + b 呼出/折叠/展开
# 或在任意分屏终端（tmux / VS Code）手动启动：
agy-side
```

> 想把 `agyx` 设为默认启动命令？取消 `~/.bashrc` 中 `# >>> agy-x >>>` 块内的 `# alias agy='agyx'` 注释即可（重跑 `install.sh` 会自动保留你的取消注释设置）。

### 快捷键与鼠标操作

| 操作 | 作用 |
| :--- | :--- |
| **`prefix + b`**（tmux） | 呼出当前 pane 的侧栏 / 折叠为 8 列窄栏 / 再次展开 |
| **`1` / `2` / `3`** 或 **`Tab`** / 点击标签 | 切换 `概览` / `文件` / `子代理` |
| **`c`** / 点击 `»` / 点击窄栏 `«` | 收起为 8 列 Live Rail / 展开侧栏 |
| **`j` / `k`** 或 **`↑` / `↓`** / 滚轮 | 移动选中行 / 预览页上下滚动 |
| **`Enter` / `l`** / 左键点击行 | 打开文件 Diff 预览 / 查看子代理详情与完整返回 |
| **`d`** / 点击 `[d] diff/file` | 文件预览中切换 Git Diff 与源文件 |
| **`w`** / 点击 `[w] wrap` | 切换软换行 |
| **`Esc` / `h`** / 右键 / 点击 `←` 或 `[esc] back` | 返回上一级 |
| **`Space` / `b` / `g` / `G`** | 翻页 / 跳至顶部或底部 |
| **`r`** / **`q`** | 重新绑定跟随会话 / 退出侧栏 |

### VS Code 集成终端配置（可选）

在**本地** VS Code 配置中加入以下条目体验最佳：

- **一键右侧分屏启动 `agy-side`**（`keybindings.json`）：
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
- **终端标签页显示动态标题 & 舒适行距**（`settings.json`）：
  ```json
  "terminal.integrated.tabs.title": "${process}${separator}${sequence}",
  "terminal.integrated.lineHeight": 1.25
  ```

---

## 架构原理

```mermaid
flowchart LR
  AGY["agy CLI"] -->|6 Lifecycle Hooks| HOOK["hook-event.sh (~4ms)"]
  AGY -->|JSONL Logs| TR["transcript.jsonl & transcript_full.jsonl"]
  AGY -->|Status Payload| HUD["agy-hud-statusline.sh"]

  HOOK -->|append| EV["events/<cid>.jsonl & sessions/<cid>.json"]
  HOOK -->|on Stop| NOTIFY["notify.js (bell / tmux / webhook)"]

  EV --> READER["TelemetryReader (incremental tail)"]
  TR --> READER
  READER -->|step_index 1:1 join & full reply| SIDE["agy-side Interactive TUI"]

  SIDE <-->|expanded / collapsed| STATE["side-state/<cid>.json"]
  STATE -->|auto compact HUD| HUD
```

---

## 本地魔改同步回仓库

仓库采用**单仓 Patch 模式**（钉住上游 commit + 导出完整 `agy-hud-diy.patch`）。如果在本机继续调整了侧栏源码、配置或 `fast-io` 规则：

```bash
cd agyX
./sync.sh
git add -A
git commit -m "chore: sync agyX customization"
git push
```

---

## 致谢与借鉴

- **[`lllopic/agy-hud`](https://github.com/lllopic/agy-hud)**：本项目状态栏插件底层基于 `agy-hud` 的插件骨架与原生状态解析构建，在此基础上深度扩展了独立交互侧栏 `agy-side`/`agyx`、8 列 Live Rail、SGR 鼠标悬停交互、毫秒级 Hook 遥测、Subagent 完整返回解析、主侧 Compact HUD 联动与终端通知体系。
- **[`HKUSTDial/Supervisor-Skills`](https://github.com/HKUSTDial/Supervisor-Skills)**：本仓库提供可选装集成（`--with-supervisor-skills`）的科研方法论与论文写作技能集。
