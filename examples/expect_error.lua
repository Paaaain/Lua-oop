---@param message string
---@param action function
return function(message, action)
    local ok, err = pcall(action)
    assert(not ok and type(err) == 'string' and err:find(message, 1, true),
        ('预期错误 %q，实际结果：%s'):format(message, tostring(err)))
end
