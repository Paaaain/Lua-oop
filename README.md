# Lua Class

一个纯 Lua 类库，提供单继承、名义接口、运行时类型检查与泛型、方法重载、
实例和静态成员、同步事件、显式资源清理以及元方法和反射。

## 开始使用

推荐使用 Lua 5.3 或 5.4。从仓库根目录运行时，`require 'class'` 会加载源码。
集成到自己的项目时，可以选用以下一种方式：

- **LuaRocks**：从 [GitHub 发布页](https://github.com/Paaaain/Lua-oop/releases/latest)
  下载对应的 `.src.rock`，例如 `lua-oop-0.1.0-1.src.rock`。
  运行 `luarocks install lua-oop-0.1.0-1.src.rock`，然后使用 `local Class = require 'class'`。
- **源码版**：将 [`class.lua`](class.lua) 和 [`class/`](class/) 放在同一级模块目录，使用 `local Class = require 'class'`。
- **单文件版**：把 [`dist/class.lua`](dist/class.lua) 放入项目，可直接作为 `class.lua` 使用同样的 `require` 调用，也可以通过宿主的脚本加载器获取它返回的 Class 表。保留仓库目录结构时可用 `local Class = require 'dist.class'`。

源码入口额外设置 `_G.Class`；单文件版不会设置它。建议使用模块返回值，
且不要在同一套类定义中混用两种入口：运行时类型按对象身份匹配。

```lua
local Class = require 'class'
local T = Class.types

local Counter = Class.define('Counter', {
    fields = { value = Class.field(0, { type = T.number }) },
    methods = {
        add = Class.method({
            params = { T.number },
            returns = { T.number },
            body = function(self, amount)
                self.value = self.value + amount
                return self.value
            end,
        }),
    },
})

local counter = Counter()
print(counter:add(3)) -- 3
assert(Class.is(counter, Counter))
```

## 可运行示例

在仓库根目录执行：

```sh
lua examples/run.lua          # 运行全部源码版示例
lua examples/run.lua bundle   # 使用同一组示例验证单文件版
lua examples/basic.lua       # 单独运行一个示例
```

| 示例                                        | 演示内容                                                                                         |
| ------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| [basic.lua](examples/basic.lua)             | 类与实例、普通方法、字段默认值与只读检查、工厂、共享值、读写属性、动态字段、静态字段／属性／方法 |
| [inheritance.lua](examples/inheritance.lua) | 初始化顺序、继承构造器、`super`、虚方法和属性覆盖、`final`、`sealed`                             |
| [interfaces.lua](examples/interfaces.lua)   | 多接口继承、名义契约、抽象类与抽象成员、方法签名、属性和事件契约                                 |
| [overloads.lua](examples/overloads.lua)     | 构造器、实例和静态方法重载，候选优先级、歧义、显式 `nil` 和多返回值                              |
| [generics.lua](examples/generics.lua)       | 内建类型、`optional`、`is`、`typeof`、泛型类与接口、约束、嵌套引用、不变性、`typearg`            |
| [events.lua](examples/events.lua)           | 实例与静态事件、订阅和取消、同步快照、错误传播、构造失败与 `dispose`                             |
| [operators.lua](examples/operators.lua)     | 全部受支持的 Lua 元方法、继承和替换元方法、`describe` 反射快照                                   |
| [luals.lua](examples/luals.lua)             | LuaLS 的类实例类型、方法选项和具体泛型类型标注                                                   |

示例使用断言检查结果，也演示如何用 `pcall` 检查预期错误。
详细签名、选项和运行时约定见 [Class API](docs/api.md)。

## .lclass 语法糖

使用 [LPegLabel 编译脚本](bin/lclass.lua) 将 JavaScript 风格的 class 声明转换为
使用本库的 `.lua` 文件；方法体保留 Lua 语法，支持字段、构造器、继承、静态成员、
get/set 属性、接口、泛型、重载、抽象类、事件、Lua 元方法和常用修饰符。

```sh
lua bin/lclass.lua examples/counter.lclass
lua bin/lclass.lua examples/contracts.lclass
lua examples/lclass.lua
```

生成模块返回 `{ Counter = Counter, NamedCounter = NamedCounter }`，可通过
`require 'examples.counter'` 使用。编译阶段需要 LPegLabel，运行生成文件不需要。
仓库附带 DLL 仅适配 **Windows 32 位 Lua 5.4**；其他环境需安装匹配的 LPegLabel。
详见 [语法、依赖与用法](docs/lclass.md)、[基础示例](examples/counter.lclass)
和 [接口、泛型与事件示例](examples/contracts.lclass)。

## LuaLS 和资源清理

把 [`class.d.lua`](class.d.lua) 放到 LuaLS 工作区或配置的 `Lua.workspace.library`
中即可为源码版、LuaRocks 安装和单文件版提供提示。也可在发布页单独下载该文件。
它只供编辑器分析，**不要在运行时加载或打包**。

`visibility` 仅用于约定和反射，不限制访问。`instance:dispose()` 显式执行清理钩子
并关闭实例事件，不会因 GC 自动调用；魔兽 handle 等外部资源由你的清理钩子负责释放。
