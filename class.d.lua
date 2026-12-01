---@meta

--- Class 的 LuaLS 声明；仅供编辑器加载，不得 require 或打包执行。
--- T 表示描述符接受的 Lua 值类型，不是运行时泛型参数的名称。
--- 类型标识由类库管理，不能通过名称冒充其他类型。
---@class LuaClass.Type<T>

--- 类实例支持动态字段；dispose 会按继承链清理资源和实例事件。
---@class LuaClass.Instance
---@field dispose fun(self: LuaClass.Instance) 幂等地释放实例资源。
---@field [string] any

--- 类对象；开放泛型和抽象类不能直接实例化。
---@class LuaClass.Class<T>: LuaClass.Type<T>
---@operator call: T
---@field of fun(self: LuaClass.Class<T>, ...: LuaClass.Type): LuaClass.Class<T>|LuaClass.Type<T> 具体化开放泛型；含未绑定参数时返回不可调用的类型引用。
---@field [string] any

--- 接口是名义契约，不能实例化。
---@class LuaClass.Interface<T>: LuaClass.Type<T>
---@field of fun(self: LuaClass.Interface<T>, ...: LuaClass.Type): LuaClass.Interface<T>|LuaClass.Type<T> 具体化开放泛型接口。

---@alias LuaClass.Visibility "public"|"protected"|"private"
---@alias LuaClass.MethodDeclaration function|LuaClass.MethodDescriptor|LuaClass.OverloadDescriptor

--- 只读基础类型表；nil 和 function 使用方括号访问。
---@class LuaClass.BuiltinTypes
---@field any LuaClass.Type<any> 接受任何值，包括 nil。
---@field boolean LuaClass.Type<boolean>
---@field number LuaClass.Type<number> 包含 Lua 整数和浮点数。
---@field string LuaClass.Type<string>
---@field table LuaClass.Type<table>
---@field thread LuaClass.Type<thread>
---@field userdata LuaClass.Type<userdata>
---@field cdata LuaClass.Type<any> 仅当宿主 type(value) 返回 cdata 时匹配；标准 LuaLS 没有对应的内建类型。
---@field ["nil"] LuaClass.Type<nil>
---@field ["function"] LuaClass.Type<function>

--- 字段的声明选项。
---@class LuaClass.FieldOptions<T>
---@field type? LuaClass.Type<T> 不设置时不检查字段值的类型。
---@field readonly? boolean 仅允许在初始化和构造期间赋值。
---@field visibility? LuaClass.Visibility 仅作为约定和反射元数据，不进行访问控制。

--- 方法描述选项；params 不包含实例 self。
---@class LuaClass.MethodOptions<F>
---@field params? LuaClass.Type[] 显式参数类型；设置后 returns 默认表示零返回值。
---@field returns? LuaClass.Type[] 必须与实际返回值数量和类型一致。
---@field body? F 普通或静态方法实现；abstract 方法不得提供实现。
---@field virtual? boolean
---@field override? boolean
---@field final? boolean
---@field abstract? boolean
---@field visibility? LuaClass.Visibility

--- 属性声明选项；抽象属性用 true 声明需要的访问器。
---@class LuaClass.PropertyOptions<T>
---@field type? LuaClass.Type<T>
---@field get? (fun(self: LuaClass.Instance|LuaClass.Class): T)|true 属性读取函数，或抽象属性的 true。
---@field set? (fun(self: LuaClass.Instance|LuaClass.Class, value: T))|true 属性写入函数，或抽象属性的 true。
---@field virtual? boolean
---@field override? boolean
---@field final? boolean
---@field abstract? boolean
---@field visibility? LuaClass.Visibility

---@class LuaClass.EventOptions
---@field visibility? LuaClass.Visibility

--- 下列描述符均为不暴露内部字段的声明值。
---@class LuaClass.FieldDescriptor<T>

---@class LuaClass.SharedValue<T>

---@class LuaClass.MethodDescriptor<F>

---@class LuaClass.OverloadDescriptor

---@class LuaClass.PropertyDescriptor<T>

---@class LuaClass.EventDescriptor

