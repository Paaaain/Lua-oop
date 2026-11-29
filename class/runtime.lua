--- 由类库管理的运行时类型标识；不能通过名称冒充其他类型。
---@class LuaClass.Type

--- 类实例支持动态字段；dispose 会按继承链清理资源和实例事件。
---@class LuaClass.Instance
---@field dispose fun(self: LuaClass.Instance) 幂等地释放实例资源。
---@field [string] any

--- 类对象；开放泛型和抽象类不能直接实例化。
---@class LuaClass.Class: LuaClass.Type
---@overload fun(...: any): LuaClass.Instance
---@field of fun(self: LuaClass.Class, ...: LuaClass.Type): LuaClass.Class|LuaClass.Type 具体化开放泛型；含未绑定参数时返回类型引用。
---@field [string] any

--- 接口是名义契约，不能实例化。
---@class LuaClass.Interface: LuaClass.Type
---@field of fun(self: LuaClass.Interface, ...: LuaClass.Type): LuaClass.Interface|LuaClass.Type 具体化开放泛型接口。

---@alias LuaClass.Visibility "public"|"protected"|"private"
---@alias LuaClass.MethodDeclaration function|LuaClass.MethodDescriptor|LuaClass.OverloadDescriptor

--- 只读基础类型表；nil 和 function 使用方括号访问。
---@class LuaClass.BuiltinTypes
---@field any LuaClass.Type 接受任何值，包括 nil。
---@field boolean LuaClass.Type
---@field number LuaClass.Type 包含 Lua 整数和浮点数。
---@field string LuaClass.Type
---@field table LuaClass.Type
---@field thread LuaClass.Type
---@field userdata LuaClass.Type
---@field cdata LuaClass.Type 仅当宿主 type(value) 返回 cdata 时匹配。
---@field ["nil"] LuaClass.Type
---@field ["function"] LuaClass.Type

--- 字段的声明选项。
---@class LuaClass.FieldOptions
---@field type? LuaClass.Type 不设置时不检查字段值的类型。
---@field readonly? boolean 仅允许在初始化和构造期间赋值。
---@field visibility? LuaClass.Visibility 仅作为约定和反射元数据，不进行访问控制。

--- 方法描述选项；params 不包含实例 self。
---@class LuaClass.MethodOptions
---@field params? LuaClass.Type[] 显式参数类型；设置后 returns 默认表示零返回值。
---@field returns? LuaClass.Type[] 必须与实际返回值数量和类型一致。
---@field body? function 普通或静态方法实现；abstract 方法不得提供实现。
---@field virtual? boolean
---@field override? boolean
---@field final? boolean
---@field abstract? boolean
---@field visibility? LuaClass.Visibility

--- 属性声明选项；抽象属性用 true 声明需要的访问器。
---@class LuaClass.PropertyOptions
---@field type? LuaClass.Type
---@field get? function|boolean 属性读取函数，或抽象属性的 true。
---@field set? function|boolean 属性写入函数，或抽象属性的 true。
---@field virtual? boolean
---@field override? boolean
---@field final? boolean
---@field abstract? boolean
---@field visibility? LuaClass.Visibility

---@class LuaClass.EventOptions
---@field visibility? LuaClass.Visibility

--- 下列描述符均为不暴露内部字段的声明值。
---@class LuaClass.FieldDescriptor

---@class LuaClass.SharedValue

---@class LuaClass.MethodDescriptor

---@class LuaClass.OverloadDescriptor

---@class LuaClass.PropertyDescriptor

---@class LuaClass.EventDescriptor

--- 实例事件或静态事件的只读端点。
---@class LuaClass.EventEndpoint
---@field subscribe fun(self: LuaClass.EventEndpoint, callback: function): fun() 按顺序订阅，返回可重复调用的取消函数。
---@field emit fun(self: LuaClass.EventEndpoint, ...: any) 同步按快照派发；监听器异常会中止并传播。

--- 类和静态成员支持的声明分组。
---@class LuaClass.MemberGroups
---@field fields? table<string, LuaClass.FieldDescriptor>
---@field properties? table<string, LuaClass.PropertyDescriptor>
---@field methods? table<string, LuaClass.MethodDeclaration>
---@field events? table<string, LuaClass.EventDescriptor>

--- 类定义；extends 为单一基类，implements 为接口数组。
---@class LuaClass.Definition: LuaClass.MemberGroups
---@field extends? LuaClass.Type
---@field implements? LuaClass.Type[]
---@field generics? LuaClass.Type[]
---@field static? LuaClass.MemberGroups
---@field operators? table<string, function> Lua 元方法名称与实现。
---@field ctor? LuaClass.MethodDeclaration
---@field dispose? fun(self: LuaClass.Instance) 按派生类到基类的顺序调用。
---@field abstract? boolean
---@field sealed? boolean

--- 接口声明不允许字段、静态成员、构造器、dispose 或运算符。
---@class LuaClass.InterfaceDefinition
---@field extends? LuaClass.Type[]
---@field generics? LuaClass.Type[]
---@field properties? table<string, LuaClass.PropertyDescriptor>
---@field methods? table<string, LuaClass.MethodDescriptor|LuaClass.OverloadDescriptor>
---@field events? table<string, LuaClass.EventDescriptor>

--- 方法重载的反射快照。
---@class LuaClass.OverloadDescription
---@field owner LuaClass.Type
---@field params? LuaClass.Type[] 未签名的普通方法没有参数描述。
---@field returns? LuaClass.Type[]
---@field virtual? boolean
---@field override? boolean
---@field final? boolean
---@field abstract? boolean
---@field visibility LuaClass.Visibility

