local T           = require 'class.types'
local M           = {}
---@type table<table, LuaClass.Internal.MemberInfo>
local descriptors = setmetatable({}, { __mode = 'k' })

--- 校验声明选项，拒绝未知键。
---@param value table
---@param allowed table<string, boolean>
---@param context string
function M.keys(value, allowed, context)
    assert(type(value) == 'table', context .. ' must be a table')
    for key in pairs(value) do
        assert(allowed[key], context .. ': unknown option ' .. tostring(key))
    end
end

--- 复制密集数组，并可对各项应用转换。
---@param value any 非数组值会被拒绝。
---@param context string
---@param transform? fun(value: any): any
---@return table copy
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

--- 创建不暴露内部记录的不可变描述符。
---@param info LuaClass.Internal.MemberInfo
---@return table descriptor
local function make(info)
    local result = {}
    descriptors[result] = info
    return setmetatable(result, {
        __newindex = function() error('member descriptors are immutable', 2) end,
        __metatable = 'Class member',
    })
end

--- 查找描述符的内部记录。
---@overload fun(value: LuaClass.FieldDescriptor|LuaClass.SharedValue|LuaClass.MethodDescriptor|LuaClass.OverloadDescriptor|LuaClass.PropertyDescriptor|LuaClass.EventDescriptor): LuaClass.Internal.MemberInfo
---@param value any
---@return LuaClass.Internal.MemberInfo|nil info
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

--- 验证并记录成员修饰符；访问权限仅作元数据。
---@param options table
---@param result LuaClass.Internal.MemberInfo
---@return LuaClass.Internal.MemberInfo result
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

--- 创建字段描述；table 默认值须用 shared 包装或改用 factory。
---@param value any 默认值，或 Class.shared 返回的显式共享值。
---@param options? LuaClass.FieldOptions
---@return LuaClass.FieldDescriptor descriptor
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

--- 显式声明共享默认引用；不会复制或释放该值。
---@param value any
---@return LuaClass.SharedValue shared
function M.shared(value)
    return make { kind = 'shared', value = value }
end

--- 创建由工厂初始化的字段；函数接收实例或声明静态字段的类。
---@param fn fun(owner: LuaClass.Instance|LuaClass.Class): any
---@param options? LuaClass.FieldOptions
---@return LuaClass.FieldDescriptor descriptor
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

--- 创建方法描述；有 params 时逐次检查参数和返回值数量与类型。
---@param options LuaClass.MethodOptions
---@return LuaClass.MethodDescriptor descriptor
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

--- 创建抽象方法签名，适用于接口或抽象类。
---@param params LuaClass.Type[]
---@param returns? LuaClass.Type[] 省略时表示零返回值。
---@return LuaClass.MethodDescriptor signature
function M.signature(params, returns)
    assert(params ~= nil, 'signature requires params')
    return M.method { params = params, returns = returns == nil and {} or returns, abstract = true }
end

--- 合并具备显式参数签名的方法；重复签名会报错。
---@param items LuaClass.MethodDescriptor[] 非空重载候选数组。
---@return LuaClass.OverloadDescriptor overload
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

--- 创建属性描述；至少声明 getter 或 setter。
---@param options LuaClass.PropertyOptions
---@return LuaClass.PropertyDescriptor descriptor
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

--- 创建同步事件描述。
---@param params? LuaClass.Type[] 事件实参类型，省略表示无参数。
---@param options? LuaClass.EventOptions
---@return LuaClass.EventDescriptor descriptor
function M.event(params, options)
    if options == nil then options = {} end
    M.keys(options, { visibility = true }, 'event')
    return make(flags(options, {
        kind = 'event', params = M.list(params == nil and {} or params, 'event params', T.requireType),
    }))
end

--- 将普通函数或方法描述转换为内部记录。
---@param value LuaClass.MethodDeclaration
---@return LuaClass.Internal.MemberInfo info
function M.methodInfo(value)
    if type(value) == 'function' then return { kind = 'method', body = value } end
    local info = descriptors[value]
    assert(info and (info.kind == 'method' or info.kind == 'overload'),
        'expected method or overload')
    return info
end

--- 复制声明树并替换泛型类型；字段默认值和共享外部值保持身份。
---@param value any
---@param bindings? table<LuaClass.Type, LuaClass.Type>
---@param seen? table<table, any>
---@return any snapshot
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