--- 实例事件或静态事件的只读端点。
---@class LuaClass.EventEndpoint
---@field subscribe fun(self: LuaClass.EventEndpoint, callback: function): fun() 按顺序订阅，返回可重复调用的取消函数。
---@field emit fun(self: LuaClass.EventEndpoint, ...: any) 同步按快照派发；监听器异常会中止并传播。

--- 类和静态成员支持的声明分组。
---@class LuaClass.MemberGroups
---@field fields? table<string, LuaClass.FieldDescriptor>
---@field properties? table<string, LuaClass.PropertyDescriptor>
---@field methods? table<string, LuaClass.MethodDeclaration>
---@field events? table<string, LuaClass.EventDescriptor>

--- 类定义；extends 为单一基类，implements 为接口数组。
---@class LuaClass.Definition: LuaClass.MemberGroups
---@field extends? LuaClass.Type
---@field implements? LuaClass.Type[]
---@field generics? LuaClass.Type[]
---@field static? LuaClass.MemberGroups
---@field operators? table<string, function> Lua 元方法名称与实现。
---@field ctor? LuaClass.MethodDeclaration
---@field dispose? fun(self: LuaClass.Instance) 按派生类到基类的顺序调用。
---@field abstract? boolean
---@field sealed? boolean

--- 接口声明不允许字段、静态成员、构造器、dispose 或运算符。
---@class LuaClass.InterfaceDefinition
---@field extends? LuaClass.Type[]
---@field generics? LuaClass.Type[]
---@field properties? table<string, LuaClass.PropertyDescriptor>
---@field methods? table<string, LuaClass.MethodDescriptor|LuaClass.OverloadDescriptor>
---@field events? table<string, LuaClass.EventDescriptor>

--- 方法重载的反射快照。
---@class LuaClass.OverloadDescription
---@field owner LuaClass.Type
---@field params? LuaClass.Type[] 未签名的普通方法没有参数描述。
---@field returns? LuaClass.Type[]
---@field virtual? boolean
---@field override? boolean
---@field final? boolean
---@field abstract? boolean
---@field visibility LuaClass.Visibility

--- 成员反射快照；不同成员种类只提供其适用的附加字段。
---@class LuaClass.MemberDescription
---@field name string
---@field kind "field"|"property"|"method"|"event"
---@field owner LuaClass.Type
---@field static boolean
---@field type? LuaClass.Type
---@field visibility LuaClass.Visibility
---@field readonly boolean
---@field virtual? boolean
---@field override? boolean
---@field final? boolean
---@field abstract? boolean
---@field readable? boolean 仅属性提供。
---@field writable? boolean 仅属性提供。
---@field overloads? LuaClass.OverloadDescription[] 仅方法提供。
---@field params? LuaClass.Type[] 仅事件提供。

--- 类或接口的反射快照；修改快照不会修改原类型。
---@class LuaClass.TypeDescription
---@field name string
---@field kind "class"|"interface"
---@field base? LuaClass.Type
---@field interfaces LuaClass.Type[]
---@field abstract boolean
---@field sealed boolean
---@field generic? LuaClass.Type
---@field open boolean
---@field parameters LuaClass.Type[]
---@field arguments LuaClass.Type[]
---@field members LuaClass.MemberDescription[]
---@field operators string[]

--- 打包后的实参数量与数值索引；保留中间和末尾的 nil。
---@class LuaClass.Internal.Packed<T>
---@field n integer
---@field [integer] T

--- 内部类型记录；不同类型种类只使用部分字段。
---@class LuaClass.Internal.TypeInfo
---@field kind string
---@field name string
---@field value? LuaClass.Type
---@field constraints? LuaClass.Type[]
---@field base any 具体基类、开放类型引用或 nil。
---@field interfaces? LuaClass.Type[]
---@field template? boolean
---@field generic? LuaClass.Type
---@field args? LuaClass.Type[]
---@field specialize? function
---@field [string] any

--- 内部成员描述记录，不属于公开反射结果。
---@class LuaClass.Internal.MemberInfo
---@field kind string
---@field name? string
---@field owner? LuaClass.Type
---@field type? LuaClass.Type
---@field params? LuaClass.Type[]
---@field returns? LuaClass.Type[]
---@field body? function
---@field abstract? boolean
---@field virtual? boolean
---@field override? boolean
---@field final? boolean
---@field visibility? LuaClass.Visibility
---@field [string] any

