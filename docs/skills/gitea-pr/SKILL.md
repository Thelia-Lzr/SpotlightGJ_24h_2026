---
name: gitea-pr
description: |
  创建和管理 Gitea Pull Request 的工作流。
  当用户要求"创建 PR"、"提 PR"、"发起 pull request"、"合并 PR"时使用此 skill。
  适用于 Gitea 托管平台（manbo-market.up.railway.app）。
---

# Gitea Pull Request 管理工作流

## 远端信息

| 项目 | 值 |
|------|-----|
| 平台 | Gitea (manbo-market.up.railway.app) |
| 仓库 | `Thelia/SpotlightGJ_24h_2026` |
| API 基地址 | `https://manbo-market.up.railway.app/api/v1` |
| 认证 | Basic Auth，用户名 `TheliaTalala`，密码 `Teddy&Terri123` |
| 代理 | `http://127.0.0.1:1080`（curl 必须配置） |
| 主分支 | `main` |
| 远端 URL（含认证） | `https://TheliaTalala:Teddy%26Terri123@manbo-market.up.railway.app/Thelia/SpotlightGJ_24h_2026.git` |

## 创建 PR 的完整流程

**所有命令必须使用 `mcp__mkr__Bash` 直接执行，不要用 Task agent 代理。**

### 1. 创建并切换到新分支

```bash
cd /workspace && git checkout -b feature/<分支名>
```

命名规范：
- 功能：`feature/<描述>`
- 修复：`fix/<描述>`
- 文档：`docs/<描述>`

### 2. 暂存并提交变更

```bash
cd /workspace && git add -A && git commit -m "类型: 简要描述"
```

### 3. 推送分支到远端

```bash
cd /workspace && git push origin feature/<分支名> 2>&1
```

超时设置 ≥120000ms（含 LFS 上传）。

### 4. 通过 API 创建 Pull Request

```bash
curl -s -x http://127.0.0.1:1080 \
  -u "TheliaTalala:Teddy&Terri123" \
  -X POST \
  -H "Content-Type: application/json" \
  -d '{"title":"PR 标题","body":"PR 描述","head":"feature/<分支名>","base":"main"}' \
  "https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026/pulls" \
  | python3 -m json.tool
```

可选字段：`"labels":[1,2]`、`"assignees":["TheliaTalala"]`

### 5. 回到 main 分支

```bash
cd /workspace && git checkout main
```

## 管理现有 PR

### 列出所有 Open PR

```bash
curl -s -x http://127.0.0.1:1080 \
  -u "TheliaTalala:Teddy&Terri123" \
  "https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026/pulls?state=open" \
  | python3 -m json.tool
```

### 查看 PR 详情

```bash
curl -s -x http://127.0.0.1:1080 \
  -u "TheliaTalala:Teddy&Terri123" \
  "https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026/pulls/<pr_number>" \
  | python3 -m json.tool
```

### 合并 PR

```bash
curl -s -x http://127.0.0.1:1080 \
  -u "TheliaTalala:Teddy&Terri123" \
  -X POST \
  -H "Content-Type: application/json" \
  -d '{"Do":"merge","delete_branch_after_merge":true}' \
  "https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026/pulls/<pr_number>/merge" \
  | python3 -m json.tool
```

合并策略（`Do` 字段）：
- `"merge"` 创建合并提交
- `"squash"` 压缩为单个提交
- `"rebase"` 变基合并

### 关闭 PR（不合并）

```bash
curl -s -x http://127.0.0.1:1080 \
  -u "TheliaTalala:Teddy&Terri123" \
  -X PATCH \
  -H "Content-Type: application/json" \
  -d '{"state":"closed"}' \
  "https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026/pulls/<pr_number>" \
  | python3 -m json.tool
```

## 关联 Issue

在 PR body 中使用关键词自动关联 Issue（合并后自动关闭）：

```
Closes #123
Fixes #123
```

示例：
```bash
curl -s -x http://127.0.0.1:1080 \
  -u "TheliaTalala:Teddy&Terri123" \
  -X POST \
  -H "Content-Type: application/json" \
  -d '{"title":"fix: 修复某功能","body":"Closes #123\n\n详细描述","head":"fix/some-bug","base":"main"}' \
  "https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026/pulls" \
  | python3 -m json.tool
```

## 关键注意事项

1. **不要用 Task agent**：git/curl 命令必须用 `mcp__mkr__Bash` 直接执行
2. **必须配置代理**：所有 curl 命令必须加 `-x http://127.0.0.1:1080`
3. **PR 前确保代码可构建**：提交前先运行构建工具
4. **分支名使用英文**：避免中文字符导致编码问题
5. **PR 完成后回到 main**：`git checkout main && git pull --rebase origin main`
6. **远端 URL 含认证**：push 时使用 `origin`（已配置认证 URL），或手动设置
