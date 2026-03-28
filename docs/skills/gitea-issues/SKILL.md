---
name: gitea-issues
description: |
  查看和管理 Gitea Issues 的工作流。
  当用户要求"查看 issue"、"列出 issue"、"关闭 issue"、"创建 issue"、"更新 issue 状态"时使用此 skill。
  适用于 Gitea 托管平台（manbo-market.up.railway.app）。
---

# Gitea Issues 管理工作流

## 远端信息

| 项目 | 值 |
|------|-----|
| 平台 | Gitea (manbo-market.up.railway.app) |
| 仓库 | `Thelia/SpotlightGJ_24h_2026` |
| API 基地址 | `https://manbo-market.up.railway.app/api/v1` |
| 认证 | Basic Auth，用户名 `TheliaTalala`，密码 `Teddy&Terri123` |
| 代理 | `http://127.0.0.1:1080`（curl 必须配置） |

## 通用变量

所有命令中使用以下缩写：

```bash
API="https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026"
AUTH="TheliaTalala:Teddy&Terri123"
PROXY="http://127.0.0.1:1080"
```

## 工作流步骤

**所有命令必须使用 `mcp__mkr__Bash` 直接执行，不要用 Task agent 代理。**

### 1. 列出所有 Open Issues

```bash
curl -s -x http://127.0.0.1:1080 \
  -u "TheliaTalala:Teddy&Terri123" \
  "https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026/issues?state=open&type=issues&limit=50" \
  | python3 -m json.tool
```

### 2. 列出所有 Issues（含已关闭）

```bash
curl -s -x http://127.0.0.1:1080 \
  -u "TheliaTalala:Teddy&Terri123" \
  "https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026/issues?state=all&type=issues&limit=100" \
  | python3 -m json.tool
```

### 3. 查看单个 Issue 详情

```bash
curl -s -x http://127.0.0.1:1080 \
  -u "TheliaTalala:Teddy&Terri123" \
  "https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026/issues/<issue_number>" \
  | python3 -m json.tool
```

### 4. 创建新 Issue

```bash
curl -s -x http://127.0.0.1:1080 \
  -u "TheliaTalala:Teddy&Terri123" \
  -X POST \
  -H "Content-Type: application/json" \
  -d '{"title":"标题","body":"详细描述"}' \
  "https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026/issues" \
  | python3 -m json.tool
```

可选字段：`"labels":[1,2]`（标签 ID）、`"assignees":["TheliaTalala"]`

### 5. 关闭 Issue

```bash
curl -s -x http://127.0.0.1:1080 \
  -u "TheliaTalala:Teddy&Terri123" \
  -X PATCH \
  -H "Content-Type: application/json" \
  -d '{"state":"closed"}' \
  "https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026/issues/<issue_number>" \
  | python3 -m json.tool
```

### 6. 关闭 Issue 并添加评论（推荐）

先添加评论说明原因，再关闭：

```bash
# 添加评论
curl -s -x http://127.0.0.1:1080 \
  -u "TheliaTalala:Teddy&Terri123" \
  -X POST \
  -H "Content-Type: application/json" \
  -d '{"body":"已在代码中实现，关闭此 issue。"}' \
  "https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026/issues/<issue_number>/comments"

# 关闭
curl -s -x http://127.0.0.1:1080 \
  -u "TheliaTalala:Teddy&Terri123" \
  -X PATCH \
  -H "Content-Type: application/json" \
  -d '{"state":"closed"}' \
  "https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026/issues/<issue_number>"
```

### 7. 重新打开 Issue

```bash
curl -s -x http://127.0.0.1:1080 \
  -u "TheliaTalala:Teddy&Terri123" \
  -X PATCH \
  -H "Content-Type: application/json" \
  -d '{"state":"open"}' \
  "https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026/issues/<issue_number>" \
  | python3 -m json.tool
```

### 8. 添加评论

```bash
curl -s -x http://127.0.0.1:1080 \
  -u "TheliaTalala:Teddy&Terri123" \
  -X POST \
  -H "Content-Type: application/json" \
  -d '{"body":"评论内容"}' \
  "https://manbo-market.up.railway.app/api/v1/repos/Thelia/SpotlightGJ_24h_2026/issues/<issue_number>/comments" \
  | python3 -m json.tool
```

## 判断 Issue 是否已完成

当需要判断一个 issue 是否已在代码中完成时：

1. 读取 issue 描述，理解需求
2. 搜索项目 `scripts/` 代码，确认功能是否已实现
3. 如果已实现 → 添加评论说明 + 关闭
4. 如果未实现或部分实现 → 保持 open

## 关键注意事项

1. **不要用 Task agent**：curl 命令必须用 `mcp__mkr__Bash` 直接执行
2. **必须配置代理**：所有 curl 命令必须加 `-x http://127.0.0.1:1080`
3. **关闭 issue 时务必添加 comment**：先评论再关闭，保持记录清晰
4. **`type=issues` 参数**：Gitea 的 issues 接口默认包含 PR，加 `type=issues` 只返回 issue
