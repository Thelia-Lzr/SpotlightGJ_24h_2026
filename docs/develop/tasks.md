# 开发任务计划

> 版本: v1.0
> 对应设计文档: game-design.md v0.2 / animation-design.md v0.1 / sound-design.md v0.1 / attributes.md v0.2 / Thelia skills.md v0.1

---

## 一、项目总览

### 技术栈

- 引擎: UrhoX (Lua 5.4)
- UI: urhox-libs/UI (Yoga Flexbox + NanoVG), UI.Scale.DEFAULT
- 脚手架: scaffold-2d.lua (纯2D，无Scene/Viewport)
- 分辨率: 模式B（系统逻辑分辨率），UI.Scale.DEFAULT 自动适配

### 目录结构

```
scripts/
├── main.lua                          # 入口
├── Core/                             # 核心基础设施
│   ├── EventBus.lua                  # 事件总线
│   ├── AnimQueue.lua                 # 动画队列
│   ├── GameState.lua                 # 全局状态
│   └── Config.lua                    # 全局常量
├── Match3/                           # 三消逻辑
│   ├── Board.lua                     # 棋盘数据模型
│   ├── MatchSolver.lua               # 匹配检测
│   ├── Gem.lua                       # 宝石定义
│   ├── SpecialGem.lua                # 特殊宝石
│   └── BoardInput.lua                # 棋盘输入
├── Battle/                           # 战斗系统
│   ├── BattleManager.lua             # 战斗主循环
│   ├── DamageResolver.lua            # 伤害结算
│   ├── BuffSystem.lua                # Buff 管理
│   ├── TurnExecutor.lua              # 回合执行
│   └── BattleLog.lua                 # 战斗日志
├── Character/                        # 自机角色（每角色独立文件）
│   ├── CharacterBase.lua             # 角色基类
│   ├── Thelia.lua                    # Thelia
│   └── Scarecrow.lua                 # Scarecrow（待技能设计）
├── Enemy/                            # 敌人（每敌人独立文件）
│   ├── EnemyBase.lua                 # 敌人基类
│   ├── Slime.lua                     # 史莱姆
│   ├── SkeletonArcher.lua            # 骷髅弓手
│   └── StoneGolem.lua                # 石头魔像
├── Roguelike/                        # 肉鸽系统
│   ├── RunManager.lua                # Run 管理
│   ├── EventPool.lua                 # 事件池
│   ├── RelicSystem.lua               # 纪念品系统
│   ├── RelicData.lua                 # 纪念品数据
│   └── ShopSystem.lua                # 商店/休息/事件
├── Animation/                        # 动效层
│   ├── BoardAnimator.lua             # 棋盘动效
│   ├── BattleAnimator.lua            # 战斗动效
│   ├── SkillAnimator.lua             # 技能演出
│   └── UIAnimator.lua                # UI 动效
├── UI/                               # 界面组件
│   ├── BattleScreen.lua              # 战斗主屏
│   ├── BoardView.lua                 # 棋盘 UI
│   ├── CharacterPanel.lua            # 角色面板
│   ├── EnemyPanel.lua                # 敌人面板
│   ├── EventCardScreen.lua           # 事件卡牌界面
│   └── RelicSelectScreen.lua         # 纪念品选择界面
└── Data/                             # 数据定义
    ├── GemTypes.lua                  # 宝石类型表
    ├── EnemyData.lua                 # 敌人数据表
    └── ChapterData.lua               # 章节数据
```

**约束**: ~37 文件，每文件 < 1000 行（目标 250~400 行，上限 700 行）。

### 音效资源目录

```
assets/audio/sfx/
├── common/                           # 通用音效
│   ├── board/                        # B01~B07 棋盘操作
│   ├── combo/                        # C01~C04 连锁
│   ├── special-gem/                  # G01~G06 特殊宝石
│   ├── combat/                       # D01~D08 战斗伤害
│   ├── portrait/                     # P01~P03 立绘切换
│   ├── critical/                     # CR01~CR03 会心阈值
│   ├── enemy/                        # E01~E05 敌方行动
│   ├── rogue/                        # R01~R10 肉鸽地图
│   └── ui/                           # U01~U03 UI 交互
└── characters/                       # 角色专属音效
    └── Thelia/
        ├── token/                    # TH-T01~T04
        └── skills/                   # TH-S01~S14
```

---

## 二、分阶段开发任务

---

### P0 — 三消棋盘核心

**目标**: 可操作的 7x7 棋盘，点击交换、匹配消除、下落填充、cascade 连锁、combo 显示。

#### 程序任务

| # | 任务 | 产出文件 | 说明 |
|---|------|---------|------|
| P0-01 | 项目入口与 UI 初始化 | `main.lua` | 基于 scaffold-2d.lua，UI.Init + 场景路由 |
| P0-02 | 事件总线 | `Core/EventBus.lua` | on/off/emit，模块间解耦通信 |
| P0-03 | 动画队列 | `Core/AnimQueue.lua` | serial/parallel/delay/call/run |
| P0-04 | 全局常量 | `Core/Config.lua` | 棋盘尺寸(7)、倍率表(3消x1.0/4消x1.7/5消x2.5/间接x0.6)、动画时长 |
| P0-05 | 宝石数据定义 | `Match3/Gem.lua` + `Data/GemTypes.lua` | 5 种基础类型枚举、特殊标记、倍率查表、形态映射 |
| P0-06 | 棋盘数据模型 | `Match3/Board.lua` | grid[7][7] 生成（无初始匹配）、填充、交换、查询 |
| P0-07 | 匹配检测 | `Match3/MatchSolver.lua` | 横/竖 3+连检测、cascade 循环、combo 计数 |
| P0-08 | 棋盘输入处理 | `Match3/BoardInput.lua` | 点击选中、相邻交换验证、无效交换反馈 |
| P0-09 | 棋盘 UI 组件 | `UI/BoardView.lua` | 绝对定位宝石 widget、backgroundImage 显示宝石图片 |
| P0-10 | 战斗界面骨架 | `UI/BattleScreen.lua` | 横屏三栏布局（左/中/右），P0 仅中栏棋盘 |
| P0-11 | 棋盘动效 | `Animation/BoardAnimator.lua` | 交换(0.15s)、消除(高亮+缩放)、下落(重力加速)、combo文字 |

