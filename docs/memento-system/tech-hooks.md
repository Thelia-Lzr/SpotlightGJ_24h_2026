# 纪念品系统 — 技术 Hook 清单

> 版本: v0.1（初版方案讨论稿）
> 用途: 告知技术侧需要在各系统中预留哪些 Hook 点，供纪念品效果挂载

---

## 一、什么是 Hook？

Hook 是代码中预留的**回调注入点**。纪念品系统通过注册 Hook 回调来实现各种效果，而不需要修改各子系统的核心逻辑。

### 架构示意

```
┌──────────────────────────────────────────────┐
│                MementoManager                │
│  - 持有玩家当前所有纪念品                       │
│  - 注册/注销 Hook 回调                         │
│  - 纪念品增减时自动更新 Hook                    │
└──────────────┬───────────────────────────────┘
               │ 注册回调
    ┌──────────┼──────────┬──────────┬──────────┐
    ▼          ▼          ▼          ▼          ▼
 Settlement  CombatState  TurnMgr  BoardMgr  RunMgr
 (结算系统)  (战斗状态)  (回合管理) (棋盘管理) (肉鸽管理)
```

### Hook 调用约定

```lua
-- 技术侧在关键节点调用 Hook：
MementoManager:fireHook("on_gem_cleared", {
    gemType = "attack",
    clearMethod = "match4",
    count = 4,
    combo = currentCombo,
})

-- 纪念品效果以回调形式挂载：
-- （由 MementoManager 在装备纪念品时自动注册）
function flameMark_onGemCleared(context)
    if context.gemType == "attack" then
        -- 额外造成 1 点灼烧伤害
        combatState:applyDamage(1, "burn")
    end
end
```

---

## 二、Hook 分类总览

| 类别 | Hook 数量 | 涉及系统 |
|------|----------|---------|
| 宝石消除类 | 5 | Settlement, BoardManager |
| 战斗回合类 | 4 | TurnManager |
| 伤害与防御类 | 5 | CombatState, Settlement |
| 技能类 | 5 | TurnManager, Character |
| Buff 类 | 3 | BuffSystem |
| 棋盘状态类 | 6 | BoardManager, BattleSceneManager, SpecialGem |
| 肉鸽进程类 | 6 | RunManager |
| 数值修正类 | 3 | Settlement, CombatState |

---

## 三、详细 Hook 定义

### 3.1 宝石消除类

这些 Hook 在宝石被消除的不同阶段触发。

#### `on_gem_cleared`

**触发时机**: 每颗宝石被消除时（逐颗触发）

**调用位置**: `Settlement.lua` — 结算每颗宝石效果时

```lua
--- @class GemClearedContext
--- @field gemType string        -- "attack"|"defense"|"adjust"|"charge"|"counter"
--- @field clearMethod string    -- "match3"|"match4"|"match5"|"indirect"
--- @field position Vector2      -- 宝石在棋盘上的位置 {row, col}
--- @field isSpecial boolean     -- 是否为特殊宝石（条纹/炸弹/彩虹）
--- @field combo number          -- 当前 combo 数

fireHook("on_gem_cleared", context)
```

**使用此 Hook 的纪念品**: 烈焰印记、纳米种子、调整回声、血之契约、反制大师

---

#### `on_gems_settled`

**触发时机**: 一组消除完全结算后（一次 match 的所有宝石处理完毕）

**调用位置**: `Settlement.lua` — 一组消除结算完成后

```lua
--- @class GemsSettledContext
--- @field gemType string        -- 该组宝石的类型
--- @field count number          -- 消除的宝石数量
--- @field clearMethod string    -- 消除方式
--- @field totalDamage number    -- 本组造成的总伤害（攻击宝石）
--- @field totalShield number    -- 本组生成的总护盾（防御宝石）
--- @field combo number          -- 当前 combo 数

fireHook("on_gems_settled", context)
```

**使用此 Hook 的纪念品**: 先手之刃、破甲之牙、铁壁堡垒、狂战士之魂、一发入魂

---

#### `on_gem_cleared_counter`

**触发时机**: 每颗宝石消除后更新全局计数器，达到阈值时触发

**调用位置**: `Settlement.lua` — 宝石消除计数

