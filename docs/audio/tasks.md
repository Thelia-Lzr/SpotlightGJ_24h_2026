# 音效生成任务计划

> 版本: v0.1
>
> 音效设计参考: [sound-design.md](../sound-design.md)
>
> 输出目录: `assets/audio/sfx/`
>
> 生成工具: ElevenLabs AI Sound Effect (text_to_sound_effect / batch_sound_effects)

---

## 总览

共 **67 个**音效，分 **6 个阶段**执行。每阶段完成后应进行试听验收，确认风格统一、频率搭配合理后再进入下一阶段。

| 阶段 | 内容 | 数量 | 核心目标 |
|------|------|------|---------|
| Phase 1 | 棋盘核心 + Thelia Token | 11 | 三消手感 + 角色辨识度 |
| Phase 2 | 战斗伤害 + Combo 连锁 | 12 | 打击反馈 + 连锁爽快感 |
| Phase 3 | 特殊宝石 + Thelia 技能 + Scarecrow 全部 | 27 | 策略深度 + 角色技能演出 + 稻草人 |
| Phase 4 | 敌方行动 + 立绘/会心 | 11 | 对手威胁感 + 状态反馈 |
| Phase 5 | 肉鸽地图 + UI | 13 | 探索氛围 + 界面完整性 |
| Phase 6 | Aqua 专属 | 待定 | 新角色上线时补充 |

---

## Phase 1: 棋盘核心 + Thelia Token

> **目标**: 让三消棋盘"能听"，建立基础操作手感；同时确立 Thelia 的角色音效辨识度。
>
> **验收标准**: 连续进行 10 次消除操作，音效节奏自然、不刺耳、不单调。Token 音效与通用消除音有明显区分。

### 批次 1-1: 棋盘操作（7 个）

| 编号 | 文件名 | prompt (English) | 时长 | 备注 |
|------|--------|-----------------|------|------|
| B01 | `b01_gem_select.ogg` | Short bright crystal tap sound, high-pitched glass chime, clean UI feedback click | ~0.5s | 轻脆确认感 |
| B02 | `b02_gem_swap.ogg` | Quick smooth swoosh sound, two glass objects sliding past each other, magical breeze | ~0.5s | 滑动交换感 |
| B03 | `b03_gem_swap_fail.ogg` | Dull thud, muted blocked impact, low wooden knock, error feedback | ~0.5s | 沉闷拒绝感 |
| B04 | `b04_match_3.ogg` | Crisp glass shattering, three small crystals breaking simultaneously, bright and clean | ~0.5s | 清脆基础消除 |
| B05 | `b05_match_4.ogg` | Powerful crystal burst with metallic resonance, four gems exploding, heavier than basic match | ~0.5s | 金属共鸣递进 |
| B06 | `b06_match_5.ogg` | Epic crystal explosion with deep bass shockwave, five gems detonating, cinematic impact with sparkle | ~1.0s | 低频冲击高潮 |
| B07 | `b07_gem_drop.ogg` | Gentle raindrop on water surface, tiny crystal landing softly, light plinking sound | ~0.5s | 轻盈下落 |

### 批次 1-2: Thelia Token（4 个）

| 编号 | 文件名 | prompt (English) | 时长 | 备注 |
|------|--------|-----------------|------|------|
| TH-T01 | `th_t01_token_spawn.ogg` | Tiny robot powering on, cute electronic beep followed by small motor whir, sci-fi miniature machine activation | ~0.5s | 机器人启动 |
| TH-T02 | `th_t02_token_match.ogg` | Small delivery robot completing task, pleasant electronic doorbell chime with conveyor belt whir, satisfying digital ding-dong | ~0.5s | 送达完成感 |
| TH-T03 | `th_t03_token_match4.ogg` | Multiple tiny robots working simultaneously, rapid electronic beeps and mechanical buzzing, efficient assembly line sound | ~0.5s | 多机器人效率 |
| TH-T04 | `th_t04_token_match5.ogg` | Robot squad completing mission, ascending electronic musical scale with harmonic chord resolution, triumphant digital fanfare | ~1.0s | 编队完成华丽 |

### Phase 1 验收检查

