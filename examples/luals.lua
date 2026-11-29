local Class = require 'class'
local T = Class.types

---@class Example.Counter: LuaClass.Instance
---@field value number
---@field add fun(self: Example.Counter, delta: number): number

---@type LuaClass.MethodOptions<fun(self: Example.Counter, delta: number): number>
local add = {
    params = { T.number },
    returns = { T.number },
    body = function(self, delta)
        self.value = self.value + delta
        return self.value
    end,
}

---@type LuaClass.Class<Example.Counter>
local Counter = Class.define('Counter', {
    fields = { value = Class.field(0, { type = T.number }) },
    methods = { add = Class.method(add) },
})

local counter = Counter() -- LuaLS 将实例推导为 Example.Counter。
assert(counter:add(3) == 3 and counter.value == 3)

---@class Example.NumberBox: LuaClass.Instance
---@field value number?

local P = Class.param 'T'
local Box = Class.define('Box', {
    generics = { P },
    fields = { value = Class.field(nil, { type = Class.optional(P) }) },
})

local NumberBox = Box:of(T.number)
---@cast NumberBox LuaClass.Class<Example.NumberBox>
local box = NumberBox()
box.value = 10
assert(box.value == 10)
print 'luals: OK'
