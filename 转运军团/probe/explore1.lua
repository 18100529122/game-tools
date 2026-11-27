-- 列出所有已加载模块
local keys = {}
for k in pairs(package.loaded) do keys[#keys+1] = k end
table.sort(keys)
return table.concat(keys, '\n')