- [ ] B04→B05→B06 频率递进自然，低频逐步增加
- [ ] B01 足够轻，不会在高频操作时产生听觉疲劳
- [ ] B07 足够短且柔和，连续下落时不刺耳
- [ ] TH-T01~T04 与 B04~B06 有明显音色区分（电子/机械 vs 水晶/玻璃）
- [ ] TH-T02→T03→T04 有类似 B04→B06 的递进感但保持机器人主题

---

## Phase 2: 战斗伤害 + Combo 连锁

> **目标**: 建立完整的打击反馈循环 — 消除宝石 → 造成伤害 → 听到打击音 → 感受到力量。Combo 递进让连锁有"越来越嗨"的感觉。
>
> **验收标准**: 模拟一次完整战斗回合（消除→伤害→护盾→combo），音效链条流畅、层次分明。

### 批次 2-1: 战斗伤害（8 个）

| 编号 | 文件名 | prompt (English) | 时长 | 备注 |
|------|--------|-----------------|------|------|
| D01 | `d01_physical_hit.ogg` | Sharp sword slash impact on metal armor, blade cutting with metallic clang, melee combat hit | ~0.5s | 金属劈砍 |
| D02 | `d02_magical_hit.ogg` | Magical energy bolt impact, arcane spark with electric crackle aftermath, spell hitting target | ~0.5s | 魔法弹击中 |
| D03 | `d03_shield_generate.ogg` | Energy crystallization forming protective barrier, hexagonal force field powering up with resonant hum | ~1.0s | 能量结晶护盾 |
| D04 | `d04_shield_block.ogg` | Force field deflecting attack, metallic energy shield clang, bright protective barrier impact | ~0.5s | 护盾弹开攻击 |
| D05 | `d05_shield_break.ogg` | Hexagonal energy shield shattering into fragments, glass-like barrier cracking and dissolving | ~1.0s | 护盾碎裂 |
| D06 | `d06_take_damage.ogg` | Heavy body impact, dull fleshy hit with low bass thud, painful blunt damage received | ~0.5s | 受伤沉闷冲击 |
| D07 | `d07_damage_number.ogg` | Very short subtle tick, tiny UI number popup sound, minimal high-pitched click | ~0.5s | 极短数字标记 |
| D08 | `d08_critical_hit.ogg` | Devastating critical strike, glass shattering with deep bass explosion, powerful impact with bright sparkle overlay | ~1.0s | 会心全频段爆发 |

### 批次 2-2: Combo 连锁（4 个）

| 编号 | 文件名 | prompt (English) | 时长 | 备注 |
|------|--------|-----------------|------|------|
| C01 | `c01_combo_x2.ogg` | Two gentle ascending chime notes, light double ding, subtle combo indicator | ~0.5s | 轻微升调 |
| C02 | `c02_combo_x3.ogg` | Three ascending musical chime notes with slight reverb, bright triple ding getting louder, exciting combo | ~0.5s | 明显升调+回响 |
| C03 | `c03_combo_x4.ogg` | Four ascending power chimes with rumbling bass undertone, dramatic combo escalation with screen shake feeling | ~1.0s | 升调+低频轰鸣 |
| C04 | `c04_combo_x5.ogg` | Epic ascending five-note fanfare with deep bass impact and sparkling high overtones, ultimate combo explosion, triumphant | ~1.5s | 全频段华丽爆发 |

### Phase 2 验收检查

- [ ] D01（物理）和 D02（魔法）音色差异明显（金属 vs 能量）
- [ ] D03→D04→D05 护盾生命周期听感完整（生成→挡住→碎裂）
- [ ] D06 低频足够沉但不会让人不适
- [ ] D08 在 D01/D02 基础上有明显强化感
- [ ] C01→C02→C03→C04 音阶递进清晰，每层低频增量可感知
- [ ] C04 作为全频段爆发，与 B06（5消）有差异化（combo 偏音乐/胜利感，5消偏爆炸/碎裂感）

---

## Phase 3: 特殊宝石 + Thelia 技能 + Scarecrow 全部

> **目标**: 补齐策略性操作的音效反馈（特殊宝石的生成与触发），Thelia 的完整技能音效演出，以及 Scarecrow 的全部专属音效（token + 技能）。
>
> **验收标准**: 特殊宝石生成→触发有"蓄力→释放"的听觉节奏；技能音效与 Thelia 的科技主题一致；Scarecrow 音效偏田野/诙谐，与正式敌人形成对比。

### 批次 3-1: 特殊宝石（6 个）

