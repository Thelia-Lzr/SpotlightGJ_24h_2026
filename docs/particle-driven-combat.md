# 粒子驱动战斗结算 — 架构设计

> 版本: v0.2
> 依赖: game-design.md v0.2, animation-design.md v0.1, character-design/attributes.md v0.2

---

## 核心思想

**宝石消除不直接改变战斗数值。**

每颗宝石碎裂后，生成一组与宝石颜色相近的动效粒子，这些粒子沿弧线飞向其作用的对应战斗 UI 元素。**粒子抵达目标的瞬间，才触发对应的数值变更**。

这一设计将「消除」与「结算」在时间上解耦：

```
传统方案:
  宝石消除 → 立即计算伤害/护盾/充能 → 播放 UI 动画

粒子驱动方案:
  宝石消除 → 生成粒子 → 粒子弧线飞行 → 抵达目标 → 触发数值变更 + UI 反馈
```

**玩家感知到的因果链**: 宝石碎了 → 能量粒子飞出去 → 砸到敌人/充入自己的能量条 → 数字跳动。整个战斗过程具有**可视化的因果关系**，而非"数字凭空变化"。

---

## 一、粒子飞行总览

### 1.1 五种宝石 → 五种粒子 → 五个目标

| 宝石类型 | 粒子颜色 | 飞行目标 | 抵达后触发的效果 |
|---------|---------|---------|----------------|
| 攻击宝石（剑/法杖） | 橙红色（物理）/ 蓝紫色（魔法） | 敌方立绘 | 造成伤害，敌方受击反馈 |
| 防御宝石（盾） | 冰蓝色 | 己方护盾条 | 增加护盾值 |
| 调整宝石（准镜） | 青绿色 | 己方会心条 + 己方立绘 | 增加会心值 + 触发纳米修复（回血 + buff） |
| 充能宝石（角色专属） | 金色 | 己方战技充能圆圈 | 增加战技充能 |
| 反制宝石（敌方专属） | 暗紫色 | 敌方立绘 | 施加负面效果 |

### 1.2 粒子飞行的视觉规范

每颗被消除的宝石产生一组粒子（不是一颗），数量由消除方式决定：

| 消除方式 | 粒子数 | 粒子大小 | 设计意图 |
|---------|-------|---------|---------|
| 3 消 (x1.0) | 3~4 颗 | 6~8px | 基础反馈，轻量 |
| 4 消 (x1.7) | 5~6 颗 | 8~10px | 明显更多，体现高倍率 |
| 5 消 (x2.5) | 7~8 颗 | 10~12px | 粒子群密集，视觉冲击 |
| 间接破坏 (x0.6) | 2 颗 | 5~6px | 弱反馈，暗示低收益 |

> 粒子数仅为视觉表现，不影响结算。一组粒子作为整体携带一颗宝石的完整数值。

### 1.3 同色拖尾

每颗飞行中的粒子身后拖出一条**与粒子同色的半透明尾迹**，增强速度感和视觉辨识度。

| 参数 | 值 | 说明 |
|------|-----|------|
| 尾迹长度 | 粒子直径的 3~4 倍 | 3 消粒子(8px)尾迹约 24~32px |
| 尾迹宽度 | 从粒子直径渐缩至 0 | 锥形，头粗尾尖 |
| 尾迹颜色 | 与粒子主色相同 | 保持类型辨识度 |
| 尾迹透明度 | 头部 opacity 0.6 → 尾端 0 | 渐隐消散 |
| 更新方式 | 每帧记录粒子位置，保留最近 4~5 帧位置 | 用历史位置序列绘制拖尾 |
| 飞行末端 | 接近目标时尾迹缩短（最后 20% 路程内渐缩至 0） | 抵达时干净收束，不残留 |

**各类型粒子的拖尾风格**:

| 宝石类型 | 拖尾风格 |
|---------|---------|
| 攻击（物理） | 橙红色尾焰，边缘略带火星散点 |
| 攻击（魔法） | 蓝紫色光迹，带微弱的螺旋扭转 |
| 防御 | 冰蓝色晶体尾迹，边缘有棱角感（非圆滑） |
| 调整 | 青绿色数据流尾迹，带细微的断续节奏（如数字脉冲） |
| 充能 | 金色光线尾迹，平滑流畅，略带暖光溢出 |
| 反制 | 暗紫色雾状尾迹，边缘弥散模糊，带腐蚀质感 |
| 纳米附加 | 橙色电流尾迹，极短（粒子直径的 2 倍），闪烁 |

