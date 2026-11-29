local Class = require 'class'
local expectError = require 'examples.expect_error'
local T = Class.types
local optionalString = Class.optional(T.string)

local Formatter = Class.define('Formatter', {
    fields = { prefix = Class.field('', { type = T.string }) },
    ctor = Class.overload {
        Class.method { params = {}, body = function(self) self.prefix = '#' end },
        Class.method { params = { T.string }, body = function(self, prefix) self.prefix = prefix end },
    },
    methods = {
        format = Class.overload {
            Class.method {
                params = {},
                returns = { T.string },
                body = function() return '(无参数)' end,
            },
            Class.method {
                params = { T.any },
                returns = { T.string },
                body = function(_, value) return 'any:' .. tostring(value) end,
            },
            Class.method {
                params = { T.number },
                returns = { T.string },
                body = function(self, value) return self.prefix .. value end,
            },
            Class.method {
                params = { T['nil'] },
                returns = { T.string },
                body = function() return '(显式 nil)' end,
            },
        },
        tuple = Class.method {
            params = { T.number, optionalString, optionalString },
            returns = { T.number, optionalString, optionalString },
            body = function(_, ...) return ... end,
        },
        wrongReturn = Class.method {
            params = {}, -- 无 returns 等同于零返回值，不等同于返回 nil。
            body = function() return nil end,
        },
        count = function(_, ...) return select('#', ...) end,
    },
    static = {
        methods = {
            convert = Class.overload {
                Class.method {
                    params = { T.number },
                    returns = { T.string },
                    body = function(value) return tostring(value) end,
                },
                Class.method {
                    params = { T.string },
                    returns = { T.string },
                    body = function(value) return value:upper() end,
                },
            },
        },
    },
})

local format = Formatter '!'
assert(Formatter():format(2) == '#2' and format:format(2) == '!2')
assert(format:format(true) == 'any:true')
assert(format:format() == '(无参数)' and format:format(nil) == '(显式 nil)')
assert(Formatter.convert(3) == '3' and Formatter.convert 'hi' == 'HI')
assert(format:count(nil, 1, nil) == 3)
local result = table.pack(format:tuple(7, nil, nil))
assert(result.n == 3 and result[1] == 7 and result[2] == nil and result[3] == nil)
expectError('no matching overload', function() format:tuple(7, nil) end)
expectError('no matching overload', function() Formatter.convert(false) end)
expectError('expected 0 values, got 1', function() format:wrongReturn() end)

local Base = Class.define 'Base'
local Derived = Class.define('Derived', { extends = Base })
local Compare = Class.define('Compare', {
    static = {
        methods = {
            choose = Class.overload {
                Class.method {
                    params = { Base, Derived },
                    returns = { T.string },
                    body = function() return '右侧更具体' end,
                },
                Class.method {
                    params = { Derived, Base },
                    returns = { T.string },
                    body = function() return '左侧更具体' end,
                },
            },
        },
    },
})
assert(Compare.choose(Base(), Derived()) == '右侧更具体')
assert(Compare.choose(Derived(), Base()) == '左侧更具体')
expectError('ambiguous overload', function() Compare.choose(Derived(), Derived()) end)
print 'overloads: OK'
