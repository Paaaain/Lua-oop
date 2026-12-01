local lpeg = require 'lpeglabel'
local P, R, S, V = lpeg.P, lpeg.R, lpeg.S, lpeg.V
local C, Cc, Cg, Cp, Ct, Cmt = lpeg.C, lpeg.Cc, lpeg.Cg, lpeg.Cp, lpeg.Ct, lpeg.Cmt
local T = lpeg.T
local M = {}

local messages = {
    name = 'expected an identifier',
    class = 'expected class or lua block',
    member = 'expected a field, method or accessor',
    open = "expected '{'",
    close = "expected '}'",
    paren = "expected ')'",
    bracket = "expected ']'",
    params = 'expected a parameter name',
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
local parameter  = identifier + C(P '...') * skip
local params     = token '(' * Cg(Ct((parameter
        * (token ',' * expect(parameter, 'params')) ^ 0) ^ -1), 'params')
    * expect(token ')', 'paren')
local modifier   = P(false)
for _, name in ipairs { 'public', 'protected', 'private', 'static', 'readonly', 'virtual', 'override', 'final' } do
    modifier = modifier + C(P(name) * wordEnd) * skip
end
-- Accessor keywords followed by '(' are ordinary method names.
local accessor = Cg(C(P 'get' * wordEnd + P 'set' * wordEnd) * skip, 'accessor') * #word
local member = Ct(Cg(Cp(), 'pos') * Cg(Ct(modifier ^ 0), 'modifiers')
    * (accessor * Cg(identifier, 'name') * params * body * Cg(Cc 'property', 'kind')
        + Cg(identifier, 'name') * (
            params * body * Cg(Cc 'method', 'kind')
            + Cg(Cc 'field', 'kind') * (
                token '=' * Cg(Cp(), 'bodyPos') * Cg(C((atom - P ';') ^ 1), 'body')
                + Cg(Cc 'nil', 'body')
            ) * expect(token ';', 'semicolon')
        )))
local qualified = C(word * (P '.' * word) ^ 0) * skip
local class = Ct(Cg(Cp(), 'pos') * keyword 'class' * Cg(Cc 'class', 'kind')
    * Cg(expect(identifier, 'name'), 'name')
    * (keyword 'extends' * Cg(expect(qualified, 'name'), 'extends')) ^ -1
    * expect(token '{', 'open')
    * Cg(Ct((-P '}' * -P(-1) * expect(member, 'member')) ^ 0), 'members')
    * expect(token '}', 'close') * token ';' ^ -1)
local luaBlock = Ct(Cg(Cp(), 'pos') * keyword 'lua' * Cg(Cc 'lua', 'kind')
    * body * token ';' ^ -1)
local grammar = skip * Ct((class + luaBlock) ^ 0) * expect(-P(1), 'class')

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
    method   = { static = true, virtual = true, override = true, final = true, visibility = true },
    property = { static = true, virtual = true, override = true, final = true, visibility = true },
}

local function validate(nodes, fail)
    local names = {}
    for _, node in ipairs(nodes) do
        if node.kind == 'class' then
            if reserved[node.name] or node.name == 'Class' or node.name == 'this'
                or node.name == 'super' or node.name == 'assert' or node.name == '_ENV' then
                return fail(node.pos, 'reserved class name: ' .. node.name)
            end
            if names[node.name] then return fail(node.pos, 'duplicate class: ' .. node.name) end
            names[node.name] = true
            if node.extends then
                for part in node.extends:gmatch '[^.]+' do
                    if reserved[part] then return fail(node.pos, 'invalid base class name') end
                end
            end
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
                if item.name == 'constructor' then
                    if item.kind ~= 'method' or item.flags.static or item.flags.virtual
                        or item.flags.override or item.flags.final then
                        return fail(item.pos, 'constructor must be an instance method without dispatch modifiers')
                    end
                elseif item.name == 'ctor' or item.name == 'dispose' or item.name == 'of' then
                    return fail(item.pos, 'reserved member name: ' .. item.name)
                end
                local previous = members[item.name]
                if previous then
                    if previous.kind ~= 'property' or item.kind ~= 'property'
                        or previous.accessor == item.accessor then
                        return fail(item.pos, 'duplicate member: ' .. item.name)
                    end
                    for _, key in ipairs { 'static', 'virtual', 'override', 'final', 'visibility' } do
                        if previous.flags[key] ~= item.flags[key] then
                            return fail(item.pos, 'accessor modifiers must match: ' .. item.name)
                        end
                    end
                    if previous.paired then return fail(item.pos, 'duplicate accessor: ' .. item.name) end
                    previous.paired = item
                    item.merged = true
                else
                    members[item.name] = item
                end
                local parameters = {}
                for i, name in ipairs(item.params or {}) do
                    if reserved[name] or name == 'this' or name == 'Class' or name == node.name
                        or (name == 'super' and item.name == 'constructor' and node.extends) then
                        return fail(item.pos, 'reserved parameter name: ' .. name)
                    end
                    if parameters[name] then return fail(item.pos, 'duplicate parameter: ' .. name) end
                    if name == '...' and i ~= #item.params then
                        return fail(item.pos, 'varargs must be the last parameter')
                    end
                    parameters[name] = true
                end
                if item.kind == 'property' then
                    local count = item.accessor == 'get' and 0 or 1
                    if #item.params ~= count or item.params[1] == '...' then
                        return fail(item.pos, 'get takes no parameters; set takes one named parameter')
                    end
                end
            end
        end
    end
    return true