#### 音效接入

| # | 音效编号 | 文件名 | 接入位置 | 触发时机 |
|---|---------|--------|---------|---------|
| P0-S01 | B01 | `common/board/b01_gem_select.ogg` | BoardInput | 玩家点击选中宝石 |
| P0-S02 | B02 | `common/board/b02_gem_swap.ogg` | BoardAnimator.playSwap | 两颗宝石交换动画开始 |
| P0-S03 | B03 | `common/board/b03_swap_fail.ogg` | BoardAnimator.playSwapFail | 无效交换弹回 |
| P0-S04 | B04 | `common/board/b04_match_3.ogg` | BoardAnimator.playRemove | 3 连消除 |
| P0-S05 | B05 | `common/board/b05_match_4.ogg` | BoardAnimator.playRemove | 4 连消除 |
| P0-S06 | B06 | `common/board/b06_match_5.ogg` | BoardAnimator.playRemove | 5 连消除 |
| P0-S07 | B07 | `common/board/b07_gem_drop.ogg` | BoardAnimator.playDrop | 宝石下落落地 |
| P0-S08 | C01 | `common/combo/c01_combo_x2.ogg` | BoardAnimator.playCombo | combo=2 时弹出 |
| P0-S09 | C02 | `common/combo/c02_combo_x3.ogg` | BoardAnimator.playCombo | combo=3 |
| P0-S10 | C03 | `common/combo/c03_combo_x4.ogg` | BoardAnimator.playCombo | combo=4 |
| P0-S11 | C04 | `common/combo/c04_combo_x5.ogg` | BoardAnimator.playCombo | combo>=5 |

#### 动效参数（来自 animation-design.md）

| 动效 | 时长 | 曲线 | 细节 |
|------|------|------|------|
| 宝石交换 | 0.15s | EaseInOutQuad | 到位弹跳 overshoot 5% |
| 无效交换 | 0.1s | — | 水平抖动 +/-3px |
| 消除高亮 | 0.08s | — | 白色半透明层 opacity 0->0.6->0 |
| 消除缩放 | 0.2s | EaseInBack | scale 100%->0%, opacity 100%->0% |
| 消除粒子 | 0.3s | — | 4~6 个同色粒子扩散淡出 |
| 下落 | 每格 0.06s | EaseInQuad | 最长 0.35s |
| 落地弹性 | 0.1s | EaseOutElastic | scaleY 压缩至 85% 再恢复 |
| 新宝石入场 | 0.05s | — | 顶部 scale 0%->100% 后下落 |
| Combo x3 文字 | 0.2s+0.5s | EaseOutBack | 150%->100% 缩放，停留后上飘淡出 |
| Combo x4 | 同上+0.15s | — | 叠加 +/-2px 震动 |
| Combo x5+ | 同上+0.2s | — | 叠加全屏白色闪光 opacity 0->0.25->0 |

#### 验收标准

- [ ] 7x7 棋盘正确显示，宝石使用 assets 图片
- [ ] 点击选中有视觉高亮
- [ ] 相邻交换触发消除动画，非相邻/无法匹配的交换弹回
- [ ] 消除后上方宝石下落填充
- [ ] cascade 连锁自动触发
- [ ] combo 文字正确弹出（x2/x3/x4/x5+）
- [ ] 所有 P0 音效正确播放（音效文件就绪后）
- [ ] MCP build 零错误

---

### P1 — 战斗系统

**目标**: 完整的玩家回合 -> 敌方回合循环，伤害/护盾结算。

#### 程序任务

| # | 任务 | 产出文件 | 说明 |
|---|------|---------|------|
| P1-01 | 全局游戏状态 | `Core/GameState.lua` | 当前角色、章节、金币、纪念品 |
| P1-02 | 角色基类 | `Character/CharacterBase.lua` | 属性、运行时状态、技能接口定义 |
| P1-03 | Thelia 角色（基础） | `Character/Thelia.lua` | 属性数据 + 技能桩函数（P2 完善） |
| P1-04 | 敌人基类 | `Enemy/EnemyBase.lua` | 属性、技能充能、doTurn |
| P1-05 | 史莱姆敌人 | `Enemy/Slime.lua` | HP=15, ATK=3, 凝胶弹射(3回合) |
| P1-06 | 敌人数据表 | `Data/EnemyData.lua` | 所有敌人的静态数据索引 |
| P1-07 | 战斗管理器 | `Battle/BattleManager.lua` | 回合状态机: PLAYER_TURN->RESOLVING->ANIMATING->CHECK_CASCADE->ENEMY_TURN->CHECK_END |
| P1-08 | 伤害结算器 | `Battle/DamageResolver.lua` | 逐颗计算(ATK/MAG x 倍率)、护盾优先扣除 |
| P1-09 | 回合执行器 | `Battle/TurnExecutor.lua` | 敌方攻击->全技能充能+1->充满释放->充能归零 |
| P1-10 | 角色面板 UI | `UI/CharacterPanel.lua` | 属性/血条/护盾条/立绘(固定阶段1)/技能充能圈(占位) |
| P1-11 | 敌人面板 UI | `UI/EnemyPanel.lua` | 属性/血条/立绘/技能充能圈(充能进度可视) |
| P1-12 | 战斗动效 | `Animation/BattleAnimator.lua` | 伤害数字、受击抖动、血条变化、护盾生成/破碎 |

