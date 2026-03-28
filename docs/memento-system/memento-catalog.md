# 纪念品词条目录

> 版本: v0.1（初版方案讨论稿）
> 按 Build 路线 + 品质分类

---

## 阅读说明

- **触发 Hook** 列标注了该纪念品需要的技术触发点，对应 [tech-hooks.md](./tech-hooks.md)
- 标记 `[现有]` 的为已实现纪念品，标记 `[新增]` 的为建议新增
- 数值均为初版草案，待平衡调整

---

## 一、通用型（不绑定特定 Build）

### 普通

| ID | 名称 | 效果 | 触发 Hook | 状态 |
|----|------|------|-----------|------|
| sharp_blade | 锋锐之刃 | ATK +2 | `on_battle_start`（属性加成） | [现有] |
| tough_charm | 坚韧护符 | 最大 HP +20 | `on_battle_start` | [现有] |
| magic_lens | 魔力透镜 | MAG +2 | `on_battle_start` | [现有] |
| iron_heart | 铁壁之心 | DEF +2 | `on_battle_start` | [现有] |
| swift_boots | 迅捷之靴 | 每场战斗的**第一回合**获得 5 点护盾 | `on_battle_start` | [新增] |
| lucky_coin | 幸运硬币 | 战斗胜利后金币 +30% | `on_battle_victory` | [新增] |

### 稀有

| ID | 名称 | 效果 | 触发 Hook | 状态 |
|----|------|------|-----------|------|
| regen_seed | 回生之种 | 每回合结束恢复 3 HP | `on_turn_end` | [现有] |
| antidote_vial | 毒抗药剂 | 受到中毒伤害 -1 | `on_debuff_damage` | [现有] |
| life_drain | 生命汲取 | 击败敌人时恢复 5 HP | `on_enemy_killed` | [现有] |
| first_blood | 先手之刃 | 每场战斗的**第一次消除**伤害 ×1.5 | `on_gems_settled`（首次标记） | [新增] |
| shop_discount | 旅商信物 | 商店价格 -20% | `on_shop_enter`（价格修正） | [新增] |
| rest_plus | 温泉石 | 休息事件回复量 +50% | `on_rest_event`（回复修正） | [新增] |

---

## 二、纳米流（调整宝石 / 纳米机械 / 持续伤害）

> **核心思路**: 最大化纳米机械层数，靠每颗宝石附带的额外伤害碾压。

### 普通

| ID | 名称 | 效果 | 触发 Hook | 状态 |
|----|------|------|-----------|------|
| nano_seed | 纳米种子 | 调整宝石消除时额外恢复 2 HP | `on_gem_cleared(type=adjust)` | [新增] |
| focus_lens | 聚焦透镜 | FOCUS +0.3（会心值获取速度提升） | `on_battle_start`（属性加成） | [新增] |

### 稀有

| ID | 名称 | 效果 | 触发 Hook | 状态 |
|----|------|------|-----------|------|
| nano_amplifier | 纳米增幅器 | 纳米机械每层附加伤害从 1 → **2** | `on_nano_damage_calc` | [新增] |
| slow_decay | 缓释胶囊 | 纳米机械每 **2 回合**才衰减 1 层（而非每回合） | `on_nano_decay` | [新增] |
| adjust_echo | 调整回声 | 消除调整宝石时，有 30% 概率在棋盘上再生成 1 颗调整宝石 | `on_gem_cleared(type=adjust)` + `on_board_fill` | [新增] |
| vital_surge | 生机涌动 | 纳米修复的治疗量 ×1.5 | `on_adjust_heal` | [新增] |

### 史诗

| ID | 名称 | 效果 | 触发 Hook | 状态 |
|----|------|------|-----------|------|
| nano_perpetual | 纳米永动 | 纳米机械**不再衰减**（完全移除回合结束的层数消耗） | `on_nano_decay`（跳过） | [新增] |
| nano_burst | 纳米共振 | 当纳米机械层数 ≥10 时，所有消除的倍率额外 +0.3 | `on_gem_multiplier_calc` | [新增] |

> **涌现组合**: 「纳米永动」+「纳米增幅器」= 纳米层数无限累积，每颗宝石附带 2×层数 的额外伤害，越打越强。

---

## 三、引爆流（特殊宝石 / 战技 / 养板）

> **核心思路**: 在棋盘上积攒特殊宝石，用战技「共振引爆」一波爆发。

### 普通

| ID | 名称 | 效果 | 触发 Hook | 状态 |
|----|------|------|-----------|------|
| charge_crystal | 蓄力水晶 | 每回合战技充能 +1 | `on_turn_end` | [现有] |
| gem_polisher | 宝石打磨器 | 4 消生成的条纹宝石改为生成炸弹宝石 | `on_special_gem_create` | [新增] |

