# 本地开发指南 (Linux)

> 肉鸽战斗三消游戏 — Roguelike Match-3 RPG

---

## 项目概览

本项目是一款基于 **UrhoX 引擎**（TapTap 星火编辑器）开发的三消 + 肉鸽 + RPG 战斗游戏。游戏使用 Lua 编写，通过 NanoVG 进行 2D 渲染，最终发布到 TapTap 平台。

---

## 目录结构

```
workspace/
├── scripts/           # 游戏代码（Lua）
│   ├── main.lua       # 入口文件
│   ├── Animation/     # 棋盘动画
│   ├── Battle/        # 战斗系统
│   ├── Core/          # 核心工具（事件总线、配置、动画队列）
│   ├── Data/          # 游戏数据（宝石类型等）
│   ├── Match3/        # 三消逻辑（棋盘、匹配求解、输入处理）
│   └── UI/            # 界面（战斗界面、棋盘视图）
│
├── assets/            # 游戏资源
│   ├── image/         # 图片（角色、宝石、背景、棋盘）
│   └── audio/         # 音效（角色技能、战斗、三消）
│
├── docs/              # 设计文档
│   ├── game-design.md # 游戏设计文档
│   ├── dev-sop.md     # 开发流程规范
│   └── ...
│
├── .project/          # 项目配置（引擎自动管理）
│   ├── project.json   # 项目元数据、入口、发布配置
│   └── settings.json  # 构建设置、多人模式配置
│
├── dist/              # 构建产物（自动生成，勿手动修改）
└── logs/              # 运行日志
```

### 引擎目录（只读，不需要修改）

| 目录 | 说明 |
|------|------|
| `engine-docs/` | 引擎 API 文档 |
| `examples/` | 示例代码 |
| `templates/` | 项目脚手架模板 |
| `urhox-libs/` | 引擎工具库 |
| `.emmylua/` | LSP 类型定义 |

---

## 环境要求

- **操作系统**: Linux (Ubuntu 24.04 或兼容发行版)
- **开发工具**: TapTap 星火编辑器 (SCE) 或 Claude Code 集成环境
- **运行时**: UrhoX 引擎（内置 Lua 5.4，无需单独安装）
- **Git**: 用于版本管理

> 本项目**不使用** Makefile、CMake、npm 等传统构建工具。所有构建通过星火编辑器或 MCP 工具链完成。

---

## 快速开始

### 1. 克隆项目

```bash
git clone <仓库地址>
cd <项目目录>
```

### 2. 确认项目结构完整

```bash
# 检查核心目录是否存在
ls scripts/main.lua       # 游戏入口
ls assets/image/           # 图片资源
ls .project/project.json   # 项目配置
```

### 3. 构建项目

本项目的构建通过 **星火编辑器 (SCE)** 的 MCP 构建工具完成，不是普通的 shell 命令。

**方式 A — 通过 Claude Code（推荐）：**

在 Claude Code 环境中，AI 助手会自动调用 `mcp__sce-urhox__build` 工具来构建。每次修改代码后告诉 AI "构建" 或 "build" 即可。

**方式 B — 通过星火编辑器 GUI：**

在星火编辑器中打开项目，使用编辑器内置的构建和预览功能。

### 4. 预览游戏

构建成功后，产物输出到 `dist/` 目录。星火编辑器或集成环境会自动提供预览服务，无需手动启动开发服务器。

### 5. 查看日志

```bash
# 构建日志
cat logs/build

# 运行时日志（如果有）
ls logs/
```

---

## 项目配置说明

### `.project/project.json` — 项目元数据

```json
{
  "entry": "main.lua",          // 入口脚本（相对于 scripts/）
  "version": "1.0.0",
  "taptap_publish": {
    "screen_orientation": "landscape",  // 横屏游戏
    "category": "rpg",                  // 游戏类型
    "title": "游戏名称"                  // 发布标题
  }
}
```

### `.project/settings.json` — 构建与运行时设置

```json
{
  "build": {
    "output_dir": "../dist",                  // 构建输出目录
    "asset_dirs": ["../assets", "../scripts"] // 资源目录
  },
  "@runtime": {
    "multiplayer": {
      "enabled": false    // 当前为单机模式
    }
  }
}
```

---

## 开发流程

项目遵循五步验证流程（详见 `docs/dev-sop.md`）：

```
S1: 编码 → S2: 构建 → S3: 预览 → S4: 日志检查 → S5: 功能测试
```

### 代码编写规范

1. **所有游戏代码放在 `scripts/` 目录下**
2. 入口文件 `scripts/main.lua` 必须包含 `Start()` 函数
3. 引用引擎库使用 `require("urhox-libs/...")`
4. 引用自己的模块使用 `require("模块路径")`（相对于 scripts/）
5. 资源路径不带 `assets/` 前缀，直接从下一级开始：
   ```lua
   -- assets/image/gems/gem_sword.png
   cache:GetResource("Texture2D", "image/gems/gem_sword.png")
   ```

### 每次修改代码后必须重新构建

这是最重要的规则。代码改动不会自动生效，必须通过构建工具重新打包后才能在预览中看到效果。

---

## 常见问题

### Q: 为什么不能直接用 Lua 解释器运行 main.lua？

游戏依赖 UrhoX 引擎运行时（渲染、物理、输入、音频等），Lua 脚本需要在引擎宿主环境中执行，不能脱离引擎独立运行。

### Q: 构建产物在哪里？

在 `dist/` 目录中。这个目录由构建工具自动生成和管理，不要手动修改其中的文件。

### Q: 如何添加新的游戏资源？

将图片放入 `assets/image/`，音效放入 `assets/audio/`，然后在 Lua 代码中通过 `cache:GetResource()` 引用。路径不需要加 `assets/` 前缀。

### Q: 如何发布到 TapTap？

1. 在 `.project/project.json` 中填写 `taptap_publish` 的 `title` 和 `category`
2. 准备发布素材（图标、截图、宣传图）
3. 通过星火编辑器或 MCP 工具执行发布

### Q: 如何进行手机测试？

通过星火编辑器生成测试二维码，用手机扫码即可在设备上测试游戏。

---

## 技术栈

| 组件 | 技术 |
|------|------|
| 游戏引擎 | UrhoX (基于 Urho3D 1.8) |
| 脚本语言 | Lua 5.4 |
| 2D 渲染 | NanoVG |
| UI 框架 | Yoga Flexbox + NanoVG |
| 发布平台 | TapTap |
| 版本管理 | Git |
