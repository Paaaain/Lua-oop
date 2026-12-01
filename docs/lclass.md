# .lclass 编译脚本

[`lclass.lua`](../lclass.lua) 使用 **LPegLabel** 解析类声明，将其编译成调用本仓库
`Class.define`、`Class.factory`、`Class.method` 和 `Class.property` 的普通 Lua 文件。
它是仓库内的独立工具，不改变类库运行时，也不要求运行生成代码时安装 LPegLabel。

这是 **JavaScript 风格的 class 声明 + Lua 方法体**，不是完整的 JavaScript/C# 编译器。
同时支持与类库对应的 C# 风格修饰符。方法体、字段初始化表达式和 `lua { ... }`
中的代码必须使用 Lua：`nil`、`and`、`..`、`if ... then ... end` 等，而不是 JS 运算符。

## 依赖和运行

- 编译器使用 Lua 5.3 或 5.4，以及支持字符串标签的 LPegLabel（推荐 1.6+）。
- 仓库附带的 [`bin/lpeglabel.dll`](../bin/lpeglabel.dll) 是 **Windows x86 / Lua 5.4**
  模块，依赖 `lua54.dll` 和相应的 VC 运行库。不能用于 64 位 Lua 或 Lua 5.3。
- 其他环境请安装与解释器版本、架构匹配的 LPegLabel，例如 `luarocks install lpeglabel`。
  命令行入口优先使用标准 `package.cpath`，再查找脚本目录里的原生模块。
- 生成的代码只依赖本仓库的 `class` 模块，支持源码版、已安装版和单文件版。
  编译脚本目前随仓库使用，不包含在原有类库的 rockspec 中。

在仓库根目录运行（`lua` 必须指向兼容的解释器）：

```powershell
lua .\bin\lclass.lua .\examples\counter.lclass
lua .\bin\lclass.lua .\examples\counter.lclass .\counter.lua
lua .\examples\lclass.lua
```

第一个命令在输入文件旁生成同名 `.lua`；第二个指定输出路径。
输出父目录必须已存在。已有输出会被覆盖，但解析或 Lua 语法检查失败时不会打开输出文件。
读取、编译、写入错误输出到 stderr，并以非零退出码结束；写入中断不保证旧文件保留。
入口支持从其他工作目录执行，输入和输出路径仍相对于调用者的工作目录。

批量编译目录内的文件（PowerShell）：

```powershell
Get-ChildItem .\scripts -Filter *.lclass -File -Recurse | ForEach-Object {
    lua .\bin\lclass.lua $_.FullName
    if ($LASTEXITCODE -ne 0) { throw "编译失败：$($_.FullName)" }
}
```

生成文件返回以类名为键的表，不会把类写入全局变量：

```lua
local classes = require 'examples.counter'
local counter = classes.Counter('demo', 10)
assert(counter:add(2) == 12)
local named = classes.NamedCounter('other', 3, 'score')
assert(named:label() == 'score: 3 points')
```

## 语法

完整可运行输入见 [`examples/counter.lclass`](../examples/counter.lclass)。

```text
lua {
    local helper = require 'my_helper'
}

class Base {
    readonly id;
    value = 0;
    history = {};
    static category = 'counter';

    constructor(id, value) {
        this.id = id
        this.value = value
    }

    virtual label() {
        return tostring(this.value)
    }

    get doubled() { return this.value * 2 }
    set doubled(value) { this.value = value / 2 }

    static format(value) { return tostring(value) }
}

class Derived extends Base {
    constructor(id, value) {
        super(id, value)
    }

    override label() {
        return 'derived: ' .. Class.super(this, Derived, 'label')
    }
}
```

### 类与模块

- 支持一个文件中多个 `class Name [extends Base] { ... }`，结尾分号可选。
- 基类是标识符或点分名称，例如 `external.Base`；必须在定义派生类时已有值。
  未定义的基类会报错，不会静默生成无继承的类。
- `lua { ... }` 是模块级 Lua 代码，可用于 `require`、局部辅助函数等，
  按其与类声明的排列顺序执行。所有类名预先声明为局部变量，以便方法闭包引用当前类。
- 模块最后自动返回所有类；不要在 `lua` 块中提前 `return`，
  也不要重声明 `Class`、`assert`、`_ENV` 或本文件类名。
  `Class` 是编译器引入的类库模块，`assert` 用于验证基类是否存在。
- 标识符使用 ASCII 字母、数字和下划线，不能以数字开头。
  类名不能是 Lua 关键字、`Class`、`this`、`super`、`assert` 或 `_ENV`。

### 字段

```text
name;
name = Lua表达式;
public readonly name = Lua表达式;
static name = Lua表达式;
```

分号必需。未初始化字段默认为 `nil`。初始化表达式生成 `Class.factory`：
实例字段每个实例求值一次，静态字段每个声明类求值一次，因此 `{}` 默认值不会在实例间共享。
初始化器中的 `this` 分别表示当前实例或声明类。

