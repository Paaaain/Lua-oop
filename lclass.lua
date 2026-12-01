local lpeg = require 'lpeglabel'
local isOperatorName = require('class.descriptors').isOperatorName
local builtins = require('class.types').builtins
local P, R, S, V = lpeg.P, lpeg.R, lpeg.S, lpeg.V
local C, Cc, Cg, Cp, Ct, Cmt = lpeg.C, lpeg.Cc, lpeg.Cg, lpeg.Cp, lpeg.Ct, lpeg.Cmt
local T = lpeg.T
local M = {}

local messages = {
    name = 'expected an identifier',
    class = 'expected a class, interface or lua block',
    member = 'expected a field, method, accessor, event or operator',
    open = "expected '{'",
    close = "expected '}'",
    paren = "expected ')'",
    bracket = "expected ']'",
    params = 'expected a parameter name',
    operatorParams = "expected '(' after operator name",
    eventParams = "expected '(' after event name",
    type = 'expected a type',
    angle = "expected '>'",
    implementation = "expected a body or ';'",
    eventEnd = "expected ';' after event declaration",
    semicolon = "expected ';' after field initializer",
    string = 'unterminated quoted string',
    long = 'unterminated long string or comment',
    comment = 'unterminated block comment',
}

local function expect(pattern, label)
    return pattern + T(label)
end
local function quoted(quote)
    return P(quote) * (P '\\z' * S ' \t\v\f\r\n' ^ 0
            + P '\\' * (P '\r\n' + P(1)) + (1 - S(quote .. '\\\r\n'))) ^ 0
        * expect(P(quote), 'string')
end

local word       = (R('az', 'AZ') + P '_') * (R('az', 'AZ', '09') + P '_') ^ 0
local wordEnd    = -(R('az', 'AZ', '09') + P '_')
local longOpen   = P '[' * P '=' ^ 0 * P '['
local longString = Cmt(P '[' * C(P '=' ^ 0) * P '[', function(source, pos, equals)
    local _, last = source:find(']' .. equals .. ']', pos, true)
    if last then return last + 1 end
    return false
end) + #longOpen * T 'long'
local luaComment = P '--' * (longString + (1 - S '\r\n') ^ 0)
local jsComment  = P '//' * (1 - S '\r\n') ^ 0
    + P '/*' * (1 - P '*/') ^ 0 * expect(P '*/', 'comment')
local skip       = (S ' \t\r\n' + luaComment + jsComment) ^ 0

local function token(text)
    return P(text) * skip
end

local function keyword(text)
    return P(text) * wordEnd * skip
end

local identifier = C(word) * skip
local qualified = C(word * (P '.' * word) ^ 0) * skip

local function list(item, separator, label)
    return item * (token(separator) * expect(item, label)) ^ 0
end

local typeRef = P {
    'reference',
    reference = Ct(Cg(Cp(), 'pos') * Cg(qualified, 'name')
        * (token '<' * Cg(Ct(expect(list(V 'reference', ',', 'type'), 'type')), 'args')
            * expect(token '>', 'angle')) ^ -1
        * (token '?' * Cg(Cc(true), 'optional')) ^ -1),
}
local typeList = list(typeRef, ',', 'type')
local annotation = token ':' * expect(typeRef, 'type')
local returnTypes = token ':' * expect(
    token '(' * Ct(typeList ^ -1) * expect(token ')', 'paren') + Ct(typeRef), 'type')
local genericParameter = Ct(Cg(Cp(), 'pos') * Cg(identifier, 'name')
    * (keyword 'extends' * Cg(Ct(expect(list(typeRef, '&', 'type'), 'type')), 'constraints')) ^ -1)
local generics = token '<' * Ct(expect(list(genericParameter, ',', 'name'), 'name'))
    * expect(token '>', 'angle')