---

## 二、粒子飞行详细设计

### 2.1 攻击粒子 → 敌方立绘

**出发**: 宝石碎裂位置（棋盘内）

**飞行路径**: 抛物线弧线，从棋盘飞向右栏敌方立绘中心。弧线顶部在棋盘与敌方之间的上方 40~60px 处。

**飞行时长**: 0.35s

**视觉表现**:
- 物理攻击（剑）: 橙红色粒子群，拖着短小的橙色尾焰，如火星飞溅
- 魔法攻击（法杖）: 蓝紫色粒子群，带环绕旋转的微光轨迹，如魔力弹

**抵达效果**:
- 粒子撞入敌方立绘，产生同色小爆裂（径向扩散，0.1s 淡出）
- 触发伤害数值变更: `damage = ATK_or_MAG x 消除倍率`
- 伤害数字从敌方头顶弹出（同 animation-design.md §3.1）
- 敌方立绘受击反馈（抖动 + 闪红）
- 敌方血条同步缩短

**同一次消除的多颗攻击宝石**: 粒子群依次出发（间隔 0.04s），到达后伤害数字**累加合并显示**。具体地，第一颗粒子抵达时显示该颗伤害，后续粒子在 0.3s 窗口内抵达的伤害叠加到同一个数字上（数字跳动更新），而非弹出多个独立数字。

### 2.2 防御粒子 → 己方护盾条

**出发**: 宝石碎裂位置

**飞行路径**: 向左飞出的弧线，飞向左栏的护盾条末端（蓝色条的右端）。弧线下凹，模拟能量汇入。

**飞行时长**: 0.3s

**视觉表现**:
- 冰蓝色粒子群，带菱形晶体感，飞行时微微闪烁
- 尾迹为淡蓝色半透明拖影

**抵达效果**:
- 粒子融入护盾条末端，产生蓝色涟漪扩散
- 触发护盾数值变更: `shield += DEF x 消除倍率`
- 护盾条向右生长，生长部分高亮闪烁
- 护盾数字（+N）以蓝色从护盾条上方弹出

### 2.3 调整粒子 → 己方会心条 + 己方立绘（分流）

调整宝石的效果有两个目标：会心增加 + 纳米修复（回血 + buff）。粒子在出发后**分流为两组**。

**出发**: 宝石碎裂位置，生成一组粒子

**分流时机**: 飞行 30% 路程后（约 0.1s），粒子群在空中分裂为两支

**分支 A — 会心粒子（约 40% 粒子量）→ 会心条**:
- 颜色: 亮青色，带锐利棱角感
- 路径: 弧线飞向左栏的会心菱形指示器
- 飞行时长: 0.3s（分流后）
- 抵达效果:
  - 粒子融入当前进度菱形，菱形闪烁脉冲
  - 触发会心数值变更: `critical += FOCUS`（每颗宝石 +1.2）
  - 会心数字跳动更新
  - 若跨越阈值（25/50/100），对应菱形从灰色变高亮金色 + 光环扩散

**分支 B — 修复粒子（约 60% 粒子量）→ 己方立绘**:
- 颜色: 青绿色，带数据流/电路感
- 路径: 弧线飞向左栏角色立绘中心
- 飞行时长: 0.35s（分流后）
- 抵达效果:
  - 粒子汇入角色立绘，立绘表面浮现淡蓝电路纹路，闪烁后淡出
  - 触发 HP 回复: `heal = <sum>`（sum = floor(消除数 x 倍率)）
  - 绿色 +N 数字从角色头顶弹出
  - 血条回复段以亮绿色填充
  - 触发纳米机械 buff: 获得 `max(0, <sum> - 2)` 层
  - 角色脚下纳米机械指示器层数跳动更新

### 2.4 充能粒子 → 己方战技充能圆圈

**出发**: 宝石碎裂位置

**飞行路径**: 弧线飞向左栏下方的战技充能圆圈。弧线带轻微螺旋，模拟能量被「吸入」圆圈。

**飞行时长**: 0.3s

**视觉表现**:
- 金色粒子群，带温暖光芒，飞行时逐渐被圆圈「吸引」（末端加速）
- 尾迹为金色光线