| 编号 | 文件名 | prompt (English) | 时长 | 备注 |
|------|--------|-----------------|------|------|
| G01 | `g01_stripe_create.ogg` | Electric spark charging up, lightning crackle forming into a line, energy gathering into stripe pattern | ~0.5s | 闪电蓄能 |
| G02 | `g02_stripe_trigger.ogg` | Laser beam sweeping across surface, directional energy wave cutting through crystals in a line | ~1.0s | 激光扫射 |
| G03 | `g03_rainbow_create.ogg` | Magical prismatic crystal resonance, ascending shimmering tones creating rainbow aura, ethereal sparkle | ~1.0s | 彩虹华丽升调 |
| G04 | `g04_rainbow_trigger.ogg` | Massive prismatic explosion, hundreds of crystals shattering simultaneously with orchestral swell, magical chain reaction | ~1.5s | 交响爆发群碎 |
| G05 | `g05_bomb_create.ogg` | Compressed energy implosion, air being sucked inward with low rumble, bomb being armed with ticking pressure | ~0.5s | 沉闷压缩蓄力 |
| G06 | `g06_bomb_explode.ogg` | Heavy explosion with glass shrapnel, deep bass detonation with high-pitched crystal debris scattering, powerful bomb blast | ~1.5s | 重磅爆炸+碎片 |

### 批次 3-2: Thelia 调整技能「纳米修复」（4 个）

| 编号 | 文件名 | prompt (English) | 时长 | 备注 |
|------|--------|-----------------|------|------|
| TH-S01 | `th_s01_nano_repair.ogg` | Futuristic nano-particle healing sound, electronic data stream transitioning to warm restoration chord, tiny machines assembling | ~1.0s | 科技修复，冷转暖 |
| TH-S02 | `th_s02_nano_buff_gain.ogg` | Tiny mechanical click and lock, micro gear engaging with brief electric hum, precise robotic component snap | ~0.5s | 机械咬合脉冲 |
| TH-S03 | `th_s03_nano_extra_damage.ogg` | Very brief electric zap, tiny spark discharge, subtle sci-fi micro shock | ~0.5s | 极短微弱电击 |
| TH-S04 | `th_s04_nano_buff_decay.ogg` | Fading electronic hum descending in pitch, machine powering down gently, energy dissipating softly | ~0.5s | 能量渐弱下行 |

### 批次 3-3: Thelia 战技「共振引爆」（4 个）

| 编号 | 文件名 | prompt (English) | 时长 | 备注 |
|------|--------|-----------------|------|------|
| TH-S05 | `th_s05_battle_charge_up.ogg` | Mechanical gear clicking with energy injection pulse, brief sci-fi power cell charging | ~0.5s | 齿轮充能 |
| TH-S06 | `th_s06_battle_ready.ogg` | Pulsating electronic resonance loop, steady sci-fi energy beacon, rhythmic power core humming ready to fire | ~3.0s | 循环脉冲就绪 |
| TH-S07 | `th_s07_resonance_burst.ogg` | Building electromagnetic charge followed by massive chain detonation, low frequency buildup exploding into rapid-fire crystal bursts, EMP shockwave | ~2.0s | 蓄力→连锁引爆 |
| TH-S08 | `th_s08_gem_transform.ogg` | Magical transformation chime, object morphing with digital glitch effect, gem changing form with electronic sparkle | ~0.5s | 宝石变形 |

### 批次 3-4: Thelia 大绝「深渊潮汐」（6 个）

| 编号 | 文件名 | prompt (English) | 时长 | 备注 |
|------|--------|-----------------|------|------|
| TH-S09 | `th_s09_ultimate_charge_up.ogg` | Deep ocean pressure building, muffled underwater rumble with high-pitched bubble rising, abyssal energy gathering | ~0.5s | 深海水压聚集 |
| TH-S10 | `th_s10_ultimate_ready.ogg` | Deep tidal waves rhythmically surging with flickering high-frequency energy sparks, oceanic power ready to unleash, looping ambient | ~3.0s | 潮汐涌动循环 |
| TH-S11 | `th_s11_abyss_tide_charge.ogg` | Intensifying deep sea compression, water rushing inward with descending bass drone, suffocating underwater pressure building to critical mass | ~1.5s | 海底压缩蓄力 |
| TH-S12 | `th_s12_abyss_tide_burst.ogg` | Catastrophic tidal wave eruption with tsunami roar, deep blue energy torrent crashing combined with metallic nano-machine swarm shattering, massive cinematic bass impact | ~2.0s | 海啸+纳米碎裂极致爆发 |
| TH-S13 | `th_s13_abyss_tide_destroy.ogg` | Water wave spreading across surface destroying crystals, splashing cascade with rapid crystal cracking sounds, washing destruction | ~1.0s | 水波冲刷碎裂 |
| TH-S14 | `th_s14_abyss_tide_refresh.ogg` | Gentle rain of crystals falling into place, rapid light tinkling drops landing in sequence, refreshing cascade of tiny chimes | ~1.0s | 雨滴般刷新 |

