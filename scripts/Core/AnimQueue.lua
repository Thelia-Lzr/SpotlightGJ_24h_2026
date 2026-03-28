-- ============================================================================
-- Core/AnimQueue.lua - 动画队列
-- 支持 serial（串行）、parallel（并行）、delay、call 操作
-- 通过 run() 启动，每帧 tick 推进
-- ============================================================================

local AnimQueue = {}
AnimQueue.__index = AnimQueue

--- 创建新的动画队列
---@return table
function AnimQueue.new()
    local self = setmetatable({}, AnimQueue)
    self.steps_ = {}       -- 步骤列表
    self.current_ = 0      -- 当前步骤索引
    self.running_ = false
    self.onComplete_ = nil
    return self
end

--- 添加串行步骤：按顺序依次执行
--- fn(done) 执行完毕后调用 done() 进入下一步
---@param fn function(done: function)
---@return table self
function AnimQueue:serial(fn)
    self.steps_[#self.steps_ + 1] = { type = "serial", fn = fn }
    return self
end

--- 添加并行步骤：同时执行多个动画，全部完成后进入下一步
--- fns 是函数数组，每个 fn(done) 完成后调用 done()
---@param fns function[]
---@return table self
function AnimQueue:parallel(fns)
    self.steps_[#self.steps_ + 1] = { type = "parallel", fns = fns }
    return self
end

--- 添加延迟步骤
---@param seconds number
---@return table self
function AnimQueue:delay(seconds)
    self.steps_[#self.steps_ + 1] = { type = "delay", duration = seconds }
    return self
end

--- 添加即时调用步骤（同步执行，不等待）
---@param fn function
---@return table self
function AnimQueue:call(fn)
    self.steps_[#self.steps_ + 1] = { type = "call", fn = fn }
    return self
end

--- 启动队列
---@param onComplete? function 全部完成后的回调
function AnimQueue:run(onComplete)
    self.onComplete_ = onComplete
    self.running_ = true
    self.current_ = 0
    self:advance_()
end

--- 是否正在运行
---@return boolean
function AnimQueue:isRunning()
    return self.running_
end

-- 内部：推进到下一步
function AnimQueue:advance_()
    if not self.running_ then return end

    self.current_ = self.current_ + 1
    if self.current_ > #self.steps_ then
        self.running_ = false
        if self.onComplete_ then
            self.onComplete_()
        end
        return
    end

    local step = self.steps_[self.current_]

    if step.type == "call" then
        step.fn()
        self:advance_()

    elseif step.type == "serial" then
        step.fn(function()
            self:advance_()
        end)

    elseif step.type == "parallel" then
        local total = #step.fns
        local completed = 0
        for i = 1, total do
            step.fns[i](function()
                completed = completed + 1
                if completed >= total then
                    self:advance_()
                end
            end)
        end

    elseif step.type == "delay" then
        step.elapsed_ = 0
        step.waiting_ = true
    end
end

--- 每帧调用，推进延迟步骤
---@param dt number
function AnimQueue:tick(dt)
    if not self.running_ then return end

    local step = self.steps_[self.current_]
    if not step then return end

    if step.type == "delay" and step.waiting_ then
        step.elapsed_ = step.elapsed_ + dt
        if step.elapsed_ >= step.duration then
            step.waiting_ = false
            self:advance_()
        end
    end
end

return AnimQueue