```lua
--- @class GemCounterContext
--- @field totalCleared number   -- 本场战斗累计消除的宝石总数
--- @field threshold number      -- 达到的阈值（如 10, 20, 30...）

fireHook("on_gem_cleared_counter", context)
```

**使用此 Hook 的纪念品**: 宝石熔炉

---

#### `on_combo`

**触发时机**: 每次 combo 发生时

**调用位置**: `BattleSceneManager.lua` — combo 计数更新后

```lua
--- @class ComboContext
--- @field comboCount number     -- 当前 combo 次数（从 1 开始）
--- @field gemsInCombo number    -- 本次 combo 消除的宝石数

fireHook("on_combo", context)
```

**使用此 Hook 的纪念品**: 连锁之环、连击挂饰、潮汐之力、永恒潮汐、连锁之王

---

#### `on_cascade_complete`

**触发时机**: 一次操作的所有连锁结束，棋盘稳定

**调用位置**: `BattleSceneManager.lua` — 级联循环结束

```lua
--- @class CascadeCompleteContext
--- @field totalCombos number    -- 本次操作的总 combo 数
--- @field totalCleared number   -- 本次操作消除的总宝石数
--- @field totalDamage number    -- 本次操作造成的总伤害

fireHook("on_cascade_complete", context)
```

**使用此 Hook 的纪念品**: （预留，未来可能需要）

---

### 3.2 战斗回合类

#### `on_turn_start`

**触发时机**: 玩家回合开始时（敌人回合结束后）

**调用位置**: `TurnManager.lua` — 切换到玩家回合时

```lua
--- @class TurnStartContext
--- @field turnNumber number     -- 当前回合数（从 1 开始）
--- @field playerHP number       -- 玩家当前 HP
--- @field playerMaxHP number    -- 玩家最大 HP
--- @field enemyHP number        -- 敌人当前 HP

fireHook("on_turn_start", context)
```

**使用此 Hook 的纪念品**: 铁皮肤、血之契约（扣血）

---

#### `on_turn_end`

**触发时机**: 玩家操作结束、即将进入敌人回合前

**调用位置**: `TurnManager.lua` — 玩家回合结束时

```lua
--- @class TurnEndContext
--- @field turnNumber number
--- @field playerHP number
--- @field shield number         -- 当前护盾值

fireHook("on_turn_end", context)
```

**使用此 Hook 的纪念品**: 回生之种、蓄力水晶

---

#### `on_enemy_turn_start`

**触发时机**: 敌人回合开始时

**调用位置**: `TurnManager.lua`

```lua
--- @class EnemyTurnContext
--- @field enemyName string
--- @field enemyHP number
--- @field skillCharges table    -- 各技能当前充能值

fireHook("on_enemy_turn_start", context)
```

**使用此 Hook 的纪念品**: （预留）

---

#### `on_enemy_turn_end`

**触发时机**: 敌人回合结束后

**调用位置**: `TurnManager.lua`

```lua
fireHook("on_enemy_turn_end", context)  -- 同 EnemyTurnContext
```

**使用此 Hook 的纪念品**: （预留）

---

### 3.3 伤害与防御类

#### `on_player_take_damage`

**触发时机**: 玩家实际受到伤害后（护盾吸收后的剩余伤害）

**调用位置**: `CombatState.lua` — `applyDamage()` 中

```lua
--- @class PlayerDamageContext
--- @field rawDamage number      -- 原始伤害（护盾吸收前）
--- @field actualDamage number   -- 实际伤害（护盾吸收后）
--- @field shieldAbsorbed number -- 护盾吸收的量
--- @field source string         -- "enemy_attack"|"enemy_skill"|"poison"|"burn"
--- @field currentHP number      -- 受伤后的 HP

fireHook("on_player_take_damage", context)
```

**使用此 Hook 的纪念品**: 厚皮、痛苦燃料、荆棘领域

---

#### `on_player_deal_damage`

**触发时机**: 玩家对敌人造成伤害后

**调用位置**: `CombatState.lua` — 敌人扣血后

```lua
--- @class PlayerDealDamageContext
--- @field damage number         -- 造成的伤害值
--- @field source string         -- "gem"|"skill"|"ultimate"|"burn"|"nano"|"special_gem"
--- @field isTrueDamage boolean  -- 是否为真实伤害（无视护盾）

fireHook("on_player_deal_damage", context)
```