### 批次 3-5: Scarecrow Token — 反制宝石/稻草束（4 个）

| 编号 | 文件名 | prompt (English) | 时长 | 备注 |
|------|--------|-----------------|------|------|
| SC-T01 | `sc_t01_token_spawn.ogg` | Handful of dry straw falling on wooden surface, light rustling hay landing with faint breeze, gentle and harmless | ~0.5s | 稻草落地，轻飘无害 |
| SC-T02 | `sc_t02_token_match.ogg` | Dry straw bundle being pulled apart, crispy grass stalks snapping and scattering, light natural crumbling | ~0.5s | 稻草拆散，干燥细碎 |
| SC-T03 | `sc_t03_token_match4.ogg` | Multiple straw bundles swept by autumn wind, rustling dry leaves and hay swirling, breezy field atmosphere | ~0.5s | 秋风卷草，田野感 |
| SC-T04 | `sc_t04_token_match5.ogg` | Large amount of straw scattering in wind with a distant crow cawing once, dry hay flying everywhere, countryside autumn ambience | ~1.0s | 大量稻草飞散+远处乌鸦叫 |

### 批次 3-6: Scarecrow 技能「摇摇晃晃」（3 个）

| 编号 | 文件名 | prompt (English) | 时长 | 备注 |
|------|--------|-----------------|------|------|
| SC-S01 | `sc_s01_wobble_charge.ogg` | Old wooden pole creaking slightly with straw rustling, gentle rocking scarecrow sound, mild wind blowing through hay | ~0.5s | 木桩嘎吱+稻草沙沙 |
| SC-S02 | `sc_s02_wobble_ready.ogg` | Rhythmic wooden creaking getting louder, unstable scarecrow wobbling on its pole, comical teetering about to fall but not falling, looping | ~3.0s | 循环嘎吱摇晃，像要倒没倒 |
| SC-S03 | `sc_s03_wobble_release.ogg` | Intense rapid wooden creaking and straw flapping building up, then sudden complete silence for a beat, followed by a single distant crow caw, anticlimactic comedic nothing-happened ending | ~1.5s | 剧烈摇晃→突然寂静→乌鸦叫，喜剧落空感 |

### Phase 3 验收检查

- [ ] G01/G03/G05 三种"生成"音各有特色（电子/华丽/沉闷）
- [ ] G02/G04/G06 三种"触发"音力度递进（条纹<彩虹<炸弹）
- [ ] TH-S01 科技感明确，与通用治疗音（P03）有区分
- [ ] TH-S03 足够短且不抢 D01/D02 的主伤害音
- [ ] TH-S06 和 TH-S10 作为循环音效，循环点自然
- [ ] TH-S07（共振引爆）有"蓄力→爆发"的节奏转折
- [ ] TH-S11→S12→S13→S14 大绝演出序列，1.8s 内音效链条流畅、情绪从压迫到释放到平静
- [ ] SC-T01~T04 与 B04~B06（通用消除）和 TH-T01~T04（Thelia Token）音色有明显区分（自然/田野 vs 水晶/电子）
- [ ] SC-T01~T04 无威胁感，消除时不会误导玩家以为有反制效果
- [ ] SC-S03 释放结尾有"什么也没发生"的喜剧落空感
- [ ] SC-S02 循环音效循环点自然

---

## Phase 4: 敌方行动 + 立绘/会心

> **目标**: 补齐敌方威胁感音效和角色状态变化反馈。
>
> **验收标准**: 敌方回合有明确的"现在轮到敌人了"的听觉切换；立绘切换和会心达成有仪式感。

### 批次 4-1: 敌方行动（5 个）

