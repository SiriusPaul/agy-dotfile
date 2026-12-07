# agy-dotfiles

个人 Antigravity CLI (`agy`) DIY 配置与插件同步仓库（单仓 patch 模式）。

## 包含内容

1. **魔改版 `agy-hud`**（[`agy-hud/UPSTREAM`](agy-hud/UPSTREAM) + [`agy-hud/agy-hud-diy.patch`](agy-hud/agy-hud-diy.patch) + [`agy-hud/config.json`](agy-hud/config.json)）
   - 会话累计 Prompt Cache 命中率统计（读取 Antigravity `transcript.jsonl` 并按 `step_index` 去重累加，2MB 截断时不误报）。
   - `contextWindowCap: 512000` 上下文窗口封顶显示与比例缩放。
   - 原生 Quota `usageCompact` 2 行精简渲染（`5h: ... / 7d: ...`），隐藏底部活动行以节省空间。
   - 修复 `~/.gemini/antigravity/brain/...` 与 `antigravity-cli/brain/...` 路径回退及状态字段归一化。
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

如果使用 VS Code Remote-SSH 集成终端觉得行距过窄，请在**本地** VS Code 用户 `settings.json` 添加：

```json
"terminal.integrated.lineHeight": 1.25
```