字段初始化顺序沿用运行时：基类先于派生类，同一类按字段名排序，
**不是源码声明顺序**。不要依赖尚未初始化的字段；全部字段初始化完成后才执行构造器。
表达式只取一个值。如果初始化表达式含有顶层分号，例如带语句的匿名函数，
请用括号包住整个表达式：

```text
callback = (function() local value = 1; return value end);
```

### 构造器、方法与继承

- `constructor(a, b) { Lua代码 }` 映射到 `ctor`，每个类最多一个。
- 实例方法隐式接收 `this`；使用 `this.field` 和 `this:method(...)`。
  实例化仍使用 `MyClass(...)`，不是 `new MyClass(...)`。
- 静态方法不接收隐式 `this`，使用 `MyClass.method(...)` 调用。
- 参数是无类型标识符列表，支持末尾 `...`，不支持默认值和尾随逗号。
  `this`、`Class`、当前类名与 Lua 关键字不能作为参数；派生构造器还保留 `super`。
- 派生构造器中的 `super(...)` 编译成
  `Class.super(this, 当前声明类, 'ctor', ...)`。
  基类链有构造器时，派生构造器必须调用一次；未声明构造器时继承最近的构造器。
- 普通方法调用基类使用 `Class.super(this, 当前声明类, '方法名', ...)`，
  不支持 JS 的 `super.method(...)`。
- 方法默认不具有虚方法语义；覆盖使用基类 `virtual` 和派生类 `override`，
  与仓库运行时一致。`final` 禁止继续覆盖。

### 属性与修饰符

`get name() { ... }` 和 `set name(value) { ... }` 合并为一个 `Class.property`。
仅有 get 为只读，仅有 set 为只写。get 不接受参数，set 必须接受一个具名参数。
静态访问器中的 `this` 是声明属性的类。访问器应使用另一个字段存储值，避免递归。
同一属性的两个访问器必须使用完全相同的修饰符。

| 成员        | 支持的修饰符                                                                 |
| ----------- | ---------------------------------------------------------------------------- |
| 字段        | `public` / `protected` / `private`、`static`、`readonly`                     |
| 方法、属性  | `public` / `protected` / `private`、`static`、`virtual`、`override`、`final` |
| constructor | `public` / `protected` / `private`                                           |

静态成员不能使用虚方法修饰符，`virtual` 与 `override` 不能同时使用。
可见性只是运行时反射元数据，**不实施访问控制**。
同名字段/方法、实例/静态成员、重复构造器和重复访问器会报错。
`constructor` 为语法保留名；`ctor`、`dispose`、`of` 和库控制的元方法仍受运行时限制。

### 注释与嵌入代码

声明之间支持 `// ...`、`/* ... */`，也支持 Lua 注释。
方法体、`lua` 块和字段表达式内使用 Lua 注释；其中 `//` 保留为 Lua 整除运算符。
解析器识别引号字符串、转义、任意等号层级的 Lua 长字符串/长注释，
以及嵌套的 `{}`、`()`、`[]`；它们内部的分号和大括号不会误切分声明。

不支持类型标注、接口声明、泛型、重载、抽象类、事件、运算符声明、
自动属性、箭头函数或完整 JS/C# 表达式。需要这些能力时，使用原有 Class API，
不要把本工具当作完整语言实现。

## Lua API 与错误

安装好的 LPegLabel 可直接由 `require` 查找；若使用仓库附带 DLL，
需先在 **32 位 Lua 5.4** 中追加搜索路径：

```lua
package.cpath = package.cpath .. ';.\\bin\\?.dll'
local compiler = require 'lclass'
local output, err = compiler.compile('class Empty {}', 'empty.lclass')
assert(output, err)
-- output 是 Lua 源码字符串；编译期间不会执行输入代码。
local classes = assert(load(output))()
local instance = classes.Empty()
```

`compile(source, filename?)` 成功返回 Lua 源码，语法或声明校验失败返回 `nil, message`。
错误包含 `文件名:行:列`，例如未闭合字符串、括号、缺失分号和重复成员。
嵌入 Lua 的语法会通过 `load(..., 't', {})` 检查但不执行；
这类错误映射到原输入行，列指向该行片段起点，并保留 Lua 原生错误信息。
这不是沙箱：运行生成代码等价于执行输入中的 Lua，只应运行可信来源的文件。
类型、继承覆盖、只读等运行时约束仍由类库检查。

回归检查：`lua examples/lclass.lua`（在仓库根目录运行）。
该脚本检查生成代码的实际行为、独立字段、继承、静态属性、复杂词法边界和错误位置。
原有 `examples/run.lua` 不加载编译器，因此类库使用者不需要额外安装 LPegLabel。
