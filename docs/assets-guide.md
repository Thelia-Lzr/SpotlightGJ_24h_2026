# 素材管理规范与使用说明

> 所有素材位于 `assets/image/`，代码引用时省略 `assets/` 前缀。

---

## 一、目录结构规范

```
assets/image/
├── {角色名}/              # 角色立绘（每个角色独立文件夹）
│   ├── {角色名}_Avatar.png
│   ├── {角色名}_token.png
│   ├── {角色名}_1.png
│   ├── {角色名}_2.png
│   └── {角色名}_3.png
├── gems/                  # 基础宝石图标
│   ├── gem_sword.png
│   └── ...
├── enchants/              # 附魔叠加层特效
│   ├── enchant_stripe.png
│   └── ...
├── boards/                # 棋盘面板
│   └── board_stone_7x7.png
├── backgrounds/           # 场景背景
│   ├── bg_jungle_day.png
│   └── ...
├── enemies/               # 敌人立绘（待补充）
│   └── {敌人名}/
├── ui/                    # UI 元素（待补充）
│   ├── icons/
│   └── hud/
└── effects/               # 战斗特效（待补充）
```

---

## 二、文件命名规范

### 通用规则

| 规则 | 说明 | 示例 |
|------|------|------|
| 语言 | **英文命名**，不使用中文 | `gem_sword.png` |
| 格式 | 全小写 + 下划线分隔（文件夹首字母大写） | `bg_jungle_night.png` |
| 时间戳 | 归档后**去掉**时间戳后缀 | `gem_sword.png`（非 `gem_sword_20260328.png`） |
| 后缀 | 统一使用 `.png` | — |

### 各类素材命名模板

| 类别 | 命名模板 | 示例 |
|------|---------|------|
| 角色立绘 | `{角色名}_1/2/3.png` | `Thelia_1.png` |
| 角色头像 | `{角色名}_Avatar.png` | `Thelia_Avatar.png` |
| 角色标记 | `{角色名}_token.png` | `Thelia_token.png` |
| 基础宝石 | `gem_{形态}.png` | `gem_sword.png`, `gem_shield.png` |
| 附魔层 | `enchant_{效果}.png` | `enchant_stripe.png` |
| 棋盘 | `board_{风格}_{尺寸}.png` | `board_stone_7x7.png` |
| 背景 | `bg_{场景名}.png` | `bg_jungle_night.png` |
| 敌人 | `enemy_{敌人名}.png` | `enemy_slime.png` |
| UI 图标 | `icon_{功能}.png` | `icon_coin.png`, `icon_heart.png` |

### 角色文件夹规则

每个角色**必须**有独立文件夹，文件夹名 = 角色英文名（首字母大写）：

```
assets/image/Thelia/       # Thelia（粉毛机能风）
assets/image/Aqua/         # Aqua（蓝发水族风，暂定名）
assets/image/{NewChar}/    # 新角色按此规则添加
```

文件夹内**固定包含**：

| 文件 | 必须 | 说明 |
|------|------|------|
| `{名}_Avatar.png` | 是 | 战斗 UI 头像，256x256 |
| `{名}_1.png` | 是 | 阶段1 完好（HP 100%~61%） |
| `{名}_2.png` | 是 | 阶段2 破损（HP 60%~31%） |
| `{名}_3.png` | 是 | 阶段3 爆衣（HP 30%~0%） |
| `{名}_token.png` | 可选 | 棋盘/地图标记 |

---

## 三、尺寸规范

| 类别 | 尺寸 | 透明底 | 说明 |
|------|------|--------|------|
| 宝石图标 | 256x256 | 是 | 正方形，棋盘内等比缩放 |
| 附魔叠加层 | 256x256 | 是 | 与宝石同尺寸，叠加对齐 |
| 角色头像 | 256x256 | 是 | — |
| 角色立绘 | 768x1024 | 是 | 3:4 竖版 |
| 棋盘面板 | 1024x1024 | 是 | 正方形 |
| 场景背景 | 1920x1080 | 否 | 16:9 横屏 |

