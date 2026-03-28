# 实时结算战斗系统 — 架构设计

> 版本: v0.3
> 依赖: game-design.md v0.2, animation-design.md v0.2, character-design/attributes.md v0.2

---

## 核心思想

**宝石消除即时结算，跳字特效与属性变化一一对应。**

每组宝石被消除后（消除动画播放完毕），**立即计算并应用所有数值变更**（伤害/护盾/充能等），同时在对应的 UI 目标位置弹出**跳字**（浮动数字），让玩家清晰看到每次消除产生的效果。

```
v0.2 粒子驱动方案（已废弃）:
  宝石消除 → 生成粒子 → 粒子弧线飞行 → 抵达目标 → 触发数值变更 + UI 反馈

v0.3 实时结算方案（当前）:
  宝石消除动画完成 → 立即计算数值 → 应用到 CombatState → 跳字特效 + UI 反馈
```

**设计理由**：
- 粒子飞行增加了复杂度（空中粒子追踪、飞行与 cascade 并行、战斗结束时粒子消散处理）
- 实时结算逻辑简单直接，跳字特效同样能提供清晰的视觉因果反馈
- 跳字内容与属性变化一一对应，玩家能直观理解每种宝石消除的效果

---

## 一、结算流程

### 1.1 触发时机

消除动画（高亮+缩放消失）播放完毕后，`gems_removed` 事件被发射，**立即触发结算**。

```
BattleSceneManager.startCascade_()
  ↓
1. MatchSolver.findMatches() → 检测匹配
  ↓
2. 无匹配 → board_settled（cascade 结束）
  ↓
3. 有匹配 → combo++, 标记宝石
  ↓
4. request_remove_anim (消除动画)
   └── 动画完成 → gems_removed 事件
  ↓
5. Settlement.settle()  ← 立即结算 + 跳字
  ↓
6. removeMarked + applyGravity + fillEmpty
  ↓
7. request_drop_anim (下落动画)
   └── 下落完成 → 递归 startCascade_()
```

### 1.2 五种宝石 → 五种结算效果

| 宝石类型 | 结算效果 | 跳字位置 | 跳字内容 |
|---------|---------|---------|---------|
| 攻击宝石（剑/法杖） | 对敌方造成伤害（先扣盾再扣血） | 敌方立绘 | 红色 `-N`（伤害值） |
| 防御宝石（盾） | 增加己方护盾 | 己方护盾条 | 蓝色 `+N`（护盾值） |
| 调整宝石（准镜） | 增加会心 + 纳米修复（回血+buff） | 己方立绘 | 黄色 `+N` 会心 / 绿色 `+N` 回血 |
| 充能宝石（角色专属） | 增加战技充能 | 己方充能圈 | 绿色 `+N`（充能值） |
| 反制宝石（敌方专属） | 对敌方造成伤害 | 敌方立绘 | 紫色 `-N`（伤害值） |

### 1.3 消除倍率（与 v0.2 一致）

| 消除方式 | 攻击/反制倍率 | 防御倍率 |
|---------|-------------|---------|
| 3 消 | ×1.0 | ×1.0 |
| 4 消 | ×1.7 | ×1.3 |
| 5 消 | ×2.5 | ×1.7 |
| 间接破坏 | ×0.6 | ×0.6 |

---

## 二、跳字特效设计

### 2.1 跳字与属性对应关系

**核心原则：每种数值变更对应一条独立的跳字，跳字颜色和前缀明确标识效果类型。**