**使用此 Hook 的纪念品**: （预留，可做"吸血"等效果）

---

#### `on_shield_generated`

**触发时机**: 护盾值增加时

**调用位置**: `CombatState.lua` — 护盾生成后

```lua
--- @class ShieldGenContext
--- @field amount number         -- 生成的护盾量
--- @field currentShield number  -- 生成后的总护盾
--- @field overflow number       -- 溢出量（如果有上限的话）

fireHook("on_shield_generated", context)
```

**使用此 Hook 的纪念品**: 护盾溢出、铁壁堡垒、狂战士之魂（阻止）

---

#### `on_shield_absorb`

**触发时机**: 护盾吸收伤害时

**调用位置**: `CombatState.lua` — 护盾减少时

```lua
--- @class ShieldAbsorbContext
--- @field absorbed number       -- 吸收的伤害量
--- @field remainingShield number -- 吸收后剩余护盾
--- @field broken boolean        -- 护盾是否被击碎（降为 0）

fireHook("on_shield_absorb", context)
```

**使用此 Hook 的纪念品**: 反射护盾

---

#### `on_debuff_damage`

**触发时机**: debuff（中毒/灼烧等）造成伤害时

**调用位置**: `BuffSystem.lua` — debuff tick 结算时

```lua
--- @class DebuffDamageContext
--- @field debuffType string     -- "poison"|"burn"|...
--- @field rawDamage number      -- 原始伤害
--- @field stacks number         -- 当前层数

--- @return number|nil           -- 返回修正后的伤害值，nil 表示不修正
fireHook("on_debuff_damage", context)
```

**使用此 Hook 的纪念品**: 毒抗药剂

---

### 3.4 技能类

#### `on_adjust_skill_trigger`

**触发时机**: 调整技能触发时（消除调整宝石后）

**调用位置**: `Settlement.lua` — 调用角色 `onAdjustGemCleared()` 时

```lua
--- @class AdjustSkillContext
--- @field sum number            -- floor(消除数 × 倍率)
--- @field healAmount number     -- 即将回复的 HP
--- @field nanoLayers number     -- 即将获得的纳米机械层数

--- @return table|nil            -- 可返回修正值 { healAmount=X, nanoLayers=Y }
fireHook("on_adjust_skill_trigger", context)
```

**使用此 Hook 的纪念品**: 生机涌动

---

#### `on_battle_skill_activate`

**触发时机**: 战技释放时

**调用位置**: `TurnManager.lua` — 战技执行前

```lua
--- @class BattleSkillContext
--- @field skillName string      -- 技能名称
--- @field criticalValue number  -- 当前会心值

fireHook("on_battle_skill_activate", context)
```

**使用此 Hook 的纪念品**: 起爆器

---

#### `on_battle_skill_settle`

**触发时机**: 战技效果结算完毕后

**调用位置**: `TurnManager.lua` — 战技引爆/效果处理完成后

```lua
--- @class BattleSkillSettleContext
--- @field gemsAffected number   -- 被波及的宝石数
--- @field specialGemsTriggered number -- 触发的特殊宝石数
--- @field totalDamage number    -- 总伤害

fireHook("on_battle_skill_settle", context)
```

**使用此 Hook 的纪念品**: 引爆核心

---

#### `on_ultimate_activate`

**触发时机**: 大绝释放时

**调用位置**: `TurnManager.lua` — 大绝执行前

```lua
--- @class UltimateContext
--- @field nanoLayers number     -- 消耗的纳米机械层数
--- @field trueDamage number     -- 即将造成的真实伤害
--- @field destroyCount number   -- 即将破坏的宝石数

--- @return table|nil            -- 可返回修正值 { destroyCount=X }
fireHook("on_ultimate_activate", context)
```

**使用此 Hook 的纪念品**: 级联回声

---

#### `on_critical_change`

**触发时机**: 会心值发生变化时

**调用位置**: `CombatState.lua` — 会心值更新后

```lua
--- @class CriticalChangeContext
--- @field oldValue number
--- @field newValue number
--- @field crossedThreshold number|nil  -- 是否跨越了某个阈值（25/50/100）

fireHook("on_critical_change", context)
```