| 编号 | 文件名 | prompt (English) | 时长 | 备注 |
|------|--------|-----------------|------|------|
| E01 | `e01_enemy_turn_start.ogg` | Ominous low drum beat, dark warning tone, heavy bass thud signaling danger approaching | ~1.0s | 沉闷危险鼓点 |
| E02 | `e02_enemy_attack.ogg` | Monster claw swipe, aggressive slashing attack with whooshing air, beast striking | ~0.5s | 利爪挥击 |
| E03 | `e03_enemy_skill_charge.ogg` | Dark energy slowly gathering, ominous low humming growing slightly louder, threatening power buildup | ~0.5s | 黑暗能量聚集 |
| E04 | `e04_enemy_skill_warning.ogg` | Urgent alarm pulsing, red alert warning beeps getting faster, imminent danger signal | ~1.0s | 急促红色警告 |
| E05 | `e05_enemy_skill_release.ogg` | Heavy dark magic blast, deep bass impact with sinister energy release, powerful enemy special attack | ~1.5s | 敌方技能沉重释放 |

### 批次 4-2: 立绘阶段切换（3 个）

| 编号 | 文件名 | prompt (English) | 时长 | 备注 |
|------|--------|-----------------|------|------|
| P01 | `p01_portrait_phase2.ogg` | Fabric tearing and ripping with debris scattering, cloth shredding with small fragments flying, damage transition | ~1.5s | 衣物撕裂+碎片 |
| P02 | `p02_portrait_phase3.ogg` | Heavy fabric tearing with intense shattering, violent ripping combined with bass impact and debris explosion, severe damage | ~2.0s | 更剧烈撕裂+闷响 |
| P03 | `p03_portrait_heal.ogg` | Warm gentle restoration light ascending, soft healing chimes rising upward, soothing repair energy with hopeful tone | ~1.5s | 温暖修复上升 |

### 批次 4-3: 会心阈值达成（3 个）

| 编号 | 文件名 | prompt (English) | 时长 | 备注 |
|------|--------|-----------------|------|------|
| CR01 | `cr01_critical_25.ogg` | Single bright golden chime, subtle power-up notification, soft metallic ding with warm glow | ~0.5s | 金色轻微提示 |
| CR02 | `cr02_critical_50.ogg` | Stronger golden resonance bell, clear power milestone achieved sound, ascending two-tone chime with reverb | ~1.0s | 更强共鸣升级 |
| CR03 | `cr03_critical_100.ogg` | Magnificent golden explosion with full spectrum shimmer, ultimate power achieved fanfare, brilliant flash with deep resonant bell and sparkling overtones | ~1.5s | 全频段金色质变 |

### Phase 4 验收检查

- [ ] E01 有明确的"回合切换"感，与玩家操作音效形成对比（暗/沉 vs 亮/脆）
- [ ] E03→E04→E05 充能→警告→释放，威胁感递进
- [ ] P01→P02 撕裂感递进，P02 比 P01 更剧烈
- [ ] P03 与 P01/P02 情绪反转明显（受伤→治疗）
- [ ] CR01→CR02→CR03 与 C01→C04 (combo) 有区分（combo 偏节奏/音阶，会心偏金色/钟声）

---

## Phase 5: 肉鸽地图 + UI

> **目标**: 补齐非战斗场景的音效，让地图探索和 UI 操作也有完整的听觉体验。
>
> **验收标准**: 在事件选择界面操作一轮（翻牌→选择→获取纪念品→丢弃），音效链条完整自然。

### 批次 5-1: 肉鸽/地图（10 个）

