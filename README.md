# agy-dotfiles

个人 Antigravity CLI (`agy`) DIY 配置与插件同步仓库（单仓 patch 模式）。

## 包含内容

1. **魔改版 `agy-hud`**（[`agy-hud/UPSTREAM`](agy-hud/UPSTREAM) + [`agy-hud/agy-hud-diy.patch`](agy-hud/agy-hud-diy.patch) + [`agy-hud/config.json`](agy-hud/config.json)）
   - 会话累计 Prompt Cache 命中率统计（读取 Antigravity `transcript.jsonl` 并按 `step_index` 去重累加，2MB 截断时不误报）。
   - `contextWindowCap: 512000` 上下文窗口封顶显示与比例缩放。
   - 原生 Quota `usageCompact` 2 行精简渲染（`5h: ... / 7d: ...`），隐藏底部活动行以节省空间。
   - 修复 `~/.gemini/antigravity/brain/...` 与 `antigravity-cli/brain/...` 路径回退及状态字段归一化。
   - **输出速度**：插件自带 `hooks.json`（`scripts/hook-event.sh`，纯 sh+awk，约 4ms/次）记录每次模型调用/工具的毫秒级时间，与 transcript 的 `output_tokens` 按 `initialNumSteps == step_index` 精确对齐；状态栏第 2 行显示 `⚡ 58 tok/s (avg 61)`（无 hook 数据时用 transcript 时间戳估算，带 `~`）。
   - **实时侧栏** `agy-side` / `agyx`：独立 TUI（`dist/watch/index.js`）每秒刷新状态计时、速度折线、上下文/缓存、时间分解、最近步骤与改动文件。tmux 内自动右侧分屏并按 pane 绑定会话；VS Code 在分屏终端里运行 `agy-side`（按 cwd 跟随）。
   - **终端标题**：`settings.json` 的 `title` → `agy-hud-title.sh`，形如 `⏳ med_agent · <会话标题>`。
   - **完成通知**：一轮 ≥ `notify.minTurnSeconds`（默认 30s）或出现工具确认框时，响铃（写入 agy 所在 tty）+ tmux 消息，可配 `notify.command` 接 ntfy/飞书（环境变量 `AGY_NOTIFY_TITLE` / `AGY_NOTIFY_MSG`）；判定日志在 `~/.gemini/antigravity-cli/plugins/agy-hud/notify.log`。
2. **`fast-io` 插件**（[`plugins/fast-io`](plugins/fast-io)）
   - 面向 `agy` CLI 的工具合并、并行读取与精简回答规则（优先 `rg`，无 `rg` 时回退 `git grep` / `grep`）。
3. **`supervisor-skills` 插件**（[`plugins/supervisor-skills`](plugins/supervisor-skills)）
   - HKUST DIAL 科研方法论与论文写作技能集（10 项核心技能 + 2 项社区技能），安装时通过 `git sparse-checkout` 仅检出 `skills/` 与 `others/`（跳过 `assets/` 与 `handbook/`）。
   - 支持 `agy plugin disable/enable supervisor-skills` 一键启停，并自动软链到 `~/.agents/skills/` 供 Codex 等其他 Agent 共用。
4. **全局偏好模板**（[`settings.template.json`](settings.template.json)）
   - 开启全屏 alt-screen 模式（`"altScreenMode": "always"`）、主题、默认模型、语音及通用权限，已剔除本机绝对路径与 OAuth 凭证。

## 新机器安装

需要 `git`、`node >= 18`、`npm`（建议同时安装 `rg` / ripgrep）。

```bash
git clone git@github.com:SiriusPaul/agy-dotfile.git
cd agy-dotfile
./install.sh
```

`install.sh` 支持重复执行（幂等）：会自动拉取钉住的上游 `agy-hud` commit、打上 DIY patch、编译生成适配本机路径的 `agy-hud-statusline.sh`，并将模板安全合并进 `~/.gemini/antigravity-cli/settings.json`（保留本机已有的 `statusLine`、`trustedWorkspaces`、`gcp` 与权限规则）。

## 本机修改后同步回仓库

如果在某台机器上又改了 `agy-hud` 源码/配置、`fast-io` 规则或 `agy` 全局设置：

