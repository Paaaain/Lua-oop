local Class = require 'class'
local expectError = require 'examples.expect_error'
local T = Class.types

local builtins = {
    { T.any,         nil },
    { T['nil'],      nil },
    { T.boolean,     false },
    { T.number,      2.5 },
    { T.string,      '2' },
    { T.table,       {} },
    { T['function'], function() end },
    { T.thread,      coroutine.create(function() end) },
    { T.userdata,    io.stdout },
}
for _, example in ipairs(builtins) do
    local token, value = example[1], example[2]
    assert(Class.is(value, token))
    if token ~= T.any then assert(Class.typeof(value) == token) end
end
assert(T.cdata ~= nil and not Class.is({}, T.cdata)) -- 标准 Lua 不产生 cdata。
assert(not Class.is('2', T.number))
assert(Class.optional(T.any) == T.any and Class.optional(T['nil']) == T['nil'])
assert(Class.optional(Class.optional(T.number)) == Class.optional(T.number))
assert(Class.is(nil, Class.optional(T.number)))
expectError('builtin types are immutable', function() T.number = T.string end)

local Item = Class.param 'Item'
local Reader = Class.interface('Reader', {
    generics = { Item },
    methods = { read = Class.signature({}, { Class.optional(Item) }) },
})

local P = Class.param 'T'
local optionalP = Class.optional(P)
local Box = Class.define('Box', {
    generics = { P },
    implements = { Reader:of(P) },
    fields = { _value = Class.field(nil, { type = optionalP }) },
    properties = {
        value = Class.property {
            type = optionalP,
            get = function(self) return self._value end,
            set = function(self, value)
                self._value = value
                self.changed:emit(value)
            end,
        },
    },
    ctor = Class.method {
        params = { optionalP },
        body = function(self, value)
            self.value = value
            local owner = assert(Class.typeof(self))
            ---@cast owner LuaClass.Class
            owner.created = owner.created + 1
        end,
    },
    methods = {
        read = Class.method {
            virtual = true,
            params = {},
            returns = { optionalP },
            body = function(self) return self.value end,
        },
    },
    events = { changed = Class.event { optionalP } },
    static = { fields = { created = Class.field(0, { type = T.number }) } },
})

local NumberBox, StringBox = Box:of(T.number), Box:of(T.string)
local numberBox, stringBox = NumberBox(nil), StringBox 'value'
assert(Box:of(T.number) == NumberBox and Reader:of(T.number) == Reader:of(T.number))
assert(NumberBox.created == 1 and StringBox.created == 1)
NumberBox(5)
assert(NumberBox.created == 2 and StringBox.created == 1)
assert(Class.is(numberBox, Reader:of(T.number)) and not Class.is(numberBox, Reader:of(T.string)))
assert(Class.typearg(stringBox, 'T') == T.string and Class.typearg(NumberBox, 'T') == T.number)
assert(Class.typearg(Reader:of(T.string), 'Item') == T.string)
local last
local cancel = numberBox.changed:subscribe(function(value) last = value end)
numberBox.value = 42
assert(last == 42 and numberBox:read() == 42)
cancel()
expectError('expected number?', function() numberBox.value = 'wrong' end)
expectError('open generic cannot be instantiated', function() Box(nil) end)
expectError('specialize generic before accessing members', function() return Box.created end)
expectError('wrong number of generic arguments', function() Box:of() end)
expectError('unbound type', function() Class.is(nil, P) end)

local U = Class.param 'U'
local LinkedBox
LinkedBox = Class.define('LinkedBox', {
    generics = { U },
    extends = Box:of(U), -- 含未绑定参数的引用，在具体化时替换。
    fields = { next = Class.field(nil, { type = Class.optional(Box:of(U)) }) },
    methods = {
        read = Class.method {
            override = true,
            params = {},
            returns = { Class.optional(U) },
            body = function(self) return Class.super(self, LinkedBox, 'read') end,
        },
    },
})
local LinkedNumberBox = LinkedBox:of(T.number)
local linked = LinkedNumberBox(7)
linked.next = numberBox
assert(linked:read() == 7 and linked.next == numberBox and Class.is(linked, NumberBox))
assert(Class.typearg(linked, 'U') == T.number and Class.typearg(linked, 'T') == T.number)
assert(Box:of(NumberBox)(numberBox):read() == numberBox)

local Printable = Class.interface 'Printable'
local Animal = Class.define 'Animal'
local Dog = Class.define('Dog', { extends = Animal, implements = { Printable } })
local A = Class.param('A', { Animal, Printable })
local Kennel = Class.define('Kennel', { generics = { A } })
assert(Class.typearg(Kennel:of(Dog), 'A') == Dog)
expectError('generic constraint failed', function() Kennel:of(Animal) end)
assert(not Class.is(Box:of(Dog)(Dog()), Box:of(Animal))) -- 泛型不变。

local open, concrete = Class.describe(LinkedBox), Class.describe(LinkedNumberBox)
assert(open.open and open.parameters[1] == U)
assert(not concrete.open and concrete.generic == LinkedBox and concrete.arguments[1] == T.number)
assert(concrete.base == NumberBox)
print 'generics: OK'