---

## 四、当前素材清单

### 4.1 角色立绘

**Thelia**（粉毛机能风）：

| 路径 | 用途 |
|------|------|
| `image/Thelia/Thelia_Avatar.png` | 头像 |
| `image/Thelia/Thelia_token.png` | 标记 |
| `image/Thelia/Thelia_1.png` | 阶段1 完好 |
| `image/Thelia/Thelia_2.png` | 阶段2 破损 |
| `image/Thelia/Thelia_3.png` | 阶段3 爆衣 |

**Aqua**（蓝发水族风，暂定名）：

| 路径 | 用途 |
|------|------|
| `image/Aqua/Aqua_Avatar.png` | 头像 |
| `image/Aqua/Aqua_1.png` | 阶段1 完好 |
| `image/Aqua/Aqua_2.png` | 阶段2 破损 |
| `image/Aqua/Aqua_3.png` | 阶段3 爆衣 |

### 4.2 基础宝石

| 路径 | 类型 | 形态 | 颜色 |
|------|------|------|------|
| `image/gems/gem_sword.png` | 普通攻击 | 剑 | 红色 |
| `image/gems/gem_staff.png` | 普通攻击 | 法杖 | 紫蓝色 |
| `image/gems/gem_shield.png` | 防御 | 盾 | 蓝色 |
| `image/gems/gem_scope.png` | 调整 | 准镜 | 绿色 |
| `image/gems/gem_gear.png` | 充能 | 齿轮 | 金色 |
| `image/gems/gem_rune.png` | 充能 | 符文 | 青色 |

### 4.3 附魔叠加层

| 路径 | 触发 | 效果 |
|------|------|------|
| `image/enchants/enchant_stripe.png` | 4 连消 | 条纹光效 |
| `image/enchants/enchant_rainbow.png` | 5 连消 | 彩虹光环 |
| `image/enchants/enchant_bomb.png` | L/T 形 | 爆炸火焰 |

### 4.4 棋盘与背景

| 路径 | 说明 |
|------|------|
| `image/boards/board_stone_7x7.png` | 7x7 石质棋盘，透明底 |
| `image/backgrounds/bg_jungle_day.png` | 丛林（日间） |
| `image/backgrounds/bg_jungle_night.png` | 丛林（夜晚） |
| `image/backgrounds/bg_shimmer_lake.png` | 微光湖 |

---

## 五、渲染层级

```
背景 (backgrounds/)
  └─ 角色立绘 / 敌人立绘
      └─ 棋盘面板 (boards/)
          └─ 基础宝石 (gems/)
              └─ 附魔叠加层 (enchants/)
                  └─ UI 元素 (ui/)
```

---

## 六、代码引用

```lua
-- 省略 assets/ 前缀
local bg    = cache:GetResource("Texture2D", "image/backgrounds/bg_jungle_day.png")
local board = cache:GetResource("Texture2D", "image/boards/board_stone_7x7.png")
local sword = cache:GetResource("Texture2D", "image/gems/gem_sword.png")
local enchant = cache:GetResource("Texture2D", "image/enchants/enchant_stripe.png")
local avatar = cache:GetResource("Texture2D", "image/Thelia/Thelia_Avatar.png")
```

---

## 七、待补充素材

| 类别 | 存放目录 | 状态 |
|------|---------|------|
| 反制宝石 | `gems/` | 待敌人设计确定 |
| 敌人立绘 | `enemies/{敌人名}/` | 待定 |
| UI 图标 | `ui/icons/` | 待定 |
| HUD 元素 | `ui/hud/` | 待定 |
| 战斗特效 | `effects/` | 待定 |
| 更多充能宝石 | `gems/` | 按角色扩展 |
| 更多场景背景 | `backgrounds/` | 按章节扩展 |
