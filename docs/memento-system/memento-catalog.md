# 纪念品词条目录

> 版本: v0.2（新增传说品质 + 价值体系）
> 按 Build 路线 + 品质分类

---

## 阅读说明

- **触发 Hook** 列标注了该纪念品需要的技术触发点，对应 [tech-hooks.md](./tech-hooks.md)
- 标记 `[现有]` 的为已实现纪念品，标记 `[新增]` 的为建议新增
- **价值** = 商店售价 / 经济系统中的基准衡量值
- 数值均为初版草案，待平衡调整

---

## 价值体系说明

纪念品价值由 **品质基准 × 强度系数** 决定：

| 品质 | 基准价值 | 强度范围 | 实际价值区间 | 商店售价 | 设计意图 |
|------|---------|---------|-------------|---------|---------|
| 普通（铜） | 30 | 0.8 ~ 1.2 | **25 ~ 35** | 价值 ×1.0 | 便宜，前期过渡 |
| 稀有（银） | 60 | 0.7 ~ 1.3 | **40 ~ 80** | 价值 ×1.0 | 中等投资，Build 组件 |
| 史诗（金） | 120 | 0.8 ~ 1.2 | **100 ~ 150** | 价值 ×1.0 | 昂贵，改变规则 |
| 传说（虹） | 200 | 0.9 ~ 1.2 | **180 ~ 240** | 价值 ×1.2 | 极贵，Build 终极形态 |

**强度系数**定义：
- **< 1.0** — 效果偏弱 / 泛用但不强力 / 有副作用（如赌徒骰子）
- **= 1.0** — 标准强度
- **> 1.0** — 效果偏强 / 直接定义 Build / 改变核心机制

**价值的用途**：
1. **商店售价** — 决定玩家在商店购买纪念品的金币花费
2. **掉落权重反比** — 价值越高，3 选 1 奖励池中出现的概率越低
3. **丢弃补偿** — 栏位已满（固定 3 个）时替换纪念品，被丢弃的纪念品返还 `价值 × 30%` 的金币

---

## 一、通用型（不绑定特定 Build）

### 普通

| 图标 | ID | 名称 | 效果 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/sharp_blade_20260329001542.png) | sharp_blade | 锋锐之刃 | ATK +2 | `on_battle_start` | 30 | [现有] |
| ![图标](../../assets/image/memento/tough_charm_20260329001540.png) | tough_charm | 坚韧护符 | 最大 HP +20 | `on_battle_start` | 30 | [现有] |
| ![图标](../../assets/image/memento/magic_lens_20260329001539.png) | magic_lens | 魔力透镜 | MAG +2 | `on_battle_start` | 30 | [现有] |
| ![图标](../../assets/image/memento/iron_heart_20260329001543.png) | iron_heart | 铁壁之心 | DEF +2 | `on_battle_start` | 30 | [现有] |
| ![图标](../../assets/image/memento/swift_boots_20260329001534.png) | swift_boots | 迅捷之靴 | 每场战斗的**第一回合**获得 5 点护盾 | `on_battle_start` | 25 | [新增] |
| ![图标](../../assets/image/memento/lucky_coin_20260329001538.png) | lucky_coin | 幸运硬币 | 战斗胜利后金币 +30% | `on_battle_victory` | 35 | [新增] |

### 稀有

| 图标 | ID | 名称 | 效果 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/regen_seed_20260329001542.png) | regen_seed | 回生之种 | 每回合结束恢复 3 HP | `on_turn_end` | 60 | [现有] |
| ![图标](../../assets/image/memento/antidote_vial_20260329001537.png) | antidote_vial | 毒抗药剂 | 受到中毒伤害 -1 | `on_debuff_damage` | 40 | [现有] |
| ![图标](../../assets/image/memento/life_drain_20260329001541.png) | life_drain | 生命汲取 | 击败敌人时恢复 5 HP | `on_enemy_killed` | 50 | [现有] |
| ![图标](../../assets/image/memento/first_blood_20260329001536.png) | first_blood | 先手之刃 | 每场战斗的**第一次消除**伤害 ×1.5 | `on_gems_settled`（首次标记） | 55 | [新增] |
| ![图标](../../assets/image/memento/shop_discount_20260329001704.png) | shop_discount | 旅商信物 | 商店价格 -20% | `on_shop_enter` | 70 | [新增] |
| ![图标](../../assets/image/memento/rest_plus_20260329001707.png) | rest_plus | 温泉石 | 休息事件回复量 +50% | `on_rest_event` | 45 | [新增] |

