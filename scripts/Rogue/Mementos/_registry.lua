-- ============================================================================
-- Rogue/Mementos/_registry.lua - 纪念品注册表
-- 集中管理所有纪念品模块的加载，供 MementoData.lua 使用
-- ============================================================================

local Registry = {}

--- 所有纪念品模块路径
local MODULE_PATHS = {
    -- ===== Common (14) =====
    "Rogue.Mementos.sharp_blade",
    "Rogue.Mementos.tough_charm",
    "Rogue.Mementos.magic_lens",
    "Rogue.Mementos.iron_heart",
    "Rogue.Mementos.swift_boots",
    "Rogue.Mementos.lucky_coin",
    "Rogue.Mementos.focus_lens",
    "Rogue.Mementos.nano_seed",
    "Rogue.Mementos.charge_crystal",
    "Rogue.Mementos.combo_charm",
    "Rogue.Mementos.ult_shard",
    "Rogue.Mementos.iron_skin",
    "Rogue.Mementos.thick_hide",
    "Rogue.Mementos.gem_polisher",

    -- ===== Uncommon (27) =====
    "Rogue.Mementos.regen_seed",
    "Rogue.Mementos.antidote_vial",
    "Rogue.Mementos.life_drain",
    "Rogue.Mementos.flame_mark",
    "Rogue.Mementos.first_blood",
    "Rogue.Mementos.shop_discount",
    "Rogue.Mementos.rest_plus",
    "Rogue.Mementos.reflect_shield",
    "Rogue.Mementos.shield_overflow",
    "Rogue.Mementos.pain_fuel",
    "Rogue.Mementos.regen_armor",
    "Rogue.Mementos.counter_master",
    "Rogue.Mementos.weakness_scan",
    "Rogue.Mementos.trophy_hunter",
    "Rogue.Mementos.merchant_mark",
    "Rogue.Mementos.event_compass",
    "Rogue.Mementos.nano_amplifier",
    "Rogue.Mementos.slow_decay",
    "Rogue.Mementos.vital_surge",
    "Rogue.Mementos.adjust_echo",
    "Rogue.Mementos.breaker_fang",
    "Rogue.Mementos.gem_eye",
    "Rogue.Mementos.spark_plug",
    "Rogue.Mementos.prism_core",
    "Rogue.Mementos.chain_amplifier",
    "Rogue.Mementos.cascade_echo",
    "Rogue.Mementos.tidal_force",
    "Rogue.Mementos.gravity_well",
    "Rogue.Mementos.glass_cannon",
    "Rogue.Mementos.blood_pact",
    "Rogue.Mementos.gambler_dice",

    -- ===== Rare (8) =====
    "Rogue.Mementos.nano_perpetual",
    "Rogue.Mementos.nano_burst",
    "Rogue.Mementos.chain_ring",
    "Rogue.Mementos.berserker_soul",
    "Rogue.Mementos.one_shot",
    "Rogue.Mementos.detonator_core",
    "Rogue.Mementos.gem_forge",
    "Rogue.Mementos.eternal_tide",
    "Rogue.Mementos.combo_king",
    "Rogue.Mementos.fortress",
    "Rogue.Mementos.thorns_aura",
    "Rogue.Mementos.chapter_keystone",

    -- ===== Legendary (2) =====
    "Rogue.Mementos.nitroglycerin",
    "Rogue.Mementos.final_prism",
}

--- 加载所有纪念品模块，返回纪念品数据列表
---@return table[] mementos 成功加载的纪念品数据列表
function Registry.loadAll()
    local mementos = {}
    for _, path in ipairs(MODULE_PATHS) do
        local ok, m = pcall(require, path)
        if ok and type(m) == "table" and m.id then
            mementos[#mementos + 1] = m
        else
            log:Write(LOG_WARNING, "[MementoRegistry] Failed to load: " .. path
                .. (not ok and (" - " .. tostring(m)) or ""))
        end
    end
    log:Write(LOG_INFO, "[MementoRegistry] Loaded " .. #mementos .. "/" .. #MODULE_PATHS .. " mementos")
    return mementos
end

return Registry