-- Only Lua comments are recognized in embedded code: // is Lua floor division.
-- Rule names must differ from failure labels, which would enable recovery.
local atoms      = {
    'atom',
    atom   = luaComment + quoted "'" + quoted '"' + longString
        + V 'brace' + V 'round' + V 'square'
        + (1 - S "{}()[]'\"" - P '--'),
    brace  = P '{' * V 'atom' ^ 0 * expect(P '}', 'close'),
    round  = P '(' * V 'atom' ^ 0 * expect(P ')', 'paren'),
    square = P '[' * V 'atom' ^ 0 * expect(P ']', 'bracket'),
}
local atom       = P(atoms)
local body       = P '{' * Cg(Cp(), 'bodyPos') * Cg(C(atom ^ 0), 'body')
    * expect(token '}', 'close')
local parameter  = Ct(Cg(Cp(), 'pos') * Cg(identifier + C(P '...') * skip, 'name')
    * Cg(annotation, 'type') ^ -1)
local params     = token '(' * Cg(Ct(list(parameter, ',', 'params') ^ -1), 'params')
    * expect(token ')', 'paren')
local implementation = expect(body + token ';', 'implementation')
local callable = params * Cg(returnTypes, 'returns') ^ -1 * implementation
local modifier   = P(false)
for _, name in ipairs { 'public', 'protected', 'private', 'static', 'readonly', 'virtual', 'override', 'final' } do
    modifier = modifier + C(P(name) * wordEnd) * skip
end
modifier = modifier + C(P 'abstract' * wordEnd) * skip * #word
-- These prefixes only start special declarations when followed by a name.
local accessor = Cg(C(P 'get' * wordEnd + P 'set' * wordEnd) * skip, 'accessor') * #word
local operator = keyword 'operators' * #word
local event = keyword 'event' * #word
local member = Ct(Cg(Cp(), 'pos') * Cg(Ct(modifier ^ 0), 'modifiers')
    * (accessor * Cg(identifier, 'name') * callable * Cg(Cc 'property', 'kind')
        + operator * Cg(identifier, 'name') * expect(params, 'operatorParams')
            * expect(body, 'open') * Cg(Cc 'operator', 'kind')
        + event * Cg(identifier, 'name') * expect(params, 'eventParams')
            * expect(token ';', 'eventEnd') * Cg(Cc 'event', 'kind')
        + Cg(identifier, 'name') * (
            callable * Cg(Cc 'method', 'kind')
            + Cg(Cc 'field', 'kind') * Cg(annotation, 'type') ^ -1 * (
                token '=' * Cg(Cp(), 'bodyPos') * Cg(C((atom - P ';') ^ 1), 'body')
                + Cg(Cc 'nil', 'body')
            ) * expect(token ';', 'semicolon')
        )))
local declarationBody = expect(token '{', 'open')
    * Cg(Ct((-P '}' * -P(-1) * expect(member, 'member')) ^ 0), 'members')
    * expect(token '}', 'close') * token ';' ^ -1
local declarationName = Cg(expect(identifier, 'name'), 'name') * Cg(generics, 'generics') ^ -1
local class = Ct(Cg(Cp(), 'pos') * (keyword 'abstract' * Cg(Cc(true), 'abstract')) ^ -1
    * keyword 'class' * Cg(Cc 'class', 'kind') * declarationName
    * (keyword 'extends' * Cg(expect(typeRef, 'type'), 'base')) ^ -1
    * (keyword 'implements' * Cg(Ct(expect(typeList, 'type')), 'implements')) ^ -1
    * declarationBody)
local interface = Ct(Cg(Cp(), 'pos') * keyword 'interface' * Cg(Cc 'interface', 'kind') * declarationName
    * (keyword 'extends' * Cg(Ct(expect(typeList, 'type')), 'parents')) ^ -1
    * declarationBody)
local luaBlock = Ct(Cg(Cp(), 'pos') * keyword 'lua' * Cg(Cc 'lua', 'kind')
    * body * token ';' ^ -1)
local grammar = skip * Ct((class + interface + luaBlock) ^ 0) * expect(-P(1), 'class')

local reserved = {}
for name in ('and break do else elseif end false for function goto if in local nil not or repeat return then true until while'):gmatch '%S+' do
    reserved[name] = true
end
local function diagnostic(source, filename, pos, message)
    local prefix = source:sub(1, pos - 1)
    local _, line = prefix:gsub('\n', '')
    local column = #prefix - (prefix:match '.*()\n' or 0) + 1
    return ('%s:%d:%d: %s'):format(filename, line + 1, column, message)