### 稀有

| ID | 名称 | 效果 | 触发 Hook | 状态 |
|----|------|------|-----------|------|
| breaker_fang | 破甲之牙 | 4 消攻击宝石额外 +5 伤害 | `on_gems_settled(match_type=4)` | [现有] |
| gem_eye | 宝石之眼 | 特殊宝石效果 +3 伤害 | `on_special_gem_triggered` | [现有] |
| spark_plug | 起爆器 | 战技释放时，额外随机生成 1 颗条纹宝石 | `on_battle_skill_activate` | [新增] |
| prism_core | 棱镜核心 | 彩虹宝石消除同色宝石时，每颗额外造成 2 伤害 | `on_special_gem_triggered(type=rainbow)` | [新增] |
| chain_amplifier | 连锁增幅 | 特殊宝石触发另一个特殊宝石时，伤害 ×1.5 | `on_special_chain` | [新增] |

### 史诗

| ID | 名称 | 效果 | 触发 Hook | 状态 |
|----|------|------|-----------|------|
| detonator_core | 引爆核心 | 战技「共振引爆」后，被波及的宝石中每 3 颗额外生成 1 颗随机特殊宝石 | `on_battle_skill_settle` | [新增] |
| gem_forge | 宝石熔炉 | 每消除 **10 颗**任意宝石（战斗内累计），在随机位置生成 1 颗特殊宝石 | `on_gem_cleared_counter` | [新增] |

> **涌现组合**: 「引爆核心」+「连锁增幅」= 引爆后生成的新特殊宝石可能触发更多连锁，连锁伤害还有 ×1.5 加成，雪球效应。

---

## 四、潮汐流（combo / 大绝 / 棋盘刷新）

> **核心思路**: 通过 combo 快速积攒大绝，靠大绝的棋盘刷新制造更多 combo，形成正循环。

### 普通

| ID | 名称 | 效果 | 触发 Hook | 状态 |
|----|------|------|-----------|------|
| combo_charm | 连击挂饰 | combo ≥3 时，每次 combo 恢复 2 HP | `on_combo(count>=3)` | [新增] |
| ult_shard | 绝技碎片 | 大绝充能上限 -1（从 5 降至 4） | `on_battle_start`（修改属性） | [新增] |

### 稀有

| ID | 名称 | 效果 | 触发 Hook | 状态 |
|----|------|------|-----------|------|
| chain_ring | 连锁之环 | combo ≥3 时随机消除 2 颗宝石 | `on_combo(count>=3)` | [现有] |
| tidal_force | 潮汐之力 | combo ≥5 时，本次消除所有宝石倍率额外 +0.5 | `on_combo(count>=5)` + `on_gem_multiplier_calc` | [新增] |
| cascade_echo | 级联回声 | 大绝的随机破坏数量 +3（MAG+3 效果，但不影响其他 MAG 计算） | `on_ultimate_activate` | [新增] |
| gravity_well | 重力之井 | 宝石下落填充后，有 15% 概率触发一次额外的随机 3 消 | `on_board_fill` | [新增] |

### 史诗

| ID | 名称 | 效果 | 触发 Hook | 状态 |
|----|------|------|-----------|------|
| eternal_tide | 永恒潮汐 | 大绝释放后的 **2 回合**内，combo 充能阈值降为 >1（即每次连锁都充能） | `on_ultimate_activate` + `on_combo` | [新增] |
| combo_king | 连锁之王 | combo 的第 4 次及以后连锁，每次消除的宝石数 ×2 结算（多算一遍） | `on_combo(count>=4)` + `on_gems_settled` | [新增] |

> **涌现组合**: 「永恒潮汐」+「连锁之环」= 大绝后 combo 疯狂充能 → 2 回合内可能再攒满一次大绝 → 大绝循环。

---

## 五、坦克流（防御 / 护盾 / 受伤反击）

> **核心思路**: 靠高防御和护盾扛住伤害，将防御转化为攻击手段。

### 普通

| ID | 名称 | 效果 | 触发 Hook | 状态 |
|----|------|------|-----------|------|
| iron_skin | 铁皮肤 | 每回合开始获得 2 点护盾 | `on_turn_start` | [新增] |
| thick_hide | 厚皮 | 受到伤害 -1（最低扣 1） | `on_player_take_damage` | [新增] |

### 稀有

