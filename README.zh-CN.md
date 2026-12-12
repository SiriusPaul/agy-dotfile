<div align="center">

<img src="assets/hero.jpg" alt="agyX — Antigravity CLI 实时交互侧栏" width="100%" />

# agyX

**为 Antigravity CLI (`agy`) 打造的实时交互侧栏与终端驾驶舱。**

[![Node](https://img.shields.io/badge/Node.js-%3E%3D18-339933?style=flat-square&logo=node.js&logoColor=white)](https://nodejs.org)
[![tmux & VS Code](https://img.shields.io/badge/tmux%20%7C%20VS%20Code-TUI%20Sidebar-06b6d4?style=flat-square&logo=tmux&logoColor=white)](#使用方式)
[![Mouse + Hover](https://img.shields.io/badge/SGR%20Mouse-Click%20%2B%20Hover-a855f7?style=flat-square)](#快捷键与鼠标)

[English](README.md) | **简体中文**

[核心特性](#核心特性) · [快速安装](#快速安装) · [使用方式](#使用方式) · [快捷键与鼠标](#快捷键与鼠标) · [致谢](#致谢)

</div>

---

让 `agy` 主对话区保持清爽，同时在右侧可点击、可折叠的实时侧栏里一眼掌握输出速度、上下文、Cache 命中率、额度、Git Diff 与 Subagent 返回结果。

<p align="center">
  <img src="assets/sidebar-views.jpg" alt="agyX 侧栏四视图：概览、文件与 Diff、子代理、8 列实时窄栏" width="100%" />
</p>

## 核心特性

- **三标签实时侧栏（`agyx` / `agy-side`）**
  - **概览（Overview）** — 实时状态计时、模型、上下文进度条、会话累计 Cache 命中率、5h/7d 额度（当前模型池高亮）、`tok/s` 速度折线、`gen / tool / idle` 耗时拆分、运行中子代理/后台任务与最近步骤。
  - **文件（Files & Diff）** — 按目录分组展示 Agent 改过的文件与仓库变更（`M`/`A`/`?`/`D` 与 `+/-` 统计），点击即看彩色行内 Git Diff 或源文件。
  - **子代理与后台任务（Subagents & Tasks）** — 实时追踪所有子代理与后台任务；点击子代理可看完整任务、**无截断的完整返回内容**以及**逐条点击展开的工作步骤详情**（tokens、thinking、工具参数与输出），点击后台任务可直接查看实时日志。
- **8 列实时窄栏（Live Rail）** — 按 `prefix + b`、`c` 或点击 `»` 一键收起（不退出、持续刷新），8 列空间浓缩展示状态、计时、`⚡tok/s`、`ctx%`、`cache%`、`5h`/`7d` 额度及运行中子代理/后台任务数（`🤖`/`◷`）。
- **全鼠标交互 + 悬停高亮（Hover）** — 点击切换标签、打开文件/子代理、滚轮翻页、右键返回；鼠标滑过按钮、标签与列表行均有即时高亮反馈。
- **主侧 HUD 自适应联动** — 侧栏展开时主状态栏自动精简为模型 / 上下文 / 模式一行，收起或关闭侧栏后自动恢复完整状态栏。
- **动态标题、完成通知与 `fast-io`** — 自动刷新终端标签标题，长耗时轮次或确认框触发响铃/tmux/Webhook 提醒，并内置 `fast-io` 工具调用提速规则。

## 快速安装

需要 `git`、`node >= 18`、`npm`（推荐同时安装 `tmux` 与 `rg`）。

```bash
git clone git@github.com:SiriusPaul/agy-dotfile.git agyX
cd agyX
./install.sh
```

> **选装科研技能包**：[`supervisor-skills`](https://github.com/HKUSTDial/Supervisor-Skills) **默认不安装**。如需安装，执行 `./install.sh --with-supervisor-skills`（或 `AGY_WITH_SUPERVISOR_SKILLS=1 ./install.sh`）。

安装完成后重启正在运行的 `agy` 会话即可生效。

## 使用方式

```bash
# tmux：一键启动 agy + 右侧实时侧栏（退出 agy 时自动关闭）
# 所有原生 agy 参数原样透传，仅消费 --side-* 选项
agyx
agyx --dangerously-skip-permissions -c
agyx --side-width 56 --side-collapsed

# 已在运行的会话：tmux 内直接按 prefix + b，或在分屏终端手动运行
agy-side
```

## 快捷键与鼠标

| 操作 | 作用 |
| :--- | :--- |
| **`prefix + b`**（tmux） | 呼出 / 收起 / 展开侧栏 |
| **`1` / `2` / `3`** · **`Tab`** · 点击标签 | 切换 `概览` / `文件` / `子代理` |
| **`c`** · 点击 `»` / `«` | 切换 8 列 Live Rail 窄栏 |
| **`j` / `k`** · **`↑` / `↓`** · 滚轮 | 移动选中项 / 预览页滚动 |
| **`Enter`** · 左键点击行 | 打开文件 Diff / 查看子代理详情 / 查看后台任务日志 |
| **`e`** · 点击步骤 `▸`/`▾` | 展开或收起子代理单步/全部详细工作内容 |
| **`d`** / **`w`** · 点击底栏按钮 | 切换 Diff/原文 · 切换软换行 |
| **`Esc`** · 右键 · 点击 `←` | 返回 |
| **`r`** / **`q`** | 刷新会话绑定 / 退出侧栏 |

> 提示：开启鼠标后按住 `Shift` 拖动即可复制侧栏文字；加 `--no-mouse`（或 `AGY_SIDE_MOUSE=0`）可关闭鼠标捕获。

<details>
<summary><b>VS Code 配置与可选环境变量</b></summary>

- **一键右侧分屏启动 `agy-side`**（本地 `keybindings.json`）：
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
- **动态标签标题与舒适行距**（本地 `settings.json`）：
  ```json
  "terminal.integrated.tabs.title": "${process}${separator}${sequence}",
  "terminal.integrated.lineHeight": 1.25
  ```
- **安装脚本环境变量**：`AGY_SHELL_RC=~/.zshrc`、`AGY_SKIP_SHELL_RC=1`、`AGY_SKIP_TMUX_CONF=1`、`AGY_WITH_SUPERVISOR_SKILLS=1`。
- **同步本地修改回仓库**：在 `agyX` 目录执行 `./sync.sh`。

</details>

## 致谢

- 状态栏底层基于 [lllopic/agy-hud](https://github.com/lllopic/agy-hud)
- 可选科研技能集来自 [HKUSTDial/Supervisor-Skills](https://github.com/HKUSTDial/Supervisor-Skills)