end

local allowed = {
    field    = { static = true, readonly = true, visibility = true },
    method   = { static = true, virtual = true, override = true, final = true, abstract = true, visibility = true },
    property = { static = true, virtual = true, override = true, final = true, abstract = true, visibility = true },
    event    = { static = true, visibility = true },
    operator = {},
}

local genericLocal = '__lclass_params'
local function typeExpression(ref, parameters, fail, role, constraint)
    local name = ref.name
    local parameter = parameters[name]
    local builtin = not role and builtins[name]
    if role and ref.optional then
        return fail(ref.pos, role .. ' cannot be optional')
    end
    local expr
    if parameter or builtin then
        if parameter and constraint then
            return fail(ref.pos, 'generic constraints cannot reference a type parameter: ' .. name)
        end
        if ref.args then return fail(ref.pos, 'type does not take generic arguments: ' .. name) end
        expr = parameter and (genericLocal .. '[' .. parameter .. ']')
            or ('Class.types[%q]'):format(name)
    else
        for part in name:gmatch '[^.]+' do
            if reserved[part] or part == genericLocal then
                return fail(ref.pos, 'invalid ' .. (role or 'type') .. ' name: ' .. name)
            end
        end
        -- Keep assert's extra return value out of type lists and generic arguments.
        expr = ('(assert(%s, %q))'):format(name, 'undefined ' .. (role or 'type') .. ': ' .. name)
        if ref.args then
            local args = {}
            for i, arg in ipairs(ref.args) do
                local code, err = typeExpression(arg, parameters, fail, nil, constraint)
                if not code then return nil, err end
                args[i] = code
            end
            expr = expr .. ':of(' .. table.concat(args, ', ') .. ')'
        end
    end
    return ref.optional and ('Class.optional(' .. expr .. ')') or expr
end

local function typeExpressions(refs, parameters, fail, role, constraint)
    local result = {}
    for i, ref in ipairs(refs) do
        local code, err = typeExpression(ref, parameters, fail, role, constraint)
        if not code then return nil, err end
        result[i] = code
    end
    return result
end

local function validateHeader(node, fail)
    local parameters = {}
    for i, param in ipairs(node.generics or {}) do
        local name = param.name
        if reserved[name] or builtins[name] or name == node.name or name == genericLocal then
            return fail(param.pos, 'reserved generic parameter name: ' .. name)
        end
        if parameters[name] then return fail(param.pos, 'duplicate generic parameter: ' .. name) end
        parameters[name] = i
    end
    for _, param in ipairs(node.generics or {}) do
        local codes, err = typeExpressions(param.constraints or {}, parameters, fail, 'constraint', true)
        if not codes then return nil, err end
        param.codes = codes
    end
    if node.base then
        local code, err = typeExpression(node.base, parameters, fail, 'base class')
        if not code then return nil, err end
        node.baseCode = code
    end
    local codes, err = typeExpressions(node.implements or node.parents or {}, parameters, fail, 'interface')
    if not codes then return nil, err end
    node.interfaceCodes = codes
    return parameters
end

local function validateSignature(node, item, parameters, fail)
    local args, types, names = {}, {}, {}
    for i, param in ipairs(item.params or {}) do
        local name = param.name
        if reserved[name] or name == 'this' or name == 'Class' or name == node.name
            or (name == 'super' and item.name == 'constructor' and node.base) then
            return fail(param.pos, 'reserved parameter name: ' .. name)
        end
        if names[name] then return fail(param.pos, 'duplicate parameter: ' .. name) end
        if name == '...' and i ~= #item.params then
            return fail(param.pos, 'varargs must be the last parameter')
        end
        names[name], args[i] = true, name
        if param.type then
            local code, err = typeExpression(param.type, parameters, fail)
            if not code then return nil, err end
            types[i] = code
        end
    end
    item.args = args
    if item.kind == 'property' then
        local count = item.accessor == 'get' and 0 or 1
        if #args ~= count or args[1] == '...' then
            return fail(item.pos, 'get takes no parameters; set takes one named parameter')
        end
        if item.returns then
            if item.accessor ~= 'get' or #item.returns ~= 1 then
                return fail(item.pos, 'only a getter may declare one return type')
            end
            local code, err = typeExpression(item.returns[1], parameters, fail)
            if not code then return nil, err end
            item.typeCode = code
        else
            item.typeCode = types[1]
        end
    elseif item.kind == 'field' and item.type then
        local code, err = typeExpression(item.type, parameters, fail)
        if not code then return nil, err end
        item.typeCode = code
    elseif item.kind == 'operator' then
        if next(types) then return fail(item.pos, 'operators do not accept type annotations') end
    elseif item.kind == 'event' or item.flags.abstract or item.returns or next(types) then
        for i, param in ipairs(item.params) do
            if param.name == '...' then return fail(param.pos, 'typed signatures cannot use varargs') end
            if not types[i] then return fail(param.pos, 'expected a type for parameter: ' .. param.name) end
        end
        local returns, err = typeExpressions(item.returns or {}, parameters, fail)
        if not returns then return nil, err end
        item.paramCodes, item.returnCodes = types, returns
    end
    return true
