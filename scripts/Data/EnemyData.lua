-- ============================================================================
-- Data/EnemyData.lua - 敌机数据索引
-- 根据 id 查找并创建敌机实例
-- ============================================================================

local Scarecrow      = require("Enemy.Scarecrow")
local Slime          = require("Enemy.Slime")
local StoneGolem     = require("Enemy.StoneGolem")
local ManEaterFlower = require("Enemy.ManEaterFlower")

local EnemyData = {}

-- 注册表：id → 构造函数
local registry_ = {
    Scarecrow      = Scarecrow.new,
    Slime          = Slime.new,
    StoneGolem     = StoneGolem.new,
    ManEaterFlower = ManEaterFlower.new,
}

--- 根据 id 创建敌机实例
---@param id string 敌机 id（如 "Scarecrow"）
---@return table|nil enemy EnemyBase 子类实例
function EnemyData.create(id)
    local ctor = registry_[id]
    if not ctor then
        print(string.format("[EnemyData] ERROR: Unknown enemy id '%s'", id))
        return nil
    end
    return ctor()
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