| 数值变更 | 跳字颜色 | 前缀 | 字号 | 位置 |
|---------|---------|------|------|------|
| 物理伤害 | 白色 | `-` | 20pt | 敌方立绘上方 |
| 魔法伤害 | 蓝紫色 | `-` | 20pt | 敌方立绘上方 |
| 真实伤害（大绝） | 金色 | `-` | 20pt | 敌方立绘上方 |
| 护盾获得 | 冰蓝色 | `+` | 16pt | 己方护盾条上方 |
| 护盾格挡 | 深蓝色 | `-` | 16pt | 己方护盾条上方 |
| 会心增加 | 黄色 | `+` | 16pt | 己方立绘上方 |
| HP 回复 | 绿色 | `+` | 16pt | 己方立绘上方 |
| 充能增加 | 绿色 | `+` | 16pt | 己方充能圈上方 |
| 纳米附加伤害 | 橙色 | `-` | 14pt | 敌方立绘上方 |

### 2.2 合并窗口

同一次消除（同一波 gems_removed）产生的**同类型**跳字，在 0.3s 合并窗口内合并为一个数字，避免密集弹出。

```
场景：一次消除了 4 颗攻击宝石（ATK=6, 4消倍率=1.7）
  每颗伤害 = 6 × 1.7 = 10.2
  总伤害 = 4 × 10.2 = 40.8 → 取整 40

跳字表现：
  t=0.00  首颗宝石结算 → 敌方弹出 "-10"
  t=0.00  后续宝石结算 → 同一跳字合并更新为 "-20" → "-30" → "-40"
  t=0.30  合并窗口关闭 → 数字飘走淡出
```

### 2.3 跳字动画

| 阶段 | 时长 | 表现 |
|------|------|------|
| 弹入 | 0.15s | 从 scale 200% → 100%，opacity 0.5 → 1.0（EaseOutBack） |
| 合并期 | 0.30s | 每次数值更新时 scale 脉冲 130% → 100%（0.15s, EaseOutBack） |
| 飘走 | 0.45s | 向上飘动 30px，opacity 1 → 0，scale 1.0 → 0.8（EaseOut） |

### 2.4 多种效果同时弹出

一次消除可能包含多种类型的宝石（如攻击+防御+调整），各类型跳字**同时弹出在各自的目标位置**，互不干扰：

- 攻击跳字 → 敌方立绘
- 防御跳字 → 己方护盾条
- 会心跳字 → 己方立绘上方
- 回血跳字 → 己方立绘中部（与会心错开 Y 位置）
- 充能跳字 → 己方充能圈

---

## 三、纳米机械附加伤害

当角色持有「纳米机械」buff 时，**每颗被消除的宝石**（无论任何类型）额外造成 1 点伤害。

| 项目 | 值 |
|------|-----|
| 伤害量 | 每颗宝石 +1（固定） |
| 跳字颜色 | 橙色 |
| 跳字大小 | 14pt（比主伤害小） |
| 跳字位置 | 敌方立绘 |
| 合并规则 | 纳米伤害独立合并（不与主攻击伤害合并），显示为独立的橙色跳字 |

**示例**：一次消除 5 颗宝石且有纳米机械 buff → 额外 5 点伤害，橙色 `-5` 跳字。

---

## 四、数据架构 — Settlement（实时结算层）

### 4.1 在现有架构中的位置

```
┌──────────────────────────────────────────────────┐
│                  BattleSceneManager              │
│  (战斗流程控制器，管理 cascade loop)                │
└──────────┬───────────────────────────────────────┘
           │ gems_removed 事件
           ▼
┌──────────────────────────────────────────────────┐
│                Settlement (重构)                  │
│  职责:                                            │
│  1. 接收消除数据（哪些宝石、消除方式、倍率）         │
│  2. 立即计算结算数值                               │
│  3. 调用 CombatState.apply() 变更数值              │
│  4. CombatState 发射 combat_value_changed 事件     │
│  5. BattleAnimator 监听事件 → 弹出跳字             │
│  6. 检查战斗是否结束                               │
└──────────┬───────────────────────────────────────┘
           │
           ▼
┌──────────────────────────────────────────────────┐
│            CombatState (不变)                     │
│  (战斗数值层: HP/Shield/Critical/Charge/Buffs)    │
│  每次 apply() 自动发射 combat_value_changed 事件   │
└──────────────────────────────────────────────────┘
           │
           ▼
┌──────────────────────────────────────────────────┐
│         BattleAnimator (简化)                     │
│  监听 combat_value_changed → 弹出跳字             │
│  合并窗口(0.3s) + 飘走动画                        │
└──────────────────────────────────────────────────┘
```