**抵达效果**:
- 粒子沿圆圈切线方向融入弧线，弧线段向前推进
- 触发充能变更: `battle_charge += 1`（每颗宝石 +1）
- 充能数字跳动更新
- 若充满: 圆圈闭合 + 金色光晕扩散 + 进入脉冲状态

### 2.5 反制粒子 → 敌方立绘

**出发**: 宝石碎裂位置

**飞行路径**: 弧线飞向右栏敌方立绘，与攻击粒子路径相似但色调不同。

**飞行时长**: 0.35s

**视觉表现**:
- 暗紫色粒子群，带腐蚀/毒雾质感，飞行路径上留下短暂的暗色残影
- 区别于攻击粒子的「锐利打击感」，反制粒子更「阴沉渗透」

**抵达效果**:
- 粒子渗入敌方立绘，敌方立绘短暂变为对应负面效果色调（中毒=绿、虚弱=灰等）
- 触发负面效果（因敌而异，由 `counter_effect` 定义）
- 敌方立绘下方出现 debuff 图标

---

## 三、纳米机械的额外粒子

当角色持有「纳米机械」buff 时，**每一颗被消除的宝石**（无论任何类型）在产生其正常粒子之外，**额外产生 1 颗微型橙色粒子**飞向敌方立绘。

| 项目 | 值 |
|------|-----|
| 粒子颜色 | 橙色，微型（4px），带电流尾迹 |
| 飞行路径 | 与攻击粒子类似但更快更小 |
| 飞行时长 | 0.25s（比普通攻击粒子更快，体现「附加」感） |
| 抵达效果 | 敌方立绘表面闪烁微弱橙色 + 小型橙色伤害数字（+1）独立弹出 |

**视觉区分**: 纳米机械粒子明显小于正常攻击粒子，且速度更快。玩家可直观感受到「每颗宝石都在额外刺伤敌人」。

**堆叠情况**: 若一次消除了 5 颗宝石且有 3 层纳米机械，则 5 颗微型橙色粒子飞向敌方。这些 +1 独立显示（不与主伤害合并），快速闪过，体现持续芯片伤害的感觉。

---

## 四、粒子飞行时序编排

### 4.1 单组消除的时序

```
t=0.00   宝石开始碎裂（高亮 0.08s + 缩放消失 0.2s）
t=0.15   碎裂过半时，粒子从宝石位置生成并开始飞行
         （不等碎裂完全结束，让粒子「从碎裂中迸出」）
t=0.15   粒子群出发，各颗粒子有 ±0.02s 的随机延迟（避免机械感）
t=0.50   粒子抵达目标 → 触发数值变更 + UI 反馈
t=0.50+  同组后续粒子陆续抵达（0.04s 间隔），累加数值
```

### 4.2 多组消除的时序（同一次 match 中多个 match group）

多组同时消除时，各组粒子**同时出发**（因为宝石同时碎裂），但飞向不同目标：

```
t=0.15   攻击宝石粒子 → 飞向敌方立绘
         防御宝石粒子 → 飞向己方护盾条
         调整宝石粒子 → 分流飞向会心条 + 己方立绘
         充能宝石粒子 → 飞向充能圆圈
         反制宝石粒子 → 飞向敌方立绘
         （纳米附加粒子同步出发 → 飞向敌方立绘）

t=0.45~0.55  各组粒子陆续抵达各自目标
             → 血条、护盾条、会心条、充能圈几乎同时跳动
             → 伤害/回复/充能数字同时弹出
             → 场面信息丰富但有序（因为飞向不同方向）
```

### 4.3 连锁（cascade）的时序

连锁消除中，每一波消除独立产生粒子：

```
第 1 波 combo=1: 宝石碎裂 → 粒子飞行 → 抵达
                              ↓
                 下落 + 新宝石填充（下落动画 0.18~0.35s）
                              ↓
第 2 波 combo=2: 新的匹配 → 宝石碎裂 → 粒子飞行 → 抵达
                              ↓
                 ...循环直到无匹配...
```

**关键**: 第 1 波的粒子**不需要全部抵达**才开始下一步。流程是：
1. 宝石碎裂动画完成 → 开始下落
2. 粒子在空中飞行（与下落并行）
3. 粒子抵达触发数值变更（可能在下一波碎裂期间）

这意味着连锁时，屏幕上**同时存在多波粒子**，不同波次的粒子在空中交错飞行，数值持续跳动 —— 这正是我们想要的「战斗节奏感」。