--- 成员反射快照；不同成员种类只提供其适用的附加字段。
---@class LuaClass.MemberDescription
---@field name string
---@field kind "field"|"property"|"method"|"event"
---@field owner LuaClass.Type
---@field static boolean
---@field type? LuaClass.Type
---@field visibility LuaClass.Visibility
---@field readonly boolean
---@field virtual? boolean
---@field override? boolean
---@field final? boolean
---@field abstract? boolean
---@field readable? boolean 仅属性提供。
---@field writable? boolean 仅属性提供。
---@field overloads? LuaClass.OverloadDescription[] 仅方法提供。
---@field params? LuaClass.Type[] 仅事件提供。

--- 类或接口的反射快照；修改快照不会修改原类型。
---@class LuaClass.TypeDescription
---@field name string
---@field kind "class"|"interface"
---@field base? LuaClass.Type
---@field interfaces LuaClass.Type[]
---@field abstract boolean
---@field sealed boolean
---@field generic? LuaClass.Type
---@field open boolean
---@field parameters LuaClass.Type[]
---@field arguments LuaClass.Type[]
---@field members LuaClass.MemberDescription[]
---@field operators string[]

--- 打包后的实参数量与数值索引；保留中间和末尾的 nil。
---@class LuaClass.Internal.Packed
---@field n integer
---@field [integer] any

--- 内部类型记录；不同类型种类只使用部分字段。
---@class LuaClass.Internal.TypeInfo
---@field kind string
---@field name string
---@field value? LuaClass.Type
---@field constraints? LuaClass.Type[]
---@field base any 具体基类、开放类型引用或 nil。
---@field interfaces? LuaClass.Type[]
---@field template? boolean
---@field generic? LuaClass.Type
---@field args? LuaClass.Type[]
---@field specialize? function
---@field [string] any

--- 内部成员描述记录，不属于公开反射结果。
---@class LuaClass.Internal.MemberInfo
---@field kind string
---@field name? string
---@field owner? LuaClass.Type
---@field type? LuaClass.Type
---@field params? LuaClass.Type[]
---@field returns? LuaClass.Type[]
---@field body? function
---@field abstract? boolean
---@field virtual? boolean
---@field override? boolean
---@field final? boolean
---@field visibility? LuaClass.Visibility
---@field [string] any

--- 使用弱键表保存的实例内部状态。
---@class LuaClass.Internal.InstanceState
---@field class LuaClass.Class
---@field values table<any, any>
---@field closers table<string, fun()>
---@field constructing boolean
---@field disposed? boolean
---@field called? table<LuaClass.Class, boolean>
---@field activeCtor? LuaClass.Class

local T        = require 'class.types'
local D        = require 'class.descriptors'
local Dispatch = require 'class.dispatch'
local Events   = require 'class.events'

--- 类库公开入口；静态注解不会取代运行时的类型与契约检查。
---@class LuaClass.API
---@field types     LuaClass.BuiltinTypes
---@field field     fun(value: any, options?: LuaClass.FieldOptions): LuaClass.FieldDescriptor 创建字段；table 默认值须使用 factory 或 shared。
---@field factory   fun(fn: function, options?: LuaClass.FieldOptions): LuaClass.FieldDescriptor 每个实例或声明类调用工厂初始化字段。
---@field shared    fun(value: any): LuaClass.SharedValue 显式共享默认引用，不复制或释放外部值。
---@field method    fun(options: LuaClass.MethodOptions): LuaClass.MethodDescriptor 创建方法声明，可选参数和返回值签名。
---@field signature fun(params: LuaClass.Type[], returns?: LuaClass.Type[]): LuaClass.MethodDescriptor 创建接口或抽象方法签名。
---@field overload  fun(items: LuaClass.MethodDescriptor[]): LuaClass.OverloadDescriptor 创建按参数类型和数量分派的重载集。
---@field property  fun(options: LuaClass.PropertyOptions): LuaClass.PropertyDescriptor 创建属性声明。
---@field event     fun(params?: LuaClass.Type[], options?: LuaClass.EventOptions): LuaClass.EventDescriptor 创建同步事件声明。
---@field optional  fun(value: LuaClass.Type): LuaClass.Type 创建允许 nil 的类型。
---@field typeof    fun(value: any): LuaClass.Type|nil 获取实例类或基础类型；未知宿主类型可能返回 nil。
local Class    = {
    types = setmetatable({}, {
        __index     = T.builtins,
        __newindex  = function() error('builtin types are immutable', 2) end,
        __pairs     = function()
            return function(_, key) return next(T.builtins, key) end, nil, nil
        end,
        __metatable = 'Class builtin types',
    })
}
for _, name in ipairs {
    'field', 'factory', 'shared', 'method', 'signature', 'overload', 'property', 'event',
} do
    Class[name] = D[name]
end
Class.optional, Class.typeof = T.optional, T.typeof

--- 浅复制映射；不复制被引用的值。
---@param source table|nil
---@return table<any, any> copy
local function copy(source)
    local result = {}
    for key, value in pairs(source or {}) do result[key] = value end
    return result
end

--- 返回排序后的成员名，并拒绝非字符串名称。
---@param source table
---@return string[] keys
local function sortedKeys(source)
    local keys = {}
    for key in pairs(source) do
        assert(type(key) == 'string', 'member names must be strings')
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end

