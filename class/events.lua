local Dispatch = require 'class.dispatch'
---@type LuaClass.Internal.Events
local M        = {}

function M.new(signature, context)
    local listeners, closed = {}, false
    local methods = {}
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
    local function close()
        closed = true
        for _, slot in ipairs(listeners) do slot.callback = nil end
        listeners = {}
    end
    return endpoint, close
end

return M
