-- 看 slot / machines 模块的全部字段 + instance 字符串字段
local parts = {}
for _, mk in ipairs({'src.game.slot','src.game.machines'}) do
  local m = package.loaded[mk]
  if type(m) == 'table' then
    local a = {}
    for k, v in pairs(m) do
      local d = type(v)
      if d == 'table' then
        local n = 0
        for _ in pairs(v) do n = n + 1 end
        d = d .. '(' .. n .. ')'
      elseif d == 'string' then
        d = d .. ' "' .. tostring(v):sub(1, 40) .. '"'
      else
        d = d .. ' ' .. tostring(v)
      end
      a[#a+1] = tostring(k) .. '=' .. d
    end
    table.sort(a)
    parts[#parts+1] = '== ' .. mk .. ' ==\n' .. table.concat(a, '\n')
  end
end
return table.concat(parts, '\n\n')