**使用此 Hook 的纪念品**: （预留，可做"会心值达到 X 时触发效果"）

---

### 3.5 Buff 类

#### `on_nano_decay`

**触发时机**: 纳米机械回合结束衰减时（衰减前调用）

**调用位置**: `BuffSystem.lua` — 回合结束处理 buff 衰减

```lua
--- @class NanoDecayContext
--- @field currentLayers number  -- 当前层数
--- @field decayAmount number    -- 即将衰减的层数（默认 1）

--- @return table|nil            -- 返回 { skip=true } 跳过衰减，或 { decayAmount=X } 修改衰减量
fireHook("on_nano_decay", context)
```

**使用此 Hook 的纪念品**: 缓释胶囊、纳米永动

---

#### `on_nano_damage_calc`

**触发时机**: 纳米机械附加伤害计算时（每颗宝石消除时）

**调用位置**: `Settlement.lua` — 计算纳米机械附加伤害

```lua
--- @class NanoDamageContext
--- @field baseDamage number     -- 基础附加伤害（默认 1）
--- @field layers number         -- 当前纳米机械层数

--- @return number|nil           -- 返回修正后的每颗附加伤害值
fireHook("on_nano_damage_calc", context)
```

**使用此 Hook 的纪念品**: 纳米增幅器

---

#### `on_buff_applied`

**触发时机**: 任何 buff/debuff 被施加时

**调用位置**: `BuffSystem.lua`

```lua
--- @class BuffAppliedContext
--- @field buffType string       -- "nanomachine"|"poison"|"burn"|...
--- @field stacks number         -- 施加的层数
--- @field target string         -- "player"|"enemy"

fireHook("on_buff_applied", context)
```

**使用此 Hook 的纪念品**: （预留）

---

### 3.6 棋盘状态类

#### `on_special_gem_create`

**触发时机**: 特殊宝石（条纹/炸弹/彩虹）生成时

**调用位置**: `BattleSceneManager.lua` — 检测到 4 消/5 消/L 形/T 形后

```lua
--- @class SpecialGemCreateContext
--- @field specialType string    -- "stripe"|"bomb"|"rainbow"
--- @field sourceMatch string    -- "match4"|"match5"|"L"|"T"
--- @field position Vector2
--- @field gemType string        -- 原宝石类型

--- @return table|nil            -- 返回 { specialType="bomb" } 可修改生成的特殊宝石类型
fireHook("on_special_gem_create", context)
```

**使用此 Hook 的纪念品**: 宝石打磨器

---

#### `on_special_gem_triggered`

**触发时机**: 特殊宝石效果触发时

**调用位置**: `SpecialGem.lua` — 特殊宝石效果计算时

```lua
--- @class SpecialGemTriggerContext
--- @field specialType string    -- "stripe"|"bomb"|"rainbow"
--- @field affectedCount number  -- 波及的宝石数量
--- @field isChained boolean     -- 是否由另一个特殊宝石引发

fireHook("on_special_gem_triggered", context)
```

**使用此 Hook 的纪念品**: 宝石之眼、棱镜核心、硝化甘油、最终棱镜

---

#### `on_bomb_range_calc` 🌈 传说级

**触发时机**: 炸弹宝石计算爆炸范围时（效果执行前）

**调用位置**: `SpecialGem.lua` — 炸弹宝石效果计算入口

```lua
--- @class BombRangeContext
--- @field baseRange number      -- 基础范围半径（默认 1，即 3×3）
--- @field position Vector2      -- 炸弹所在位置
--- @field isChained boolean     -- 是否由连锁触发

--- @return table|nil            -- 返回 { range=2 } 将范围改为 5×5
---                              -- 范围公式: (2*range+1) × (2*range+1)
---                              -- range=1 → 3×3, range=2 → 5×5
fireHook("on_bomb_range_calc", context)
```

**使用此 Hook 的纪念品**: 硝化甘油

**实现要点**:
- 修改 `SpecialGem.lua` 中炸弹效果的范围参数，从硬编码改为先查询 Hook
- **特效同步**: 爆炸粒子扩散半径需跟随 range 缩放（`range/baseRange` 倍），屏幕震动幅度相应加大
- **边界处理**: 5×5 在 7×7 棋盘边角会超出边界，需 clamp 到棋盘范围内
- **音效**: range ≥ 2 时切换为更厚重的爆炸音效（低频加重）