#### 音效接入

| # | 音效编号 | 文件名 | 接入位置 | 触发时机 |
|---|---------|--------|---------|---------|
| P1-S01 | D01 | `common/combat/d01_physical_hit.ogg` | BattleAnimator | 物理攻击宝石伤害结算 |
| P1-S02 | D02 | `common/combat/d02_magical_hit.ogg` | BattleAnimator | 魔法攻击宝石伤害结算 |
| P1-S03 | D03 | `common/combat/d03_shield_gain.ogg` | BattleAnimator | 消除防御宝石生成护盾 |
| P1-S04 | D04 | `common/combat/d04_shield_block.ogg` | BattleAnimator | 护盾抵消伤害 |
| P1-S05 | D05 | `common/combat/d05_shield_break.ogg` | BattleAnimator | 护盾值降至 0 碎裂 |
| P1-S06 | D06 | `common/combat/d06_take_damage.ogg` | BattleAnimator | 扣血（护盾扣完后扣HP） |
| P1-S07 | D07 | `common/combat/d07_damage_number.ogg` | BattleAnimator | 伤害数字弹出 |
| P1-S08 | E01 | `common/enemy/e01_enemy_turn.ogg` | TurnExecutor | 进入敌方回合 |
| P1-S09 | E02 | `common/enemy/e02_enemy_attack.ogg` | BattleAnimator | 敌人普通攻击动画 |
| P1-S10 | E03 | `common/enemy/e03_skill_charge.ogg` | BattleAnimator | 敌人技能充能 +1 |
| P1-S11 | E04 | `common/enemy/e04_skill_ready.ogg` | BattleAnimator | 技能差 1 格充满时警告 |
| P1-S12 | E05 | `common/enemy/e05_skill_release.ogg` | BattleAnimator | 敌人技能释放 |
| P1-S13 | TH-T01 | `characters/Thelia/token/th_t01_token_spawn.ogg` | BoardAnimator | Thelia 充能宝石在棋盘生成 |
| P1-S14 | TH-T02 | `characters/Thelia/token/th_t02_token_match.ogg` | BoardAnimator | Thelia 充能宝石 3 消 |
| P1-S15 | TH-T03 | `characters/Thelia/token/th_t03_token_match4.ogg` | BoardAnimator | Thelia 充能宝石 4 消 |
| P1-S16 | TH-T04 | `characters/Thelia/token/th_t04_token_match5.ogg` | BoardAnimator | Thelia 充能宝石 5 消 |

#### 动效参数

| 动效 | 时长 | 曲线 | 细节 |
|------|------|------|------|
| 伤害数字弹出 | 0.15s+0.6s | EaseOutBack | scale 200%->100%, 上飘 30px 后淡出 |
| 伤害数字颜色 | — | — | 物理=白, 魔法=蓝紫, 真实=金, 灼烧=橙红 |
| 同次结算合并 | 0.3s | — | 同次消除多颗宝石伤害合并为一个总数字 |
| 敌人受击 | 0.12s | 3次衰减 | 水平抖动 +/-8px + 红色闪烁 opacity 0->0.4->0 |
| 护盾生成 | 0.2s | EaseOutBack | 蓝色六边形 scale 0%->100%, 蓝色+N弹出 |
| 护盾破碎 | 0.4s | — | 碎裂为 6~8 片飞散淡出 + 全屏蓝光 0.1s |
| 血条扣血 | 0.3s | EaseOutQuad | 红色段缩短, 白色残影延迟 0.5s 后跟上 |
| 血条回血 | 0.3s | — | 绿色高亮填充后变回红色 |
| 敌方回合开始 | 0.2s | — | 棋盘亮度降至 85% |
| 敌人攻击 | 0.25s+0.15s | — | 前冲 40px -> 回弹 |
| 敌方回合结束 | 0.2s+0.15s | — | 敌人归位, 棋盘亮度恢复, 延迟后恢复输入 |

#### 验收标准

- [ ] 消除攻击宝石 -> 敌人血条减少 + 伤害数字弹出
- [ ] 消除防御宝石 -> 获得护盾 + 护盾条显示
- [ ] 敌方回合：普通攻击 -> 玩家扣血（先扣护盾）
- [ ] 敌方技能充能可视，充满自动释放
- [ ] HP <= 0 时战斗结束（胜利/失败判定）
- [ ] 角色面板显示属性/血条/护盾/立绘
- [ ] 充能宝石使用 Thelia token 素材
- [ ] 所有 P1 音效正确接入
- [ ] MCP build 零错误

---

### P2 — 角色技能 + Buff + 会心

**目标**: Thelia 三技能完整可用，会心系统生效。

#### 程序任务

| # | 任务 | 产出文件 | 说明 |
|---|------|---------|------|
| P2-01 | Buff 系统 | `Battle/BuffSystem.lua` | 层数管理、衰减、触发钩子（纳米机械等） |
| P2-02 | 战斗日志 | `Battle/BattleLog.lua` | 记录每步操作，调试用 |
| P2-03 | Thelia 技能完善 | `Character/Thelia.lua` | 纳米修复 / 共振引爆 / 深渊潮汐完整实现 |
| P2-04 | 会心系统 | CharacterPanel + BattleManager | 会心值累积(每颗调整宝石 += FOCUS)、阈值判定(25/50/100) |
| P2-05 | 技能充能圈交互 | `UI/CharacterPanel.lua` | 战技/大绝圆圈：充能进度弧线、充满脉冲、悬停浮窗、点击释放 |
| P2-06 | 技能演出动效 | `Animation/SkillAnimator.lua` | 纳米修复/共振引爆/深渊潮汐 完整演出 |
| P2-07 | 立绘阶段切换 | `UI/CharacterPanel.lua` + `Animation/BattleAnimator.lua` | HP 跨越 61%/31% 阈值时立绘切换（交叉溶解） |