--- 创建泛型类型参数；所有基类或接口约束必须同时满足。
---@param name string 参数名称，同一泛型定义内不得重复。
---@param constraints? LuaClass.Type[] 具体基类和接口约束。
---@return LuaClass.Type parameter 泛型参数标识。
function Class.param(name, constraints)
    return T.param(name, D.list(constraints == nil and {} or constraints, 'constraints', T.requireType))
end

--- 检查值是否匹配基础类型、类或名义接口；开放类型不能作为检查目标。
---@param value any 待检查的值。
---@param expected LuaClass.Type 已具体化的目标类型。
---@return boolean matches
function Class.is(value, expected)
    return T.matches(value, expected)
end

local reserved      = { of = true, dispose = true, ctor = true }
local operatorNames = {}
for _, name in ipairs {
    '__add', '__sub', '__mul', '__div', '__idiv', '__mod', '__pow', '__unm',
    '__band', '__bor', '__bxor', '__bnot', '__shl', '__shr', '__concat',
    '__eq', '__lt', '__le', '__len', '__tostring', '__call', '__pairs',
} do
    operatorNames[name] = true
end

local definitionKeys = {
    extends    = true,
    implements = true,
    generics   = true,
    fields     = true,
    properties = true,
    methods    = true,
    events     = true,
    static     = true,
    operators  = true,
    ctor       = true,
    dispose    = true,
    abstract   = true,
    sealed     = true,
}
local groups         = { fields = 'field', properties = 'property', methods = 'method', events = 'event' }
local define, instantiate, specialize

--- 验证并安装允许的 Lua 元方法。
---@param meta LuaClass.Internal.TypeInfo
---@param declarations? table<string, function>
local function addOperators(meta, declarations)
    for key, fn in pairs(declarations or {}) do
        assert(operatorNames[key], 'unsupported or reserved operator ' .. tostring(key))
        assert(type(fn) == 'function', key .. ': operator must be a function')
        meta.operators[key] = fn
    end
end

--- 验证类型是指定种类且不含未绑定的泛型参数。
---@param value any
---@param kind "class"|"interface"
---@param context string
---@return LuaClass.Internal.TypeInfo info
local function requireClosed(value, kind, context)
    local info = T.info(value)
    assert(info and info.kind == kind and not T.open(value),
        context .. ': expected a concrete ' .. kind)
    return info
end

--- 检查可选类型描述符是否已具体化。
---@param value LuaClass.Type|nil
---@param context string
local function validateType(value, context)
    if value then
        T.requireType(value)
        assert(not T.open(value), context .. ': unbound type ' .. T.name(value))
    end
end

--- 检查方法或事件签名中的所有类型是否已具体化。
---@param info LuaClass.Internal.MemberInfo
---@param context string
local function validateSignature(info, context)
    for _, key in ipairs { 'params', 'returns' } do
        for _, value in ipairs(info[key] or {}) do validateType(value, context) end
    end
end

--- 对比两个方法的参数和返回值签名。
---@param a LuaClass.Internal.MemberInfo
---@param b LuaClass.Internal.MemberInfo
---@return boolean compatible
local function compatible(a, b)
    return T.sameList(a.params, b.params) and T.sameList(a.returns, b.returns)
end

--- 检查 override 是否对应可覆盖且非 final 的基类成员。
---@param current LuaClass.Internal.MemberInfo
---@param previous LuaClass.Internal.MemberInfo
---@param context string
local function checkOverride(current, previous, context)
    assert(current.override, context .. ': inherited member requires override = true')
    assert(not previous.final, context .. ': cannot override final member')
    assert(previous.virtual or previous.abstract or previous.override,
        context .. ': base member is not virtual')
end

