local separator = package.config:sub(1, 1)
local directory = arg[0]:match('^(.*[/\\])') or ('.' .. separator)
local root = directory .. '..' .. separator
package.path = root .. '?.lua;' .. root .. '?' .. separator .. 'init.lua;' .. package.path
package.cpath = package.cpath .. ';' .. directory .. '?.dll;' .. directory .. '?.so'

local function fatal(message)
    io.stderr:write(message, '\n')
    os.exit(1)
end

if not arg[1] or arg[3] or not arg[1]:match('%.lclass$') then
    fatal('Usage: lua bin/lclass.lua input.lclass [output.lua]')
end
local input = arg[1]
local output = arg[2] or input:gsub('%.lclass$', '.lua')
if not output:match('%.lua$') then fatal('Output filename must end with .lua') end
local compiler = require 'lclass'
local file, err = io.open(input, 'rb')
if not file then fatal(err) end
local source, readError = file:read('*a')
local closed, closeError = file:close()
if not source then fatal(readError) end
if not closed then fatal(closeError) end
local compiled, compileError = compiler.compile(source, input)
if not compiled then fatal(compileError) end
file, err = io.open(output, 'wb')
if not file then fatal(err) end
local written, writeError = file:write(compiled)
closed, closeError = file:close()
if not written then fatal(writeError) end
if not closed then fatal(closeError) end
io.stdout:write(input, ' -> ', output, '\n')
