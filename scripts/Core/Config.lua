-- ============================================================================
-- Core/Config.lua - 全局常量配置
-- 棋盘尺寸、倍率表、动画时长、UI 尺寸常量
-- ============================================================================

local Config = {}

-- 棋盘
Config.BOARD_COLS = 7
Config.BOARD_ROWS = 7
Config.GEM_TYPES_COUNT = 5  -- 基础类型数（不含反制）

-- 消除倍率（攻击/魔法宝石）
Config.MATCH_MULTIPLIER = {
    [3] = 1.0,
    [4] = 1.7,
    [5] = 2.5,
}
Config.INDIRECT_MULTIPLIER = 0.6

-- 防御宝石倍率（较平缓）
Config.DEF_MULTIPLIER = {
    [3] = 1.0,
    [4] = 1.3,
    [5] = 1.7,
}

-- 动画时长（秒）
Config.ANIM = {
    SWAP_DURATION       = 0.15,
    SWAP_FAIL_DURATION  = 0.1,
    REMOVE_HIGHLIGHT    = 0.08,
    REMOVE_SCALE        = 0.2,
    REMOVE_PARTICLE     = 0.3,
    DROP_PER_CELL       = 0.06,
    DROP_MAX            = 0.35,
    LANDING_BOUNCE      = 0.1,
    NEW_GEM_ENTER       = 0.05,
    COMBO_TEXT_IN        = 0.2,
    COMBO_TEXT_STAY      = 0.5,
    COMBO_SHAKE          = 0.15,
    COMBO_FLASH          = 0.2,
    -- 特殊宝石动画时长
    SPECIAL_SYNTHESIS     = 0.40,  -- 特殊宝石合成特效（消除后、下落前）
    SPECIAL_GEN           = 0.45,  -- 特殊宝石生成入场
    SPECIAL_TRIGGER_STRIPE  = 0.40,  -- 条纹扫光
    SPECIAL_TRIGGER_BOMB    = 0.35,  -- 炸弹爆炸
    SPECIAL_TRIGGER_RAINBOW = 0.60,  -- 彩虹连线
    SPECIAL_BREATHING       = 1.5,   -- 覆盖层呼吸周期
}

-- UI 尺寸（CSS 像素，UI.Scale.DEFAULT 下 1px ≈ 1 CSS px）
Config.UI = {
    GEM_SIZE         = 70,   -- 宝石格子尺寸（进一步放大）
    GEM_GAP          = 1,    -- 宝石间距（石盘沟槽较窄）
    GEM_INSET        = 5,    -- 宝石图像内缩（每边留白，确保宝石在石盘格子内）
    BOARD_PADDING    = 73,   -- 棋盘内边距（匹配石盘雕花边框）
    LEFT_COL_WIDTH   = "18%",
    CENTER_COL_WIDTH = "64%",
    RIGHT_COL_WIDTH  = "18%",
    COMBO_FONT_SIZE  = 32,
    INFO_FONT_SIZE   = 14,
}

-- 音效路径
Config.SFX = {
    GEM_SELECT  = "audio/sfx/common/board/b01_gem_select.ogg",
    GEM_SWAP    = "audio/sfx/common/board/b02_gem_swap.ogg",
    SWAP_FAIL   = "audio/sfx/common/board/b03_gem_swap_fail.ogg",
    MATCH_3     = "audio/sfx/common/board/b04_match_3.ogg",
    MATCH_4     = "audio/sfx/common/board/b05_match_4.ogg",
    MATCH_5     = "audio/sfx/common/board/b06_match_5.ogg",
    GEM_DROP    = "audio/sfx/common/board/b07_gem_drop.ogg",
    COMBO_X2    = "audio/sfx/common/combo/c01_combo_x2.ogg",
    COMBO_X3    = "audio/sfx/common/combo/c02_combo_x3.ogg",
    COMBO_X4    = "audio/sfx/common/combo/c03_combo_x4.ogg",
    COMBO_X5    = "audio/sfx/common/combo/c04_combo_x5.ogg",
    -- 战斗命中音效
    PHYSICAL_HIT  = "audio/sfx/common/combat/d01_physical_hit.ogg",
    MAGICAL_HIT   = "audio/sfx/common/combat/d02_magical_hit.ogg",
    SHIELD_GAIN   = "audio/sfx/common/combat/d03_shield_generate.ogg",
    SHIELD_BLOCK  = "audio/sfx/common/combat/d04_shield_block.ogg",
    SHIELD_BREAK  = "audio/sfx/common/combat/d05_shield_break.ogg",
    TAKE_DAMAGE   = "audio/sfx/common/combat/d06_take_damage.ogg",
    DAMAGE_NUMBER = "audio/sfx/common/combat/d07_damage_number.ogg",
    -- 敌方回合音效
    ENEMY_TURN    = "audio/sfx/common/enemy/e01_enemy_turn.ogg",
    ENEMY_ATTACK  = "audio/sfx/common/enemy/e02_enemy_attack.ogg",
    SKILL_CHARGE  = "audio/sfx/common/enemy/e03_skill_charge.ogg",
    SKILL_READY   = "audio/sfx/common/enemy/e04_skill_ready.ogg",
    SKILL_RELEASE = "audio/sfx/common/enemy/e05_skill_release.ogg",
    -- P2: 角色技能音效（Thelia）
    NANO_REPAIR       = "audio/sfx/thelia/t01_nano_repair.ogg",
    NANO_PARTICLE_HIT = "audio/sfx/thelia/t02_nano_particle_hit.ogg",
    BATTLE_SKILL_CAST = "audio/sfx/thelia/t03_battle_skill_cast.ogg",
    ULTIMATE_CAST     = "audio/sfx/thelia/t04_ultimate_cast.ogg",
    ULTIMATE_HIT      = "audio/sfx/thelia/t05_ultimate_hit.ogg",
    GEM_DESTROY       = "audio/sfx/thelia/t06_gem_destroy.ogg",
    -- P2: 暴击系统
    CRIT_THRESHOLD_25  = "audio/sfx/common/combat/d08_crit_tier_25.ogg",
    CRIT_THRESHOLD_50  = "audio/sfx/common/combat/d09_crit_tier_50.ogg",
    CRIT_THRESHOLD_100 = "audio/sfx/common/combat/d10_crit_tier_100.ogg",
    -- P2: Buff 系统
    BUFF_APPLY   = "audio/sfx/common/combat/d11_buff_apply.ogg",
    BUFF_EXPIRE  = "audio/sfx/common/combat/d12_buff_expire.ogg",
    -- 特殊宝石触发音效
    SPECIAL_STRIPE  = "audio/sfx/common/board/b08_stripe_sweep.ogg",
    SPECIAL_BOMB    = "audio/sfx/common/board/b09_bomb_explode.ogg",
    SPECIAL_RAINBOW = "audio/sfx/common/board/b10_rainbow_cascade.ogg",
}

-- 宝石图片映射已内聚到 GemTypes.buildImageMap()，不再在此维护

return Config