| 编号 | 文件名 | prompt (English) | 时长 | 备注 |
|------|--------|-----------------|------|------|
| R01 | `r01_card_flip.ogg` | Playing card flipping over, crisp paper snap, clean card reveal sound | ~0.5s | 卡牌翻转 |
| R02 | `r02_card_select.ogg` | Firm card placement, satisfying click with slight echo, decisive selection confirmed | ~0.5s | 卡牌选择确认 |
| R03 | `r03_memento_acquire.ogg` | Treasure chest opening with magical item reveal, sparkling reward obtained fanfare, joyful acquisition chime | ~1.5s | 宝箱+物品获取 |
| R04 | `r04_memento_discard.ogg` | Object crumbling to dust, item dissolving sadly, mournful disintegration with fading echo | ~1.0s | 物品消散遗憾 |
| R05 | `r05_water_of_oblivion.ogg` | Mystical water washing over and dissolving paper, gentle flowing water erasing something, cleansing splash | ~1.0s | 水流冲刷溶解 |
| R06 | `r06_enter_shop.ogg` | Cozy shop door bell chiming, welcoming entrance jingle, warm merchant greeting bell | ~1.0s | 温馨门铃 |
| R07 | `r07_purchase_item.ogg` | Coins clinking together, gold coins dropping and jingling, satisfying payment sound | ~0.5s | 金币叮当 |
| R08 | `r08_enter_boss.ogg` | Massive stone gate grinding open with deep bass rumble, ominous door revealing darkness, epic boss entrance | ~2.0s | 石门开启+低频压迫 |
| R09 | `r09_battle_victory.ogg` | Triumphant victory fanfare with ascending brass melody, sparkling celebration with heroic chord resolution, joyful win | ~3.0s | 胜利号角+星光 |
| R10 | `r10_battle_defeat.ogg` | Sorrowful energy fading away, descending mournful tones dissolving into silence, tragic defeat echo | ~2.0s | 能量消散+沉寂 |

### 批次 5-2: UI 通用（3 个）

| 编号 | 文件名 | prompt (English) | 时长 | 备注 |
|------|--------|-----------------|------|------|
| U01 | `u01_button_click.ogg` | Clean minimal UI click, soft digital tap, subtle interface button press | ~0.5s | 通用按钮 |
| U02 | `u02_panel_open.ogg` | Smooth interface panel sliding open, gentle swoosh expanding outward, UI menu appearing | ~0.5s | 面板展开 |
| U03 | `u03_panel_close.ogg` | Interface panel sliding closed, quick inward swoosh, UI menu collapsing | ~0.5s | 面板收起 |

### Phase 5 验收检查

- [ ] R01→R02 翻牌→选择的节奏自然
- [ ] R03 获取纪念品的欢快感 vs R04 丢弃的遗憾感，情绪对比鲜明
- [ ] R08（Boss 出场）是全游戏最有压迫感的音效之一
- [ ] R09 和 R10 作为一局游戏的终点，仪式感充分
- [ ] U01~U03 足够轻和短，高频操作不疲劳

---

## Phase 6: 新角色专属音效（待定）

> 当 Aqua 的技能设计完成后，按以下流程补充。
> Scarecrow 已在 Phase 3 中完成。

### 6.1 Aqua（蓝发水族风）

**前置条件**: Aqua 技能设计完成 + token 形态确定

**音色基调**: 水流/海洋。柔和水声、气泡、贝壳共鸣、珊瑚振动。

| 批次 | 内容 | 数量 |
|------|------|------|
| 6-1a | Aqua Token (AQ-T01~T04) | 4 |
| 6-1b | Aqua 调整技能 | 2~4 |
| 6-1c | Aqua 战技 | 3~5 |
| 6-1d | Aqua 大绝 | 4~6 |

---

## 执行备注

### 批量生成策略

- 每个批次使用 `batch_sound_effects` 一次性生成，减少等待
- 同一批次内的音效风格应保持一致（同一频段、同一场景）
- 循环音效（TH-S06、TH-S10）生成时加 `loop: true`

### 质量控制

- 生成后逐个试听，不合适的重新生成
- 同一批次内的音效**相互对比**，确保层次分明
- 跨批次音效**放在一起对比**，确保不会频率冲突

### 文件管理

- 所有音效输出到 `assets/audio/sfx/` 对应子目录
- 文件名严格按编号命名（见 sound-design.md §七）
- 验收通过后在本文档对应条目标记 `[x]`

---

## 进度追踪

| 阶段 | 状态 | 完成数 / 总数 | 备注 |
|------|------|-------------|------|
| Phase 1 | **已完成** | 11 / 11 | 棋盘 7 + Token 4 |
| Phase 2 | **已完成** | 12 / 12 | 战斗伤害 8 + Combo 4 |
| Phase 3 | **已完成** | 27 / 27 | 特殊宝石 6 + Thelia 技能 14 + Scarecrow 全部 7 |
| Phase 4 | 待执行 | 0 / 11 | |
| Phase 5 | 待执行 | 0 / 13 | |
| Phase 6 | 阻塞 | 0 / 待定 | 等待 Aqua 技能设计 |
| **总计** | | **50 / 74+** | |