--- 合并继承重载和当前声明，并编译有效方法。
---@param value LuaClass.MethodDeclaration
---@param inherited LuaClass.Internal.MemberInfo|nil
---@param owner LuaClass.Type
---@param name string
---@param isStatic boolean
---@param isInterface boolean
---@return LuaClass.Internal.MemberInfo member
local function methodMember(value, inherited, owner, name, isStatic, isInterface)
    local candidates, own = {}, Dispatch.candidates(value)
    local template = T.info(owner).template
    if inherited then
        assert(inherited.kind == 'method', name .. ': member kind conflict')
        for i, candidate in ipairs(inherited.candidates) do candidates[i] = candidate end
    end
    for index, original in ipairs(own) do
        local current = copy(original)
        if not template then validateSignature(current, name) end
        for j = 1, index - 1 do
            assert(not T.sameList(current.params, own[j].params), name .. ': duplicate signature')
        end
        if isInterface then
            assert(current.abstract and current.params,
                name .. ': interface methods require signatures')
            assert(not current.override and not current.final,
                name .. ': invalid interface method modifiers')
        end
        local match
        for i, previous in ipairs(candidates) do
            if T.sameList(current.params, previous.params) then
                match = i
                if isInterface then
                    assert(compatible(current, previous), name .. ': conflicting interface signature')
                else
                    checkOverride(current, previous, name)
                    assert(compatible(current, previous), name .. ': incompatible override signature')
                end
                break
            end
        end
        if not match then
            assert(template or not current.override, name .. ': override has no matching base signature')
            for _, previous in ipairs(candidates) do
                assert(current.params and previous.params,
                    name .. ': cannot merge signed and unsigned methods')
            end
        end
        current.owner = owner
        candidates[match or (#candidates + 1)] = current
    end
    return {
        kind       = 'method',
        candidates = candidates,
        owner      = owner,
        static     = isStatic,
        name       = name,
        call       = Dispatch.compile(candidates, T.name(owner) .. '.' .. name, not isStatic),
    }
end

--- 验证成员分组、继承冲突和修饰符，记录字段初始化顺序。
---@param meta LuaClass.Internal.TypeInfo
---@param declarations LuaClass.MemberGroups|nil
---@param isStatic boolean
---@param isInterface boolean
local function addMembers(meta, declarations, isStatic, isInterface)
    declarations = declarations or {}
    if isStatic then D.keys(declarations, groups, 'static') end
    local destination = isStatic and meta.statics or meta.members
    local opposite = isStatic and meta.members or meta.statics
    local ownNames = {}
    for _, group in ipairs { 'fields', 'properties', 'methods', 'events' } do
        local entries = declarations[group] == nil and {} or declarations[group]
        assert(type(entries) == 'table', group .. ' must be a table')
        for _, name in ipairs(sortedKeys(entries)) do
            assert(name ~= '' and not reserved[name] and not operatorNames[name]
                and name ~= '__index' and name ~= '__newindex' and name ~= '__metatable'
                and name ~= '__gc' and name ~= '__close', 'reserved member ' .. name)
            assert(not ownNames[name] and not opposite[name], name .. ': member name conflict')
            ownNames[name] = true
            local value, inherited = entries[name], destination[name]
            local member
            if group == 'methods' then
                member = methodMember(value, inherited, meta.token, name, isStatic, isInterface)
            else
                local info = D.info(value)
                assert(info and info.kind == groups[group], name .. ': invalid ' .. group .. ' descriptor')
                member = copy(info)
                member.owner, member.name, member.static = meta.token, name, isStatic
                if not meta.template then
                    validateType(member.type, name)
                    validateSignature(member, name)
                end
                if isInterface then
                    assert(group ~= 'fields', 'interfaces cannot declare fields')
                    assert(group ~= 'properties' or member.abstract,
                        name .. ': interface properties must be abstract')
                    assert(not member.override and not member.final,
                        name .. ': invalid interface modifiers')
                end
                if inherited then
                    assert(member.kind == inherited.kind, name .. ': member kind conflict')
                    if isInterface then
                        if member.kind == 'property' then
                            assert(member.type == inherited.type, name .. ': interface property conflict')
                            member.get = member.get or inherited.get
                            member.set = member.set or inherited.set
                        else
                            assert(T.sameList(member.params, inherited.params),
                                name .. ': interface event conflict')
                        end
                    else
                        assert(member.kind == 'property', name .. ': inherited member cannot be replaced')
                        checkOverride(member, inherited, name)
                        assert(member.type == inherited.type
                            and (not inherited.get or member.get)
                            and (not inherited.set or member.set), name .. ': incompatible property override')
                    end
                else
                    assert(meta.template or not member.override, name .. ': override has no base member')
                end
                if member.kind == 'field' then
                    if not member.factory and not meta.template then
                        T.check(member.default, member.type, name .. ' default')
                    end
                    if not isStatic then meta.fields[#meta.fields + 1] = member end
                end
            end
            destination[name] = member
        end
    end
end

--- 合并多接口契约；相同签名的冲突不会静默覆盖。
---@param destination table<string, LuaClass.Internal.MemberInfo>
---@param source table<string, LuaClass.Internal.MemberInfo>
---@param context string
local function mergeContract(destination, source, context)
    for name, member in pairs(source) do
        local existing = destination[name]
        if not existing then
            destination[name] = member
        else
            assert(existing.kind == member.kind, context .. '.' .. name .. ': interface kind conflict')
            local merged = copy(existing)
            if member.kind == 'method' then
                merged.candidates = { table.unpack(existing.candidates) }
                for _, candidate in ipairs(member.candidates) do
                    local found = false
                    for _, previous in ipairs(merged.candidates) do
                        if T.sameList(candidate.params, previous.params) then
                            assert(compatible(candidate, previous),
                                context .. '.' .. name .. ': interface signature conflict')
                            found = true
                            break
                        end
                    end
                    if not found then merged.candidates[#merged.candidates + 1] = candidate end
                end
            elseif member.kind == 'property' then
                assert(existing.type == member.type, context .. '.' .. name .. ': interface property conflict')
                merged.get, merged.set = existing.get or member.get, existing.set or member.set
            elseif member.kind == 'event' then
                assert(T.sameList(existing.params, member.params),
                    context .. '.' .. name .. ': interface event conflict')
            end
            destination[name] = merged
        end
    end
end

--- 检查成员是否完整实现接口要求。
---@param implementation LuaClass.Internal.MemberInfo|nil
---@param requirement LuaClass.Internal.MemberInfo
---@return boolean satisfies
local function satisfies(implementation, requirement)
    if not implementation or implementation.kind ~= requirement.kind then return false end
    if requirement.kind == 'method' then
        for _, candidate in ipairs(requirement.candidates) do
            local found = false
            for _, actual in ipairs(implementation.candidates) do
                if compatible(candidate, actual) and not actual.abstract then
                    found = true; break
                end
            end
            if not found then return false end
        end
        return true
    end
    if requirement.kind == 'property' then
        return not implementation.abstract and implementation.type == requirement.type
            and (not requirement.get or implementation.get ~= nil)
            and (not requirement.set or implementation.set ~= nil)
    end
    return T.sameList(implementation.params, requirement.params)
end

--- 判断成员或其重载集中是否仍有抽象实现。
---@param member LuaClass.Internal.MemberInfo
---@return boolean|nil abstract
local function hasAbstract(member)
    if member.kind == 'method' then
        for _, candidate in ipairs(member.candidates) do
            if candidate.abstract then return true end
        end
    end
    return member.abstract
end

--- 读取方法、属性或内部存储中的成员值。
---@param member LuaClass.Internal.MemberInfo
---@param receiver LuaClass.Instance|LuaClass.Type
---@param values table
---@return any value
local function readMember(member, receiver, values)
    if member.kind == 'method' then return member.call end
    if member.kind == 'property' then
        assert(type(member.get) == 'function', member.name .. ': property is not readable')
        return T.check(member.get(receiver), member.type, member.name .. ' get')
    end
    return values[member.name]
end

--- 对每次字段或属性写入执行 readonly 和类型检查。
---@param member LuaClass.Internal.MemberInfo
---@param receiver LuaClass.Instance|LuaClass.Type
---@param values table
---@param value any
---@param initializing boolean
local function writeMember(member, receiver, values, value, initializing)
    if member.kind == 'property' then
        assert(type(member.set) == 'function', member.name .. ': property is readonly')
        T.check(value, member.type, member.name .. ' set')
        member.set(receiver, value)
    elseif member.kind == 'field' then
        assert(not member.readonly or initializing, member.name .. ': field is readonly')
        T.check(value, member.type, member.name)
        values[member.name] = value
    else
        error(member.name .. ': member is readonly', 3)
    end
end

--- 解析类对象的静态成员和泛型具体化入口。
---@param token LuaClass.Class|LuaClass.Interface
---@param key any
---@return any value
local function classIndex(token, key)
    local meta = T.info(token)
    if key == 'of' then
        return function(self, ...)
            assert(self == token, "of must be called with ':'")
            assert(meta.template, meta.name .. ': not an open generic')
            return specialize(token, ...)
        end
    end
    assert(not meta.template, meta.name .. ': specialize generic before accessing members')
    local member = meta.statics[key]
    if member then
        local owner = T.info(member.owner)
        return readMember(member, member.owner, owner.values)
    end
    if meta.members[key] then error(meta.name .. '.' .. tostring(key) .. ': instance member', 2) end
end

--- 静态赋值始终写入成员声明类的存储。
---@param token LuaClass.Class|LuaClass.Interface
---@param key any
---@param value any
local function classNewIndex(token, key, value)
    local meta = T.info(token)
    assert(not meta.template, meta.name .. ': specialize generic before accessing members')
    local member = meta.statics[key]
    assert(member, meta.name .. ': undeclared static member ' .. tostring(key))
    local owner = T.info(member.owner)
    writeMember(member, member.owner, owner.values, value, owner.initializing)
end

--- 幂等清理派生类到基类的钩子，并在错误时仍关闭全部实例事件。
---@param instance LuaClass.Instance
local function dispose(instance)
    local state = T.state(instance)
    assert(state, 'dispose expects a Class instance')
    if state.disposed then return end
    assert(not state.constructing, 'cannot dispose during construction')
    state.disposed = true
    local errors, current = {}, state.class
    while current do
        local meta = T.info(current)
        if meta.dispose then
            local ok, failure = pcall(meta.dispose, instance)
            if not ok then errors[#errors + 1] = { value = failure } end
        end
        current = meta.base
    end
    for _, close in pairs(state.closers) do close() end
    if #errors == 1 then error(errors[1].value, 0) end
    if #errors > 1 then
        local messages = { 'multiple dispose errors:' }
        for _, failure in ipairs(errors) do messages[#messages + 1] = tostring(failure.value) end
        error(table.concat(messages, '\n'), 0)
    end
end

--- 读取受管理成员或动态实例字段。
---@param instance LuaClass.Instance
---@param key any
---@return any value
local function instanceIndex(instance, key)
    local state = T.state(instance)
    if key == 'dispose' then return dispose end
    local meta = T.info(state.class)
    local member = meta.members[key]
    if member then return readMember(member, instance, state.values) end
    assert(not meta.statics[key], tostring(key) .. ': static member is not accessible through instance')
    return state.values[key]
end

--- 写入受管理成员或动态字段，禁止通过实例访问静态成员。
---@param instance LuaClass.Instance
---@param key any
---@param value any
local function instanceNewIndex(instance, key, value)
    local state, meta = T.state(instance), T.info(T.state(instance).class)
    assert(key ~= 'dispose', 'dispose is reserved')
    local member = meta.members[key]
    if member then
        writeMember(member, instance, state.values, value, state.constructing)
    else
        assert(not reserved[key] and not meta.statics[key], tostring(key) .. ': reserved or static member')
        state.values[key] = value
    end
end

--- 查找当前类及其基类链上最近声明的构造器。
---@param token LuaClass.Type|nil
---@return LuaClass.Type|nil owner
local function nearestCtor(token)
    while token do
        local meta = T.info(token)
        if meta.ctor then return token end
        token = meta.base
    end
end

--- 调用最近的构造器，并检测缺失或重复的基类构造调用。
---@param instance LuaClass.Instance
---@param token LuaClass.Type|nil
---@param ... any
local function invokeCtor(instance, token, ...)
    local state = T.state(instance)
    local owner = nearestCtor(token)
    if not owner then
        assert(select('#', ...) == 0, 'class without constructor takes no arguments')
        return
    end
    assert(not state.called[owner], T.name(owner) .. ': constructor called twice')
    state.called[owner] = true
    local meta, previous = T.info(owner), state.activeCtor
    state.activeCtor = owner
    meta.ctor(instance, ...)
    state.activeCtor = previous
    local required = nearestCtor(meta.base)
    assert(not required or state.called[required], meta.name .. ': missing base constructor call')
end

--- 从声明当前方法的类的直接基类开始调用方法或构造器。
--- 基类构造器必须在当前类的活动构造器中显式调用一次。
---@param instance LuaClass.Instance 当前实例。
---@param declaring LuaClass.Class 声明当前方法的类，可为开放泛型定义。
---@param name string 基类方法名；构造器使用 "ctor"。
---@param ... any 转发给基类方法或构造器的参数。
---@return any ... 基类方法的返回值；构造器不返回值。
function Class.super(instance, declaring, name, ...)
    local state = T.state(instance)
    assert(state, 'super expects a Class instance')
    local current = state.class
    while current and current ~= declaring and T.info(current).generic ~= declaring do
        current = T.info(current).base
    end
    assert(current, 'super declaring class is not in instance hierarchy')
    local base = T.info(current).base
    assert(base, 'super has no base class')
    if name == 'ctor' then
        assert(state.constructing and state.activeCtor == current,
            'base constructor can only be called from the active constructor')
        return invokeCtor(instance, base, ...)
    end
    local member = T.info(base).members[name]
    assert(member and member.kind == 'method', 'super expects a base method')
    return member.call(instance, ...)
end

--- 初始化实例事件和字段，随后执行构造链；失败时关闭内部事件。
---@param token LuaClass.Class|LuaClass.Interface
---@param ... any 构造参数。
---@return LuaClass.Instance instance
instantiate = function(token, ...)
    local meta = T.info(token)
    assert(meta.kind == 'class', meta.name .. ': interfaces cannot be instantiated')
    assert(not meta.template, meta.name .. ': open generic cannot be instantiated')
    assert(not meta.abstract, meta.name .. ': abstract class cannot be instantiated')
    local instance = setmetatable({}, meta.instanceMT)
    local state = {
        class = token, values = {}, closers = {}, constructing = true, called = {},
    }
    T.bind(instance, state)
    local args = table.pack(...)
    local ok, failure = pcall(function()
        for _, name in ipairs(sortedKeys(meta.members)) do
            local member = meta.members[name]
            if member.kind == 'event' then
                state.values[name], state.closers[name] =
                    Events.new(member.params, meta.name .. '.' .. name)
            end
        end
        for _, field in ipairs(meta.fields) do
            local value = field.default
            if field.factory then value = field.factory(instance) end
            state.values[field.name] = T.check(value, field.type, field.name .. ' initialization')
        end
        invokeCtor(instance, token, table.unpack(args, 1, args.n))
    end)
    state.constructing, state.called, state.activeCtor = false, nil, nil
    if not ok then
        for _, close in pairs(state.closers) do close() end
        state.disposed = true
        error(failure, 0)
    end
    return instance
end

--- 验证类或接口的顶层声明选项。
---@param spec table
---@param isInterface boolean
local function validateDefinition(spec, isInterface)
    D.keys(spec, definitionKeys, 'class definition')
    for _, key in ipairs {
        'generics', 'fields', 'properties', 'methods', 'events', 'static', 'operators', 'implements',
    } do
        assert(spec[key] == nil or type(spec[key]) == 'table', key .. ' must be a table')
    end
    if spec.extends ~= nil then
        if isInterface then
            D.list(spec.extends, 'interface extends', T.requireType)
        else
            T.requireType(spec.extends)
        end
    end
    if spec.ctor ~= nil then D.methodInfo(spec.ctor) end
    for _, key in ipairs { 'abstract', 'sealed' } do
        assert(spec[key] == nil or type(spec[key]) == 'boolean', key .. ' must be boolean')
    end
    assert(not (spec.abstract and spec.sealed), 'abstract class cannot be sealed')
    assert(spec.dispose == nil or type(spec.dispose) == 'function', 'dispose hook must be a function')
    if isInterface then
        for _, key in ipairs { 'fields', 'static', 'operators', 'ctor', 'dispose', 'implements', 'sealed', 'abstract' } do
            assert(spec[key] == nil, 'interface cannot declare ' .. key)
        end
    end
end

--- 拒绝重复、未声明或不属于此定义的泛型参数。
---@param spec table
---@param parameters LuaClass.Type[]
local function validateParameters(spec, parameters)
    local allowed, names = {}, {}
    for _, param in ipairs(parameters) do
        local info = T.info(param)
        assert(info and info.kind == 'param', 'generics requires Class.param descriptors')
        assert(not allowed[param] and not names[info.name], 'duplicate generic parameter')
        allowed[param], names[info.name] = true, true
    end
    local visited = {}
    ---@param value any
    local function walk(value)
        local info = T.info(value)
        if info then
            if info.kind == 'param' then
                assert(allowed[value], 'undeclared generic parameter ' .. info.name)
            elseif info.kind == 'optional' then
                walk(info.value)
            elseif info.kind == 'reference' then
                for _, arg in ipairs(info.args) do walk(arg) end
            end
            return
        end
        if type(value) ~= 'table' or visited[value] then return end
        visited[value] = true
        local descriptor = D.info(value)
        for key, item in pairs(descriptor or value) do
            if not descriptor or (key ~= 'default' and key ~= 'value') then walk(item) end
        end
    end
    walk(spec)
end

--- 创建开放类型或具体类型，解析继承、成员与接口契约。
---@overload fun(name: string, original: any, isInterface: false, generic?: LuaClass.Type, arguments?: LuaClass.Type[]): LuaClass.Class
---@overload fun(name: string, original: any, isInterface: true, generic?: LuaClass.Type, arguments?: LuaClass.Type[]): LuaClass.Interface
---@param name string
---@param original any
---@param isInterface boolean
---@param generic? LuaClass.Type
---@param arguments? LuaClass.Type[]
---@return LuaClass.Class|LuaClass.Interface type
define = function(name, original, isInterface, generic, arguments)
    assert(type(name) == 'string' and name ~= '', 'type needs a name')
    local spec = D.snapshot(original)
    validateDefinition(spec, isInterface)
    local parameters = D.list(spec.generics or {}, 'generics', T.requireType)
    validateParameters(spec, parameters)
    local token = {}
    local meta  = {
        token        = token,
        kind         = isInterface and 'interface' or 'class',
        name         = name,
        members      = {},
        statics      = {},
        interfaces   = {},
        fields       = {},
        values       = {},
        operators    = {},
        requirements = {},
        abstract     = spec.abstract or false,
        sealed       = spec.sealed or false,
        dispose      = spec.dispose,
        generic      = generic,
        arguments    = arguments,
    }
    T.register(token, meta)
    setmetatable(token, {
        __call      = instantiate,
        __index     = classIndex,
        __newindex  = classNewIndex,
        __tostring  = function() return name end,
        __metatable = 'Class',
    })
    if #parameters > 0 then
        meta.template, meta.parameters, meta.spec, meta.cache = true, parameters, spec, {}
        meta.specialize = function(...) return specialize(token, ...) end
        if isInterface then
            meta.interfaces = D.list(spec.extends or {}, 'interface extends', T.requireType)
        else
            meta.base = spec.extends
            meta.interfaces = D.list(spec.implements or {}, 'implements', T.requireType)
        end
        addMembers(meta, spec, false, isInterface)
        if not isInterface then
            addMembers(meta, spec.static, true, false)
            addOperators(meta, spec.operators)
        end
        return token
    end
    if isInterface then
        meta.interfaces = D.list(spec.extends or {}, 'interface extends', function(parent)
            requireClosed(parent, 'interface', name .. ' extends')
            return parent
        end)
        for _, parent in ipairs(meta.interfaces) do
            mergeContract(meta.members, T.info(parent).members, name)
        end
    else
        if spec.extends then
            local parent = requireClosed(spec.extends, 'class', name .. ' extends')
            assert(not parent.sealed, name .. ': cannot inherit sealed class')
            meta.base, meta.members, meta.statics = spec.extends, copy(parent.members), copy(parent.statics)
            meta.fields = { table.unpack(parent.fields) }
            meta.operators, meta.requirements = copy(parent.operators), copy(parent.requirements)
        end
        meta.interfaces = D.list(spec.implements or {}, 'implements', function(interface)
            requireClosed(interface, 'interface', name .. ' implements')
            return interface
        end)
        for _, interface in ipairs(meta.interfaces) do
            mergeContract(meta.requirements, T.info(interface).members, name)
        end
    end
    addMembers(meta, spec, false, isInterface)
    if not isInterface then
        addMembers(meta, spec.static, true, false)
        for memberName, requirement in pairs(meta.requirements) do
            assert(meta.abstract or satisfies(meta.members[memberName], requirement),
                name .. '.' .. memberName .. ': interface contract not implemented')
        end
        for _, collection in ipairs { meta.members, meta.statics } do
            for memberName, member in pairs(collection) do
                assert(meta.abstract or not hasAbstract(member),
                    name .. '.' .. memberName .. ': abstract member not implemented')
            end
        end
        if spec.ctor then
            local candidates = Dispatch.candidates(spec.ctor)
            for index, candidate in ipairs(candidates) do
                validateSignature(candidate, name .. '.ctor')
                for previous = 1, index - 1 do
                    assert(not T.sameList(candidate.params, candidates[previous].params),
                        name .. '.ctor: duplicate signature')
                end
                assert(not candidate.abstract and not candidate.override
                    and not candidate.virtual and not candidate.final, 'invalid constructor modifiers')
                assert(not candidate.returns or #candidate.returns == 0,
                    'constructor cannot declare return values')
            end
            meta.ctor = Dispatch.compile(candidates, name .. '.ctor', true)
        end
        addOperators(meta, spec.operators)
        meta.instanceMT                                     = copy(meta.operators)
        meta.instanceMT.__index, meta.instanceMT.__newindex = instanceIndex, instanceNewIndex
        meta.instanceMT.__metatable                         = 'Class instance'
        meta.initializing                                   = true
        for _, memberName in ipairs(sortedKeys(meta.statics)) do
            local member = meta.statics[memberName]
            if member.owner == token then
                if member.kind == 'field' then
                    local value = member.default
                    if member.factory then value = member.factory(token) end
                    meta.values[memberName] = T.check(value, member.type, memberName .. ' initialization')
                elseif member.kind == 'event' then
                    meta.values[memberName] = Events.new(member.params, name .. '.' .. memberName)
                end
            end
        end
        meta.initializing = false
    end
    return token
end

local cacheResult, cachePending = {}, {}
--- 按类型身份缓存泛型具体化结果；失败时清理进行中的标记。
---@param generic LuaClass.Class|LuaClass.Interface
---@param ... LuaClass.Type 实际类型或尚未绑定的类型参数。
---@return LuaClass.Type specialized 具体类型或含未绑定参数的类型引用。
specialize = function(generic, ...)
    local meta = T.info(generic)
    local args = table.pack(...)
    assert(args.n == #meta.parameters, meta.name .. ': wrong number of generic arguments')
    local names, open, node, bindings = {}, false, meta.cache, {}
    for i = 1, args.n do
        local argument = T.requireType(args[i])
        assert(not T.info(argument).template, 'generic argument must be a type or parameter, not a template')
        names[i], open = T.name(argument), open or T.open(argument)
        bindings[meta.parameters[i]] = argument
        node[argument] = node[argument] or {}
        node = node[argument]
    end
    if node[cacheResult] then return node[cacheResult] end
    assert(not node[cachePending], meta.name .. ': cyclic generic specialization')
    local name = meta.name .. '<' .. table.concat(names, ', ') .. '>'
    if open then
        node[cacheResult] = T.token {
            kind = 'reference', generic = generic, args = args, name = name,
        }
        return node[cacheResult]
    end
    for i, param in ipairs(meta.parameters) do
        for _, constraint in ipairs(T.info(param).constraints) do
            local expected = T.substitute(constraint, bindings)
            assert(T.subtype(args[i], expected),
                name .. ': generic constraint failed for ' .. T.name(param))
        end
    end
    node[cachePending] = true
    local ok, result = pcall(function()
        local spec = D.snapshot(meta.spec, bindings)
        spec.generics = nil
        return define(name, spec, meta.kind == 'interface', generic, args)
    end)
    node[cachePending] = nil
    if not ok then error(result, 0) end
    node[cacheResult] = result
    return result
end

--- 定义类；声明表会被快照，类对象通过调用语法创建实例。
---@param name string 类名，仅用于显示和诊断，不决定类型身份。
---@param spec? LuaClass.Definition 类声明，省略时创建空类。
---@return LuaClass.Class class
function Class.define(name, spec)
    return define(name, spec == nil and {} or spec, false)
end

--- 定义不可实例化的名义接口，支持继承多个接口。
---@param name string 接口名，仅用于显示和诊断。
---@param spec? LuaClass.InterfaceDefinition 接口声明。
---@return LuaClass.Interface interface
function Class.interface(name, spec)
    return define(name, spec == nil and {} or spec, true)
end

--- 从具体类或实例向基类查找最近的同名泛型参数；找不到时抛错。
---@param value LuaClass.Instance|LuaClass.Class|LuaClass.Interface 实例或具体类型。
---@param name string 泛型参数名。
---@return LuaClass.Type argument 对应的实际类型。
function Class.typearg(value, name)
    local state = T.state(value)
    local token = state and state.class or value
    local meta = T.info(token)
    assert(meta and (meta.kind == 'class' or meta.kind == 'interface'), 'typearg expects a class or instance')
    while meta do
        if meta.generic then
            for i, parameter in ipairs(T.info(meta.generic).parameters) do
                if T.name(parameter) == name then return meta.arguments[i] end
            end
        end
        meta = meta.base and T.info(meta.base)
    end
    error('unknown type argument ' .. tostring(name), 2)
end

--- 根据显式元数据或下划线命名约定推断可见性。
---@param name string
---@param explicit? LuaClass.Visibility
---@return LuaClass.Visibility visibility
local function visibility(name, explicit)
    if explicit then return explicit end
    if name:sub(1, 2) == '__' then return 'private' end
    if name:sub(1, 1) == '_' then return 'protected' end
    return 'public'
end

--- 返回类或接口的反射快照，不暴露可修改的内部注册表。
---@param token LuaClass.Class|LuaClass.Interface 需要描述的类型。
---@return LuaClass.TypeDescription description 成员、继承和泛型信息的快照。
function Class.describe(token)
    local meta = T.info(token)
    assert(meta and (meta.kind == 'class' or meta.kind == 'interface'), 'describe expects a class or interface')
    local result = {
        name       = meta.name,
        kind       = meta.kind,
        base       = meta.base,
        interfaces = { table.unpack(meta.interfaces) },
        abstract   = meta.abstract,
        sealed     = meta.sealed,
        generic    = meta.generic,
        open       = meta.template or false,
        parameters = { table.unpack(meta.parameters or {}) },
        arguments  = { table.unpack(meta.arguments or {}) },
        members    = {},
        operators  = {},
    }
    for _, collection in ipairs { meta.members, meta.statics } do
        for _, name in ipairs(sortedKeys(collection)) do
            local member = collection[name]
            local entry = {
                name       = name,
                kind       = member.kind,
                owner      = member.owner,
                static     = member.static,
                type       = member.type,
                visibility = visibility(name, member.visibility),
                readonly   = member.readonly or (member.kind == 'property' and not member.set) or false,
                virtual    = member.virtual,
                override   = member.override,
                final      = member.final,
                abstract   = member.abstract,
            }
            if member.kind == 'property' then
                entry.readable, entry.writable = not not member.get, not not member.set
            elseif member.kind == 'method' then
                entry.overloads = {}
                for i, candidate in ipairs(member.candidates) do
                    entry.overloads[i] = {
                        owner      = candidate.owner,
                        params     = candidate.params and copy(candidate.params),
                        returns    = candidate.returns and copy(candidate.returns),
                        virtual    = candidate.virtual,
                        override   = candidate.override,
                        final      = candidate.final,
                        abstract   = candidate.abstract,
                        visibility = visibility(name, candidate.visibility),
                    }
                end
                entry.visibility = entry.overloads[1].visibility
            elseif member.kind == 'event' then
                entry.params = copy(member.params)
            end
            result.members[#result.members + 1] = entry
        end
    end
    for _, name in ipairs(sortedKeys(meta.operators)) do result.operators[#result.operators + 1] = name end
    return result
end

return Class
