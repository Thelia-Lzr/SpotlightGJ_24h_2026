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
}

-- 宝石图片资源路径
Config.GEM_IMAGES = {
    attack_physical = "image/gems/gem_sword.png",
    attack_magical  = "image/gems/gem_staff.png",
    defense         = "image/gems/gem_shield.png",
    adjust          = "image/gems/gem_scope.png",
    -- charge 和 counter 由 BattleConfig 动态设定
}

-- 充能宝石形态 → 图片映射
Config.CHARGE_IMAGES = {
    gear = "image/gems/gem_gear.png",
    rune = "image/gems/gem_rune.png",
}

return Config
