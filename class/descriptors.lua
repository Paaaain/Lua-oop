local T           = require 'class.types'
---@type LuaClass.Internal.Descriptors
local M           = {}
local descriptors = setmetatable({}, { __mode = 'k' })

local operatorNames = {}
for _, name in ipairs {
    '__add', '__sub', '__mul', '__div', '__idiv', '__mod', '__pow', '__unm',
    '__band', '__bor', '__bxor', '__bnot', '__shl', '__shr', '__concat',
    '__eq', '__lt', '__le', '__len', '__tostring', '__call', '__pairs',
} do
    operatorNames[name] = true
end

function M.isOperatorName(name)
    return operatorNames[name] == true
end

function M.keys(value, allowed, context)
    assert(type(value) == 'table', context .. ' must be a table')
    for key in pairs(value) do
        assert(allowed[key], context .. ': unknown option ' .. tostring(key))
    end
end

function M.list(value, context, transform)
    assert(type(value) == 'table', context .. ' must be an array')
    local count = 0
    for key in pairs(value) do
        assert(type(key) == 'number' and key >= 1 and key % 1 == 0,
            context .. ' must be a dense array')
        count = count + 1
    end
    local copy = {}
    for i = 1, count do
        assert(value[i] ~= nil, context .. ' must be a dense array')
        copy[i] = transform and transform(value[i]) or value[i]
    end
    return copy
end

local function make(info)
    local result = {}
    descriptors[result] = info
    return setmetatable(result, {
        __newindex = function() error('member descriptors are immutable', 2) end,
        __metatable = 'Class member',
    })
end

function M.info(value)
    return descriptors[value]
end

local modifiers = {
    virtual    = true,
    override   = true,
    final      = true,
    abstract   = true,
    visibility = true,
}

local function flags(options, result)
    for key in pairs(modifiers) do
        local value = options[key]
        if value ~= nil then
            if key == 'visibility' then
                assert(value == 'public' or value == 'protected' or value == 'private',
                    'invalid visibility')
            else
                assert(type(value) == 'boolean', key .. ' must be boolean')
            end
            result[key] = value
        end
    end
    assert(not (result.abstract and result.final), 'abstract member cannot be final')
    return result
end

function M.field(value, options)
    if options == nil then options = {} end
    M.keys(options, { type = true, readonly = true, visibility = true }, 'field')
    if options.type ~= nil then T.requireType(options.type) end
    assert(options.readonly == nil or type(options.readonly) == 'boolean',
        'readonly must be boolean')
    local shared = descriptors[value]
    local isShared = shared and shared.kind == 'shared'
    assert(type(value) ~= 'table' or isShared,
        'table defaults require Class.factory or Class.shared')
    local default = value
    if isShared then default = shared.value end
    return make(flags(options, {
        kind     = 'field',
        default  = default,
        type     = options.type,
        readonly = options.readonly,
        shared   = isShared,
    }))
end

function M.shared(value)
    return make { kind = 'shared', value = value }
end

function M.factory(fn, options)
    assert(type(fn) == 'function', 'factory must be a function')
    local descriptor = M.field(nil, options)
    descriptors[descriptor].factory = fn
    return descriptor
end

local methodKeys = {
    params     = true,
    returns    = true,
    body       = true,
    virtual    = true,
    override   = true,
    final      = true,
    abstract   = true,
    visibility = true,
}

function M.method(options)
    M.keys(options, methodKeys, 'method')
    assert(options.body == nil or type(options.body) == 'function', 'invalid method body')
    assert(options.abstract or options.body, 'method needs body or abstract = true')
    assert(not (options.abstract and options.body), 'abstract method cannot have body')
    local info = flags(options, { kind = 'method', body = options.body })
    if options.params ~= nil then
        info.params = M.list(options.params, 'params', T.requireType)
        info.returns = M.list(options.returns == nil and {} or options.returns, 'returns', T.requireType)
    else
        assert(options.returns == nil, 'returns requires params')
    end
    return make(info)
end

function M.signature(params, returns)
    assert(params ~= nil, 'signature requires params')
    return M.method { params = params, returns = returns == nil and {} or returns, abstract = true }
end

function M.overload(items)
    local list = M.list(items, 'overload', function(item)
        local info = descriptors[item]
        assert(info and info.kind == 'method' and info.params,
            'overload requires signed method descriptors')
        return item
    end)
    assert(#list > 0, 'overload cannot be empty')
    for i, item in ipairs(list) do
        for j = 1, i - 1 do
            assert(not T.sameList(descriptors[item].params, descriptors[list[j]].params),
                'duplicate overload signature')
        end
    end
    return make { kind = 'overload', items = list }
end

function M.property(options)
    M.keys(options, {
        type       = true,
        get        = true,
        set        = true,
        virtual    = true,
        override   = true,
        final      = true,
        abstract   = true,
        visibility = true,
    }, 'property')
    if options.type ~= nil then T.requireType(options.type) end
    for _, key in ipairs { 'get', 'set' } do
        local accessor = options[key]
        assert(accessor == nil or type(accessor) == 'function'
            or (options.abstract and accessor == true), 'invalid property ' .. key)
        assert(not options.abstract or type(accessor) ~= 'function',
            'abstract property cannot have accessor bodies')
    end
    assert(options.get or options.set, 'property needs get or set')
    return make(flags(options, {
        kind = 'property', type = options.type, get = options.get, set = options.set,
    }))
end

function M.event(params, options)
    if options == nil then options = {} end
    M.keys(options, { visibility = true }, 'event')
    return make(flags(options, {
        kind = 'event', params = M.list(params == nil and {} or params, 'event params', T.requireType),
    }))
end

function M.methodInfo(value)
    if type(value) == 'function' then return { kind = 'method', body = value } end
    local info = descriptors[value]
    assert(info and (info.kind == 'method' or info.kind == 'overload'),
        'expected method or overload')
    return info
end

function M.snapshot(value, bindings, seen)
    if T.info(value) then return T.substitute(value, bindings or {}) end
    if type(value) ~= 'table' then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local info = descriptors[value]
    local source = info or value
    local result = {}
    local output = info and make(result) or result
    seen[value] = output
    for key, item in pairs(source) do
        -- Defaults are external values, not declaration trees.
        if info and (key == 'default' or key == 'value') then
            result[key] = item
        else
            result[key] = M.snapshot(item, bindings, seen)
        end
    end
    return output
end

return M