### 4.2 模块职责

| 模块 | 文件 | 职责 |
|------|------|------|
| **Settlement** | `scripts/Battle/Settlement.lua` | 消除→计算→结算 的调度中枢（原 ParticleSettlement 重构） |
| **CombatState** | `scripts/Battle/CombatState.lua` | 战斗数值的唯一真相源（不变） |
| **BattleAnimator** | `scripts/Animation/BattleAnimator.lua` | 跳字特效（简化：去除粒子相关代码） |
| **BoardAnimator** | `scripts/Animation/BoardAnimator.lua` | 棋盘动画（简化：去除粒子飞行 + NanoVG 拖尾） |
| **BattleSceneManager** | `scripts/Battle/BattleSceneManager.lua` | 不变，gems_removed 事件触发结算 |

### 4.3 数据流

```lua
-- 1. BattleSceneManager 消除动画完成后发射 gems_removed
EventBus.emit("gems_removed", {
    matchedGems = { ... },
    combo = 2,
})

-- 2. Settlement 监听事件，立即逐颗结算
function Settlement:onGemsRemoved_(data)
    for gemId, info in pairs(data.matchedGems) do
        local value = self:calculateGemValue_(info.type, info.clearMethod)
        self:applyEffect_(info.type, value, info.clearMethod)
    end

    -- 纳米机械附加伤害（一次性合计）
    if self.buffSystem_ and self.buffSystem_:hasBuff("player", "nanomachine") then
        local gemCount = countGems(data.matchedGems)
        self.combatState_:applyDamage("enemy", gemCount, "nanomachine")
    end

    -- 调整宝石回调（纳米修复）
    self:fireAdjustCallback_()

    -- combo > 2 大绝充能
    if data.combo > 2 then
        self.combatState_:apply("player", "ultCharge", 1, "combo_bonus")
    end

    -- 检查战斗结束
    self:checkBattleEnd_()

    -- 通知 cascade 继续
    if not self.battleEnded_ then
        EventBus.emit("wave_settled", { combo = data.combo })
    end
end

-- 3. CombatState.apply() 内部自动发射 combat_value_changed
-- 4. BattleAnimator 监听 combat_value_changed → 弹出跳字
```

---

## 五、与 cascade 流程的集成

### 5.1 修改后的 cascade 流程

与 v0.2 相比，简化了时序控制：

```
BattleSceneManager.startCascade_()
  ↓
1. MatchSolver.findMatches() → 检测匹配
  ↓
2. 无匹配 → board_settled（cascade 结束）
  ↓
3. 有匹配 → combo++, 标记宝石
  ↓
4. request_remove_anim (消除动画)
   └── 动画完成 →
       a) gems_removed → Settlement.settle()  ← 立即结算
       b) removeMarked + applyGravity + fillEmpty
       c) request_drop_anim (下落动画)
          └── 下落完成 → 递归 startCascade_()
```

**关键简化**：
- 结算是**同步的**（在 gems_removed 回调中完成），不需要等待飞行动画
- 不需要追踪"空中粒子数量"
- `board_settled` 触发条件恢复为简单的"无匹配"
- 不再需要 `wave_settled` 事件来协调 cascade（Settlement 结算完直接继续）

### 5.2 关键变更点（相对 v0.2 粒子方案）

| v0.2 粒子方案 | v0.3 实时方案 |
|--------------|-------------|
| `gems_removed` → 粒子飞行 → 抵达结算 | `gems_removed` → 立即结算 |
| 需要追踪 `inFlightCount_` | 不需要 |
| `board_settled` 需等粒子落地 | `board_settled` = 无匹配即可 |
| BoardAnimator 包含粒子飞行 + NanoVG 拖尾 | BoardAnimator 仅有棋盘动画 |
| 结算分散在多个粒子 onArrived 回调中 | 结算集中在一个函数中同步完成 |

