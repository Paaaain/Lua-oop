local Class = require 'class'
local expectError = require 'examples.expect_error'
local T = Class.types

local order = {}
local Base = Class.define('Base', {
    fields = {
        _value = Class.factory(function()
            order[#order + 1] = 'base field'
            return 0
        end, { type = T.number }),
    },
    properties = {
        value = Class.property {
            type = T.number,
            virtual = true,
            get = function(self) return self._value end,
        },
    },
    ctor = function(self, value)
        order[#order + 1] = 'base ctor'
        self._value = value
    end,
    methods = {
        label = Class.method {
            virtual = true,
            params = {},
            returns = { T.string },
            body = function() return 'Base' end,
        },
    },
})

local Derived
Derived = Class.define('Derived', {
    extends = Base,
    fields = {
        name = Class.factory(function()
            order[#order + 1] = 'derived field'
            return 'derived'
        end),
    },
    ctor = Class.method {
        params = { T.number },
        body = function(self, value)
            order[#order + 1] = 'derived ctor'
            Class.super(self, Derived, 'ctor', value)
        end,
    },
    properties = {
        value = Class.property {
            type = T.number,
            override = true,
            get = function(self) return self._value * 2 end,
        },
    },
    methods = {
        label = Class.method {
            override = true,
            final = true,
            params = {},
            returns = { T.string },
            body = function(self) return Class.super(self, Derived, 'label') .. '/' .. self.name end,
        },
    },
})

-- 不声明 ctor 时使用最近继承的构造器。
local Leaf = Class.define('Leaf', { extends = Derived, sealed = true })
local leaf = Leaf(9)
assert(leaf.value == 18 and leaf:label() == 'Base/derived')
assert(table.concat(order, ',') == 'base field,derived field,derived ctor,base ctor')
expectError('cannot inherit sealed class', function()
    Class.define('InvalidLeaf', { extends = Leaf })
end)
expectError('cannot override final member', function()
    Class.define('InvalidOverride', {
        extends = Derived,
        methods = {
            label = Class.method {
                override = true,
                params = {},
                returns = { T.string },
                body = function() return 'invalid' end,
            },
        },
    })
end)

local MissingSuper = Class.define('MissingSuper', {
    extends = Base,
    ctor = function() end,
})
expectError('missing base constructor call', function() MissingSuper(1) end)

local DoubleSuper
DoubleSuper = Class.define('DoubleSuper', {
    extends = Base,
    ctor = function(self, value)
        Class.super(self, DoubleSuper, 'ctor', value)
        Class.super(self, DoubleSuper, 'ctor', value)
    end,
})
expectError('constructor called twice', function() DoubleSuper(1) end)
expectError('active constructor', function() Class.super(leaf, Derived, 'ctor', 1) end)

local Empty = Class.define 'Empty'
assert(Class.is(Empty(), Empty))
expectError('takes no arguments', function() Empty(nil) end)
print 'inheritance: OK'