--- 使用弱键表保存的实例内部状态。
---@class LuaClass.Internal.InstanceState
---@field class LuaClass.Class
---@field values table<any, any>
---@field closers table<string, fun()>
---@field constructing boolean
---@field disposed? boolean
---@field called? table<LuaClass.Class, boolean>
---@field activeCtor? LuaClass.Class

--- 类库公开入口；静态注解不会取代运行时的类型与契约检查。
---@class LuaClass.API
---@field types     LuaClass.BuiltinTypes
local Class = {}

--- 创建泛型类型参数；所有基类或接口约束必须同时满足。
---@param name string 参数名称，同一泛型定义内不得重复。
---@param constraints? LuaClass.Type[] 具体基类和接口约束。
---@return LuaClass.Type parameter 泛型参数标识。
function Class.param(name, constraints) end

--- 检查值是否匹配基础类型、类或名义接口；开放类型不能作为检查目标。
---@param value any 待检查的值。
---@param expected LuaClass.Type 已具体化的目标类型。
---@return boolean matches
function Class.is(value, expected) end

--- 从声明当前方法的类的直接基类开始调用方法或构造器。
--- 基类构造器必须在当前类的活动构造器中显式调用一次。
---@param instance LuaClass.Instance 当前实例。
---@param declaring LuaClass.Class 声明当前方法的类，可为开放泛型定义。
---@param name string 基类方法名；构造器使用 "ctor"。
---@param ... any 转发给基类方法或构造器的参数。
---@return any ... 基类方法的返回值；构造器不返回值。
function Class.super(instance, declaring, name, ...) end

--- 定义类；声明表会被快照，类对象通过调用语法创建实例。
---@param name string 类名，仅用于显示和诊断，不决定类型身份。
---@param spec? LuaClass.Definition 类声明，省略时创建空类。
---@return LuaClass.Class<LuaClass.Instance> class
function Class.define(name, spec) end

--- 定义不可实例化的名义接口，支持继承多个接口。
---@param name string 接口名，仅用于显示和诊断。
---@param spec? LuaClass.InterfaceDefinition 接口声明。
---@return LuaClass.Interface interface
function Class.interface(name, spec) end

--- 从具体类或实例向基类查找最近的同名泛型参数；找不到时抛错。
---@param value LuaClass.Instance|LuaClass.Class|LuaClass.Interface 实例或具体类型。
---@param name string 泛型参数名。
---@return LuaClass.Type argument 对应的实际类型。
function Class.typearg(value, name) end

--- 返回类或接口的反射快照，不暴露可修改的内部注册表。
---@param token LuaClass.Class|LuaClass.Interface 需要描述的类型。
---@return LuaClass.TypeDescription description 成员、继承和泛型信息的快照。
function Class.describe(token) end

--- 创建字段描述；table 默认值须用 shared 包装或改用 factory。
---@generic T
---@param value LuaClass.SharedValue<T>|T 默认值，或 Class.shared 返回的显式共享值。
---@param options? LuaClass.FieldOptions<T>
---@return LuaClass.FieldDescriptor<T> descriptor
function Class.field(value, options) end

--- 创建由工厂初始化的字段；函数接收实例或声明静态字段的类。
---@generic T
---@param fn fun(owner: LuaClass.Instance|LuaClass.Class): T
---@param options? LuaClass.FieldOptions<T>
---@return LuaClass.FieldDescriptor<T> descriptor
function Class.factory(fn, options) end

--- 显式声明共享默认引用；不会复制或释放该值。
---@generic T
---@param value T
---@return LuaClass.SharedValue<T> shared
function Class.shared(value) end

--- 创建方法描述；有 params 时逐次检查参数和返回值数量与类型。
---@generic F: function
---@param options LuaClass.MethodOptions<F>
---@return LuaClass.MethodDescriptor<F> descriptor
function Class.method(options) end