end

local function addMember(members, item, fail)
    local previous = members[item.name]
    if not previous then
        members[item.name] = item
        return true
    end
    if previous.kind == 'property' and item.kind == 'property' and previous.accessor ~= item.accessor then
        if previous.paired then return fail(item.pos, 'duplicate accessor: ' .. item.name) end
        for _, key in ipairs { 'static', 'virtual', 'override', 'final', 'abstract', 'visibility' } do
            if previous.flags[key] ~= item.flags[key] then
                return fail(item.pos, 'accessor modifiers must match: ' .. item.name)
            end
        end
        if previous.typeCode and item.typeCode and previous.typeCode ~= item.typeCode then
            return fail(item.pos, 'accessor types must match: ' .. item.name)
        end
        previous.typeCode = previous.typeCode or item.typeCode
        previous.paired = item
    elseif previous.kind == 'method' and item.kind == 'method' and previous.flags.static == item.flags.static then
        if not previous.paramCodes or not item.paramCodes then
            return fail(item.pos, 'duplicate member: ' .. item.name .. ' (overloads require typed signatures)')
        end
        local signature = table.concat(item.paramCodes, ', ')
        if not previous.overloads then
            previous.overloads = {}
            previous.signatures = { [table.concat(previous.paramCodes, ', ')] = true }
        end
        if previous.signatures[signature] then return fail(item.pos, 'duplicate overload signature: ' .. item.name) end
        previous.signatures[signature] = true
        previous.overloads[#previous.overloads + 1] = item
    else
        return fail(item.pos, 'duplicate member: ' .. item.name)
    end
    item.merged = true
    return true
end

local function validate(nodes, fail)
    local names = {}
    for _, node in ipairs(nodes) do
        if node.kind ~= 'lua' then
            if reserved[node.name] or node.name == 'Class' or node.name == 'this'
                or node.name == 'super' or node.name == 'assert' or node.name == '_ENV' or node.name == genericLocal then
                return fail(node.pos, 'reserved ' .. node.kind .. ' name: ' .. node.name)
            end
            if names[node.name] then return fail(node.pos, 'duplicate ' .. node.kind .. ': ' .. node.name) end
            names[node.name] = true
            local parameters, err = validateHeader(node, fail)
            if not parameters then return nil, err end
            local members = {}
            for _, item in ipairs(node.members) do
                item.flags = {}
                for _, flag in ipairs(item.modifiers) do
                    local key, value = flag, true
                    if flag == 'public' or flag == 'protected' or flag == 'private' then
                        key, value = 'visibility', flag
                    end
                    if item.flags[key] then return fail(item.pos, 'duplicate modifier: ' .. key) end
                    if not allowed[item.kind][key] then
                        return fail(item.pos, 'invalid ' .. item.kind .. ' modifier: ' .. flag)
                    end
                    item.flags[key] = value
                end
                if item.flags.virtual and item.flags.override then
                    return fail(item.pos, 'virtual and override cannot be combined')
                end
                if item.flags.static and (item.flags.virtual or item.flags.override or item.flags.final) then
                    return fail(item.pos, 'static members cannot be virtual, override or final')
                end
                if node.kind == 'interface' then
                    if item.kind == 'field' or item.kind == 'operator' or item.flags.static or item.name == 'constructor' then
                        return fail(item.pos, 'interfaces cannot declare this member: ' .. item.name)
                    end
                    if item.flags.override or item.flags.final then
                        return fail(item.pos, 'interface members cannot be override or final')
                    end
                    if item.kind ~= 'event' then item.flags.abstract = true end
                end
                if item.kind == 'operator' then
                    if not isOperatorName(item.name) then
                        return fail(item.pos, 'unsupported or reserved operator: ' .. item.name)
                    end
                elseif item.name == 'constructor' then
                    if item.kind ~= 'method' or item.flags.static or item.flags.virtual
                        or item.flags.override or item.flags.final or item.flags.abstract then
                        return fail(item.pos, 'constructor must be an instance method without dispatch modifiers')
                    end
                    if item.returns and #item.returns > 0 then
                        return fail(item.pos, 'constructor cannot declare return values')
                    end
                    if not node.constructor then node.constructor = item end
                elseif item.name == 'ctor' or item.name == 'dispose' or item.name == 'of' then
                    return fail(item.pos, 'reserved member name: ' .. item.name)
                end
                if item.kind == 'method' or item.kind == 'property' then
                    if item.flags.abstract then
                        if node.kind == 'class' and not node.abstract then
                            return fail(item.pos, 'abstract members require an abstract class')
                        end
                        if item.flags.static or item.flags.final then
                            return fail(item.pos, 'abstract members cannot be static or final')
                        end
                        if item.body then return fail(item.pos, 'abstract members cannot have a body') end
                    elseif not item.body then
                        return fail(item.pos, 'concrete members require a body')
                    end
                end
                local valid, failure = validateSignature(node, item, parameters, fail)
                if not valid then return nil, failure end
                valid, failure = addMember(members, item, fail)
                if not valid then return nil, failure end
            end
        end
    end
    return true
end

local function options(flags, typeCode)
    local result = {}
    if typeCode then result[#result + 1] = 'type = ' .. typeCode .. ',' end
    for _, key in ipairs { 'readonly', 'virtual', 'override', 'final', 'abstract', 'visibility' } do
        if flags[key] ~= nil then
            result[#result + 1] = key .. ' = '
                .. (key == 'visibility' and string.format('%q', flags[key]) or 'true') .. ','
        end
    end
    return table.concat(result, '\n')
end

function M.compile(source, filename)
    assert(type(source) == 'string', 'source must be a string')
    filename = filename or 'input.lclass'
    local function fail(pos, message)
        return nil, diagnostic(source, filename, pos, message)
    end
    local nodes, label, pos = grammar:match(source)
    if not nodes then return fail(pos, messages[label] or tostring(label)) end
    local valid, err = validate(nodes, fail)
    if not valid then return nil, err end

    local lines, origins, exports = {}, {}, {}
    local function emit(text, origin)
        for line in (text .. '\n'):gmatch '(.-)\n' do
            lines[#lines + 1], origins[#lines + 1] = line, origin or 1
        end
    end
    local function raw(text, origin)
        for line in (text .. '\n'):gmatch '(.-)\n' do
            emit(line, origin)
            origin = origin + #line + 1
        end
    end
    local function fn(item, owner, receiver)
        local args = table.concat(item.args, ', ')
        if receiver then args = 'this' .. (args ~= '' and ', ' .. args or '') end
        emit('function(' .. args .. ')', item.pos)
        if item.name == 'constructor' and owner.base then
            emit('local function super(...) return Class.super(this, ' .. owner.name .. ", 'ctor', ...) end", item.pos)
        end
        raw(item.body, item.bodyPos)
        emit('end,', item.pos)
    end
    local function array(items)
        return '{' .. table.concat(items, ', ') .. '}'
    end
    local function method(item, node)
        emit('Class.method {', item.pos)
        emit(options(item.flags), item.pos)
        if item.paramCodes then
            emit('params = ' .. array(item.paramCodes) .. ',', item.pos)
            emit('returns = ' .. array(item.returnCodes) .. ',', item.pos)
        end
        if item.body then
            emit('body =', item.pos)
            fn(item, node, not item.flags.static)
        end
        emit('},', item.pos)
    end
    local function methods(item, node)
        if item.overloads then emit('Class.overload {', item.pos) end
        method(item, node)
        if item.overloads then
            for _, candidate in ipairs(item.overloads) do method(candidate, node) end
            emit('},', item.pos)
        end
    end
    local function accessorBody(item, node)
        if item.flags.abstract then
            emit(item.accessor .. ' = true,', item.pos)
        else
            emit(item.accessor .. ' =', item.pos)
            fn(item, node, true)
        end
    end
    local function group(node, kind, name, static)
        local started = false
        for _, item in ipairs(node.members) do
            if item.kind == kind and (not not item.flags.static) == static
                and item.name ~= 'constructor' and not item.merged then
                if not started then
                    emit(name .. ' = {', node.pos)
                    started = true
                end
                local key = ('[%q] = '):format(item.name)
                if kind == 'field' then
                    emit(key .. 'Class.factory(function(this)\nreturn (', item.pos)
                    raw(item.body, item.bodyPos or item.pos)
                    emit(')\nend, {\n' .. options(item.flags, item.typeCode) .. '\n}),', item.pos)
                elseif kind == 'method' then
                    emit(key, item.pos)
                    methods(item, node)
                elseif kind == 'property' then
                    emit(key .. 'Class.property {\n' .. options(item.flags, item.typeCode), item.pos)
                    accessorBody(item, node)
                    if item.paired then accessorBody(item.paired, node) end
                    emit('},', item.pos)
                elseif kind == 'event' then
                    emit(key .. 'Class.event(' .. array(item.paramCodes) .. ', {\n'
                        .. options(item.flags) .. '\n}),', item.pos)
                else
                    emit(key, item.pos)
                    fn(item, node, true)
                end
            end
        end
        if started then emit('},', node.pos) end
    end
    local function groups(node, static)
        group(node, 'field', 'fields', static)
        group(node, 'method', 'methods', static)
        group(node, 'property', 'properties', static)
        group(node, 'event', 'events', static)
    end
    emit "-- Generated by lclass; do not edit.\nlocal Class = require 'class'"
    for _, node in ipairs(nodes) do
        if node.kind ~= 'lua' then
            emit('local ' .. node.name, node.pos)
            exports[#exports + 1] = ('[%q] = %s,'):format(node.name, node.name)
        end
    end
    for _, node in ipairs(nodes) do
        if node.kind == 'lua' then
            raw(node.body, node.bodyPos)
        else
            if node.generics then
                emit('do\nlocal ' .. genericLocal .. ' = {', node.pos)
                for _, param in ipairs(node.generics) do
                    emit(('Class.param(%q, %s),'):format(param.name, array(param.codes)), param.pos)
                end
                emit('}', node.pos)
            end
            local isInterface = node.kind == 'interface'
            emit(('%s = Class.%s(%q, {'):format(node.name,
                isInterface and 'interface' or 'define', node.name), node.pos)
            if node.generics then emit('generics = ' .. genericLocal .. ',', node.pos) end
            if node.abstract then emit('abstract = true,', node.pos) end
            if node.baseCode then emit('extends = ' .. node.baseCode .. ',', node.pos) end
            if #node.interfaceCodes > 0 then
                local key = isInterface and 'extends' or 'implements'
                emit(key .. ' = ' .. array(node.interfaceCodes) .. ',', node.pos)
            end
            if node.constructor then
                emit('ctor =', node.constructor.pos)
                methods(node.constructor, node)
            end
            groups(node, false)
            if not isInterface then
                group(node, 'operator', 'operators', false)
                emit('static = {', node.pos)
                groups(node, true)
                emit('},', node.pos)
            end
            emit('})', node.pos)
            if node.generics then emit('end', node.pos) end
        end
    end
    emit('return {\n' .. table.concat(exports, '\n') .. '\n}')
    local output = table.concat(lines, '\n') .. '\n'
    local chunk, luaError = load(output, '@' .. filename .. '.lua', 't', {})
    if not chunk then
        local line = tonumber(luaError:match ':(%d+):')
        return fail(origins[line] or 1, 'invalid embedded Lua: ' .. luaError)
    end
    return output
end

return M
