-- ============================================================================
-- Battle/MementoManager.lua - 纪念品 Hook 管理器
-- 纪念品系统通过 Hook 回调挂载效果，各子系统在关键节点调用 fireHook
-- 当前为预留框架：提供注册/注销/触发接口，纪念品效果待后续实现
-- ============================================================================

local MementoManager = {}
MementoManager.__index = MementoManager

--- 优先级常量（品质对应）
MementoManager.PRIORITY = {
    COMMON   = 10,
    UNCOMMON = 20,
    RARE     = 30,
    EPIC     = 40,
    LEGENDARY = 50,
}

--- 品质名 → 优先级映射
local RARITY_TO_PRIORITY = {
    common    = MementoManager.PRIORITY.COMMON,
    uncommon  = MementoManager.PRIORITY.UNCOMMON,
    rare      = MementoManager.PRIORITY.RARE,
    epic      = MementoManager.PRIORITY.EPIC,
    legendary = MementoManager.PRIORITY.LEGENDARY,
}

--- 创建 MementoManager 实例
---@return table
function MementoManager.new()
    local self = setmetatable({}, MementoManager)

    -- hookName → { { mementoId, callback, priority }, ... }（按 priority 排序）
    self.hooks_ = {}

    -- mementoId → { hookName1, hookName2, ... }（用于快速注销）
    self.mementoHooks_ = {}

    -- 当前装备的纪念品列表（mementoData 引用）
    self.equipped_ = {}

    -- 战斗内计数器（每场战斗重置）
    self.counters_ = {}

    -- 外部子系统引用（由 main/rogue_main 注入，用于 Hook 上下文自动注入）
    ---@type table|nil
    self.combatState_ = nil
    ---@type table|nil
    self.buffSystem_ = nil

    print("[MementoManager] Initialized")
    return self
end

--- 注入 CombatState 引用（Hook 上下文自动注入用）
---@param combatState table CombatState 实例
function MementoManager:setCombatState(combatState)
    self.combatState_ = combatState
    print("[MementoManager] CombatState injected")
end

--- 注入 BuffSystem 引用（Hook 上下文自动注入用）
---@param buffSystem table BuffSystem 实例
function MementoManager:setBuffSystem(buffSystem)
    self.buffSystem_ = buffSystem
    print("[MementoManager] BuffSystem injected")
end

--- 销毁
function MementoManager:destroy()
    self.hooks_ = {}
    self.mementoHooks_ = {}
    self.equipped_ = {}
    self.counters_ = {}
    self.combatState_ = nil
    self.buffSystem_ = nil
    print("[MementoManager] Destroyed")
end

-- ============================================================================
-- Hook 注册 / 注销
-- ============================================================================

