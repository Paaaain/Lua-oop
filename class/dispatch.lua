local T = require 'class.types'
local D = require 'class.descriptors'
local M = {}

--- 精确校验打包值的数量和类型，包括尾随 nil。
---@param values LuaClass.Internal.Packed
---@param signature LuaClass.Type[]
---@param context string 错误消息上下文。
function M.checkArgs(values, signature, context)
    if values.n ~= #signature then
        error(context .. ': expected ' .. #signature .. ' values, got ' .. values.n, 3)
    end
    for i, expected in ipairs(signature) do
        T.check(values[i], expected, context .. ' [' .. i .. ']')
    end
end

--- 展开普通方法或重载描述符，得到内部候选列表。
---@param descriptor LuaClass.MethodDeclaration
---@return LuaClass.Internal.MemberInfo[] candidates
function M.candidates(descriptor)
    local info = D.methodInfo(descriptor)
    if info.kind == 'method' then return { info } end
    local result = {}
    for i, item in ipairs(info.items) do result[i] = D.info(item) end
    return result
end

--- 检查候选是否接受实参；未签名方法不限制参数。
---@param candidate LuaClass.Internal.MemberInfo
---@param args LuaClass.Internal.Packed
---@return boolean accepts
local function accepts(candidate, args)
    if not candidate.params then return true end
    if args.n ~= #candidate.params then return false end
    for i, expected in ipairs(candidate.params) do
        if not T.matches(args[i], expected) then return false end
    end
    return true
end

--- 判断 a 是否在全部参数位置不宽于 b，且至少一处更具体。
---@param a LuaClass.Internal.MemberInfo
---@param b LuaClass.Internal.MemberInfo
---@return boolean dominates
local function dominates(a, b)
    if not b.params then return a.params ~= nil end
    if not a.params then return false end
    local strict = false
    for i, expected in ipairs(b.params) do
        if not T.subtype(a.params[i], expected) then return false end
        if not T.subtype(expected, a.params[i]) then strict = true end
    end
    return strict
end

--- 选择唯一不被其他匹配候选支配的方法；无匹配或歧义时抛错。
---@param candidates LuaClass.Internal.MemberInfo[]
---@param args LuaClass.Internal.Packed
---@param context string
---@return LuaClass.Internal.MemberInfo candidate
function M.select(candidates, args, context)
    local applicable = {}
    for _, candidate in ipairs(candidates) do
        if accepts(candidate, args) then applicable[#applicable + 1] = candidate end
    end
    local winner
    for _, candidate in ipairs(applicable) do
        local dominated = false
        for _, other in ipairs(applicable) do
            if candidate ~= other and dominates(other, candidate) then
                dominated = true
                break
            end
        end
        if not dominated then
            if winner then error(context .. ': ambiguous overload', 3) end
            winner = candidate
        end
    end
    if not winner then error(context .. ': no matching overload', 3) end
    if winner.abstract then error(context .. ': abstract method', 3) end
    return winner
end

--- 构造分派函数；单个未签名的普通方法直接返回原函数。
---@param candidates LuaClass.Internal.MemberInfo[]
---@param context string
---@param instanceMethod boolean 是否从参数中分离实例 self。
---@return function callable
function M.compile(candidates, context, instanceMethod)
    if #candidates == 1 and not candidates[1].params and not candidates[1].abstract then
        return candidates[1].body
    end
    return function(...)
        local packed = table.pack(...)
        local receiver, args = nil, packed
        if instanceMethod then
            receiver = packed[1]
            args = { n = packed.n - 1 }
            for i = 2, packed.n do args[i - 1] = packed[i] end
        end
        local candidate = M.select(candidates, args, context)
        local results
        if instanceMethod then
            results = table.pack(candidate.body(receiver, table.unpack(args, 1, args.n)))
        else
            results = table.pack(candidate.body(table.unpack(args, 1, args.n)))
        end
        if candidate.returns then M.checkArgs(results, candidate.returns, context .. ' returns') end
        return table.unpack(results, 1, results.n)
    end
end

return M
