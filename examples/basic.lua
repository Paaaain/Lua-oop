local Class = require 'class'
local expectError = require 'examples.expect_error'
local T = Class.types

local sharedConfig = { step = 2 }
local definition = {
    fields = {
        id = Class.field('', { type = T.string, readonly = true }),
        _count = Class.field(0, { type = T.number }),
        __history = Class.factory(function(self)
            assert(Class.is(self, T.table))
            return {}
        end, { type = T.table }),
        config = Class.field(Class.shared(sharedConfig), { type = T.table }),
        label = Class.field(nil, { type = Class.optional(T.string), visibility = 'public' }),
    },
    properties = {
        count = Class.property {
            type = T.number,
            get = function(self) return self._count end,
            set = function(self, value) self._count = value end,
        },
        last = Class.property {
            type = Class.optional(T.number),
            get = function(self) return self.__history[#self.__history] end,
        },
        resetTo = Class.property {
            type = T.number,
            set = function(self, value) self.count = value end,
        },
    },
    methods = {
        increment = function(self)
            self.count = self.count + self.config.step
            table.insert(self.__history, self.count)
            return self.count
        end,
    },
    ctor = function(self, id) self.id = id end,
    static = {
        fields = {
            unit = Class.field('points', { readonly = true }),
            _total = Class.field(0, { type = T.number }),
            origin = Class.factory(function(owner) return tostring(owner) end),
        },
        properties = {
            total = Class.property {
                type = T.number,
                get = function(owner) return owner._total end,
                set = function(owner, value) owner._total = value end,
            },
        },
        methods = {
            format = function(value) return value .. ' points' end,
        },
    },
}

local Counter = Class.define('Counter', definition)
definition.fields._count = Class.field(100) -- 定义已快照，修改原表不影响构造。
local NamedCounter = Class.define('NamedCounter', { extends = Counter })
local a, b = Counter 'a', NamedCounter 'b'

assert(a.id == 'a' and b.id == 'b' and b.count == 0)
assert(a:increment() == 2 and a.last == 2 and b.last == nil)
assert(a.__history ~= b.__history and a.config == b.config and b.config == sharedConfig)
a.label   = 'demo'
a.note    = { '动态字段' }
a.resetTo = 10
assert(a.count == 10 and a.label == 'demo' and a.note[1] == '动态字段')

NamedCounter.total = 7
assert(Counter.total == 7 and NamedCounter.origin == 'Counter')
assert(Counter.unit == 'points' and NamedCounter.format(7) == '7 points')
expectError('field is readonly', function() a.id = 'other' end)
expectError('field is readonly', function() Counter.unit = 'meters' end)
expectError('property is readonly', function() a.last = 0 end)
expectError('property is not readable', function() return a.resetTo end)
expectError('expected number', function() a.count = '10' end)
expectError('static member is not accessible through instance', function() return a.total end)
expectError('instance member', function() return Counter.count end)
expectError('undeclared static member', function() Counter.note = true end)
expectError('table defaults require', function() Class.field {} end)

assert(Class.typeof(b) == NamedCounter and Class.is(b, Counter))
assert(not Class.is(a, Class.define 'Counter')) -- 同名类也有不同身份。
print 'basic: OK'
