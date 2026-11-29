local Class = require 'class'
local expectError = require 'examples.expect_error'
local T = Class.types

local trace = {}
local Base = Class.define('Base', {
    events = {
        changed = Class.event({ T.number }, { visibility = 'protected' }),
        ready = Class.event(),
    },
    static = { events = { globalNotice = Class.event { T.string } } },
    dispose = function() trace[#trace + 1] = 'base' end,
})
local Derived = Class.define('Derived', {
    extends = Base,
    dispose = function(self)
        trace[#trace + 1] = 'derived'
        self:dispose() -- 重入不会再次执行清理钩子。
    end,
})

local a, b = Derived(), Derived()
assert(a.changed ~= b.changed and Derived.globalNotice == Base.globalNotice)
local calls = {}
local cancelSecond, cancelThird
local cancelFirst = a.changed:subscribe(function(value)
    calls[#calls + 1] = 'first:' .. value
    cancelSecond()
    if not cancelThird then
        cancelThird = a.changed:subscribe(function(nextValue)
            calls[#calls + 1] = 'third:' .. nextValue
        end)
    end
end)
cancelSecond = a.changed:subscribe(function(value) calls[#calls + 1] = 'second:' .. value end)
a.changed:emit(1)
a.changed:emit(2)
b.changed:emit(3)
assert(table.concat(calls, ',') == 'first:1,second:1,first:2,third:2')
cancelFirst()
cancelFirst()
expectError('expected number', function() a.changed:emit 'wrong' end)
expectError('expected 0 values, got 1', function() a.ready:emit(nil) end)

local listenerError = {}
local cancelFailure = a.ready:subscribe(function() error(listenerError) end)
local completed = 0
local cancelReady = a.ready:subscribe(function() completed = completed + 1 end)
local ok, failure = pcall(function() a.ready:emit() end)
assert(not ok and failure == listenerError and completed == 0)
cancelFailure()
a.ready:emit()
assert(completed == 1)

local notice
local cancelNotice = Derived.globalNotice:subscribe(function(value) notice = value end)
a:dispose()
a:dispose()
assert(table.concat(trace, ',') == 'derived,base')
expectError('event disposed', function() a.changed:emit(1) end)
expectError('event disposed', function() a.ready:subscribe(function() end) end)
cancelReady() -- 释放后取消订阅仍然安全。
Base.globalNotice:emit '实例释放后，静态事件仍可用'
assert(notice == '实例释放后，静态事件仍可用')
cancelNotice()
b:dispose()

local disposeError = {}
local Faulty = Class.define('Faulty', {
    extends = Base,
    dispose = function() error(disposeError) end,
})
local faulty = Faulty()
ok, failure = pcall(function() faulty:dispose() end)
assert(not ok and failure == disposeError and trace[5] == 'base')
expectError('event disposed', function() faulty.ready:emit() end)

---@type LuaClass.EventEndpoint?
local captured
local FailedCtor = Class.define('FailedCtor', {
    events = { ready = Class.event() },
    ctor = function(self)
        captured = self.ready
        self:dispose() -- 构造期间不允许释放；失败后库关闭已创建的实例事件。
    end,
})
expectError('cannot dispose during construction', function() FailedCtor() end)
local failedEndpoint = assert(captured)
expectError('event disposed', function() failedEndpoint:emit() end)
print 'events: OK'
