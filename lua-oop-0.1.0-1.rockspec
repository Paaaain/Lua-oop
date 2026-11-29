rockspec_format = '3.0'
package = 'lua-oop'
version = '0.1.0-1'

source = {
    url = 'git+https://github.com/Paaaain/Lua-oop.git',
    tag = 'v0.1.0',
}

description = {
    summary = 'Pure Lua class library with nominal interfaces and runtime generics',
    homepage = 'https://github.com/Paaaain/Lua-oop',
    license = 'No license specified',
}

dependencies = {
    'lua >= 5.3',
}

build = {
    type = 'builtin',
    modules = {
        ['class'] = 'class.lua',
        ['class.types'] = 'class/types.lua',
        ['class.descriptors'] = 'class/descriptors.lua',
        ['class.dispatch'] = 'class/dispatch.lua',
        ['class.events'] = 'class/events.lua',
        ['class.runtime'] = 'class/runtime.lua',
    },
}