--- 注册 Hook 回调
---@param hookName string Hook 名称（如 "on_gem_cleared"）
---@param mementoId string 纪念品 ID
---@param callback function 回调函数 function(context, mementoData) → table|nil
---@param priority number 优先级（数值越小越先执行）
function MementoManager:registerHook(hookName, mementoId, callback, priority)
    if not self.hooks_[hookName] then
        self.hooks_[hookName] = {}
    end

    -- 添加到 hook 列表
    local entry = {
        mementoId = mementoId,
        callback  = callback,
        priority  = priority or MementoManager.PRIORITY.COMMON,
    }
    local list = self.hooks_[hookName]
    list[#list + 1] = entry

    -- 按优先级排序（小数先执行）
    table.sort(list, function(a, b)
        if a.priority ~= b.priority then
            return a.priority < b.priority
        end
        return false  -- 同优先级保持插入顺序
    end)

    -- 记录该纪念品注册了哪些 hook
    if not self.mementoHooks_[mementoId] then
        self.mementoHooks_[mementoId] = {}
    end
    local mHooks = self.mementoHooks_[mementoId]
    mHooks[#mHooks + 1] = hookName

    print(string.format("[MementoManager] Registered hook: %s <- %s (priority %d)",
        hookName, mementoId, entry.priority))
end

--- 注销指定纪念品的所有 Hook 回调
---@param mementoId string
function MementoManager:unregisterAll(mementoId)
    local hookNames = self.mementoHooks_[mementoId]
    if not hookNames then return end

    for _, hookName in ipairs(hookNames) do
        local list = self.hooks_[hookName]
        if list then
            -- 从后往前移除，避免索引错位
            for i = #list, 1, -1 do
                if list[i].mementoId == mementoId then
                    table.remove(list, i)
                end
            end
        end
    end

    self.mementoHooks_[mementoId] = nil
    print(string.format("[MementoManager] Unregistered all hooks for: %s", mementoId))
end

-- ============================================================================
-- Hook 触发
-- ============================================================================

--- 向 context 注入公共子系统引用（combatState / buffSystem / mementoManager）
--- 仅在 context 中尚未存在对应字段时注入，不覆盖调用方显式传入的值
---@param context table Hook 上下文
function MementoManager:enrichContext_(context)
    if self.combatState_ and not context.combatState then
        context.combatState = self.combatState_
    end
    if self.buffSystem_ and not context.buffSystem then
        context.buffSystem = self.buffSystem_
    end
    if not context.mementoManager then
        context.mementoManager = self
    end
end

--- 触发 Hook（各子系统调用）
--- 对于普通 Hook：依次调用所有回调
--- 对于修正类 Hook：回调可返回修正值，链式叠加
---@param hookName string Hook 名称
---@param context table 上下文数据
---@return table|nil 汇总的修正结果（仅修正类 Hook 有返回值）
function MementoManager:fireHook(hookName, context)
    local list = self.hooks_[hookName]
    if not list or #list == 0 then
        return nil
    end

    -- 自动注入公共引用
    self:enrichContext_(context)

    local result = nil
    local blocked = false

    for _, entry in ipairs(list) do
        if blocked then break end

        -- 查找对应的纪念品数据
        local mementoData = nil
        for _, m in ipairs(self.equipped_) do
            if m.id == entry.mementoId then
                mementoData = m
                break
            end
        end

        local ok, ret = pcall(entry.callback, context, mementoData)
        if not ok then
            print(string.format("[MementoManager] Hook error (%s/%s): %s",
                hookName, entry.mementoId, tostring(ret)))
        elseif ret then
            -- 处理返回值
            if ret.block then
                blocked = true
                result = result or {}
                result.block = true
            else
                result = result or {}
                -- 合并修正值
                for k, v in pairs(ret) do
                    result[k] = v
                end
            end
        end
    end

    return result, blocked
end

--- 触发修正类 Hook（链式处理，前一个回调的返回值影响后续输入）
--- 用于 on_gem_multiplier_calc / on_damage_calc / on_heal_calc 等
---@param hookName string Hook 名称
---@param context table 上下文数据（含可修正字段）
---@param modifyField string 要修正的字段名（如 "baseMultiplier"）
---@return number 最终修正后的值
function MementoManager:fireModifierHook(hookName, context, modifyField)
    local list = self.hooks_[hookName]
    if not list or #list == 0 then
        return context[modifyField] or 0
    end

    -- 自动注入公共引用
    self:enrichContext_(context)

    local currentValue = context[modifyField] or 0

    for _, entry in ipairs(list) do
        local mementoData = nil
        for _, m in ipairs(self.equipped_) do
            if m.id == entry.mementoId then
                mementoData = m
                break
            end
        end

        -- 每次调用前更新 context 中的值
        context[modifyField] = currentValue

        local ok, ret = pcall(entry.callback, context, mementoData)
        if not ok then
            print(string.format("[MementoManager] Modifier hook error (%s/%s): %s",
                hookName, entry.mementoId, tostring(ret)))
        elseif type(ret) == "number" then
            currentValue = ret
        end
    end

    return currentValue
end

-- ============================================================================
-- 装备 / 卸下纪念品
-- ============================================================================

--- 装备纪念品（自动注册所有 Hook）
---@param mementoData table MementoData.POOL 中的纪念品数据
function MementoManager:equip(mementoData)
    if not mementoData or not mementoData.id then return end

    -- 添加到已装备列表
    self.equipped_[#self.equipped_ + 1] = mementoData

    -- 如果纪念品定义了 hooks 字段，自动注册
    if mementoData.hooks then
        local defaultPriority = RARITY_TO_PRIORITY[mementoData.rarity]
            or MementoManager.PRIORITY.COMMON
        for _, hookDef in ipairs(mementoData.hooks) do
            -- hook 定义可通过 priority 字段覆盖默认品质优先级
            local prio = hookDef.priority or defaultPriority
            self:registerHook(hookDef.name, mementoData.id, hookDef.handler, prio)
        end
    end

    print(string.format("[MementoManager] Equipped: %s (%s)",
        mementoData.name or mementoData.id, mementoData.rarity or "?"))
end

--- 卸下纪念品（自动注销所有 Hook）
---@param mementoId string
function MementoManager:unequip(mementoId)
    -- 从已装备列表移除
    for i = #self.equipped_, 1, -1 do
        if self.equipped_[i].id == mementoId then
            table.remove(self.equipped_, i)
            break
        end
    end

    -- 注销所有 Hook
    self:unregisterAll(mementoId)

    print(string.format("[MementoManager] Unequipped: %s", mementoId))
end

--- 获取当前装备的纪念品列表
---@return table[]
function MementoManager:getEquipped()
    return self.equipped_
end

--- 检查是否装备了指定纪念品
---@param mementoId string
---@return boolean
function MementoManager:hasMemento(mementoId)
    for _, m in ipairs(self.equipped_) do
        if m.id == mementoId then
            return true
        end
    end
    return false
end

-- ============================================================================
-- 战斗计数器（每场战斗重置）
-- ============================================================================

--- 重置所有战斗内计数器（包括纪念品自定义计数器）
function MementoManager:resetBattleCounters()
    -- 清空所有计数器（含纪念品自定义的），再设基础计数器
    self.counters_ = {}
    self.counters_.totalCleared = 0     -- 本场累计消除宝石数
    self.counters_.firstSettled = false -- 是否已经结算过第一次消除
end

--- 获取计数器值
---@param key string
---@return any
function MementoManager:getCounter(key)
    return self.counters_[key]
end

--- 设置计数器值
---@param key string
---@param value any
function MementoManager:setCounter(key, value)
    self.counters_[key] = value
end

--- 增加计数器（数字型）
---@param key string
---@param delta number
---@return number newValue
function MementoManager:incrementCounter(key, delta)
    local old = self.counters_[key] or 0
    self.counters_[key] = old + (delta or 1)
    return self.counters_[key]
end

return MementoManager
