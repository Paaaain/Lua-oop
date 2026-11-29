local T        = require 'class.types'
local D        = require 'class.descriptors'
local Dispatch = require 'class.dispatch'
local Events   = require 'class.events'

---@type LuaClass.API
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

local function copy(source)
    local result = {}
    for key, value in pairs(source or {}) do result[key] = value end
    return result
end

local function sortedKeys(source)
    local keys = {}
    for key in pairs(source) do
        assert(type(key) == 'string', 'member names must be strings')
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end

function Class.param(name, constraints)
    return T.param(name, D.list(constraints == nil and {} or constraints, 'constraints', T.requireType))
end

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

local function addOperators(meta, declarations)
    for key, fn in pairs(declarations or {}) do
        assert(operatorNames[key], 'unsupported or reserved operator ' .. tostring(key))
        assert(type(fn) == 'function', key .. ': operator must be a function')
        meta.operators[key] = fn
    end
end

local function requireClosed(value, kind, context)
    local info = T.info(value)
    assert(info and info.kind == kind and not T.open(value),
        context .. ': expected a concrete ' .. kind)
    return info
end

local function validateType(value, context)
    if value then
        T.requireType(value)
        assert(not T.open(value), context .. ': unbound type ' .. T.name(value))
    end
end

local function validateSignature(info, context)
    for _, key in ipairs { 'params', 'returns' } do
        for _, value in ipairs(info[key] or {}) do validateType(value, context) end
    end
end

local function compatible(a, b)
    return T.sameList(a.params, b.params) and T.sameList(a.returns, b.returns)
end

local function checkOverride(current, previous, context)
    assert(current.override, context .. ': inherited member requires override = true')
    assert(not previous.final, context .. ': cannot override final member')
    assert(previous.virtual or previous.abstract or previous.override,
        context .. ': base member is not virtual')
end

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

local function hasAbstract(member)
    if member.kind == 'method' then
        for _, candidate in ipairs(member.candidates) do
            if candidate.abstract then return true end
        end
    end
    return member.abstract
end

local function readMember(member, receiver, values)
    if member.kind == 'method' then return member.call end
    if member.kind == 'property' then
        assert(type(member.get) == 'function', member.name .. ': property is not readable')
        return T.check(member.get(receiver), member.type, member.name .. ' get')
    end
    return values[member.name]
end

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

local function classNewIndex(token, key, value)
    local meta = T.info(token)
    assert(not meta.template, meta.name .. ': specialize generic before accessing members')
    local member = meta.statics[key]
    assert(member, meta.name .. ': undeclared static member ' .. tostring(key))
    local owner = T.info(member.owner)
    writeMember(member, member.owner, owner.values, value, owner.initializing)
end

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

local function instanceIndex(instance, key)
    local state = T.state(instance)
    if key == 'dispose' then return dispose end
    local meta = T.info(state.class)
    local member = meta.members[key]
    if member then return readMember(member, instance, state.values) end
    assert(not meta.statics[key], tostring(key) .. ': static member is not accessible through instance')
    return state.values[key]
end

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

local function nearestCtor(token)
    while token do
        local meta = T.info(token)
        if meta.ctor then return token end
        token = meta.base
    end
end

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

local function validateParameters(spec, parameters)
    local allowed, names = {}, {}
    for _, param in ipairs(parameters) do
        local info = T.info(param)
        assert(info and info.kind == 'param', 'generics requires Class.param descriptors')
        assert(not allowed[param] and not names[info.name], 'duplicate generic parameter')
        allowed[param], names[info.name] = true, true
    end
    local visited = {}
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

function Class.define(name, spec)
    return define(name, spec == nil and {} or spec, false)
end

function Class.interface(name, spec)
    return define(name, spec == nil and {} or spec, true)
end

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

local function visibility(name, explicit)
    if explicit then return explicit end
    if name:sub(1, 2) == '__' then return 'private' end
    if name:sub(1, 1) == '_' then return 'protected' end
    return 'public'
end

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