end

local function options(flags)
    local result = {}
    for _, key in ipairs { 'readonly', 'virtual', 'override', 'final', 'visibility' } do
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
        local args = table.concat(item.params or {}, ', ')
        if receiver then args = 'this' .. (args ~= '' and ', ' .. args or '') end
        emit('function(' .. args .. ')', item.pos)
        if item.name == 'constructor' and owner.extends then
            emit('local function super(...) return Class.super(this, ' .. owner.name .. ", 'ctor', ...) end", item.pos)
        end
        raw(item.body, item.bodyPos)
        emit('end,', item.pos)
    end
    emit "-- Generated by lclass; do not edit.\nlocal Class = require 'class'"
    for _, node in ipairs(nodes) do
        if node.kind == 'class' then
            emit('local ' .. node.name, node.pos)
            exports[#exports + 1] = ('[%q] = %s,'):format(node.name, node.name)
        end
    end
    for _, node in ipairs(nodes) do
        if node.kind == 'lua' then
            raw(node.body, node.bodyPos)
        else
            emit(('%s = Class.define(%q, {'):format(node.name, node.name), node.pos)
            if node.extends then
                emit(('extends = assert(%s, %q),'):format(node.extends, 'undefined base class: ' .. node.extends), node.pos)
            end
            for _, item in ipairs(node.members) do
                if item.name == 'constructor' then
                    emit('ctor = Class.method {', item.pos)
                    emit(options(item.flags), item.pos)
                    emit('body =', item.pos)
                    fn(item, node, true)
                    emit('},', item.pos)
                end
            end
            local function groups(static)
                for _, kind in ipairs { 'field', 'method', 'property' } do
                    emit(({ field = 'fields', method = 'methods', property = 'properties' })[kind] .. ' = {', node.pos)
                    for _, item in ipairs(node.members) do
                        if item.kind == kind and (not not item.flags.static) == static
                            and item.name ~= 'constructor' and not item.merged then
                            local key = ('[%q] = '):format(item.name)
                            if kind == 'field' then
                                emit(key .. 'Class.factory(function(this)\nreturn (', item.pos)
                                raw(item.body, item.bodyPos or item.pos)
                                emit(')\nend, {\n' .. options(item.flags) .. '\n}),', item.pos)
                            elseif kind == 'method' then
                                emit(key .. 'Class.method {\n' .. options(item.flags) .. '\nbody =', item.pos)
                                fn(item, node, not static)
                                emit('},', item.pos)
                            else
                                emit(key .. 'Class.property {\n' .. options(item.flags), item.pos)
                                emit(item.accessor .. ' =', item.pos)
                                fn(item, node, true)
                                if item.paired then
                                    emit(item.paired.accessor .. ' =', item.paired.pos)
                                    fn(item.paired, node, true)
                                end
                                emit('},', item.pos)
                            end
                        end
                    end
                    emit('},', node.pos)
                end
            end
            groups(false)
            emit('static = {', node.pos)
            groups(true)
            emit('},\n})', node.pos)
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