| ID | 名称 | 效果 | 触发 Hook | 状态 |
|----|------|------|-----------|------|
| reflect_shield | 反射护盾 | 护盾吸收伤害时，反弹 30% 给敌人（向下取整） | `on_shield_absorb` | [新增] |
| shield_overflow | 护盾溢出 | 护盾超出最大值时，溢出部分转化为对敌人的伤害 | `on_shield_generated` | [新增] |
| regen_armor | 再生甲 | HP 低于 50% 时，防御宝石消除额外回复 3 HP | `on_gem_cleared(type=defense)` + HP 条件检查 | [新增] |
| pain_fuel | 痛苦燃料 | 受到伤害时，战技充能 +1 | `on_player_take_damage` | [新增] |

### 史诗

| ID | 名称 | 效果 | 触发 Hook | 状态 |
|----|------|------|-----------|------|
| fortress | 铁壁堡垒 | 护盾上限变为无限；当护盾 ≥30 时，每次消除额外对敌人造成「当前护盾值 ×10%」的伤害（向下取整） | `on_shield_generated` + `on_gems_settled` | [新增] |
| thorns_aura | 荆棘领域 | 受到敌人攻击时，自动消除棋盘上 3 颗随机攻击宝石（视为间接破坏） | `on_player_take_damage` + `on_board_auto_clear` | [新增] |

> **涌现组合**: 「铁壁堡垒」+「反射护盾」= 叠高护盾 → 每次消除附带护盾伤害 + 敌人攻击被反弹，攻防一体。

---

## 六、风险代价型（高收益高风险）

> **设计意图**: 制造"要不要拿"的纠结时刻，让取舍更有趣。

### 稀有

| ID | 名称 | 效果 | 代价 | 触发 Hook |
|----|------|------|------|-----------|
| glass_cannon | 玻璃大炮 | ATK 和 MAG ×2 | 最大 HP 减半 | `on_battle_start` |
| blood_pact | 血之契约 | 每次消除攻击宝石额外 +3 伤害 | 每回合开始失去 2 HP | `on_gem_cleared(type=attack)` + `on_turn_start` |
| gambler_dice | 赌徒骰子 | 每次消除结算时，伤害随机 ×0.5 或 ×2.0（50/50） | — （风险即代价） | `on_gem_multiplier_calc` |

### 史诗

| ID | 名称 | 效果 | 代价 | 触发 Hook |
|----|------|------|------|-----------|
| berserker_soul | 狂战士之魂 | HP 越低伤害越高：每损失 10% HP → 所有伤害 +10% | 无法获得护盾 | `on_gems_settled` + `on_shield_generated`（阻止） |
| one_shot | 一发入魂 | 每场战斗第一次消除伤害 ×5 | 之后每次消除伤害 -20% | `on_gems_settled`（首次标记 + 后续减益） |

---

## 七、敌人交互型

> **设计意图**: 根据遇到的敌人类型产生不同价值，增加局内决策的不确定性。

### 稀有

| ID | 名称 | 效果 | 触发 Hook |
|----|------|------|-----------|
| counter_master | 反制大师 | 反制宝石消除时效果触发 2 次 | `on_gem_cleared(type=counter)` |
| weakness_scan | 弱点扫描 | 战斗开始时显示敌人所有技能信息（正常是隐藏充能技能描述的） | `on_battle_start` |
| trophy_hunter | 奖杯猎人 | 击杀精英怪时额外获得 1 个纪念品选择机会 | `on_elite_killed` |

---

## 八、特殊获取渠道纪念品（非战斗掉落）

> 从商店购买、随机事件获得等渠道独占的纪念品。

| ID | 名称 | 效果 | 获取渠道 | 品质 |
|----|------|------|---------|------|
| merchant_mark | 商人印记 | 每次进入商店恢复 10 HP | 商店购买 | 稀有 |
| event_compass | 事件罗盘 | 遗忘之水使用后，新抽取的事件卡牌品质提升 | 随机事件 | 稀有 |
| chapter_keystone | 章节基石 | 通过 Boss 后，所有纪念品效果 +20% | 章节奖励 | 史诗 |

---

## 九、设计检查清单

每设计一个新纪念品时，检查以下问题：

- [ ] **它鼓励什么行为？** — 拿到后玩家会怎么改变操作？
- [ ] **它属于哪条 Build 路线？** — 还是通用型？
- [ ] **它和哪些纪念品有协同？** — 列出至少 1 个组合
- [ ] **它有对应的技术 Hook 吗？** — 查看 tech-hooks.md 确认
- [ ] **数值合理吗？** — 不会太强导致必拿，也不会太弱无人问津
- [ ] **措辞清晰吗？** — 效果描述 ≤20 字，玩家一看就懂