```bash
cd agy-dotfile
./sync.sh
git add -A
git commit -m "chore: sync agy DIY config"
git push
```

## 本地终端备忘

### 实时侧栏

- tmux：`agyx`（= `agy` + 右侧侧栏，退出时自动关闭），或在已运行 agy 的 pane 里另开一个 shell 执行 `agy-side`；宽度用 `AGY_SIDE_WIDTH` 调整（默认 52 列）。
- 三个标签页（`1`/`2`/`3` 或 `Tab` 切换）：
  - **概览**：状态计时、模型、上下文、**5h / 周额度**（当前模型池高亮）、缓存、速度折线、耗时、本轮、最近 5 步、改动文件。
  - **文件**：agent 改过的文件 + 当前仓库其他改动（git 状态与 +/- 行数）；`j/k` 选择，`⏎` 看 diff，`d` 切换 diff/原文，`w` 换行，`space`/`b` 翻页，`esc` 返回。
  - **子代理**：当前会话的 subagent 状态、任务、调用数/输出/速度；`⏎` 看完整任务与最近步骤。
- `agy-side` / `agyx` 是软链到 `~/.local/bin` 的脚本，不是 alias；`install.sh` 会在 `~/.bashrc` 写入带标记的 `agy-dotfiles` 块，确保 `~/.local/bin` 在 PATH 里（可重复执行，不会重复写入）。块里有注释掉的 `alias agy='agyx'` 和 `AGY_SIDE_WIDTH`，取消注释后重跑安装也会保留。用 `AGY_SHELL_RC=~/.zshrc` 换成其他 rc 文件，或用 `AGY_SKIP_SHELL_RC=1` 跳过。
- **收起 / 展开**（不退出）：侧栏里按 `c` 或点标签栏右侧的 `»`，会缩成约 8 列的状态条（状态、计时、tok/s、ctx%、5h/7d、子代理数，照常实时刷新）；按 `c`/`⏎` 或点状态条展开。tmux 里在 agy 那一格按 **`prefix + b`** 也能开关（`install.sh` 会在 `~/.tmux.conf` 写入带标记的块；`AGY_SKIP_TMUX_CONF=1` 可跳过）。VS Code 没法从程序里改分屏宽度，把分隔线拖到 15 列以内会自动变成状态条。`q` 才是真正退出。
- **鼠标**：点标签切换，点文件看 diff，点子代理看详情，点 `←` / 右键返回，滚轮滚动；预览底部 `[d] [w] [esc]` 可点。开启鼠标后在侧栏里选文字要按住 Shift 拖；`--no-mouse` 或 `AGY_SIDE_MOUSE=0` 可关掉鼠标。
- **侧栏展开时状态栏自动精简**：只显示模型、上下文、模式（额度、速度、缓存都在侧栏里）；收起或关闭侧栏后恢复。可以用 agy-hud `config.json` 的 `"sidebar": {"compactHud": false}` 关掉这个行为。
- `agyx` 会把所有 agy 参数原样透传（例如 `agyx --dangerously-skip-permissions -c`），只消费 `--side-collapsed`、`--side-width N`、`--side-no-mouse`、`--no-side` 这几个侧栏专用参数。
- VS Code：分屏终端后运行 `agy-side`，或在本地 `keybindings.json` 加一键分屏：

```json
{ "key": "ctrl+alt+h", "when": "terminalFocus", "command": "runCommands",
  "args": { "commands": ["workbench.action.terminal.split",
    { "command": "workbench.action.terminal.sendSequence", "args": { "text": "agy-side\r" } }] } }
```

- 侧栏快捷键：`q` 退出，`r` 重新选择会话。hooks 在 agy 启动时加载，装完需重启 agy。

### 终端标题

- VS Code 标签页显示 agy 标题：`"terminal.integrated.tabs.title": "${process}${separator}${sequence}"`
- tmux：`set -g set-titles on`，或 `set -g pane-border-status top` + `set -g pane-border-format ' #{pane_title} '`

### 行距

如果使用 VS Code Remote-SSH 集成终端觉得行距过窄，请在**本地** VS Code 用户 `settings.json` 添加：

```json
"terminal.integrated.lineHeight": 1.25
```
