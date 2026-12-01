local separator = package.config:sub(1, 1)
package.cpath = package.cpath .. ';.' .. separator .. 'bin' .. separator .. '?.dll'
local compiler = require 'lclass'
local Class = require 'class'

local function compile(source)
    local result, err = compiler.compile(source, 'sample.lclass')
    assert(result, err)
    return result
end

local function evaluate(source)
    return assert(load(compile(source), '@sample.lua'))()
end

local file = assert(io.open('examples' .. separator .. 'counter.lclass', 'rb'))
local source = assert(file:read('*a'))
assert(file:close())
local exports = evaluate(source)
local Counter, NamedCounter = exports.Counter, exports.NamedCounter
local a, b = Counter('a', 2), NamedCounter('b', 5, 'demo')
assert(a:add(3) == 5 and a:label() == '5 points')
assert(b:label() == 'demo: 5 points' and Class.is(b, Counter))
assert(a.history ~= b.history and #b.history == 0)
assert(Counter.format(2) == '2 points' and NamedCounter.unit == 'points')
assert(not pcall(function() a.id = 'changed' end))
b.value = 9
assert(b.value == 9)

local complex = evaluate([====[
/* } outer comment */
lua {
    local calls = 0
    local function nextValue() calls = calls + 1; return calls end
}
class Complex {
    sequence = nextValue();
    text = "}; class Fake {";
    long = [==[ }; -- /* [=[ ]=] ]==];
    values = { inner = { "}", ";" }, fn = function() return { 1, 2 } end };
    callback = (function() local n = 1; return n end);
    missing;
    static _total = 0;
    static get total() { return this._total }
    static set total(value) { this._total = value }
    get() { return "ordinary method" }
    count(...) {
        -- } and " are ignored in comments
        --[==[ } ) ] and ' ]==]
        local nested = { ["}"] = function() return { 8 // 3 } end }
        local text = "escaped quote: \" }"
        if text then
            return nested["}"]()[1], select('#', ...)
        end
    }
}
]====]).Complex
local x, y = complex(), complex()
assert(x.sequence == 1 and y.sequence == 2 and x.missing == nil)
assert(x.text == '}; class Fake {' and x.long == ' }; -- /* [=[ ]=] ')
assert(x.values ~= y.values and x.values.inner ~= y.values.inner)
assert(x.values.fn()[2] == 2 and x.callback() == 1)
local division, count = x:count(nil, 7, nil)
assert(division == 2 and count == 3 and x:get() == 'ordinary method')
complex.total = 7
assert(complex.total == 7)

local escaped = evaluate("class Escaped { value = 'a\\z \r\n b'; method() { return '\\\r\n' } }").Escaped()
assert(escaped.value == 'ab' and escaped:method() == '\n')
assert(next(evaluate('')) == nil)
assert(compile("lua { error('must not execute while compiling') }"))
local missingBase = compile('class Derived extends Missing {}')
local ok, err = pcall(assert(load(missingBase)))
assert(not ok and err:find('undefined base class: Missing', 1, true))

local function reject(source, expected)
    local result, message = compiler.compile(source, 'bad.lclass')
    assert(result == nil, 'unexpected success: ' .. source)
    assert(message:match('^bad%.lclass:%d+:%d+: '), message)
    assert(message:find(expected, 1, true), source .. '\n' .. message .. '\nexpected: ' .. expected)
end

for _, case in ipairs {
    { 'class A {', "expected '}'" },
    { 'class A {\n value = 1\n}', "expected ';'" },
    { 'class A { value = "unterminated; }', 'unterminated quoted string' },
    { 'class A { value = [==[ unfinished; }', 'unterminated long string' },
    { 'class A { m() { --[=[ unfinished } }', 'unterminated long string' },
    { '/* unfinished', 'unterminated block comment' },
    { 'class A { value = (1 + 2; }', "expected ')'" },
    { 'class A { m() { return array[1 } }', "expected ']'" },
    { 'class A { m(a,) {} }', 'expected a parameter name' },
    { 'class A { m(..., a) {} }', 'varargs must be the last parameter' },
    { 'class A { m(a, a) {} }', 'duplicate parameter' },
    { 'class A { m(this) {} }', 'reserved parameter' },
    { 'class A { m(A) {} }', 'reserved parameter' },
    { 'class A { value; value; }', 'duplicate member' },
    { 'class A { value; static value; }', 'duplicate member' },
    { 'class A { get value() {} get value() {} }', 'duplicate member' },
    { 'class A { get value() {} set value(v) {} set value(v) {} }', 'duplicate accessor' },
    { 'class A { get value(v) {} }', 'get takes no parameters' },
    { 'class A { set value(...) {} }', 'set takes one named parameter' },
    { 'class A { static get value() {} set value(v) {} }', 'accessor modifiers must match' },
    { 'class A { public private value; }', 'duplicate modifier' },
    { 'class A { virtual value; }', 'invalid field modifier' },
    { 'class A { readonly m() {} }', 'invalid method modifier' },
    { 'class A { virtual override m() {} }', 'cannot be combined' },
    { 'class A { static virtual m() {} }', 'static members cannot be virtual' },
    { 'class A { static constructor() {} }', 'constructor must be an instance method' },
    { 'class A { constructor; }', 'constructor must be an instance method' },
    { 'class A { ctor() {} }', 'reserved member' },
    { 'class A {} class A {}', 'duplicate class' },
    { 'class Class {}', 'reserved class name' },
    { 'class this {}', 'reserved class name' },
    { 'class assert {}', 'reserved class name' },
    { 'class _ENV {}', 'reserved class name' },
    { 'class A extends local {}', 'invalid base class name' },
    { 'class A { m() { local = } }', 'invalid embedded Lua' },
    { 'class A {} unexpected', 'expected class or lua block' },
} do
    reject(case[1], case[2])
end

local _, location = compiler.compile('class A {\r\n  value = 1\r\n}', 'location.lclass')
assert(location:find('location.lclass:3:1:', 1, true), location)
local _, luaLocation = compiler.compile('class A {\n m() {\n  local = 1\n }\n}', 'location.lclass')
assert(luaLocation:find('location.lclass:3:', 1, true), luaLocation)
print 'lclass: OK'
