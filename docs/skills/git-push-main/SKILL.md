---
name: git-push-main
description: |
  Git 提交并直接推送到 main 分支的工作流。
  当用户要求"提交代码"、"推送到 main"、"直接推 main 不用开 PR"时使用此 skill。
  适用于 Gitea 托管平台（manbo-market.up.railway.app）。
---

# Git 提交 & 直接推送 main 工作流

## 远端信息

| 项目 | 值 |
|------|-----|
| 平台 | Gitea (manbo-market.up.railway.app) |
| 仓库 | `Thelia/SpotlightGJ_24h_2026` |
| 认证 | 用户名 `TheliaTalala`，密码 `Teddy&Terri123` |
| URL（含认证） | `https://TheliaTalala:Teddy%26Terri123@manbo-market.up.railway.app/Thelia/SpotlightGJ_24h_2026.git` |

## 工作流步骤

**所有命令必须使用 `mcp__mkr__Bash` 直接执行，不要用 Task agent 代理。**

### 1. 检查状态

```bash
cd /workspace && git status --short
```

### 2. 暂存变更

```bash
git add -A
```

### 3. 提交

```bash
git commit -m "类型: 简要描述

详细说明"
```

### 4. 确保在 main 分支

```bash
git checkout main
```

### 5. 拉取远端（防止 rejected）

```bash
git pull --rebase origin main 2>&1
```

**这一步不可省略**。远端可能有其他提交（如已合并的 PR），不拉取会导致 push rejected。

### 6. 推送

```bash
git push origin main 2>&1
```

超时设置 ≥120000ms（含 LFS 上传）。

### 7. 确认

输出包含 `main -> main` 即成功。

## 冲突处理

| 情况 | 命令 |
|------|------|
| push rejected | `git pull --rebase origin main` 后重试 |
| rebase 冲突 | 手动解决后 `git rebase --continue`，再 push |
| 远端 URL 不对 | `git remote set-url origin https://TheliaTalala:Teddy%26Terri123@manbo-market.up.railway.app/Thelia/SpotlightGJ_24h_2026.git` |

## 关键注意事项

1. **不要用 Task agent**：推送命令必须用 `mcp__mkr__Bash` 直接执行，Task agent 可能报告成功但实际未执行
2. **必须先 pull**：每次 push 前先 `git pull --rebase`，避免 rejected
3. **LFS 自动处理**：`.gitattributes` 已配置，push 时自动上传 LFS 对象
4. **代理不影响 git**：`git push` 不需要 HTTP 代理，仅 curl 调用 API 时需要