### 4.4 大绝充能的特殊时序

大绝「深渊潮汐」的充能条件是 combo > 2。判定时机为**每波消除的粒子全部抵达后**：

```
combo 1: 粒子抵达 → 不触发大绝充能
combo 2: 粒子抵达 → 不触发大绝充能
combo 3: 粒子抵达 → 大绝充能 +1
                     → 大绝充能圆圈弧线推进 + 紫色闪光
combo 4: 粒子抵达 → 大绝充能 +1
...
```

---

## 五、数据架构 — ParticleSettlement（粒子结算层）

### 5.1 在现有架构中的位置

```
┌──────────────────────────────────────────────────┐
│                  BattleSceneManager              │
│  (战斗流程控制器，管理 cascade loop)                │
└──────────┬───────────────────────────────────────┘
           │ gems_matched 事件
           ▼
┌──────────────────────────────────────────────────┐
│               ParticleSettlement (新增)           │
│  职责:                                            │
│  1. 接收消除数据（哪些宝石、消除方式、倍率）         │
│  2. 计算每颗宝石的结算数值（伤害/护盾/充能等）       │
│  3. 生成粒子飞行任务（出发点、目标、携带数值）       │
│  4. 通知 BoardAnimator 播放粒子动画               │
│  5. 粒子抵达时，通知 CombatState 变更数值          │
│  6. 追踪空中粒子数量，判断结算是否完成              │
└──────────┬───────────┬───────────────────────────┘
           │           │
           ▼           ▼
┌────────────────┐  ┌──────────────────────────────┐
│ BoardAnimator  │  │       CombatState (新增)      │
│ (粒子动画播放)  │  │  (战斗数值层: HP/Shield/      │
│                │  │   Critical/Charge/Buffs)      │
└────────────────┘  └──────────────────────────────┘
```

### 5.2 模块职责

| 模块 | 文件 | 职责 |
|------|------|------|
| **ParticleSettlement** | `scripts/Battle/ParticleSettlement.lua` | 消除→粒子→结算 的调度中枢 |
| **CombatState** | `scripts/Battle/CombatState.lua` | 战斗数值的唯一真相源（HP/护盾/会心/充能/buff） |
| **BoardAnimator** (扩展) | `scripts/Animation/BoardAnimator.lua` | 新增粒子飞行动画能力 |
| **BattleSceneManager** (修改) | `scripts/Battle/BattleSceneManager.lua` | 消除后不再直接结算，改为调用 ParticleSettlement |

### 5.3 数据流

```lua
-- 1. BattleSceneManager 检测到消除后，不直接结算，而是通知 ParticleSettlement
EventBus.emit("gems_removed", {
    matchedGems = {
        -- gemId → { type, row, col, clearMethod }
        [gem_17] = { type = "attack", row = 3, col = 5, clearMethod = "match4" },
        [gem_22] = { type = "defense", row = 3, col = 6, clearMethod = "match4" },
        ...
    },
    combo = 2,
})

-- 2. ParticleSettlement 计算每颗宝石的结算数据，生成粒子任务
local tasks = {}
for gemId, info in pairs(matchedGems) do
    local task = {
        gemId       = gemId,
        gemType     = info.type,          -- "attack" / "defense" / "adjust" / "charge" / "counter"
        clearMethod = info.clearMethod,    -- "match3" / "match4" / "match5" / "indirect"
        fromPos     = { row = info.row, col = info.col },  -- 棋盘坐标（需转为屏幕坐标）
        target      = resolveTarget(info.type),             -- 飞行目标 UI 元素标识
        value       = calculateValue(info),                 -- 携带的数值（伤害/护盾/充能等）
        multiplier  = Config.MATCH_MULTIPLIER[matchLength] or Config.INDIRECT_MULTIPLIER,
        particleVisual = resolveVisual(info.type),          -- 粒子颜色/大小/尾迹
    }
    table.insert(tasks, task)
end

-- 3. 通知 BoardAnimator 播放粒子飞行
EventBus.emit("request_particle_fly", {
    tasks = tasks,
    onParticleArrived = function(task)
        -- 4. 单颗粒子抵达时的回调
        CombatState.apply(task)   -- 变更数值
        EventBus.emit("combat_value_changed", { ... })  -- 通知 UI 更新
    end,
    onAllArrived = function()
        -- 5. 本波所有粒子抵达后的回调
        CombatState.checkBattleEnd()  -- 检查战斗是否结束
        -- 若未结束，cascade 继续
    end,
})
```