#### 音效接入

| # | 音效编号 | 文件名 | 接入位置 | 触发时机 |
|---|---------|--------|---------|---------|
| P2-S01 | TH-S01 | `characters/Thelia/skills/th_s01_nano_repair.ogg` | SkillAnimator | 纳米修复触发（调整宝石消除） |
| P2-S02 | TH-S02 | `characters/Thelia/skills/th_s02_nano_buff_gain.ogg` | SkillAnimator | 获得纳米机械 buff 层 |
| P2-S03 | TH-S03 | `characters/Thelia/skills/th_s03_nano_chip_dmg.ogg` | SkillAnimator | 纳米附加伤害（每颗宝石+1） |
| P2-S04 | TH-S04 | `characters/Thelia/skills/th_s04_nano_decay.ogg` | SkillAnimator | 纳米机械回合衰减 -1 |
| P2-S05 | TH-S05 | `characters/Thelia/skills/th_s05_battle_charge.ogg` | SkillAnimator | 战技充能增加 |
| P2-S06 | TH-S06 | `characters/Thelia/skills/th_s06_battle_ready.ogg` | SkillAnimator | 战技充满就绪（循环脉冲） |
| P2-S07 | TH-S07 | `characters/Thelia/skills/th_s07_resonance_burst.ogg` | SkillAnimator | 共振引爆释放 |
| P2-S08 | TH-S08 | `characters/Thelia/skills/th_s08_gen_special.ogg` | SkillAnimator | 会心>=25 生成特殊宝石 |
| P2-S09 | TH-S09 | `characters/Thelia/skills/th_s09_ult_charge.ogg` | SkillAnimator | 大绝充能增加 |
| P2-S10 | TH-S10 | `characters/Thelia/skills/th_s10_ult_ready.ogg` | SkillAnimator | 大绝充满就绪（循环涌动） |
| P2-S11 | TH-S11 | `characters/Thelia/skills/th_s11_abyss_tide_charge.ogg` | SkillAnimator | 深渊潮汐蓄力 |
| P2-S12 | TH-S12 | `characters/Thelia/skills/th_s12_abyss_tide_burst.ogg` | SkillAnimator | 深渊潮汐真伤爆发 |
| P2-S13 | TH-S13 | `characters/Thelia/skills/th_s13_abyss_tide_destroy.ogg` | SkillAnimator | 深渊潮汐棋盘破坏 |
| P2-S14 | TH-S14 | `characters/Thelia/skills/th_s14_abyss_tide_refresh.ogg` | SkillAnimator | 深渊潮汐棋盘刷新 |
| P2-S15 | D08 | `common/combat/d08_critical_strike.ogg` | BattleAnimator | 会心一击伤害 |
| P2-S16 | P01 | `common/portrait/p01_phase1_to_2.ogg` | BattleAnimator | 立绘阶段 1->2 切换（受伤） |
| P2-S17 | P02 | `common/portrait/p02_phase2_to_3.ogg` | BattleAnimator | 立绘阶段 2->3 切换（重伤） |
| P2-S18 | P03 | `common/portrait/p03_phase_recover.ogg` | BattleAnimator | 立绘恢复（治疗） |
| P2-S19 | CR01 | `common/critical/cr01_crit_25.ogg` | BattleAnimator | 会心达到 25 |
| P2-S20 | CR02 | `common/critical/cr02_crit_50.ogg` | BattleAnimator | 会心达到 50 |
| P2-S21 | CR03 | `common/critical/cr03_crit_100.ogg` | BattleAnimator | 会心达到 100 |

#### 动效参数

| 动效 | 时长 | 曲线 | 细节 |
|------|------|------|------|
| 纳米修复触发 | 0.2s+0.3s | — | 蓝绿数据流粒子飞向角色 + 角色表面电路纹闪烁 |
| 纳米 buff 叠加 | 0.15s | — | 脚下环形指示器脉冲放大 |
| 纳米附加伤害 | — | — | 敌方头顶小型橙色 +1，电流线连接角色 |
| 共振引爆释放 | 0.3s+0.3s+0.5s | — | 圆圈碎裂 -> 特殊宝石高频闪烁+涟漪 -> 同时触发效果 |
| 共振引爆保留 | 0.2s | — | 特殊宝石回归 opacity 0->100%, scale 80%->100% |
| 深渊潮汐蓄力 | 0.5s | — | 画面压暗 40%, 水波纹, 纳米层数倒数 |
| 深渊潮汐爆发 | 0.6s | — | 蓝色洪流+水花粒子, 敌方抖动+/-15px, 金色大数字 scale 300%->120% |
| 深渊潮汐棋盘破坏 | 0.4s | — | 水波从中心扩散, MAG 颗宝石依次碎裂(间隔 0.03s) |
| 深渊潮汐棋盘刷新 | 0.3s | — | 新宝石雨滴般落入+涟漪 |
| 立绘切换(受伤) | 0.3s+0.4s+0.3s | — | 变暗->交叉溶解->bounce 105%->100%+碎裂粒子 |
| 立绘切换(恢复) | 同上 | — | 蓝绿光粒汇聚, 无震动 |
| 充能弧线增加 | 0.2s | EaseOutQuad | 弧线延伸+闪烁光点 |
| 充能满 | 0.3s+循环1.2s | EaseInOutSine | 光晕扩散 -> 脉冲 100%<->108% |
| 会心 25 达成 | 0.2s | — | 菱形高亮+光环 |
| 会心 50 达成 | 0.3s | — | 更强共鸣 |
| 会心 100 达成 | 0.5s | — | 全屏金色闪光 |

#### 验收标准

