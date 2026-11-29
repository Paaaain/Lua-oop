---@type LuaClass.Internal.Types
local M         = {}
local records   = setmetatable({}, { __mode = 'k' })
local instances = setmetatable({}, { __mode = 'k' })
local optionals = setmetatable({}, { __mode = 'k' })

function M.info(value)
    return records[value]
end

function M.register(value, info)
    records[value] = info
    return value
end

function M.token(info)
    local token = {}
    records[token] = info
    return setmetatable(token, {
        __tostring = function() return info.name end,
        __newindex = function() error('type descriptors are immutable', 2) end,
        __metatable = 'Class type',
    })
end

M.builtins = {}
for _, name in ipairs {
    'any', 'nil', 'boolean', 'number', 'string', 'table',
    'function', 'thread', 'userdata', 'cdata',
} do
    M.builtins[name] = M.token { kind = 'primitive', name = name }
end

function M.requireType(value)
    if not records[value] then error('expected a Class type descriptor', 3) end
    return value
end

function M.name(value)
    local info = records[value]
    return info and info.name or tostring(value)
end

function M.optional(value)
    M.requireType(value)
    if value == M.builtins.any or value == M.builtins['nil']
        or records[value].kind == 'optional' then
        return value
    end
    if not optionals[value] then
        optionals[value] = M.token {
            kind = 'optional', value = value, name = M.name(value) .. '?',
        }
    end
    return optionals[value]
end

function M.param(name, constraints)
    assert(type(name) == 'string' and name ~= '', 'generic parameter needs a name')
    local copy = {}
    for i, constraint in ipairs(constraints or {}) do
        local info = records[M.requireType(constraint)]
        assert(info.kind == 'class' or info.kind == 'interface',
            'generic constraints must be classes or interfaces')
        assert(not info.template, 'generic constraints must be concrete types')
        copy[i] = constraint
    end
    return M.token { kind = 'param', name = name, constraints = copy }
end

function M.bind(instance, state)
    instances[instance] = state
end

function M.state(instance)
    return instances[instance]
end

function M.typeof(value)
    local state = instances[value]
    return state and state.class or M.builtins[type(value)]
end

function M.open(value)
    local info = records[M.requireType(value)]
    if info.kind == 'optional' then return M.open(info.value) end
    return info.kind == 'param' or info.kind == 'reference' or info.template == true
end

function M.subtype(actual, expected, seen)
    if actual == expected or expected == M.builtins.any then return true end
    local a, e = records[actual], records[expected]
    if not a or not e then return false end
    if e.kind == 'optional' then
        if actual == M.builtins['nil'] then return true end
        return M.subtype(a.kind == 'optional' and a.value or actual, e.value)
    end
    if a.kind == 'optional' then return false end
    if expected == M.builtins.table and a.kind == 'class' then return true end
    seen = seen or {}
    if seen[actual] then return false end
    seen[actual] = true
    if a.base and M.subtype(a.base, expected, seen) then return true end
    for _, interface in ipairs(a.interfaces or {}) do
        if M.subtype(interface, expected, seen) then return true end
    end
    return false
end

function M.matches(value, expected)
    M.requireType(expected)
    if M.open(expected) then error('unbound type ' .. M.name(expected), 3) end
    return M.subtype(M.typeof(value), expected)
end

function M.check(value, expected, context)
    if expected and not M.matches(value, expected) then
        error(context .. ': expected ' .. M.name(expected)
            .. ', got ' .. M.name(M.typeof(value)), 3)
    end
    return value
end

function M.substitute(value, bindings)
    local info = records[value]
    if not info then return value end
    if bindings[value] then return bindings[value] end
    if info.kind == 'optional' then
        return M.optional(M.substitute(info.value, bindings))
    end
    if info.kind == 'reference' then
        local args = {}
        for i, argument in ipairs(info.args) do
            args[i] = M.substitute(argument, bindings)
        end
        return records[info.generic].specialize(table.unpack(args))
    end
    return value
end

function M.sameList(a, b)
    if a == nil or b == nil then return a == b end
    if #a ~= #b then return false end
    for i = 1, #a do
        if a[i] ~= b[i] then return false end
    end
    return true
end

return M
