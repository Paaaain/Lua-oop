local mode = arg[1] or 'source'
assert(mode == 'source' or mode == 'bundle', '用法：lua examples/run.lua [source|bundle]')
if mode == 'bundle' then
    package.loaded.class = require 'dist.class'
end

for _, name in ipairs {
    'basic', 'inheritance', 'interfaces', 'overloads', 'generics', 'events', 'operators', 'luals',
} do
    require('examples.' .. name)
end
print(('全部示例通过 (%s)'):format(mode))
