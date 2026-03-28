---
name: git-push-pr
description: |
  Git 提交、推送并创建 Gitea PR 的完整工作流。
  当需要将代码变更提交到远端仓库并创建 Pull Request 时使用此 skill。
  触发场景：(1) 用户要求提交代码 (2) 用户要求推送到远端 (3) 用户要求创建 PR
  适用于 Gitea 托管平台（manbo-market.up.railway.app）。
---

# Git 提交推送 & 创建 PR 工作流

## 远端信息

- **平台**: Gitea (manbo-market.up.railway.app)
- **仓库**: `Thelia/SpotlightGJ_24h_2026`
- **远端 URL**: `https://manbo-market.up.railway.app/Thelia/SpotlightGJ_24h_2026.git`
- **认证**: 用户名 `TheliaTalala`，密码 `Teddy&Terri123`
- **URL 编码密码**: `Teddy%26Terri123`（`&` → `%26`）

## LFS 配置

项目已配置 Git LFS 追踪以下格式（见 `.gitattributes`）：

```
*.png *.jpg *.jpeg *.gif *.bmp *.webp *.tga *.psd
*.mp3 *.wav *.ogg *.flac *.fbx *.obj *.blend
*.ttf *.otf *.mp4 *.mov 等
```

推送前无需额外配置 LFS，`git push` 会自动上传 LFS 对象。

## 工作流步骤

### 步骤 1: 检查变更状态

```bash
cd /workspace && git status
```

若工作区干净则无需提交。

### 步骤 2: 暂存所有变更

```bash
git add -A
```

### 步骤 3: 提交

```bash
git commit -m "feat: 简要描述

详细说明（分类列出变更内容）"
```

提交信息规范：首行 `类型: 描述`，空行后分类列出变更。

### 步骤 4: 创建新分支

```bash
git checkout -b feat/分支名称
```

分支名使用 `feat/`、`fix/`、`docs/` 等前缀。

### 步骤 5: 推送分支到远端

```bash
git push -u origin feat/分支名称 2>&1
```

**超时设置**: 推送含 LFS 大文件时需设置足够长的超时（≥120s）。

### 步骤 6: 通过 Gitea API 创建 PR

```bash
curl -x http://127.0.0.1:1080 -X POST \
  "https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026/pulls" \
  -H "Content-Type: application/json" \
  -u "TheliaTalala:Teddy&Terri123" \
  -d '{
    "title": "提交标题",
    "body": "PR 描述（Markdown 格式）",
    "head": "feat/分支名称",
    "base": "main"
  }'
```

**关键点**:
- 必须使用代理 `-x http://127.0.0.1:1080`（沙箱网络限制）
- `-u` 中的密码用原始值 `Teddy&Terri123`，curl 会自动处理
- `head` 填分支名，`base` 填目标分支（通常 `main`）

### 步骤 7: 确认结果

API 返回 JSON 中检查：
- `"state": "open"` — PR 创建成功
- `"html_url"` — PR 页面链接
- `"mergeable": true` — 可合并

## 常见问题

| 问题 | 解决方案 |
|------|---------|
| `git push` 超时 | 使用 `mcp__mkr__Bash` 直接执行，设 timeout ≥120000 |
| Task agent 报告执行但实际未执行 | 不要用 Task agent，直接用 `mcp__mkr__Bash` 手动执行每一步 |
| 远端 URL 不对 | `git remote set-url origin https://TheliaTalala:Teddy%26Terri123@manbo-market.up.railway.app/Thelia/SpotlightGJ_24h_2026.git` |
| LFS 对象上传失败 | 确认 `.gitattributes` 中已追踪对应格式 |

## 直接推送到 main（不开 PR）

若用户要求直接推送而不开 PR：

```bash
git push origin main 2>&1
```

跳过步骤 4 和步骤 6 即可。
