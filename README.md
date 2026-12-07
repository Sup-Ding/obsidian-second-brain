# Obsidian 自进化第二大脑 Skill

一个面向普通用户的可复用 skill：把 Obsidian 建库、规则文件、素材摄入、体检、月度复盘和验收封装成一句话可调用的流程。默认只处理本地 Markdown，不联网，不依赖 Obsidian MCP 或 CLI。

## 安装

把仓库克隆到客户端的 skills 目录：

```powershell
# Codex
git clone https://github.com/<你的用户名>/obsidian-second-brain.git "$env:USERPROFILE\.codex\skills\obsidian-second-brain"

# WorkBuddy
git clone https://github.com/<你的用户名>/obsidian-second-brain.git "$env:USERPROFILE\.workbuddy\skills\obsidian-second-brain"
```

也可以下载 Release 压缩包，解压后把 `obsidian-second-brain` 文件夹放进：

- WorkBuddy：`%USERPROFILE%\.workbuddy\skills\`
- Codex：`%USERPROFILE%\.codex\skills\`

下载压缩包后，也可以在本目录运行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/install.ps1 -Target Both
```

安装后重启 WorkBuddy；Codex 新建对话即可看到。已有同名 skill 时默认拒绝覆盖，确认要更新再加 `-Force`。

## 直接对 AI 说

- `帮我从零搭一个第二大脑，路径是 D:\知识库，只处理本地 Markdown`
- `把这个库升级到第二大脑规范，先给我看差异`
- `摄入素材`
- `体检`
- `月度复盘`
- `生成定时任务清单`
- `验收知识库`

## 工作方式

1. 用户把本地 Markdown 放进 `原始资料 raw/` 顶层。
2. AI 读取规则并生成来源摘要、概念/实体页、综述、日志和报告。
3. 自检通过后，素材移入 `原始资料 raw/已摄入/`。
4. 体检和月度复盘只写报告，不擅自删除或改写无法核实的内容。
5. 定时任务只生成安装清单，由用户在 WorkBuddy 中手动创建；skill 不写客户端数据库。

## 目录

```text
AGENTS.md
CLAUDE.md
README.md
原始资料 raw/
知识库 wiki/
报告 reports/
```

详细规则见 `SKILL.md` 和 `references/`。

## 主要文件

| 文件 | 用途 |
| --- | --- |
| `SKILL.md` | 触发条件、执行流程和硬规则 |
| `references/` | 页面规范、自动化清单、故障排查、升级边界 |
| `assets/vault/` | 新库模板，包括 `AGENTS.md`、Bases、综述、目录和日志 |
| `assets/automations/` | 三个定时任务的提示词 |
| `scripts/bootstrap.ps1` | 新建或升级库，默认只预览，`-Apply` 才写入 |
| `scripts/verify.ps1` | 文件级验收，检查 frontmatter、五段骨架、双链和 Bases |
| `scripts/automation-check.ps1` | 只读核验 WorkBuddy 任务，不写数据库 |
| `scripts/install.ps1` | 安装到 WorkBuddy 和/或 Codex |

## 安全边界

- 不删除原文，不覆盖已有页面。
- 规则文件修改必须先给用户看差异。
- 不联网抓取，不调用 ima，不安装额外 Obsidian 组件。
- 不伪造任务、报告、来源或链接。
- 不把个人知识库、附件、令牌、密码和 `.workbuddy/` 数据提交到仓库。

## 致谢

本 skill 的思路来自抖音创作者 **大梁Max** 的公开视频《用Obsidian打造自进化知识系统，开启你的AI第二大脑》。感谢分享这套方法。

- 作者：大梁Max
- 平台：抖音
- 原视频：https://www.douyin.com/video/7689767373842304306
- 说明：本项目是独立整理与实现，不代表作者的官方发布或背书。

## 发布

仓库发布步骤见 `PUBLISH.md`。许可证见 `LICENSE`。