### 5.4 CombatState 数值变更接口

```lua
CombatState = {
    -- 自机
    player = {
        hp, maxHp, shield,
        critical,                    -- 会心（0~100，整场累积）
        battleCharge, maxBattleCharge,
        ultimateCharge, maxUltimateCharge,
        buffs = {},                  -- { nanomachine = { stacks = 3 } }
        stats = { ATK, MAG, DEF, FOCUS },
    },
    -- 敌机
    enemy = {
        hp, maxHp, shield,
        skills = {},                 -- 各技能当前充能
        debuffs = {},
        stats = { ATK },
    },
}

-- 粒子抵达时调用
function CombatState.apply(task)
    if task.gemType == "attack" then
        local dmg = task.value
        -- 先扣护盾，再扣血
        if self.enemy.shield > 0 then
            local shieldAbsorb = math.min(self.enemy.shield, dmg)
            self.enemy.shield = self.enemy.shield - shieldAbsorb
            dmg = dmg - shieldAbsorb
        end
        self.enemy.hp = math.max(0, self.enemy.hp - dmg)

    elseif task.gemType == "defense" then
        self.player.shield = self.player.shield + task.value

    elseif task.gemType == "adjust" then
        -- 会心 + 回血 + 纳米机械（由分流粒子分别触发）
        if task.subType == "critical" then
            self.player.critical = math.min(100, self.player.critical + task.value)
        elseif task.subType == "repair" then
            self.player.hp = math.min(self.player.maxHp, self.player.hp + task.value)
            local stacks = math.max(0, task.sumValue - 2)
            self.player.buffs.nanomachine = (self.player.buffs.nanomachine or 0) + stacks
        end

    elseif task.gemType == "charge" then
        self.player.battleCharge = math.min(
            self.player.maxBattleCharge,
            self.player.battleCharge + 1
        )

    elseif task.gemType == "counter" then
        -- 因敌而异
        applyCounterEffect(self.enemy, task)
    end
end
```

---

## 六、空中粒子追踪与战斗结束检测

### 6.1 为什么需要实时检测

传统方案中，消除瞬间计算伤害，结算结果即时可知。粒子驱动方案中，**数值变更分散在粒子飞行的时间窗口内**。这意味着：

- 敌人 HP 可能在第 3 颗攻击粒子抵达时才降至 0
- 此时可能还有防御粒子和充能粒子仍在空中飞行
- 必须有一个机制知道「所有结算已完成，可以判定战斗结果了」

### 6.2 追踪机制

ParticleSettlement 维护一个**空中粒子计数器**：

```lua
ParticleSettlement = {
    inFlightCount_ = 0,        -- 当前空中粒子总数
    pendingWaves_  = 0,        -- 待处理的消除波次数
    battleEnded_   = false,    -- 战斗是否已结束
}

function ParticleSettlement:dispatch(tasks)
    self.inFlightCount_ = self.inFlightCount_ + #tasks
    for _, task in ipairs(tasks) do
        EventBus.emit("request_particle_fly", {
            task = task,
            onArrived = function()
                self.inFlightCount_ = self.inFlightCount_ - 1
                CombatState.apply(task)
                self:checkImmediate_()   -- 每颗粒子抵达后立即检测
            end,
        })
    end
end
```

### 6.3 分层检测策略

战斗结束检测分为**即时检测**和**波次检测**两层：

**即时检测**（每颗粒子抵达时）:

```lua
function ParticleSettlement:checkImmediate_()
    if self.battleEnded_ then return end

    -- 敌人 HP 归零 → 立即判定胜利
    if CombatState.enemy.hp <= 0 then
        self.battleEnded_ = true
        self:onBattleEnd_("victory")
        return
    end

    -- 自机 HP 归零 → 立即判定失败
    -- （通常在敌方回合，但纳米机械反伤或某些 debuff 可能在玩家回合触发）
    if CombatState.player.hp <= 0 then
        self.battleEnded_ = true
        self:onBattleEnd_("defeat")
        return
    end
end
```

**波次检测**（一波消除的所有粒子抵达后）:

```lua
function ParticleSettlement:onWaveComplete_()
    -- 本波粒子全部到达
    -- 更新 combo 充能判定（大绝充能等依赖 combo 数的逻辑在此处理）
    if self.currentCombo_ > 2 then
        CombatState.player.ultimateCharge = math.min(
            CombatState.player.maxUltimateCharge,
            CombatState.player.ultimateCharge + 1
        )
        EventBus.emit("ultimate_charge_changed", { ... })
    end

    -- 通知 cascade 继续下一波
    if not self.battleEnded_ then
        EventBus.emit("wave_settled")  -- BattleSceneManager 收到后继续 startCascade_
    end
end
```

### 6.4 战斗结束时的空中粒子处理

当检测到战斗结束时（无论胜败），所有仍在空中的粒子**统一消散**，不再飞向目标：

| 表现 | 说明 |
|------|------|
| 粒子减速 | 飞行速度在 0.05s 内降至 0 |
| 颜色褪去 | 粒子颜色向灰色渐变（0.1s） |
| 拖尾收缩 | 同色拖尾长度缩短至 0 |
| 淡出消散 | opacity 1→0（0.15s），同时 scale 缩至 50% |
| 总时长 | 约 0.2s 内全部消散完毕 |

**设计意图**: 战斗已有结果，空中粒子的「能量」失去意义，统一消散既干净又暗示「尘埃落定」。消散后立即进入胜利/失败演出流程。

---

## 七、与现有 cascade 流程的集成

### 7.1 修改后的 cascade 流程

```
BattleSceneManager.startCascade_()
  ↓
1. MatchSolver.findMatches() → 检测匹配
  ↓
2. 无匹配 → 所有空中粒子是否落地？
   ├─ 是 → board_settled（cascade 结束）
   └─ 否 → 等待粒子落地后再 settled
  ↓
3. 有匹配 → combo++, 标记宝石
  ↓
4. request_remove_anim (宝石碎裂动画)
   ├── 碎裂过程中 → ParticleSettlement.dispatch(tasks)
   │                → 粒子开始飞行（与碎裂动画并行）
   └── 碎裂完成 → removeMarked + applyGravity + fillEmpty
  ↓
5. request_drop_anim (下落动画)
   │   此时粒子可能仍在空中飞行（并行）
   └── 下落完成 → 递归 startCascade_()
  ↓
6. 递归中...粒子陆续抵达，数值持续更新
   （不需要等粒子到达才开始下一波碎裂）
  ↓
7. 无匹配 + 所有粒子到达 → board_settled
```

### 7.2 关键变更点

| 现有流程 | 变更 |
|---------|------|
| `gems_matched` 事件后直接结算伤害 | 改为通知 `ParticleSettlement.dispatch()` |
| `board_settled` 在无匹配时立即触发 | 改为无匹配 **且** `inFlightCount_ == 0` 时触发 |
| 不存在战斗结束检测 | 新增 `checkImmediate_()` 每颗粒子到达时检测 |
| `BoardAnimator` 只有碎裂/下落动画 | 新增 `playParticleFly()` 粒子弧线飞行动画 |

---

## 八、BoardAnimator 扩展 — 粒子飞行动画

### 8.1 坐标转换

粒子需要从棋盘格子坐标飞向 UI 元素位置。两者都在同一个 UI 树中，需要统一坐标系：

```lua
-- 粒子出发点: 棋盘内宝石的屏幕位置
local fromX, fromY = BoardView.getCellPosition(task.fromPos.row, task.fromPos.col)
-- 需要加上棋盘面板在整个 BattleScreen 中的偏移

-- 粒子目标点: 各 UI 元素的屏幕位置
local targets = {
    enemy_portrait  = { x = ..., y = ... },  -- 右栏敌方立绘中心
    player_shield   = { x = ..., y = ... },  -- 左栏护盾条末端
    player_critical = { x = ..., y = ... },  -- 左栏会心指示器
    player_portrait = { x = ..., y = ... },  -- 左栏角色立绘中心
    player_charge   = { x = ..., y = ... },  -- 左栏战技充能圆圈
}
```

### 8.2 弧线飞行实现

粒子飞行路径使用二次贝塞尔曲线:

```lua
-- P0 = 出发点, P1 = 控制点(弧线顶部), P2 = 目标点
-- 控制点在 P0-P2 连线的垂直方向偏移，形成弧线

function calcArcControlPoint(from, to, arcHeight)
    local midX = (from.x + to.x) / 2
    local midY = (from.y + to.y) / 2
    -- 弧线向上偏移（负 Y 方向）
    return { x = midX, y = midY - arcHeight }
end

-- 每帧更新粒子位置: B(t) = (1-t)^2 * P0 + 2(1-t)t * P1 + t^2 * P2
```