---

## 二、纳米流（调整宝石 / 纳米机械 / 持续伤害）

> **核心思路**: 最大化纳米机械层数，靠每颗宝石附带的额外伤害碾压。

### 普通

| 图标 | ID | 名称 | 效果 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/nano_seed_20260329001700.png) | nano_seed | 纳米种子 | 调整宝石消除时额外恢复 2 HP | `on_gem_cleared(type=adjust)` | 25 | [新增] |
| ![图标](../../assets/image/memento/focus_lens_20260329001659.png) | focus_lens | 聚焦透镜 | FOCUS +0.3（会心值获取速度提升） | `on_battle_start` | 30 | [新增] |

### 稀有

| 图标 | ID | 名称 | 效果 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/nano_amplifier_20260329001659.png) | nano_amplifier | 纳米增幅器 | 纳米机械每层附加伤害从 1 → **2** | `on_nano_damage_calc` | 70 | [新增] |
| ![图标](../../assets/image/memento/slow_decay_20260329001711.png) | slow_decay | 缓释胶囊 | 纳米机械每 **2 回合**才衰减 1 层（而非每回合） | `on_nano_decay` | 60 | [新增] |
| ![图标](../../assets/image/memento/adjust_echo_20260329001703.png) | adjust_echo | 调整回声 | 消除调整宝石时，有 30% 概率在棋盘上再生成 1 颗调整宝石 | `on_gem_cleared(type=adjust)` + `on_board_fill` | 55 | [新增] |
| ![图标](../../assets/image/memento/vital_surge_20260329001701.png) | vital_surge | 生机涌动 | 纳米修复的治疗量 ×1.5 | `on_adjust_heal` | 65 | [新增] |

### 史诗

| 图标 | ID | 名称 | 效果 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/nano_perpetual_20260329001703.png) | nano_perpetual | 纳米永动 | 纳米机械**不再衰减**（完全移除回合结束的层数消耗） | `on_nano_decay`（跳过） | 140 | [新增] |
| ![图标](../../assets/image/memento/nano_burst_20260329001702.png) | nano_burst | 纳米共振 | 当纳米机械层数 ≥10 时，所有消除的倍率额外 +0.3 | `on_gem_multiplier_calc` | 120 | [新增] |

> **涌现组合**: 「纳米永动」+「纳米增幅器」= 纳米层数无限累积，每颗宝石附带 2×层数 的额外伤害，越打越强。

---

## 三、引爆流（特殊宝石 / 战技 / 养板）

> **核心思路**: 在棋盘上积攒特殊宝石，用战技「共振引爆」一波爆发。

### 普通

| 图标 | ID | 名称 | 效果 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/charge_crystal_20260329001831.png) | charge_crystal | 蓄力水晶 | 每回合战技充能 +1 | `on_turn_end` | 35 | [现有] |
| ![图标](../../assets/image/memento/gem_polisher_20260329001826.png) | gem_polisher | 宝石打磨器 | 4 消生成的条纹宝石改为生成炸弹宝石 | `on_special_gem_create` | 30 | [新增] |

### 稀有

| 图标 | ID | 名称 | 效果 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/breaker_fang_20260329001828.png) | breaker_fang | 破甲之牙 | 4 消攻击宝石额外 +5 伤害 | `on_gems_settled(match_type=4)` | 55 | [现有] |
| ![图标](../../assets/image/memento/gem_eye_20260329001829.png) | gem_eye | 宝石之眼 | 特殊宝石效果 +3 伤害 | `on_special_gem_triggered` | 60 | [现有] |
| ![图标](../../assets/image/memento/spark_plug_20260329001830.png) | spark_plug | 起爆器 | 战技释放时，额外随机生成 1 颗条纹宝石 | `on_battle_skill_activate` | 65 | [新增] |
| ![图标](../../assets/image/memento/prism_core_20260329001832.png) | prism_core | 棱镜核心 | 彩虹宝石消除同色宝石时，每颗额外造成 2 伤害 | `on_special_gem_triggered(type=rainbow)` | 55 | [新增] |
| ![图标](../../assets/image/memento/chain_amplifier_20260329001825.png) | chain_amplifier | 连锁增幅 | 特殊宝石触发另一个特殊宝石时，伤害 ×1.5 | `on_special_chain` | 75 | [新增] |

