local Class = require 'class'
local expectError = require 'examples.expect_error'
local T = Class.types

local function numberOf(operand)
    if type(operand) == 'number' then return operand end
    return operand._value
end

local Value = Class.define('Value', {
    fields = {
        _value = Class.field(0, { type = T.number }),
        __tag = Class.field 'unit',
    },
    properties = { value = Class.property { get = numberOf, type = T.number } },
    ctor = function(self, value) self._value = value end,
    methods = {
        scale = Class.method {
            params = { T.number },
            returns = { T.number },
            body = function(self, factor) return self.value * factor end,
        },
    },
    events = { changed = Class.event { T.number } },
    static = { fields = { unit = Class.field('m', { readonly = true }) } },
    operators = {
        __add = function(a, b) return numberOf(a) + numberOf(b) end,
        __sub = function(a, b) return a.value - b.value end,
        __mul = function(a, b) return a.value * b.value end,
        __div = function(a, b) return a.value / b.value end,
        __idiv = function(a, b) return a.value // b.value end,
        __mod = function(a, b) return a.value % b.value end,
        __pow = function(a, b) return a.value ^ b.value end,
        __unm = function(a) return -a.value end,
        __band = function(a, b) return a.value & b.value end,
        __bor = function(a, b) return a.value | b.value end,
        __bxor = function(a, b) return a.value ~ b.value end,
        __bnot = function(a) return ~a.value end,
        __shl = function(a, b) return a.value << b.value end,
        __shr = function(a, b) return a.value >> b.value end,
        __concat = function(a, b) return tostring(a) .. tostring(b) end,
        __eq = function(a, b) return a.value == b.value end,
        __lt = function(a, b) return a.value < b.value end,
        __le = function(a, b) return a.value <= b.value end,
        __len = function(a) return a.value end,
        __tostring = function(a) return ('Value(%d)'):format(a.value) end,
        __call = function(a, factor) return a:scale(factor) end,
        __pairs = function(a) return next, { value = a.value }, nil end,
    },
})

local a, b = Value(6), Value(2)
assert(a + b == 8 and 2 + a == 8 and a - b == 4 and a * b == 12)
assert(a / b == 3 and a // b == 3 and a % b == 0 and a ^ b == 36 and -a == -6)
assert(a & b == 2 and a | b == 6 and a ~ b == 4 and ~b == -3)
assert(a << b == 24 and a >> b == 1)
assert(a .. b == 'Value(6)Value(2)' and tostring(a) == 'Value(6)')
assert(a == Value(6) and b < a and a <= Value(6))
assert(#a == 6 and a(3) == 18)
assert(rawget(a, '_value') == nil)
local public = {}
for key, value in pairs(a) do public[key] = value end
assert(public.value == 6 and next(public, 'value') == nil)

local LabeledValue = Class.define('LabeledValue', {
    extends = Value,
    operators = { __tostring = function(self) return 'n=' .. self.value end },
})
local labeled = LabeledValue(4)
assert(tostring(labeled) == 'n=4' and labeled + a == 10)
expectError('unsupported or reserved operator', function()
    Class.define('Invalid', { operators = { __index = function() end } })
end)

local description = Class.describe(LabeledValue)
local members = {}
for _, member in ipairs(description.members) do members[member.name] = member end
assert(description.name == 'LabeledValue' and description.kind == 'class' and description.base == Value)
assert(#description.operators == 22)
assert(members.value.readable and not members.value.writable and members.value.readonly)
assert(members._value.visibility == 'protected' and members.__tag.visibility == 'private')
assert(members.unit.static and members.unit.owner == Value)
assert(members.changed.params[1] == T.number)
local signature = members.scale.overloads[1]
assert(signature.owner == Value and signature.params[1] == T.number and signature.returns[1] == T.number)
signature.params[1] = T.string -- 修改的是快照，不是实际方法签名。
assert(labeled:scale(2) == 8)
print 'operators: OK'