---

#### `on_stripe_range_calc` 🌈 传说级

**触发时机**: 条纹宝石计算清除范围时（效果执行前）

**调用位置**: `SpecialGem.lua` — 条纹宝石效果计算入口

```lua
--- @class StripeRangeContext
--- @field baseLines number      -- 基础行/列数（默认 1）
--- @field direction string      -- "horizontal"|"vertical"
--- @field position Vector2      -- 条纹宝石所在位置
--- @field isChained boolean     -- 是否由连锁触发

--- @return table|nil            -- 返回 { lines=3 } 将清除范围改为 3 行/列
---                              -- lines=1 → 清 1 行/列, lines=3 → 清 3 行/列
---                              -- 清除的行/列以宝石所在行/列为中心向两侧扩展
fireHook("on_stripe_range_calc", context)
```

**使用此 Hook 的纪念品**: 最终棱镜

**实现要点**:
- 修改 `SpecialGem.lua` 中条纹效果的行/列遍历，从单行改为查询 Hook 后按 lines 数遍历
- **行/列计算**: 以宝石所在行/列为中心，向两侧各扩展 `floor((lines-1)/2)` 行/列
  - 例：宝石在第 4 行，lines=3 → 清除第 3、4、5 行
  - 边界 clamp：第 1 行的宝石 lines=3 → 清除第 1、2 行（不越界）
- **特效同步**: 单线激光变为三线平行激光
  - 中央线：原始亮度 100%
  - 两侧线：亮度 70%，略细
  - 三线同时发射，间距等于格子尺寸
- **音效**: lines ≥ 3 时切换为多重激光音效（叠加回响）

---

#### `on_special_chain`

**触发时机**: 特殊宝石引发了另一个特殊宝石时（连锁反应）

**调用位置**: `SpecialGem.lua` — 检测到特殊宝石链式触发

```lua
--- @class SpecialChainContext
--- @field sourceType string     -- 触发源的特殊类型
--- @field targetType string     -- 被触发的特殊类型
--- @field chainDepth number     -- 连锁深度（第几层连锁）

fireHook("on_special_chain", context)
```

**使用此 Hook 的纪念品**: 连锁增幅

---

#### `on_board_fill`

**触发时机**: 棋盘空位被新宝石填充后

**调用位置**: `BattleSceneManager.lua` — 重力下落 + 填充完成后

```lua
--- @class BoardFillContext
--- @field filledCount number    -- 本次填充的新宝石数
--- @field newGems table         -- 新宝石列表 [{type, position}]

fireHook("on_board_fill", context)
```

**使用此 Hook 的纪念品**: 调整回声、重力之井

---

### 3.7 肉鸽进程类

#### `on_battle_start`

**触发时机**: 每场战斗开始时（棋盘初始化完成、第一回合前）

**调用位置**: `TurnManager.lua` 或 `RunManager.lua` — 战斗初始化

```lua
--- @class BattleStartContext
--- @field enemyName string
--- @field enemyType string      -- "normal"|"elite"|"boss"
--- @field chapter number        -- 当前章节
--- @field playerStats table     -- { HP, maxHP, ATK, MAG, DEF, FOCUS }

fireHook("on_battle_start", context)
```

**用途**: 属性加成类纪念品在此生效（修改 playerStats），战斗初始效果在此触发。

**使用此 Hook 的纪念品**: 所有 stat_boost 类、迅捷之靴、玻璃大炮、弱点扫描、一发入魂（重置首次标记）

---

#### `on_battle_victory`

**触发时机**: 战斗胜利时

**调用位置**: `TurnManager.lua` — 敌人 HP 归零

```lua
--- @class BattleVictoryContext
--- @field enemyName string
--- @field enemyType string
--- @field turnsUsed number      -- 战斗用了多少回合
--- @field remainingHP number    -- 剩余 HP
--- @field maxCombo number       -- 本场最大 combo

fireHook("on_battle_victory", context)
```

**使用此 Hook 的纪念品**: 幸运硬币

---

#### `on_enemy_killed`

