# 发布到 GitHub

这个目录就是可发布的 skill 包。发布前先确认没有个人知识库、附件、令牌或本机绝对路径。

## 发布前检查

```powershell
rg -n "C:\\\\Users\\\\|token|api[_-]?key|password|secret" .
git status --short
```

只应看到 skill 代码、模板、说明和许可证。不要提交：

- `第二大脑/`
- `第二大脑附件库/`
- `.workbuddy/`
- `.obsidian/`
- `*.token`、`*.key`、`.env`

## 方式一：网页上传

1. 登录 GitHub，点右上角 `+` → `New repository`。
2. 仓库名填 `obsidian-second-brain`，选择 `Public`，不要勾选自动生成 README。
3. 创建后点 `uploading an existing file`。
4. 把本目录里的 `SKILL.md`、`README.md`、`LICENSE`、`.gitignore`、`meta.json`、`references/`、`assets/`、`scripts/` 拖进去。
5. 提交信息填 `Initial release`，点 `Commit changes`。
6. 在仓库设置里添加 topics：`obsidian`、`second-brain`、`knowledge-management`、`ai-agent`、`codex`、`workbuddy`。

## 方式二：Git 命令行

本机已安装 Git。进入本目录后执行：

```powershell
git init
git add .
git commit -m "Initial release: Obsidian second-brain skill"
git branch -M main
git remote add origin https://github.com/<你的用户名>/obsidian-second-brain.git
git push -u origin main
```

第一次推送时，Git Credential Manager 会打开浏览器登录 GitHub。不要在命令里写明文令牌。

## 方式三：GitHub Desktop

1. 安装 GitHub Desktop 并登录。
2. `File` → `Add local repository`，选择本目录。
3. 点 `Publish repository`。
4. 取消 `Keep this code private`，选择公开仓库，发布。

## 方式四：GitHub CLI

本机当前没有 `gh`。需要时先安装：

```powershell
winget install --id GitHub.cli
gh auth login
cd "本目录绝对路径"
gh repo create obsidian-second-brain --public --source . --remote origin --push
```

## 发布 Release

网页进入仓库 `Releases` → `Draft a new release`：

- Tag：`v1.0.0`
- Title：`v1.0.0`
- 上传 `obsidian-second-brain-skill.zip`
- 说明写：首个可复用版本，支持本地 Markdown、自动摄入、体检、月度复盘和验收。

## 别人怎么安装

```powershell
git clone https://github.com/<你的用户名>/obsidian-second-brain.git "$env:USERPROFILE\.codex\skills\obsidian-second-brain"
git clone https://github.com/<你的用户名>/obsidian-second-brain.git "$env:USERPROFILE\.workbuddy\skills\obsidian-second-brain"
```