--- 创建抽象方法签名，适用于接口或抽象类。
---@param params LuaClass.Type[]
---@param returns? LuaClass.Type[] 省略时表示零返回值。
---@return LuaClass.MethodDescriptor<function> signature
function Class.signature(params, returns) end

--- 合并具备显式参数签名的方法；重复签名会报错。
---@param items LuaClass.MethodDescriptor[] 非空重载候选数组。
---@return LuaClass.OverloadDescriptor overload
function Class.overload(items) end

--- 创建属性描述；至少声明 getter 或 setter。
---@generic T
---@param options LuaClass.PropertyOptions<T>
---@return LuaClass.PropertyDescriptor<T> descriptor
function Class.property(options) end

--- 创建同步事件描述。
---@param params? LuaClass.Type[] 事件实参类型，省略表示无参数。
---@param options? LuaClass.EventOptions
---@return LuaClass.EventDescriptor descriptor
function Class.event(params, options) end

--- 返回可接受 nil 的类型；相同参数复用同一标识。
---@generic T
---@param value LuaClass.Type<T>
---@return LuaClass.Type<T|nil> type
function Class.optional(value) end

--- 返回实例的具体类或原生值的基础类型。
---@generic T
---@param value T
---@return LuaClass.Type<T>|nil type 未知宿主类型没有对应描述符。
function Class.typeof(value) end

do
    ---@class LuaClass.Internal.Types
    local M = {}

    ---@type table<string, LuaClass.Type>
    M.builtins = {}

    --- 按标识对象查找类型记录；普通值不会被当成类型。
    ---@param value any
    ---@return any info 已登记的 LuaClass.Internal.TypeInfo；未知标识返回 nil。
    function M.info(value) end

    --- 将类或接口对象登记为名义类型。
    ---@generic T: table
    ---@param value T
    ---@param info LuaClass.Internal.TypeInfo
    ---@return T token
    function M.register(value, info) end

    --- 创建不可通过普通赋值修改的类型标识。
    ---@param info LuaClass.Internal.TypeInfo
    ---@return LuaClass.Type token
    function M.token(info) end

    --- 验证值是本库登记的类型标识，失败时抛错。
    ---@param value any
    ---@return LuaClass.Type type
    function M.requireType(value) end

    --- 返回类型显示名；未知值使用 Lua 的 tostring。
    ---@param value any
    ---@return string name
    function M.name(value) end

    M.optional = Class.optional

    --- 创建泛型参数；约束必须是具体类或接口。
    ---@param name string
    ---@param constraints? LuaClass.Type[]
    ---@return LuaClass.Type parameter
    function M.param(name, constraints) end

    --- 以实例身份关联内部状态，弱键不阻止实例被回收。
    ---@param instance LuaClass.Instance
    ---@param state LuaClass.Internal.InstanceState
    function M.bind(instance, state) end

    --- 查找实例内部状态；非本库实例返回 nil。
    ---@param instance any
    ---@return any state 已登记的 LuaClass.Internal.InstanceState；未知实例返回 nil。
    function M.state(instance) end

    M.typeof = Class.typeof

    --- 判断类型是否包含尚未绑定的泛型参数。
    ---@param value LuaClass.Type
    ---@return boolean open
    function M.open(value) end

    --- 判断名义类型包含关系；seen 防止继承和接口图重复遍历。
    ---@param actual any 类型标识；未知宿主类型可能为 nil。
    ---@param expected LuaClass.Type
    ---@param seen? table<LuaClass.Type, boolean>
    ---@return boolean matches
    function M.subtype(actual, expected, seen) end

    --- 判断值是否匹配已具体化的目标类型。
    ---@param value any
    ---@param expected LuaClass.Type
    ---@return boolean matches
    function M.matches(value, expected) end

    --- 校验值并原样返回；未指定类型时不检查。
    ---@generic T
    ---@param value T
    ---@param expected LuaClass.Type|nil
    ---@param context string 错误消息上下文。
    ---@return T value
    function M.check(value, expected, context) end

    --- 将泛型参数和嵌套类型引用替换为对应绑定。
    ---@param value any
    ---@param bindings table<LuaClass.Type, LuaClass.Type>
    ---@return any substituted
    function M.substitute(value, bindings) end

    --- 按长度及类型对象身份比较两个签名数组。
    ---@param a LuaClass.Type[]|nil
    ---@param b LuaClass.Type[]|nil
    ---@return boolean equal
    function M.sameList(a, b) end