### 史诗

| 图标 | ID | 名称 | 效果 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/detonator_core_20260329001835.png) | detonator_core | 引爆核心 | 战技「共振引爆」后，被波及的宝石中每 3 颗额外生成 1 颗随机特殊宝石 | `on_battle_skill_settle` | 130 | [新增] |
| ![图标](../../assets/image/memento/gem_forge_20260329001828.png) | gem_forge | 宝石熔炉 | 每消除 **10 颗**任意宝石（战斗内累计），在随机位置生成 1 颗特殊宝石 | `on_gem_cleared_counter` | 120 | [新增] |

### 传说 🌈

| 图标 | ID | 名称 | 效果 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/nitroglycerin_20260329001832.png) | nitroglycerin | 硝化甘油 | 炸弹宝石爆炸范围从 3×3 扩大至 **5×5**（特效同步放大） | `on_special_gem_triggered(type=bomb)` + `on_bomb_range_calc` | 220 | [新增] |
| ![图标](../../assets/image/memento/final_prism_20260329001952.png) | final_prism | 最终棱镜 | 条纹宝石清除范围从 1 行/列扩大至 **3 行/列**（特效同步扩展为三线激光） | `on_special_gem_triggered(type=stripe)` + `on_stripe_range_calc` | 240 | [新增] |

> **硝化甘油 — 设计笔记**:
> - 5×5 范围在 7×7 棋盘上覆盖超过一半的面积，单次引爆最多波及 25 颗宝石
> - 与「引爆核心」联动：引爆 25 颗 ÷ 3 = 额外生成 8 颗特殊宝石，雪崩级连锁
> - 与「连锁增幅」联动：大范围更容易命中其他特殊宝石，触发连锁 ×1.5
> - **特效要求**: 爆炸粒子扩散半径 ×1.67，屏幕震动幅度加大，爆炸音效加重低频

> **最终棱镜 — 设计笔记**:
> - 3 行/列 = 在 7×7 棋盘上一次清除 21 颗宝石（3/7 = 42.9% 棋盘）
> - 与「宝石之眼」联动：21 颗间接破坏 × 每颗 +3 伤害 = 额外 63 伤害
> - 横向条纹清 3 行 vs 纵向条纹清 3 列，视觉差异明显
> - **特效要求**: 单线激光变为三线平行激光，中央线最亮、两侧线稍暗，扫射动画加宽

> **涌现组合 — 传说级**:
> ```
> 「硝化甘油」+「最终棱镜」+「引爆核心」
> = 炸弹 5×5 炸出条纹宝石 → 条纹清 3 行 → 波及更多炸弹/条纹 → 连锁核爆
> = 战技引爆时，整个棋盘几乎被清空重填，combo 数爆炸
> = 这就是引爆流的终极形态
> ```

---

## 四、潮汐流（combo / 大绝 / 棋盘刷新）

> **核心思路**: 通过 combo 快速积攒大绝，靠大绝的棋盘刷新制造更多 combo，形成正循环。

### 普通

| 图标 | ID | 名称 | 效果 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/combo_charm_20260329001931.png) | combo_charm | 连击挂饰 | combo ≥3 时，每次 combo 恢复 2 HP | `on_combo(count>=3)` | 25 | [新增] |
| ![图标](../../assets/image/memento/ult_shard_20260329001955.png) | ult_shard | 绝技碎片 | 大绝充能上限 -1（从 5 降至 4） | `on_battle_start`（修改属性） | 35 | [新增] |

### 稀有

| 图标 | ID | 名称 | 效果 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/chain_ring_20260329001929.png) | chain_ring | 连锁之环 | combo ≥3 时随机消除 2 颗宝石 | `on_combo(count>=3)` | 60 | [现有] |
| ![图标](../../assets/image/memento/tidal_force_20260329001933.png) | tidal_force | 潮汐之力 | combo ≥5 时，本次消除所有宝石倍率额外 +0.5 | `on_combo(count>=5)` + `on_gem_multiplier_calc` | 70 | [新增] |
| ![图标](../../assets/image/memento/cascade_echo_20260329001931.png) | cascade_echo | 级联回声 | 大绝的随机破坏数量 +3（MAG+3 效果，但不影响其他 MAG 计算） | `on_ultimate_activate` | 65 | [新增] |
| ![图标](../../assets/image/memento/gravity_well_20260329001928.png) | gravity_well | 重力之井 | 宝石下落填充后，有 15% 概率触发一次额外的随机 3 消 | `on_board_fill` | 55 | [新增] |

