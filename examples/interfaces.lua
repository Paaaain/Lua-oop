local Class = require 'class'
local expectError = require 'examples.expect_error'
local T = Class.types

local Readable = Class.interface('Readable', {
    properties = { value = Class.property { type = T.number, abstract = true, get = true } },
    methods = { read = Class.signature({}, { T.number }) },
})
local Writable = Class.interface('Writable', {
    properties = { value = Class.property { type = T.number, abstract = true, set = true } },
    events = { changed = Class.event { T.number } },
})
local Cell = Class.interface('Cell', { extends = { Readable, Writable } })

local AbstractCell = Class.define('AbstractCell', {
    abstract = true,
    implements = { Cell },
    fields = { _value = Class.field(0, { type = T.number }) },
    methods = {
        reset = Class.method { abstract = true, params = {} },
    },
})
expectError('interfaces cannot be instantiated', function() Cell() end)
expectError('abstract class cannot be instantiated', function() AbstractCell() end)
expectError('interface contract not implemented', function()
    Class.define('IncompleteCell', { extends = AbstractCell })
end)

local NumberCell = Class.define('NumberCell', {
    extends = AbstractCell,
    properties = {
        value = Class.property {
            type = T.number,
            get = function(self) return self._value end,
            set = function(self, value)
                self._value = value
                self.changed:emit(value)
            end,
        },
    },
    methods = {
        read = Class.method {
            params = {},
            returns = { T.number },
            body = function(self) return self.value end,
        },
        reset = Class.method {
            override = true,
            params = {},
            body = function(self) self.value = 0 end,
        },
    },
    events = { changed = Class.event { T.number } },
})

local cell = NumberCell()
local updates = {}
local cancel = cell.changed:subscribe(function(value) updates[#updates + 1] = value end)
cell.value = 12
assert(cell:read() == 12)
cell:reset()
assert(cell.value == 0 and table.concat(updates, ',') == '12,0')
cancel()
assert(Class.is(cell, Cell) and Class.is(cell, Readable) and Class.is(cell, Writable))
assert(not Class.is({ value = 0, read = function() return 0 end }, Readable))

local description = Class.describe(Cell)
assert(description.kind == 'interface' and description.interfaces[1] == Readable)
for _, member in ipairs(description.members) do
    if member.name == 'value' then
        assert(member.readable and member.writable and member.abstract)
    end
end
print 'interfaces: OK'