### 8.3 UI 实现方案

每颗粒子是一个小型 UI 面板（absolute 定位），挂在 BattleScreen 的顶层覆盖容器内：

```lua
-- 粒子覆盖层（z-index 最高，不阻挡点击）
local particleLayer = UI.Panel {
    width = "100%", height = "100%",
    position = "absolute",
    pointerEvents = "none",      -- 不响应点击
}

-- 每颗粒子 widget
local particle = UI.Panel {
    width = 8, height = 8,
    borderRadius = 4,            -- 圆形
    backgroundColor = color,
    position = "absolute",
    left = fromX, top = fromY,
    opacity = 1,
}
```

粒子位置通过 `SubscribeToEvent("Update")` 逐帧更新（贝塞尔插值），到达后移除 widget。

---

## 九、事件接口汇总

### 9.1 新增事件

| 事件名 | 发射方 | 监听方 | 数据 |
|--------|-------|-------|------|
| `gems_removed` | BattleSceneManager | ParticleSettlement | `{ matchedGems, combo }` |
| `request_particle_fly` | ParticleSettlement | BoardAnimator | `{ task, onArrived }` |
| `particle_arrived` | BoardAnimator | ParticleSettlement | `{ task }` |
| `combat_value_changed` | ParticleSettlement | BattleScreen (各 UI) | `{ field, oldValue, newValue, source }` |
| `wave_settled` | ParticleSettlement | BattleSceneManager | `{ combo }` |
| `battle_ended` | ParticleSettlement | BattleSceneManager | `{ result = "victory"/"defeat" }` |

### 9.2 修改事件

| 事件名 | 变更 |
|--------|------|
| `gems_matched` | 不再触发结算逻辑，仅用于 UI combo 文字显示 |
| `board_settled` | 触发条件增加 `inFlightCount_ == 0` |

---

## 十、文件结构变更

```
scripts/
├── Battle/
│   ├── BattleSceneManager.lua   # [修改] 去除直接结算，接入 ParticleSettlement
│   ├── BattleConfig.lua         # [不变]
│   ├── ParticleSettlement.lua   # [新增] 粒子结算调度中枢
│   └── CombatState.lua          # [新增] 战斗数值状态层
│
├── Animation/
│   └── BoardAnimator.lua        # [扩展] 新增 playParticleFly() 方法
│
└── UI/
    ├── BattleScreen.lua         # [扩展] 新增粒子覆盖层 + 各 UI 目标位置暴露
    └── BoardView.lua            # [不变]
```

---

## 十一、性能注意事项

| 关注点 | 策略 |
|--------|------|
| **同屏粒子数量** | 一次 5 消产生 ~8 颗粒子 x 5 种宝石 = 最多 ~40 颗同屏。UI 面板轻量，可接受 |
| **粒子回收** | 粒子 widget 抵达后立即从 UI 树移除，不缓存复用（数量小，创建销毁开销可控） |
| **逐帧更新** | 所有空中粒子共享一个 `Update` 事件回调，内部遍历活跃粒子列表 |
| **数字合并** | 同类型粒子在 0.3s 窗口内抵达同一目标时，合并为一个跳动数字而非独立弹出 |

---

## 设计决策记录

- [x] 粒子驱动而非即时结算 — 核心设计，不可回退
- [x] 粒子飞行与下落动画并行 — 不阻塞 cascade 流程
- [x] 战斗结束即时检测（每颗粒子到达时） — 避免「敌人已死但粒子还在飞」的滞后感
- [x] 纳米机械的附加粒子独立于主粒子 — 视觉上区分「正常效果」和「buff 附加效果」

## 已确认 (v0.2)

- [x] 粒子飞行**不需要音效** — 大量粒子同屏时会嘈杂，宝石碎裂和粒子抵达的音效已足够
- [x] 调整宝石粒子分流比例 **40% 会心 / 60% 修复** — 先按此比例实现，实际观感不佳再调
- [x] 战斗结束时空中粒子**统一消散** — 无论胜败，粒子减速→褪色→淡出（见 §6.4）
- [x] 粒子飞行**添加同色拖尾** — 锥形渐隐尾迹，各类型有独立风格（见 §1.3）