**触发时机**: 敌人被击败时（与 on_battle_victory 的区别：未来可能有多敌人战斗）

**调用位置**: `CombatState.lua`

```lua
--- @class EnemyKilledContext
--- @field enemyName string
--- @field enemyType string
--- @field overkillDamage number -- 溢出伤害

fireHook("on_enemy_killed", context)
```

**使用此 Hook 的纪念品**: 生命汲取、奖杯猎人

---

#### `on_shop_enter`

**触发时机**: 进入商店事件时

**调用位置**: `RunManager.lua`

```lua
--- @class ShopContext
--- @field items table           -- 商品列表
--- @field playerCoins number    -- 玩家当前金币

--- @return table|nil            -- 返回 { priceMultiplier=0.8 } 修改价格
fireHook("on_shop_enter", context)
```

**使用此 Hook 的纪念品**: 旅商信物、商人印记

---

#### `on_rest_event`

**触发时机**: 休息事件结算时

**调用位置**: `RunManager.lua`

```lua
--- @class RestContext
--- @field baseHeal number       -- 基础回复量

--- @return table|nil            -- 返回 { healMultiplier=1.5 } 修改回复
fireHook("on_rest_event", context)
```

**使用此 Hook 的纪念品**: 温泉石

---

#### `on_chapter_clear`

**触发时机**: Boss 战胜利、章节通过时

**调用位置**: `RunManager.lua`

```lua
--- @class ChapterClearContext
--- @field chapter number
--- @field totalBattles number
--- @field totalDamageDealt number

fireHook("on_chapter_clear", context)
```

**使用此 Hook 的纪念品**: 章节基石

---

### 3.8 数值修正类（拦截 Hook）

这些 Hook 的特殊之处在于：回调可以**返回修正值**，影响最终结算。

#### `on_gem_multiplier_calc`

**触发时机**: 计算宝石消除倍率时

**调用位置**: `Settlement.lua` — 计算每颗宝石的最终倍率

```lua
--- @class MultiplierCalcContext
--- @field baseMultiplier number -- 基础倍率（1.0/1.7/2.5/0.6）
--- @field gemType string
--- @field clearMethod string
--- @field combo number

--- @return number|nil           -- 返回最终倍率，nil 表示不修正
fireHook("on_gem_multiplier_calc", context)
```

**使用此 Hook 的纪念品**: 纳米共振、潮汐之力、赌徒骰子

---

#### `on_damage_calc`

**触发时机**: 最终伤害计算时（所有加成汇总后）

**调用位置**: `Settlement.lua` — 伤害应用前

```lua
--- @class DamageCalcContext
--- @field rawDamage number      -- 汇总后的原始伤害
--- @field source string         -- 伤害来源
--- @field playerHP number
--- @field playerMaxHP number

--- @return number|nil           -- 返回修正后的伤害值
fireHook("on_damage_calc", context)
```

**使用此 Hook 的纪念品**: 狂战士之魂、一发入魂（后续减益）

---

#### `on_heal_calc`

**触发时机**: 治疗量计算时

**调用位置**: `CombatState.lua` — HP 回复前

```lua
--- @class HealCalcContext
--- @field baseHeal number       -- 基础回复量
--- @field source string         -- "adjust"|"turn_end"|"kill"|"rest"
--- @field currentHP number
--- @field maxHP number

--- @return number|nil           -- 返回修正后的回复量
fireHook("on_heal_calc", context)
```

**使用此 Hook 的纪念品**: 生机涌动

---

## 四、Hook 优先级与冲突处理

### 执行顺序

当多个纪念品注册了同一个 Hook 时，按以下顺序执行：

1. **普通品质** 先执行（基础加成先算）
2. **稀有品质** 中间执行
3. **史诗品质** 最后执行（可以覆盖前面的结果）
4. 同品质内按装备顺序（纪念品栏位从左到右）

### 修正类 Hook 的冲突

对于可返回修正值的 Hook（`on_gem_multiplier_calc` 等）：

- 多个纪念品的修正**依次叠加**（链式处理）
- 前一个回调的返回值作为下一个回调的输入
- 例：基础倍率 1.0 → 纳米共振 +0.3 → 赌徒骰子 ×2 = (1.0 + 0.3) × 2 = 2.6