- [ ] 消除调整宝石 -> 纳米修复自动触发(回血 + 获得 buff)
- [ ] 纳米机械 buff 生效：每颗消除的宝石附加 1 点伤害
- [ ] 纳米机械每回合衰减 1 层
- [ ] 充能宝石消除 -> 战技充能增加
- [ ] 战技充满 -> 圆圈脉冲发光 -> 点击释放共振引爆
- [ ] 共振引爆：触发所有特殊宝石效果但不消耗它们
- [ ] 会心 >= 25/50/100 时正确触发对应强化
- [ ] combo > 2 时大绝充能 +1
- [ ] 大绝充满 -> 点击释放深渊潮汐完整演出
- [ ] 深渊潮汐不消耗回合
- [ ] 立绘在 HP 跨越 61%/31% 时正确切换
- [ ] 所有 P2 音效正确接入
- [ ] MCP build 零错误

---

### P3 — 特殊宝石

**目标**: 4消/5消/L-T形 生成并触发特殊宝石。

#### 程序任务

| # | 任务 | 产出文件 | 说明 |
|---|------|---------|------|
| P3-01 | 特殊宝石逻辑 | `Match3/SpecialGem.lua` | 生成条件(4连/5连/L-T形) + 触发效果(条纹/彩虹/炸弹) |
| P3-02 | 匹配检测升级 | `Match3/MatchSolver.lua` | 增加 L/T 形检测、特殊宝石生成位置选择 |
| P3-03 | 棋盘动效升级 | `Animation/BoardAnimator.lua` | 特殊宝石生成/触发动效 |
| P3-04 | 宝石附魔层渲染 | `UI/BoardView.lua` | 附魔叠加层(enchant_stripe/rainbow/bomb)显示 |

#### 音效接入

| # | 音效编号 | 文件名 | 接入位置 | 触发时机 |
|---|---------|--------|---------|---------|
| P3-S01 | G01 | `common/special-gem/g01_stripe_gen.ogg` | BoardAnimator | 4 消生成条纹宝石 |
| P3-S02 | G02 | `common/special-gem/g02_stripe_trigger.ogg` | BoardAnimator | 条纹宝石触发（扫行/列） |
| P3-S03 | G03 | `common/special-gem/g03_rainbow_gen.ogg` | BoardAnimator | 5 消生成彩虹宝石 |
| P3-S04 | G04 | `common/special-gem/g04_rainbow_trigger.ogg` | BoardAnimator | 彩虹宝石触发（同色消除） |
| P3-S05 | G05 | `common/special-gem/g05_bomb_gen.ogg` | BoardAnimator | L/T 形生成炸弹宝石 |
| P3-S06 | G06 | `common/special-gem/g06_bomb_trigger.ogg` | BoardAnimator | 炸弹宝石爆炸（3x3） |

#### 动效参数

| 动效 | 时长 | 细节 |
|------|------|------|
| 条纹生成 | 0.25s+0.2s | 光线汇聚 -> scale 0->120%->100% |
| 炸弹生成 | 0.2s+0.25s | 十字闪光 -> 旋转凝聚 rotation 180->0 |
| 彩虹生成 | 0.3s+0.2s | 5 道彩色光线汇聚 -> 彩虹光环爆发 |
| 条纹触发 | 0.4s | 裂开 -> 光线扫行/列(逐格延迟 0.02s) |
| 炸弹触发 | 0.35s | 膨胀 130% -> 爆炸冲击波 3x3 |
| 彩虹触发 | 0.6s | 升起旋转 -> 光束连接同色 -> 依次闪烁消除 |

#### 验收标准

- [ ] 4 连消正确生成条纹宝石（附 enchant_stripe 叠加层）
- [ ] 5 连消正确生成彩虹宝石
- [ ] L/T 形正确生成炸弹宝石
- [ ] 条纹宝石触发时扫除整行或整列
- [ ] 炸弹宝石触发时消除 3x3 范围
- [ ] 彩虹宝石触发时消除所有同色宝石
- [ ] 被特殊宝石波及的宝石按间接破坏(x0.6)结算
- [ ] 特殊宝石动效和音效正确播放
- [ ] MCP build 零错误

---

### P4 — 肉鸽系统

**目标**: 完整的一局 Run 体验：事件卡牌选择、纪念品系统、商店/休息、Boss 出场。

#### 程序任务

| # | 任务 | 产出文件 | 说明 |
|---|------|---------|------|
| P4-01 | Run 管理器 | `Roguelike/RunManager.lua` | 章节推进、事件池抽取补位、Boss 规则 |
| P4-02 | 事件池 | `Roguelike/EventPool.lua` | 按比例生成(战斗40%/精英15%/商店10%/事件15%/休息10%/Boss10%)、类型去重 |
| P4-03 | 纪念品系统 | `Roguelike/RelicSystem.lua` | 栏位管理(3/4/5)、equip/unequip、EventBus 钩子注册 |
| P4-04 | 纪念品数据 | `Roguelike/RelicData.lua` | 数据驱动定义：基础强化/宝石效果/连锁强化/技能相关/协同效果 |
| P4-05 | 商店/休息/事件 | `Roguelike/ShopSystem.lua` | 金币消费、回血/升级二选一、随机事件分支 |
| P4-06 | 章节数据 | `Data/ChapterData.lua` | 3 章事件总数(12/14/16)、Boss 位置、背景资源 |
| P4-07 | 事件卡牌界面 | `UI/EventCardScreen.lua` | 3 张卡牌展示/选择/遗忘之水 |
| P4-08 | 纪念品选择界面 | `UI/RelicSelectScreen.lua` | 3 选 1、栏满丢弃、放弃选择 |
| P4-09 | UI 动效 | `Animation/UIAnimator.lua` | 卡牌入场/选择/退场、纪念品飞入/丢弃、VS 开场 |