### 史诗

| 图标 | ID | 名称 | 效果 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/eternal_tide_20260329001932.png) | eternal_tide | 永恒潮汐 | 大绝释放后的 **2 回合**内，combo 充能阈值降为 >1（即每次连锁都充能） | `on_ultimate_activate` + `on_combo` | 140 | [新增] |
| ![图标](../../assets/image/memento/combo_king_20260329001934.png) | combo_king | 连锁之王 | combo 的第 4 次及以后连锁，每次消除的宝石数 ×2 结算（多算一遍） | `on_combo(count>=4)` + `on_gems_settled` | 130 | [新增] |

> **涌现组合**: 「永恒潮汐」+「连锁之环」= 大绝后 combo 疯狂充能 → 2 回合内可能再攒满一次大绝 → 大绝循环。

---

## 五、坦克流（防御 / 护盾 / 受伤反击）

> **核心思路**: 靠高防御和护盾扛住伤害，将防御转化为攻击手段。

### 普通

| 图标 | ID | 名称 | 效果 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/iron_skin_20260329002105.png) | iron_skin | 铁皮肤 | 每回合开始获得 2 点护盾 | `on_turn_start` | 30 | [新增] |
| ![图标](../../assets/image/memento/thick_hide_20260329002103.png) | thick_hide | 厚皮 | 受到伤害 -1（最低扣 1） | `on_player_take_damage` | 25 | [新增] |

### 稀有

| 图标 | ID | 名称 | 效果 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/reflect_shield_20260329002104.png) | reflect_shield | 反射护盾 | 护盾吸收伤害时，反弹 30% 给敌人（向下取整） | `on_shield_absorb` | 65 | [新增] |
| ![图标](../../assets/image/memento/shield_overflow_20260329002107.png) | shield_overflow | 护盾溢出 | 护盾超出最大值时，溢出部分转化为对敌人的伤害 | `on_shield_generated` | 60 | [新增] |
| ![图标](../../assets/image/memento/regen_armor_20260329002108.png) | regen_armor | 再生甲 | HP 低于 50% 时，防御宝石消除额外回复 3 HP | `on_gem_cleared(type=defense)` + HP 条件检查 | 50 | [新增] |
| ![图标](../../assets/image/memento/pain_fuel_20260329002105.png) | pain_fuel | 痛苦燃料 | 受到伤害时，战技充能 +1 | `on_player_take_damage` | 75 | [新增] |

### 史诗

| 图标 | ID | 名称 | 效果 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/fortress_20260329002106.png) | fortress | 铁壁堡垒 | 护盾上限变为无限；当护盾 ≥30 时，每次消除额外对敌人造成「当前护盾值 ×10%」的伤害（向下取整） | `on_shield_generated` + `on_gems_settled` | 150 | [新增] |
| ![图标](../../assets/image/memento/thorns_aura_20260329002111.png) | thorns_aura | 荆棘领域 | 受到敌人攻击时，自动消除棋盘上 3 颗随机攻击宝石（视为间接破坏） | `on_player_take_damage` + `on_board_auto_clear` | 130 | [新增] |

> **涌现组合**: 「铁壁堡垒」+「反射护盾」= 叠高护盾 → 每次消除附带护盾伤害 + 敌人攻击被反弹，攻防一体。

---

## 六、风险代价型（高收益高风险）

> **设计意图**: 制造"要不要拿"的纠结时刻，让取舍更有趣。

### 稀有

| 图标 | ID | 名称 | 效果 | 代价 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/glass_cannon_20260329002230.png) | glass_cannon | 玻璃大炮 | ATK 和 MAG ×2 | 最大 HP 减半 | `on_battle_start` | 80 | [新增] |
| ![图标](../../assets/image/memento/blood_pact_20260329002231.png) | blood_pact | 血之契约 | 每次消除攻击宝石额外 +3 伤害 | 每回合开始失去 2 HP | `on_gem_cleared(type=attack)` + `on_turn_start` | 70 | [新增] |
| ![图标](../../assets/image/memento/gambler_dice_20260329002232.png) | gambler_dice | 赌徒骰子 | 每次消除结算时，伤害随机 ×0.5 或 ×2.0（50/50） | — （风险即代价） | `on_gem_multiplier_calc` | 45 | [新增] |