end

do
    ---@class LuaClass.Internal.Descriptors
    local M = {}

    --- 判断名称是否为类库支持的 Lua 元方法。
    ---@param name any
    ---@return boolean
    function M.isOperatorName(name) end

    --- 校验声明选项，拒绝未知键。
    ---@param value table
    ---@param allowed table<string, boolean>
    ---@param context string
    function M.keys(value, allowed, context) end

    --- 复制密集数组，并可对各项应用转换。
    ---@overload fun(value: any, context: string, transform?: function): any[]
    ---@generic T, U
    ---@param value T[] 非数组值会被拒绝。
    ---@param context string
    ---@param transform? fun(value: T): U 转换结果为 nil 或 false 时保留原项。
    ---@return (T|U)[] copy
    function M.list(value, context, transform) end

    --- 创建不暴露内部记录的不可变描述符。
    ---@param info LuaClass.Internal.MemberInfo
    ---@return table descriptor
    local function make(info) end

    --- 查找描述符的内部记录。
    ---@overload fun(value: LuaClass.FieldDescriptor|LuaClass.SharedValue|LuaClass.MethodDescriptor|LuaClass.OverloadDescriptor|LuaClass.PropertyDescriptor|LuaClass.EventDescriptor): LuaClass.Internal.MemberInfo
    ---@param value any
    ---@return LuaClass.Internal.MemberInfo|nil info
    function M.info(value) end

    --- 验证并记录成员修饰符；访问权限仅作元数据。
    ---@param options table
    ---@param result LuaClass.Internal.MemberInfo
    ---@return LuaClass.Internal.MemberInfo result
    local function flags(options, result) end

    M.field = Class.field

    M.shared = Class.shared

    M.factory = Class.factory

    M.method = Class.method

    M.signature = Class.signature

    M.overload = Class.overload

    M.property = Class.property

    M.event = Class.event

    --- 将普通函数或方法描述转换为内部记录。
    ---@param value LuaClass.MethodDeclaration
    ---@return LuaClass.Internal.MemberInfo info
    function M.methodInfo(value) end

    --- 复制声明树并替换泛型类型；字段默认值和共享外部值保持身份。
    ---@generic T
    ---@param value T
    ---@param bindings? table<LuaClass.Type, LuaClass.Type>
    ---@param seen? table<table, any>
    ---@return T snapshot
    function M.snapshot(value, bindings, seen) end
end

do
    ---@class LuaClass.Internal.Dispatch
    local M = {}

    --- 精确校验打包值的数量和类型，包括尾随 nil。
    ---@param values LuaClass.Internal.Packed
    ---@param signature LuaClass.Type[]
    ---@param context string 错误消息上下文。
    function M.checkArgs(values, signature, context) end

    --- 展开普通方法或重载描述符，得到内部候选列表。
    ---@param descriptor LuaClass.MethodDeclaration
    ---@return LuaClass.Internal.MemberInfo[] candidates
    function M.candidates(descriptor) end

    --- 检查候选是否接受实参；未签名方法不限制参数。
    ---@param candidate LuaClass.Internal.MemberInfo
    ---@param args LuaClass.Internal.Packed
    ---@return boolean accepts
    local function accepts(candidate, args) end

    --- 判断 a 是否在全部参数位置不宽于 b，且至少一处更具体。
    ---@param a LuaClass.Internal.MemberInfo
    ---@param b LuaClass.Internal.MemberInfo
    ---@return boolean dominates
    local function dominates(a, b) end

    --- 选择唯一不被其他匹配候选支配的方法；无匹配或歧义时抛错。
    ---@param candidates LuaClass.Internal.MemberInfo[]
    ---@param args LuaClass.Internal.Packed
    ---@param context string
    ---@return LuaClass.Internal.MemberInfo candidate
    function M.select(candidates, args, context) end

    --- 构造分派函数；单个未签名的普通方法直接返回原函数。
    ---@param candidates LuaClass.Internal.MemberInfo[]
    ---@param context string
    ---@param instanceMethod boolean 是否从参数中分离实例 self。
    ---@return function callable
    function M.compile(candidates, context, instanceMethod) end
