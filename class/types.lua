local M         = {}
---@type table<any, LuaClass.Internal.TypeInfo>
local records   = setmetatable({}, { __mode = 'k' })
---@type table<LuaClass.Instance, LuaClass.Internal.InstanceState>
local instances = setmetatable({}, { __mode = 'k' })
---@type table<LuaClass.Type, LuaClass.Type>
local optionals = setmetatable({}, { __mode = 'k' })

--- 按标识对象查找类型记录；普通值不会被当成类型。
---@param value any
---@return any info 已登记的 LuaClass.Internal.TypeInfo；未知标识返回 nil。
function M.info(value)
    return records[value]
end

--- 将类或接口对象登记为名义类型。
---@param value table
---@param info LuaClass.Internal.TypeInfo
---@return LuaClass.Type token
function M.register(value, info)
    records[value] = info
    return value
end

--- 创建不可通过普通赋值修改的类型标识。
---@param info LuaClass.Internal.TypeInfo
---@return LuaClass.Type token
function M.token(info)
    local token = {}
    records[token] = info
    return setmetatable(token, {
        __tostring = function() return info.name end,
        __newindex = function() error('type descriptors are immutable', 2) end,
        __metatable = 'Class type',
    })
end

---@type table<string, LuaClass.Type>
M.builtins = {}
for _, name in ipairs {
    'any', 'nil', 'boolean', 'number', 'string', 'table',
    'function', 'thread', 'userdata', 'cdata',
} do
    M.builtins[name] = M.token { kind = 'primitive', name = name }
end

--- 验证值是本库登记的类型标识，失败时抛错。
---@param value any
---@return LuaClass.Type type
function M.requireType(value)
    if not records[value] then error('expected a Class type descriptor', 3) end
    return value
end

--- 返回类型显示名；未知值使用 Lua 的 tostring。
---@param value any
---@return string name
function M.name(value)
    local info = records[value]
    return info and info.name or tostring(value)
end

--- 返回可接受 nil 的类型；相同参数复用同一标识。
---@param value LuaClass.Type
---@return LuaClass.Type type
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

--- 创建泛型参数；约束必须是具体类或接口。
---@param name string
---@param constraints? LuaClass.Type[]
---@return LuaClass.Type parameter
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

--- 以实例身份关联内部状态，弱键不阻止实例被回收。
---@param instance LuaClass.Instance
---@param state LuaClass.Internal.InstanceState
function M.bind(instance, state)
    instances[instance] = state
end

--- 查找实例内部状态；非本库实例返回 nil。
---@param instance any
---@return any state 已登记的 LuaClass.Internal.InstanceState；未知实例返回 nil。
function M.state(instance)
    return instances[instance]
end

--- 返回实例的具体类或原生值的基础类型。
---@param value any
---@return LuaClass.Type|nil type 未知宿主类型没有对应描述符。
function M.typeof(value)
    local state = instances[value]
    return state and state.class or M.builtins[type(value)]
end

--- 判断类型是否包含尚未绑定的泛型参数。
---@param value LuaClass.Type
---@return boolean open
function M.open(value)
    local info = records[M.requireType(value)]
    if info.kind == 'optional' then return M.open(info.value) end
    return info.kind == 'param' or info.kind == 'reference' or info.template == true
end

--- 判断名义类型包含关系；seen 防止继承和接口图重复遍历。
---@param actual any 类型标识；未知宿主类型可能为 nil。
---@param expected LuaClass.Type
---@param seen? table<LuaClass.Type, boolean>
---@return boolean matches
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

--- 判断值是否匹配已具体化的目标类型。
---@param value any
---@param expected LuaClass.Type
---@return boolean matches
function M.matches(value, expected)
    M.requireType(expected)
    if M.open(expected) then error('unbound type ' .. M.name(expected), 3) end
    return M.subtype(M.typeof(value), expected)
end

--- 校验值并原样返回；未指定类型时不检查。
---@generic T
---@param value T
---@param expected LuaClass.Type|nil
---@param context string 错误消息上下文。
---@return T value
function M.check(value, expected, context)
    if expected and not M.matches(value, expected) then
        error(context .. ': expected ' .. M.name(expected)
            .. ', got ' .. M.name(M.typeof(value)), 3)
    end
    return value
end

--- 将泛型参数和嵌套类型引用替换为对应绑定。
---@param value any
---@param bindings table<LuaClass.Type, LuaClass.Type>
---@return any substituted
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

--- 按长度及类型对象身份比较两个签名数组。
---@param a LuaClass.Type[]|nil
---@param b LuaClass.Type[]|nil
---@return boolean equal
function M.sameList(a, b)
    if a == nil or b == nil then return a == b end
    if #a ~= #b then return false end
    for i = 1, #a do
        if a[i] ~= b[i] then return false end
    end
    return true
end

return M