### 史诗

| 图标 | ID | 名称 | 效果 | 代价 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/berserker_soul_20260329002229.png) | berserker_soul | 狂战士之魂 | HP 越低伤害越高：每损失 10% HP → 所有伤害 +10% | 无法获得护盾 | `on_gems_settled` + `on_shield_generated`（阻止） | 140 | [新增] |
| ![图标](../../assets/image/memento/one_shot_20260329002235.png) | one_shot | 一发入魂 | 每场战斗第一次消除伤害 ×5 | 之后每次消除伤害 -20% | `on_gems_settled`（首次标记 + 后续减益） | 100 | [新增] |

---

## 七、敌人交互型

> **设计意图**: 根据遇到的敌人类型产生不同价值，增加局内决策的不确定性。

### 稀有

| 图标 | ID | 名称 | 效果 | 触发 Hook | 价值 | 状态 |
|------|-----|------|------|-----------|------|------|
| ![图标](../../assets/image/memento/counter_master_20260329002234.png) | counter_master | 反制大师 | 反制宝石消除时效果触发 2 次 | `on_gem_cleared(type=counter)` | 55 | [新增] |
| ![图标](../../assets/image/memento/weakness_scan_20260329002236.png) | weakness_scan | 弱点扫描 | 战斗开始时显示敌人所有技能信息（正常是隐藏充能技能描述的） | `on_battle_start` | 40 | [新增] |
| ![图标](../../assets/image/memento/trophy_hunter_20260329002235.png) | trophy_hunter | 奖杯猎人 | 击杀精英怪时额外获得 1 个纪念品选择机会 | `on_elite_killed` | 80 | [新增] |

---

## 八、特殊获取渠道纪念品（非战斗掉落）

> 从商店购买、随机事件获得等渠道独占的纪念品。

| 图标 | ID | 名称 | 效果 | 获取渠道 | 品质 | 价值 | 状态 |
|------|-----|------|------|---------|------|------|------|
| ![图标](../../assets/image/memento/merchant_mark_20260329002233.png) | merchant_mark | 商人印记 | 每次进入商店恢复 10 HP | 商店购买 | 稀有 | 50 | [新增] |
| ![图标](../../assets/image/memento/event_compass_20260329002231.png) | event_compass | 事件罗盘 | 遗忘之水使用后，新抽取的事件卡牌品质提升 | 随机事件 | 稀有 | 65 | [新增] |
| ![图标](../../assets/image/memento/chapter_keystone_20260329002310.png) | chapter_keystone | 章节基石 | 通过 Boss 后，所有纪念品效果 +20% | 章节奖励 | 史诗 | 150 | [新增] |

---

## 九、价值速查总表

按价值从高到低排序，便于平衡调整：