### 阻止类 Hook

某些纪念品需要**阻止**默认行为（如「狂战士之魂」阻止护盾生成）：

```lua
-- 回调返回 { block = true } 阻止默认行为
function berserkerSoul_onShieldGenerated(context)
    return { block = true }  -- 阻止护盾生成
end
```

---

## 五、实现建议

### MementoManager 核心接口

```lua
local MementoManager = {}

--- 注册 Hook 回调
--- @param hookName string
--- @param mementoId string
--- @param callback function
--- @param priority number       -- 品质对应优先级
function MementoManager:registerHook(hookName, mementoId, callback, priority) end

--- 注销 Hook 回调（丢弃纪念品时）
--- @param mementoId string
function MementoManager:unregisterAll(mementoId) end

--- 触发 Hook（各系统调用）
--- @param hookName string
--- @param context table
--- @return table|nil            -- 汇总的修正结果
function MementoManager:fireHook(hookName, context) end

--- 装备纪念品（自动注册所有 Hook）
--- @param mementoData table     -- MementoData.POOL 中的纪念品数据
function MementoManager:equip(mementoData) end

--- 卸下纪念品（自动注销所有 Hook）
--- @param mementoId string
function MementoManager:unequip(mementoId) end
```

### 纪念品数据扩展

在 `MementoData.lua` 中，每个纪念品需要新增 `hooks` 字段：

```lua
{
    id       = "flame_mark",
    name     = "烈焰印记",
    desc     = "攻击宝石消除时额外造成 1 点灼烧伤害",
    icon     = "...",
    rarity   = "uncommon",
    category = "gem_effect",
    effect   = { type = "gem_bonus_damage", gemType = "attack", value = 1 },

    -- 新增：Hook 注册信息
    hooks = {
        {
            name = "on_gem_cleared",
            handler = function(context, mementoData)
                if context.gemType == "attack" then
                    -- 额外造成 1 点灼烧伤害
                    CombatState:applyDamage(mementoData.effect.value, "burn")
                end
            end,
        },
    },
}
```

---

## 六、各系统需要预留 Hook 的位置速查

| 系统文件 | 需要添加的 Hook 调用 | 优先级 |
|---------|---------------------|--------|
| **Settlement.lua** | `on_gem_cleared`, `on_gems_settled`, `on_gem_cleared_counter`, `on_gem_multiplier_calc`, `on_damage_calc`, `on_nano_damage_calc`, `on_adjust_skill_trigger` | 🔴 高 |
| **CombatState.lua** | `on_player_take_damage`, `on_player_deal_damage`, `on_shield_generated`, `on_shield_absorb`, `on_enemy_killed`, `on_critical_change`, `on_heal_calc` | 🔴 高 |
| **TurnManager.lua** | `on_turn_start`, `on_turn_end`, `on_enemy_turn_start`, `on_enemy_turn_end`, `on_battle_start`, `on_battle_victory`, `on_battle_skill_activate`, `on_battle_skill_settle`, `on_ultimate_activate` | 🔴 高 |
| **BuffSystem.lua** | `on_nano_decay`, `on_debuff_damage`, `on_buff_applied` | 🟡 中 |
| **BattleSceneManager.lua** | `on_combo`, `on_cascade_complete`, `on_board_fill`, `on_special_gem_create` | 🟡 中 |
| **SpecialGem.lua** | `on_special_gem_triggered`, `on_bomb_range_calc` 🌈, `on_stripe_range_calc` 🌈, `on_special_chain` | 🟡 中 |
| **RunManager.lua** | `on_shop_enter`, `on_rest_event`, `on_chapter_clear` | 🟢 低（肉鸽框架完善时添加） |

---

## 七、测试清单

每实现一个 Hook 后，用以下方式验证：

- [ ] 创建一个测试纪念品，注册该 Hook
- [ ] 触发对应游戏行为，确认回调被调用
- [ ] 确认 context 中所有字段值正确
- [ ] 确认修正类 Hook 的返回值能正确影响结算
- [ ] 确认阻止类 Hook 能正确阻止默认行为
- [ ] 装备/卸下纪念品后，确认 Hook 正确注册/注销
- [ ] 多个纪念品注册同一 Hook 时，确认优先级和叠加逻辑