end

do
    ---@class LuaClass.Internal.Events
    local M = {}
    local methods = {}

    --- 创建事件端点及其关闭函数；关闭后拒绝订阅和新的派发。
    ---@param signature LuaClass.Type[] 事件参数签名。
    ---@param context string 错误消息上下文。
    ---@return LuaClass.EventEndpoint endpoint
    ---@return fun() close
    function M.new(signature, context) end

    --- 注册同步监听器；取消函数可重复调用，不影响已创建的派发快照。
    ---@param callback function
    ---@return fun() cancel
    function methods:subscribe(callback) end

    --- 先校验参数，再按快照顺序同步调用；异常原样传播并中断本轮派发。
    ---@param ... any
    function methods:emit(...) end

    --- 关闭端点并释放监听器引用。
    local function close() end
end

do
    --- 以下局部函数声明记录实现细节，不属于 Class 的公开 API。
    --- 浅复制映射；不复制被引用的值。
    ---@generic K, V
    ---@param source table<K, V>|nil
    ---@return table<K, V> copy
    local function copy(source) end

    --- 返回排序后的成员名，并拒绝非字符串名称。
    ---@param source table
    ---@return string[] keys
    local function sortedKeys(source) end

    --- 验证并安装允许的 Lua 元方法。
    ---@param meta LuaClass.Internal.TypeInfo
    ---@param declarations? table<string, function>
    local function addOperators(meta, declarations) end

    --- 验证类型是指定种类且不含未绑定的泛型参数。
    ---@param value any
    ---@param kind "class"|"interface"
    ---@param context string
    ---@return LuaClass.Internal.TypeInfo info
    local function requireClosed(value, kind, context) end

    --- 检查可选类型描述符是否已具体化。
    ---@param value LuaClass.Type|nil
    ---@param context string
    local function validateType(value, context) end

    --- 检查方法或事件签名中的所有类型是否已具体化。
    ---@param info LuaClass.Internal.MemberInfo
    ---@param context string
    local function validateSignature(info, context) end

    --- 对比两个方法的参数和返回值签名。
    ---@param a LuaClass.Internal.MemberInfo
    ---@param b LuaClass.Internal.MemberInfo
    ---@return boolean compatible
    local function compatible(a, b) end

    --- 检查 override 是否对应可覆盖且非 final 的基类成员。
    ---@param current LuaClass.Internal.MemberInfo
    ---@param previous LuaClass.Internal.MemberInfo
    ---@param context string
    local function checkOverride(current, previous, context) end

    --- 合并继承重载和当前声明，并编译有效方法。
    ---@param value LuaClass.MethodDeclaration
    ---@param inherited LuaClass.Internal.MemberInfo|nil
    ---@param owner LuaClass.Type
    ---@param name string
    ---@param isStatic boolean
    ---@param isInterface boolean
    ---@return LuaClass.Internal.MemberInfo member
    local function methodMember(value, inherited, owner, name, isStatic, isInterface) end

    --- 验证成员分组、继承冲突和修饰符，记录字段初始化顺序。
    ---@param meta LuaClass.Internal.TypeInfo
    ---@param declarations LuaClass.MemberGroups|nil
    ---@param isStatic boolean
    ---@param isInterface boolean
    local function addMembers(meta, declarations, isStatic, isInterface) end

    --- 合并多接口契约；相同签名的冲突不会静默覆盖。
    ---@param destination table<string, LuaClass.Internal.MemberInfo>
    ---@param source table<string, LuaClass.Internal.MemberInfo>
    ---@param context string
    local function mergeContract(destination, source, context) end

    --- 检查成员是否完整实现接口要求。
    ---@param implementation LuaClass.Internal.MemberInfo|nil
    ---@param requirement LuaClass.Internal.MemberInfo
    ---@return boolean satisfies
    local function satisfies(implementation, requirement) end

    --- 判断成员或其重载集中是否仍有抽象实现。
    ---@param member LuaClass.Internal.MemberInfo
    ---@return boolean|nil abstract
    local function hasAbstract(member) end

    --- 读取方法、属性或内部存储中的成员值。
    ---@param member LuaClass.Internal.MemberInfo
    ---@param receiver LuaClass.Instance|LuaClass.Type
    ---@param values table
    ---@return any value
    local function readMember(member, receiver, values) end

    --- 对每次字段或属性写入执行 readonly 和类型检查。
    ---@param member LuaClass.Internal.MemberInfo
    ---@param receiver LuaClass.Instance|LuaClass.Type
    ---@param values table
    ---@param value any
    ---@param initializing boolean
    local function writeMember(member, receiver, values, value, initializing) end

    --- 解析类对象的静态成员和泛型具体化入口。
    ---@param token LuaClass.Class|LuaClass.Interface
    ---@param key any
    ---@return any value
    local function classIndex(token, key) end

    --- 静态赋值始终写入成员声明类的存储。
    ---@param token LuaClass.Class|LuaClass.Interface
    ---@param key any
    ---@param value any
    local function classNewIndex(token, key, value) end

    --- 幂等清理派生类到基类的钩子，并在错误时仍关闭全部实例事件。
    ---@param instance LuaClass.Instance
    local function dispose(instance) end

    --- 读取受管理成员或动态实例字段。
    ---@param instance LuaClass.Instance
    ---@param key any
    ---@return any value
    local function instanceIndex(instance, key) end

    --- 写入受管理成员或动态字段，禁止通过实例访问静态成员。
    ---@param instance LuaClass.Instance
    ---@param key any
    ---@param value any
    local function instanceNewIndex(instance, key, value) end

    --- 查找当前类及其基类链上最近声明的构造器。
    ---@param token LuaClass.Type|nil
    ---@return LuaClass.Type|nil owner
    local function nearestCtor(token) end

    --- 调用最近的构造器，并检测缺失或重复的基类构造调用。
    ---@param instance LuaClass.Instance
    ---@param token LuaClass.Type|nil
    ---@param ... any
    local function invokeCtor(instance, token, ...) end

    --- 初始化实例事件和字段，随后执行构造链；失败时关闭内部事件。
    ---@param token LuaClass.Class|LuaClass.Interface
    ---@param ... any 构造参数。
    ---@return LuaClass.Instance instance
    local function instantiate(token, ...) end

    --- 验证类或接口的顶层声明选项。
    ---@param spec table
    ---@param isInterface boolean
    local function validateDefinition(spec, isInterface) end

    --- 拒绝重复、未声明或不属于此定义的泛型参数。
    ---@param spec table
    ---@param parameters LuaClass.Type[]
    local function validateParameters(spec, parameters) end

    ---@param value any
    local function walk(value) end

    --- 创建开放类型或具体类型，解析继承、成员与接口契约。
    ---@overload fun(name: string, original: any, isInterface: false, generic?: LuaClass.Type, arguments?: LuaClass.Type[]): LuaClass.Class
    ---@overload fun(name: string, original: any, isInterface: true, generic?: LuaClass.Type, arguments?: LuaClass.Type[]): LuaClass.Interface
    ---@param name string
    ---@param original any
    ---@param isInterface boolean
    ---@param generic? LuaClass.Type
    ---@param arguments? LuaClass.Type[]
    ---@return LuaClass.Class|LuaClass.Interface type
    local function define(name, original, isInterface, generic, arguments) end

    --- 按类型身份缓存泛型具体化结果；失败时清理进行中的标记。
    ---@param generic LuaClass.Class|LuaClass.Interface
    ---@param ... LuaClass.Type 实际类型或尚未绑定的类型参数。
    ---@return LuaClass.Type specialized 具体类型或含未绑定参数的类型引用。
    local function specialize(generic, ...) end

    --- 根据显式元数据或下划线命名约定推断可见性。
    ---@param name string
    ---@param explicit? LuaClass.Visibility
    ---@return LuaClass.Visibility visibility
    local function visibility(name, explicit) end
end

return Class
