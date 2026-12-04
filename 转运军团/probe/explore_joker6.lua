-- 完整导出 getProjectedSymbolWeights（含所有键，不只六类）
local bf = package.loaded['src.game.battlefield']
local cores = select(2, debug.getupvalue(bf.new, 32))
local out = {}
local ok, r = pcall(cores.getProjectedSymbolWeights)
if ok and type(r) == 'table' then
  local a = {}
  for k, v in pairs(r) do a[#a+1] = tostring(k) .. '=' .. string.format('%.4f', tonumber(v) or -1) end
  table.sort(a)
  out[#out+1] = 'projected: ' .. table.concat(a, '  ')
  local total = 0
  for _, v in pairs(r) do total = total + (tonumber(v) or 0) end
  out[#out+1] = 'total=' .. total
else
  out[#out+1] = 'projected ERR: ' .. tostring(r)
end
-- 原始符号权重表
local C = package.loaded['src.data.constants']
local a = {}
for k, v in pairs(C.slot.symbolWeights) do a[#a+1] = k .. '=' .. v end
table.sort(a)
out[#out+1] = 'canonical: ' .. table.concat(a, '  ')
-- getJokerChance 原始函数逻辑关键常量
local st = rawget(_G, '__sbSlotMod_v1')
if st and st.jokerOrig then
  local fu = require('jit.util')
  local ok2, info = pcall(fu.funcinfo, st.jokerOrig)
  if ok2 and type(info) == 'table' then
    local cs = {}
    for c = 1, (info.gcconsts or 0) do
      local s = fu.funck(st.jokerOrig, -c)
      if type(s) == 'string' then cs[#cs+1] = s end
    end
    out[#out+1] = 'jokerOrig consts: ' .. table.concat(cs, '|')
    -- 数值常量
    local nums = {}
    for c = 1, (info.gcconsts or 0) do
      local n = fu.funck(st.jokerOrig, -c)
      if type(n) == 'number' then nums[#nums+1] = tostring(n) end
    end
    out[#out+1] = 'jokerOrig numconsts: ' .. table.concat(nums, '|')
  end
end
return table.concat(out, '\n')
