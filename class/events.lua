local Dispatch = require 'class.dispatch'
local M        = {}

--- 创建事件端点及其关闭函数；关闭后拒绝订阅和新的派发。
---@param signature LuaClass.Type[] 事件参数签名。
---@param context string 错误消息上下文。
---@return LuaClass.EventEndpoint endpoint
---@return fun() close
function M.new(signature, context)
    local listeners, closed = {}, false
    local methods = {}
    --- 注册同步监听器；取消函数可重复调用，不影响已创建的派发快照。
    ---@param callback function
    ---@return fun() cancel
    function methods:subscribe(callback)
        assert(not closed, context .. ': event disposed')
        assert(type(callback) == 'function', context .. ': listener must be a function')
        local slot = { callback = callback }
        listeners[#listeners + 1] = slot
        return function()
            for i, item in ipairs(listeners) do
                if item == slot then
                    table.remove(listeners, i)
                    slot.callback = nil
                    break
                end
            end
        end
    end

    --- 先校验参数，再按快照顺序同步调用；异常原样传播并中断本轮派发。
    ---@param ... any
    function methods:emit(...)
        assert(not closed, context .. ': event disposed')
        local args = table.pack(...)
        Dispatch.checkArgs(args, signature, context)
        local snapshot = {}
        for i, slot in ipairs(listeners) do snapshot[i] = slot.callback end
        for _, callback in ipairs(snapshot) do callback(table.unpack(args, 1, args.n)) end
    end

    local endpoint = setmetatable({}, {
        __index     = methods,
        __newindex  = function() error(context .. ': event endpoint is readonly', 2) end,
        __metatable = 'Class event',
    })
    --- 关闭端点并释放监听器引用。
    local function close()
        closed = true
        for _, slot in ipairs(listeners) do slot.callback = nil end
        listeners = {}
    end
    return endpoint, close
end

return M