#### 音效接入

| # | 音效编号 | 文件名 | 接入位置 | 触发时机 |
|---|---------|--------|---------|---------|
| P4-S01 | R01 | `common/rogue/r01_card_flip.ogg` | UIAnimator | 事件卡牌翻开 |
| P4-S02 | R02 | `common/rogue/r02_card_select.ogg` | UIAnimator | 事件卡牌选中确认 |
| P4-S03 | R03 | `common/rogue/r03_relic_get.ogg` | UIAnimator | 纪念品获得 |
| P4-S04 | R04 | `common/rogue/r04_relic_discard.ogg` | UIAnimator | 纪念品丢弃 |
| P4-S05 | R05 | `common/rogue/r05_forget_water.ogg` | UIAnimator | 遗忘之水使用 |
| P4-S06 | R06 | `common/rogue/r06_enter_shop.ogg` | UIAnimator | 进入商店 |
| P4-S07 | R07 | `common/rogue/r07_purchase.ogg` | UIAnimator | 购买物品 |
| P4-S08 | R08 | `common/rogue/r08_boss_gate.ogg` | UIAnimator | 进入 Boss 战 |
| P4-S09 | R09 | `common/rogue/r09_victory.ogg` | UIAnimator | 战斗胜利 |
| P4-S10 | R10 | `common/rogue/r10_defeat.ogg` | UIAnimator | 战斗失败 |
| P4-S11 | U01 | `common/ui/u01_button_click.ogg` | UI 全局 | 通用按钮点击 |
| P4-S12 | U02 | `common/ui/u02_panel_open.ogg` | UI 全局 | 面板打开 |
| P4-S13 | U03 | `common/ui/u03_panel_close.ogg` | UI 全局 | 面板关闭 |

#### 动效参数

| 动效 | 时长 | 细节 |
|------|------|------|
| 卡牌入场 | 0.4s(间隔0.08s) | 从下方滑入，+/-3 度旋转 |
| 卡牌待选 | 循环 2.5s | 上下 +/-3px 浮动 EaseInOutSine |
| 卡牌悬停 | 0.15s | 上浮 10px + 放大 108% + 投影加深 |
| 卡牌翻转 | 0.3s | scaleX 100%->0%->100% |
| 遗忘之水 | 0.4s | 水流洒落+卡牌溶解沉没 |
| 纪念品入场 | 0.5s(间隔0.1s) | 从宝箱飞出，旋转 360 度 |
| 纪念品获得 | 0.4s | 飞向左上角栏位，到位弹跳 130%->100% |
| 纪念品丢弃 | 0.4s | 碎裂为灰色碎片消散 |
| VS 开场 | 0.6s+0.5s+0.5s | VS 对撞闪光 -> 碎裂 -> 宝石逐列落入(间隔0.05s) |
| 胜利 | 0.8s+0.5s | 敌人碎裂 -> "VICTORY" 弹出+金色粒子 |
| 失败 | 1.0s+0.6s | 角色沉没灰度化 -> "GAME OVER" 淡入 |

#### 验收标准

- [ ] 3 张事件卡牌正确展示，选择后消失并补位
- [ ] 事件类型分布符合设计比例
- [ ] 遗忘之水正确跳过非 Boss 卡牌
- [ ] Boss 在最后 3 张时必定出现
- [ ] 战斗胜利后 3 选 1 纪念品
- [ ] 纪念品栏满时需丢弃或放弃
- [ ] 纪念品效果通过 EventBus 钩子正确生效
- [ ] 商店可购买、休息可回血或升级
- [ ] 所有 P4 音效正确接入
- [ ] MCP build 零错误

---

### P5 — 更多敌人 + 体验打磨

**目标**: 丰富内容，完善体验，补全全部通用动效。

#### 程序任务

| # | 任务 | 产出文件 | 说明 |
|---|------|---------|------|
| P5-01 | 骷髅弓手 | `Enemy/SkeletonArcher.lua` | HP=20, ATK=5, 骨箭齐射(2回合, 12伤害无视3护盾) |
| P5-02 | 石头魔像 | `Enemy/StoneGolem.lua` | HP=40, ATK=4, 大地震颤(4回合, 20伤害+3颗石块) |
| P5-03 | 更多纪念品 | `Roguelike/RelicData.lua` | 补充各分类纪念品至 15+ 种 |
| P5-04 | 背景视差 | `UI/BattleScreen.lua` | 鼠标位移驱动背景 +/-15px 微动 |
| P5-05 | 氛围粒子 | `Animation/UIAnimator.lua` | 背景浮动粒子(丛林=落叶, 湖泊=光点) |
| P5-06 | 低血量警示 | `UI/CharacterPanel.lua` | HP<30% 血条闪烁 + 屏幕边缘红色渐晕 |
| P5-07 | 会心指示器 UI | `UI/CharacterPanel.lua` | 5 段菱形指示器 + 阈值高亮 |
| P5-08 | 纪念品栏 UI | `UI/BattleScreen.lua` | 左上角图标栏 + 悬停浮窗 + 触发高亮 |
| P5-09 | 战斗统计 | `UI/BattleScreen.lua` | 失败后显示本局统计(总伤害/最大combo/消除数) |
| P5-10 | 完整 3 章流程 | `Data/ChapterData.lua` | 3 章完整事件池 + Boss 配置 |

#### 验收标准

- [ ] 骷髅弓手、石头魔像行为正确
- [ ] 15+ 种纪念品效果均正确生效
- [ ] 背景有视差微动效果
- [ ] 低血量有视觉警示
- [ ] 会心指示器正确显示并在阈值时高亮
- [ ] 战斗失败后显示统计数据
- [ ] 完整 3 章可通关（或死亡）
- [ ] MCP build 零错误

---

## 三、音效资源总表

