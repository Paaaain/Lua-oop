--- 模块入口；公开类型和函数注解定义在 class.runtime。
local Class = require 'class.runtime'

---Add to Global table

_G.Class = Class

return Class
