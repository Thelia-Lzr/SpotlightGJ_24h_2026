-- ============================================================================
-- Core/EventBus.lua - 事件总线
-- 模块间解耦通信，支持 on/off/emit
-- ============================================================================

local EventBus = {}

---@type table<string, table<function, boolean>>
local listeners_ = {}

--- 注册事件监听
---@param event string 事件名
---@param callback function 回调函数
function EventBus.on(event, callback)
    if not listeners_[event] then
        listeners_[event] = {}
    end
    listeners_[event][callback] = true
end

--- 移除事件监听
---@param event string 事件名
---@param callback function 回调函数
function EventBus.off(event, callback)
    if listeners_[event] then
        listeners_[event][callback] = nil
    end
end

--- 发射事件
---@param event string 事件名
---@param ... any 事件参数
function EventBus.emit(event, ...)
    if not listeners_[event] then return end
    for callback, _ in pairs(listeners_[event]) do
        callback(...)
    end
end

--- 清除所有监听
function EventBus.clear()
    listeners_ = {}
end

return EventBus