供音效同事参考的完整清单，按阶段和优先级排列。

### 通用音效（49 个）

| 阶段 | 类别 | 编号 | 文件路径 | 描述 | 时长 |
|------|------|------|---------|------|------|
| P0 | 棋盘 | B01 | `common/board/b01_gem_select.ogg` | 宝石选中，水晶"叮" | ~0.1s |
| P0 | 棋盘 | B02 | `common/board/b02_gem_swap.ogg` | 宝石交换，滑动"嗖" | ~0.2s |
| P0 | 棋盘 | B03 | `common/board/b03_swap_fail.ogg` | 交换失败，沉闷"咚" | ~0.15s |
| P0 | 棋盘 | B04 | `common/board/b04_match_3.ogg` | 3 消，玻璃碎裂 | ~0.25s |
| P0 | 棋盘 | B05 | `common/board/b05_match_4.ogg` | 4 消，+金属共鸣 | ~0.3s |
| P0 | 棋盘 | B06 | `common/board/b06_match_5.ogg` | 5 消，+低频冲击 | ~0.4s |
| P0 | 棋盘 | B07 | `common/board/b07_gem_drop.ogg` | 宝石下落，雨滴"嘀嗒" | ~0.15s |
| P0 | Combo | C01 | `common/combo/c01_combo_x2.ogg` | Combo x2 | ~0.2s |
| P0 | Combo | C02 | `common/combo/c02_combo_x3.ogg` | Combo x3 | ~0.3s |
| P0 | Combo | C03 | `common/combo/c03_combo_x4.ogg` | Combo x4 | ~0.35s |
| P0 | Combo | C04 | `common/combo/c04_combo_x5.ogg` | Combo x5+ | ~0.5s |
| P1 | 战斗 | D01 | `common/combat/d01_physical_hit.ogg` | 物理伤害，金属劈砍 | ~0.25s |
| P1 | 战斗 | D02 | `common/combat/d02_magical_hit.ogg` | 魔法伤害，能量击中 | ~0.3s |
| P1 | 战斗 | D03 | `common/combat/d03_shield_gain.ogg` | 护盾生成 | ~0.35s |
| P1 | 战斗 | D04 | `common/combat/d04_shield_block.ogg` | 护盾抵消 | ~0.2s |
| P1 | 战斗 | D05 | `common/combat/d05_shield_break.ogg` | 护盾破碎 | ~0.4s |
| P1 | 战斗 | D06 | `common/combat/d06_take_damage.ogg` | 受伤扣血 | ~0.3s |
| P1 | 战斗 | D07 | `common/combat/d07_damage_number.ogg` | 伤害数字弹出 | ~0.05s |
| P1 | 敌方 | E01 | `common/enemy/e01_enemy_turn.ogg` | 敌人回合开始 | ~0.3s |
| P1 | 敌方 | E02 | `common/enemy/e02_enemy_attack.ogg` | 敌人普通攻击 | ~0.3s |
| P1 | 敌方 | E03 | `common/enemy/e03_skill_charge.ogg` | 技能充能+1 | ~0.2s |
| P1 | 敌方 | E04 | `common/enemy/e04_skill_ready.ogg` | 技能差1格警告 | ~0.3s |
| P1 | 敌方 | E05 | `common/enemy/e05_skill_release.ogg` | 技能释放 | ~0.5s |
| P2 | 战斗 | D08 | `common/combat/d08_critical_strike.ogg` | 会心一击 | ~0.35s |
| P2 | 立绘 | P01 | `common/portrait/p01_phase1_to_2.ogg` | 立绘 1->2 撕裂 | ~0.6s |
| P2 | 立绘 | P02 | `common/portrait/p02_phase2_to_3.ogg` | 立绘 2->3 重伤 | ~0.7s |
| P2 | 立绘 | P03 | `common/portrait/p03_phase_recover.ogg` | 立绘恢复 | ~0.5s |
| P2 | 会心 | CR01 | `common/critical/cr01_crit_25.ogg` | 会心 25 达成 | ~0.2s |
| P2 | 会心 | CR02 | `common/critical/cr02_crit_50.ogg` | 会心 50 达成 | ~0.3s |
| P2 | 会心 | CR03 | `common/critical/cr03_crit_100.ogg` | 会心 100 达成 | ~0.5s |
| P3 | 特殊 | G01 | `common/special-gem/g01_stripe_gen.ogg` | 条纹生成 | ~0.3s |
| P3 | 特殊 | G02 | `common/special-gem/g02_stripe_trigger.ogg` | 条纹触发 | ~0.4s |
| P3 | 特殊 | G03 | `common/special-gem/g03_rainbow_gen.ogg` | 彩虹生成 | ~0.35s |
| P3 | 特殊 | G04 | `common/special-gem/g04_rainbow_trigger.ogg` | 彩虹触发 | ~0.6s |
| P3 | 特殊 | G05 | `common/special-gem/g05_bomb_gen.ogg` | 炸弹生成 | ~0.25s |
| P3 | 特殊 | G06 | `common/special-gem/g06_bomb_trigger.ogg` | 炸弹爆炸 | ~0.5s |
| P4 | 肉鸽 | R01 | `common/rogue/r01_card_flip.ogg` | 卡牌翻开 | ~0.2s |
| P4 | 肉鸽 | R02 | `common/rogue/r02_card_select.ogg` | 卡牌选择 | ~0.25s |
| P4 | 肉鸽 | R03 | `common/rogue/r03_relic_get.ogg` | 纪念品获得 | ~0.5s |
| P4 | 肉鸽 | R04 | `common/rogue/r04_relic_discard.ogg` | 纪念品丢弃 | ~0.3s |
| P4 | 肉鸽 | R05 | `common/rogue/r05_forget_water.ogg` | 遗忘之水 | ~0.4s |
| P4 | 肉鸽 | R06 | `common/rogue/r06_enter_shop.ogg` | 进入商店 | ~0.3s |
| P4 | 肉鸽 | R07 | `common/rogue/r07_purchase.ogg` | 购买物品 | ~0.2s |
| P4 | 肉鸽 | R08 | `common/rogue/r08_boss_gate.ogg` | Boss 战入场 | ~0.8s |
| P4 | 肉鸽 | R09 | `common/rogue/r09_victory.ogg` | 战斗胜利 | ~1.0s |
| P4 | 肉鸽 | R10 | `common/rogue/r10_defeat.ogg` | 战斗失败 | ~0.8s |
| P4 | UI | U01 | `common/ui/u01_button_click.ogg` | 按钮点击 | ~0.08s |
| P4 | UI | U02 | `common/ui/u02_panel_open.ogg` | 面板打开 | ~0.2s |
| P4 | UI | U03 | `common/ui/u03_panel_close.ogg` | 面板关闭 | ~0.15s |

