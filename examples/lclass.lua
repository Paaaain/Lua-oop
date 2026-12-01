local separator = package.config:sub(1, 1)
package.cpath = package.cpath .. ';.' .. separator .. 'bin' .. separator .. '?.dll'
local compiler = require 'lclass'
local Class = require 'class'
local expectError = require 'examples.expect_error'

local function compile(source, filename)
    local result, err = compiler.compile(source, filename or 'sample.lclass')
    assert(result, err)
    return result
end

local function evaluate(source, filename)
    return assert(load(compile(source, filename), '@' .. (filename or 'sample.lclass')))()
end

local function example(name)
    local path = 'examples' .. separator .. name
    local file = assert(io.open(path, 'rb'))
    local source = assert(file:read('*a'))
    assert(file:close())
    return evaluate(source, path)
end

local exports = example('counter.lclass')
local Counter, NamedCounter = exports.Counter, exports.NamedCounter
local a, b = Counter('a', 2), NamedCounter('b', 5, 'demo')
assert(a:add(3) == 5 and a:label() == '5 points')
assert(b:label() == 'demo: 5 points' and Class.is(b, Counter))
assert(tostring(a) == '5 points' and tostring(b) == 'demo: 5 points')
assert(a.history ~= b.history and #b.history == 0)
assert(Counter.format(2) == '2 points' and NamedCounter.unit == 'points')
assert(not pcall(function() a.id = 'changed' end))
b.value = 9
assert(b.value == 9)

local compiled = evaluate([====[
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
    operators() { return "ordinary method too" }
    operators __add(other) {
        local left = type(this) == 'number' and this or this.sequence
        local right = type(other) == 'number' and other or other.sequence
        return left + right
    }
    operators __call(...) { return this.sequence, ... }
    operators __tostring() { return 'Complex(' .. this.sequence .. ')' }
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
class Labeled extends Complex {
    operators __tostring() { return 'n=' .. this.sequence }
}
]====])
local complex = compiled.Complex
local x, y = complex(), complex()
assert(x.sequence == 1 and y.sequence == 2 and x.missing == nil)
assert(x.text == '}; class Fake {' and x.long == ' }; -- /* [=[ ]=] ')
assert(x.values ~= y.values and x.values.inner ~= y.values.inner)
assert(x.values.fn()[2] == 2 and x.callback() == 1)
local division, count = x:count(nil, 7, nil)
assert(division == 2 and count == 3 and x:get() == 'ordinary method')
assert(x:operators() == 'ordinary method too' and x + y == 3 and 10 + y == 12)
local sequence, first, last = x(nil, 4)
assert(sequence == 1 and first == nil and last == 4)
local labeled = compiled.Labeled()
assert(tostring(x) == 'Complex(1)' and tostring(labeled) == 'n=3' and labeled + x == 4)
complex.total = 7
assert(complex.total == 7)

local contracts = example('contracts.lclass')
local T = Class.types
local NumberBuffer = contracts.Buffer:of(T.number)
local StringBuffer = contracts.Buffer:of(T.string)
local buffer = contracts.NumberBuffer(7)
assert(Class.is(buffer, contracts.Readable:of(T.number)) and not Class.is(buffer, contracts.Readable:of(T.string)))
assert(Class.is(buffer, contracts.CellContract:of(T.number)))
assert(Class.typearg(buffer, 'T') == T.number and StringBuffer('abc'):read() == 'abc')
assert(buffer.value == 7 and contracts.NumberBuffer():read() == nil)
assert(buffer:format(2) == '#2' and buffer:format('hello') == 'HELLO')
assert(NumberBuffer.convert(12) == '12' and NumberBuffer.convert('ABC') == 'abc')
assert(contracts.NumberBuffer.ready == NumberBuffer.ready and NumberBuffer.ready ~= StringBuffer.ready)
local ready = 0
local cancelReady = NumberBuffer.ready:subscribe(function() ready = ready + 1 end)
contracts.NumberBuffer.ready:emit()
assert(ready == 1)
cancelReady()
local updates = {}
local cancel = buffer.changed:subscribe(function(...) updates[#updates + 1] = table.pack(...) end)
buffer.value = 11
buffer:clear()
assert(updates[1][1] == 11 and updates[2].n == 1 and updates[2][1] == nil and buffer:read() == nil)
cancel()
buffer.previous = NumberBuffer(4)
assert(buffer.previous:read() == 4)
expectError('expected number?', function() buffer.changed:emit('wrong') end)
expectError('no matching overload', function() buffer:format(false) end)
expectError('abstract class cannot be instantiated', function() contracts.Cell:of(T.number)() end)
expectError('interfaces cannot be instantiated', function() contracts.CellContract:of(T.number)() end)

local constrained = evaluate [[
interface Named {}
class Animal {}
class Dog extends Animal implements Named {}
class Pair<A, B> {
    first: A?;
    second: B?;
}
class Kennel<E extends Animal & Named> {
    entry: Pair<Pair<E, number>, string>?;
    inspect(value: function, none: nil): (string, nil) { return value(), none }
    abstract() { return 'ordinary method' }
}
class Collision<E> {
    check(value: E): () {}
    check(value: number): () {}
}
]]
local Dog = constrained.Dog
local kennel = constrained.Kennel:of(Dog)()
local Inner = constrained.Pair:of(Dog, T.number)
local Outer = constrained.Pair:of(Inner, T.string)
kennel.entry = Outer()
kennel.entry.first = Inner()
kennel.entry.first.first = Dog()
assert(Class.is(kennel.entry.first.first, Dog) and kennel:abstract() == 'ordinary method')
local tuple = table.pack(kennel:inspect(function() return 'called' end, nil))
assert(tuple.n == 2 and tuple[1] == 'called' and tuple[2] == nil)
expectError('generic constraint failed', function() constrained.Kennel:of(constrained.Animal) end)
expectError('duplicate signature', function() constrained.Collision:of(T.number) end)
expectError('interface contract not implemented', function()
    evaluate 'interface I { tick(): number; } class C implements I { tick() { return 1 } }'
end)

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
    { 'class A { operators __unknown() {} }', 'unsupported or reserved operator: __unknown' },
    { 'class A { operators __index() {} }', 'unsupported or reserved operator: __index' },
    { 'class A { operators __add(other) {} operators __add(other) {} }', 'duplicate member: __add' },
    { 'class A { static operators __tostring() {} }', 'invalid operator modifier: static' },
    { 'class A { operators __len; }', "expected '(' after operator name" },
    { 'class A { operators __len() }', "expected '{'" },
    { 'interface I { value: number; }', 'interfaces cannot declare this member' },
    { 'interface I { read(): number { return 1 } }', 'abstract members cannot have a body' },
    { 'interface I { static event ready(); }', 'interfaces cannot declare this member' },
    { 'class A { abstract read(): number; }', 'abstract members require an abstract class' },
    { 'class A { read(); }', 'concrete members require a body' },
    { 'abstract class A { abstract static read(); }', 'abstract members cannot be static or final' },
    { 'class A<T, T> {}', 'duplicate generic parameter' },
    { 'class A<T extends T> {}', 'generic constraints cannot reference a type parameter' },
    { 'class A<T> extends Box<T {}', "expected '>'" },
    { 'class A { f(value: number): string {} f(value: number): number {} }', 'duplicate overload signature' },
    { 'class A { f(value) {} f(value: number) {} }', 'overloads require typed signatures' },
    { 'class A { f(x, y: number) {} }', 'expected a type for parameter: x' },
    { 'class A { f(...): number {} }', 'typed signatures cannot use varargs' },
    { 'class A { constructor(): number {} }', 'constructor cannot declare return values' },
    { 'class A { get v(): number {} set v(x: string) {} }', 'accessor types must match' },
    { 'class A { event changed(value); }', 'expected a type for parameter: value' },
    { 'class A { event ready() {} }', "expected ';' after event declaration" },
    { 'class A {} class A {}', 'duplicate class' },
    { 'class Class {}', 'reserved class name' },
    { 'class this {}', 'reserved class name' },
    { 'class assert {}', 'reserved class name' },
    { 'class _ENV {}', 'reserved class name' },
    { 'class A extends local {}', 'invalid base class name' },
    { 'class A { m() { local = } }', 'invalid embedded Lua' },
    { 'class A {} unexpected', 'expected a class, interface or lua block' },
} do
    reject(case[1], case[2])
end

local _, location = compiler.compile('class A {\r\n  value = 1\r\n}', 'location.lclass')
assert(location:find('location.lclass:3:1:', 1, true), location)
local _, luaLocation = compiler.compile('class A {\n m() {\n  local = 1\n }\n}', 'location.lclass')
assert(luaLocation:find('location.lclass:3:', 1, true), luaLocation)
print 'lclass: OK'
