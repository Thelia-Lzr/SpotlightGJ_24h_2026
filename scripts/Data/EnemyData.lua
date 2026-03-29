-- ============================================================================
-- Data/EnemyData.lua - 敌机数据索引
-- 根据 id 查找并创建敌机实例
-- ============================================================================

local Scarecrow      = require("Enemy.Scarecrow")
local Slime          = require("Enemy.Slime")
local StoneGolem     = require("Enemy.StoneGolem")
local ManEaterFlower     = require("Enemy.ManEaterFlower")
local SilenceStoneGolem  = require("Enemy.SilenceStoneGolem")

local EnemyData = {}

-- 注册表：id → 构造函数
local registry_ = {
    Scarecrow      = Scarecrow.new,
    Slime          = Slime.new,
    StoneGolem     = StoneGolem.new,
    ManEaterFlower     = ManEaterFlower.new,
    SilenceStoneGolem  = SilenceStoneGolem.new,
}

--- 根据 id 创建敌机实例
--- 支持 "Elite_" 前缀自动创建精英版本（如 "Elite_StoneGolem"）
---@param id string 敌机 id（如 "Scarecrow"、"Elite_StoneGolem"）
---@return table|nil enemy EnemyBase 子类实例
function EnemyData.create(id)
    -- 检查是否为精英版本
    local isElite = false
    local baseId = id
    if id:sub(1, 6) == "Elite_" then
        isElite = true
        baseId = id:sub(7)
    end

    local ctor = registry_[baseId]
    if not ctor then
        print(string.format("[EnemyData] ERROR: Unknown enemy id '%s'", id))
        return nil
    end

    return ctor(isElite)
end

--- 获取所有已注册的敌机 id 列表
---@return string[]
function EnemyData.getRegisteredIds()
    local ids = {}
    for id, _ in pairs(registry_) do
        ids[#ids + 1] = id
    end
    return ids
end

return EnemyData