### Thelia 专属音效（18 个）

| 阶段 | 类别 | 编号 | 文件路径 | 描述 | 时长 |
|------|------|------|---------|------|------|
| P1 | Token | TH-T01 | `characters/Thelia/token/th_t01_token_spawn.ogg` | Token 出现，机器人启动 | ~0.25s |
| P1 | Token | TH-T02 | `characters/Thelia/token/th_t02_token_match.ogg` | Token 3 消，送达"叮咚" | ~0.3s |
| P1 | Token | TH-T03 | `characters/Thelia/token/th_t03_token_match4.ogg` | Token 4 消，密集运转 | ~0.35s |
| P1 | Token | TH-T04 | `characters/Thelia/token/th_t04_token_match5.ogg` | Token 5 消，编队和弦 | ~0.4s |
| P2 | 技能 | TH-S01 | `characters/Thelia/skills/th_s01_nano_repair.ogg` | 纳米修复触发 | ~0.4s |
| P2 | 技能 | TH-S02 | `characters/Thelia/skills/th_s02_nano_buff_gain.ogg` | 纳米 buff 获得 | ~0.1s |
| P2 | 技能 | TH-S03 | `characters/Thelia/skills/th_s03_nano_chip_dmg.ogg` | 纳米附加伤害 | ~0.08s |
| P2 | 技能 | TH-S04 | `characters/Thelia/skills/th_s04_nano_decay.ogg` | 纳米回合衰减 | ~0.2s |
| P2 | 技能 | TH-S05 | `characters/Thelia/skills/th_s05_battle_charge.ogg` | 战技充能增加 | ~0.15s |
| P2 | 技能 | TH-S06 | `characters/Thelia/skills/th_s06_battle_ready.ogg` | 战技就绪（循环） | 循环 |
| P2 | 技能 | TH-S07 | `characters/Thelia/skills/th_s07_resonance_burst.ogg` | 共振引爆释放 | ~0.8s |
| P2 | 技能 | TH-S08 | `characters/Thelia/skills/th_s08_gen_special.ogg` | 生成特殊宝石 | ~0.25s |
| P2 | 技能 | TH-S09 | `characters/Thelia/skills/th_s09_ult_charge.ogg` | 大绝充能增加 | ~0.2s |
| P2 | 技能 | TH-S10 | `characters/Thelia/skills/th_s10_ult_ready.ogg` | 大绝就绪（循环） | 循环 |
| P2 | 技能 | TH-S11 | `characters/Thelia/skills/th_s11_abyss_tide_charge.ogg` | 深渊潮汐蓄力 | ~0.5s |
| P2 | 技能 | TH-S12 | `characters/Thelia/skills/th_s12_abyss_tide_burst.ogg` | 深渊潮汐爆发 | ~0.8s |
| P2 | 技能 | TH-S13 | `characters/Thelia/skills/th_s13_abyss_tide_destroy.ogg` | 深渊潮汐棋盘破坏 | ~0.4s |
| P2 | 技能 | TH-S14 | `characters/Thelia/skills/th_s14_abyss_tide_refresh.ogg` | 深渊潮汐棋盘刷新 | ~0.3s |

### 待设计角色音效

| 角色 | 编号范围 | 状态 | 音色方向 |
|------|---------|------|---------|
| Aqua | AQ-T01~T04, AQ-S01~Sxx | 待技能设计 | 水流/海洋/气泡/贝壳 |
| Scarecrow | SC-T01~T04, SC-S01~Sxx | 待技能设计 | 田野/稻草/风声/木质 |

---

## 四、每阶段验证流程

每个阶段完成后，执行以下 5 步验证（对应 dev-sop.md）：

1. **S1 编码** — 所有任务代码完成
2. **S2 构建** — 调用 MCP `build` 工具，确认零错误
3. **S3 预览** — Preview 确认 UI 显示正常
4. **S4 日志** — 检查运行日志，确认无运行时错误
5. **S5 验收** — 按该阶段验收标准逐项检查

---

## 五、代码规范

| 规范 | 要求 |
|------|------|
| 单文件行数 | < 1000 行（目标 250~400，上限 700） |
| 模块通信 | 通过 EventBus，禁止模块间直接依赖 |
| 动效-逻辑分离 | 逻辑层计算数据 -> emit 事件 -> Animator 播放动效 -> 回调通知逻辑继续 |
| 角色扩展 | 继承 CharacterBase，实现 7 个必要方法 |
| 敌人扩展 | 继承 EnemyBase，实现 getData/doTurn/onCounterMatched |
| 纪念品扩展 | 数据驱动 hooks，无需修改战斗代码 |
| 音效播放 | 通过 Animator 层统一播放，不在逻辑层直接调用 |
| 资源路径 | 省略 `assets/` 前缀 |
| 数组索引 | Lua 从 1 开始 |