---

## 六、战斗结束检测

实时结算后直接检查 HP：

```lua
function Settlement:checkBattleEnd_()
    if self.battleEnded_ then return end

    local eValues = self.combatState_:getEnemy()
    if eValues.hp <= 0 then
        self.battleEnded_ = true
        EventBus.emit("battle_end", { won = true })
        return
    end

    local pValues = self.combatState_:getPlayer()
    if pValues.hp <= 0 then
        self.battleEnded_ = true
        EventBus.emit("battle_end", { won = false })
        return
    end
end
```

不再需要 v0.2 中的"空中粒子消散"逻辑。

---

## 七、事件接口汇总

### 7.1 保留事件

| 事件名 | 发射方 | 监听方 | 数据 |
|--------|-------|-------|------|
| `gems_removed` | BattleSceneManager | Settlement | `{ matchedGems, combo }` |
| `combat_value_changed` | CombatState | BattleAnimator (跳字) | `{ target, field, oldValue, newValue, source }` |
| `wave_settled` | Settlement | TurnManager | `{ combo }` |
| `battle_end` | Settlement / TurnManager | BattleSceneManager | `{ won }` |

### 7.2 废弃事件

| 事件名 | 原用途 | 废弃原因 |
|--------|-------|---------|
| `request_particle_fly` | 通知 BoardAnimator 播放粒子飞行 | 不再有粒子飞行 |
| `particle_arrived` | 粒子抵达通知 | 不再有粒子 |

---

## 八、文件结构变更

```
scripts/
├── Battle/
│   ├── BattleSceneManager.lua   # [不变]
│   ├── BattleConfig.lua         # [不变]
│   ├── Settlement.lua           # [重构] ParticleSettlement → Settlement，去除粒子调度
│   ├── CombatState.lua          # [不变]
│   ├── TurnManager.lua          # [微调] 去除 wave_settled 对粒子的依赖
│   └── BuffSystem.lua           # [不变]
│
├── Animation/
│   ├── BoardAnimator.lua        # [简化] 去除粒子飞行 + NanoVG 拖尾代码
│   └── BattleAnimator.lua       # [不变] 跳字特效已满足需求
│
└── UI/
    ├── BattleScreen.lua         # [不变]
    └── BoardView.lua            # [不变]
```

---

## 九、性能改善

| 对比项 | v0.2 粒子方案 | v0.3 实时方案 |
|--------|-------------|-------------|
| 每帧开销 | 逐帧更新所有飞行粒子位置 + NanoVG 拖尾渲染 | 无额外每帧开销 |
| NanoVG 上下文 | 需要独立的 trailNvg_ 上下文 | 不需要 |
| UI 节点数 | 大量临时粒子 Panel | 仅跳字 Label（数量少、生命周期短） |
| 代码复杂度 | ~300行粒子飞行+拖尾代码 | 结算逻辑集中在 ~150 行 |

---

## 设计决策记录

- [x] ~~粒子驱动而非即时结算~~ → **v0.3 回退为实时结算**，保留跳字特效作为视觉反馈
- [x] 跳字内容与增加的属性一一对应 — 每种数值变更生成独立跳字
- [x] 0.3s 合并窗口 — 同类型跳字合并，避免密集弹出
- [x] 纳米机械附加伤害独立跳字（橙色，与主伤害区分）
- [x] 结算同步完成，不阻塞 cascade 流程

## 已确认 (v0.3)

- [x] 跳字**不需要粒子飞行动画** — 直接在目标位置弹出即可
- [x] 跳字颜色与宝石类型对应 — 攻击白/蓝紫、防御蓝、调整黄/绿、充能绿、纳米橙
- [x] BattleAnimator 现有跳字系统已满足需求 — 无需重写，仅需接入新 Settlement