| 价值 | 图标 | ID | 名称 | 品质 | 分类 |
|------|------|-----|------|------|------|
| 240 | ![图标](../../assets/image/memento/final_prism_20260329001952.png) | final_prism | 最终棱镜 | 传说 | 引爆流 |
| 220 | ![图标](../../assets/image/memento/nitroglycerin_20260329001832.png) | nitroglycerin | 硝化甘油 | 传说 | 引爆流 |
| 150 | ![图标](../../assets/image/memento/fortress_20260329002106.png) | fortress | 铁壁堡垒 | 史诗 | 坦克流 |
| 150 | ![图标](../../assets/image/memento/chapter_keystone_20260329002310.png) | chapter_keystone | 章节基石 | 史诗 | 特殊渠道 |
| 140 | ![图标](../../assets/image/memento/nano_perpetual_20260329001703.png) | nano_perpetual | 纳米永动 | 史诗 | 纳米流 |
| 140 | ![图标](../../assets/image/memento/eternal_tide_20260329001932.png) | eternal_tide | 永恒潮汐 | 史诗 | 潮汐流 |
| 140 | ![图标](../../assets/image/memento/berserker_soul_20260329002229.png) | berserker_soul | 狂战士之魂 | 史诗 | 风险型 |
| 130 | ![图标](../../assets/image/memento/detonator_core_20260329001835.png) | detonator_core | 引爆核心 | 史诗 | 引爆流 |
| 130 | ![图标](../../assets/image/memento/thorns_aura_20260329002111.png) | thorns_aura | 荆棘领域 | 史诗 | 坦克流 |
| 130 | ![图标](../../assets/image/memento/combo_king_20260329001934.png) | combo_king | 连锁之王 | 史诗 | 潮汐流 |
| 120 | ![图标](../../assets/image/memento/nano_burst_20260329001702.png) | nano_burst | 纳米共振 | 史诗 | 纳米流 |
| 120 | ![图标](../../assets/image/memento/gem_forge_20260329001828.png) | gem_forge | 宝石熔炉 | 史诗 | 引爆流 |
| 100 | ![图标](../../assets/image/memento/one_shot_20260329002235.png) | one_shot | 一发入魂 | 史诗 | 风险型 |
| 80 | ![图标](../../assets/image/memento/glass_cannon_20260329002230.png) | glass_cannon | 玻璃大炮 | 稀有 | 风险型 |
| 80 | ![图标](../../assets/image/memento/trophy_hunter_20260329002235.png) | trophy_hunter | 奖杯猎人 | 稀有 | 敌人交互 |
| 75 | ![图标](../../assets/image/memento/chain_amplifier_20260329001825.png) | chain_amplifier | 连锁增幅 | 稀有 | 引爆流 |
| 75 | ![图标](../../assets/image/memento/pain_fuel_20260329002105.png) | pain_fuel | 痛苦燃料 | 稀有 | 坦克流 |
| 70 | ![图标](../../assets/image/memento/nano_amplifier_20260329001659.png) | nano_amplifier | 纳米增幅器 | 稀有 | 纳米流 |
| 70 | ![图标](../../assets/image/memento/shop_discount_20260329001704.png) | shop_discount | 旅商信物 | 稀有 | 通用 |
| 70 | ![图标](../../assets/image/memento/tidal_force_20260329001933.png) | tidal_force | 潮汐之力 | 稀有 | 潮汐流 |
| 70 | ![图标](../../assets/image/memento/blood_pact_20260329002231.png) | blood_pact | 血之契约 | 稀有 | 风险型 |
| 65 | ![图标](../../assets/image/memento/vital_surge_20260329001701.png) | vital_surge | 生机涌动 | 稀有 | 纳米流 |
| 65 | ![图标](../../assets/image/memento/spark_plug_20260329001830.png) | spark_plug | 起爆器 | 稀有 | 引爆流 |
| 65 | ![图标](../../assets/image/memento/cascade_echo_20260329001931.png) | cascade_echo | 级联回声 | 稀有 | 潮汐流 |
| 65 | ![图标](../../assets/image/memento/reflect_shield_20260329002104.png) | reflect_shield | 反射护盾 | 稀有 | 坦克流 |
| 65 | ![图标](../../assets/image/memento/event_compass_20260329002231.png) | event_compass | 事件罗盘 | 稀有 | 特殊渠道 |
| 60 | ![图标](../../assets/image/memento/regen_seed_20260329001542.png) | regen_seed | 回生之种 | 稀有 | 通用 |
| 60 | ![图标](../../assets/image/memento/slow_decay_20260329001711.png) | slow_decay | 缓释胶囊 | 稀有 | 纳米流 |
| 60 | ![图标](../../assets/image/memento/gem_eye_20260329001829.png) | gem_eye | 宝石之眼 | 稀有 | 引爆流 |
| 60 | ![图标](../../assets/image/memento/chain_ring_20260329001929.png) | chain_ring | 连锁之环 | 稀有 | 潮汐流 |
| 60 | ![图标](../../assets/image/memento/shield_overflow_20260329002107.png) | shield_overflow | 护盾溢出 | 稀有 | 坦克流 |
| 55 | ![图标](../../assets/image/memento/first_blood_20260329001536.png) | first_blood | 先手之刃 | 稀有 | 通用 |
| 55 | ![图标](../../assets/image/memento/adjust_echo_20260329001703.png) | adjust_echo | 调整回声 | 稀有 | 纳米流 |
| 55 | ![图标](../../assets/image/memento/breaker_fang_20260329001828.png) | breaker_fang | 破甲之牙 | 稀有 | 引爆流 |
| 55 | ![图标](../../assets/image/memento/prism_core_20260329001832.png) | prism_core | 棱镜核心 | 稀有 | 引爆流 |
| 55 | ![图标](../../assets/image/memento/gravity_well_20260329001928.png) | gravity_well | 重力之井 | 稀有 | 潮汐流 |
| 55 | ![图标](../../assets/image/memento/counter_master_20260329002234.png) | counter_master | 反制大师 | 稀有 | 敌人交互 |
| 50 | ![图标](../../assets/image/memento/life_drain_20260329001541.png) | life_drain | 生命汲取 | 稀有 | 通用 |
| 50 | ![图标](../../assets/image/memento/regen_armor_20260329002108.png) | regen_armor | 再生甲 | 稀有 | 坦克流 |
| 50 | ![图标](../../assets/image/memento/merchant_mark_20260329002233.png) | merchant_mark | 商人印记 | 稀有 | 特殊渠道 |
| 45 | ![图标](../../assets/image/memento/rest_plus_20260329001707.png) | rest_plus | 温泉石 | 稀有 | 通用 |
| 45 | ![图标](../../assets/image/memento/gambler_dice_20260329002232.png) | gambler_dice | 赌徒骰子 | 稀有 | 风险型 |
| 40 | ![图标](../../assets/image/memento/antidote_vial_20260329001537.png) | antidote_vial | 毒抗药剂 | 稀有 | 通用 |
| 40 | ![图标](../../assets/image/memento/weakness_scan_20260329002236.png) | weakness_scan | 弱点扫描 | 稀有 | 敌人交互 |
| 35 | ![图标](../../assets/image/memento/charge_crystal_20260329001831.png) | charge_crystal | 蓄力水晶 | 普通 | 引爆流 |
| 35 | ![图标](../../assets/image/memento/lucky_coin_20260329001538.png) | lucky_coin | 幸运硬币 | 普通 | 通用 |
| 35 | ![图标](../../assets/image/memento/ult_shard_20260329001955.png) | ult_shard | 绝技碎片 | 普通 | 潮汐流 |
| 30 | ![图标](../../assets/image/memento/sharp_blade_20260329001542.png) | sharp_blade | 锋锐之刃 | 普通 | 通用 |
| 30 | ![图标](../../assets/image/memento/tough_charm_20260329001540.png) | tough_charm | 坚韧护符 | 普通 | 通用 |
| 30 | ![图标](../../assets/image/memento/magic_lens_20260329001539.png) | magic_lens | 魔力透镜 | 普通 | 通用 |
| 30 | ![图标](../../assets/image/memento/iron_heart_20260329001543.png) | iron_heart | 铁壁之心 | 普通 | 通用 |
| 30 | ![图标](../../assets/image/memento/focus_lens_20260329001659.png) | focus_lens | 聚焦透镜 | 普通 | 纳米流 |
| 30 | ![图标](../../assets/image/memento/gem_polisher_20260329001826.png) | gem_polisher | 宝石打磨器 | 普通 | 引爆流 |
| 30 | ![图标](../../assets/image/memento/iron_skin_20260329002105.png) | iron_skin | 铁皮肤 | 普通 | 坦克流 |
| 25 | ![图标](../../assets/image/memento/swift_boots_20260329001534.png) | swift_boots | 迅捷之靴 | 普通 | 通用 |
| 25 | ![图标](../../assets/image/memento/nano_seed_20260329001700.png) | nano_seed | 纳米种子 | 普通 | 纳米流 |
| 25 | ![图标](../../assets/image/memento/combo_charm_20260329001931.png) | combo_charm | 连击挂饰 | 普通 | 潮汐流 |
| 25 | ![图标](../../assets/image/memento/thick_hide_20260329002103.png) | thick_hide | 厚皮 | 普通 | 坦克流 |

---

## 十、设计检查清单

每设计一个新纪念品时，检查以下问题：

- [ ] **它鼓励什么行为？** — 拿到后玩家会怎么改变操作？
- [ ] **它属于哪条 Build 路线？** — 还是通用型？
- [ ] **它和哪些纪念品有协同？** — 列出至少 1 个组合
- [ ] **它有对应的技术 Hook 吗？** — 查看 tech-hooks.md 确认
- [ ] **数值合理吗？** — 不会太强导致必拿，也不会太弱无人问津
- [ ] **措辞清晰吗？** — 效果描述 ≤20 字，玩家一看就懂
- [ ] **价值定了吗？** — 参考品质基准 × 强度系数
