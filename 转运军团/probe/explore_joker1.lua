-- 深挖 getJokerChance 的内部：它的两个函数 upvalue + 调用计数包装
local bf = package.loaded['src.game.battlefield']
local cores = select(2, debug.getupvalue(bf.new, 32))
local fu = require('jit.util')
local out = {}
local function consts(f)
  local ok, info = pcall(fu.funcinfo, f)
  local found = {}
  if ok and type(info) == 'table' then
    for c = 1, (info.gcconsts or 0) do
      local s = fu.funck(f, -c)
      if type(s) == 'string' and #s < 60 then found[#found+1] = s end
    end
  end
  return table.concat(found, '|')
end
local gj = cores.getJokerChance
for i = 1, 64 do
  local n, v = debug.getupvalue(gj, i)
  if not n then break end
  if type(v) == 'function' then
    out[#out+1] = 'upv#' .. i .. ' fn consts: ' .. consts(v)
    for j = 1, 64 do
      local n2, v2 = debug.getupvalue(v, j)
      if not n2 then break end
      local d = type(v2)
      if d == 'table' then
        local a = {}
        local cnt = 0
        for kk, vv in pairs(v2) do cnt = cnt + 1; if cnt <= 8 then a[#a+1] = tostring(kk) .. ':' .. type(vv) end end
        out[#out+1] = '  upv#' .. j .. ' ' .. n2 .. ' tbl(' .. cnt .. '){' .. table.concat(a, ',') .. '}'
      else
        out[#out+1] = '  upv#' .. j .. ' ' .. n2 .. ' = ' .. d .. ' ' .. tostring(v2):sub(1, 40)
      end
    end
  end
end
-- 当前各值
local ok1, r1 = pcall(gj)
out[#out+1] = 'getJokerChance() now = ' .. tostring(r1)
-- isGoldenLeverSymbol / SPECIAL 相关
local slotMod = package.loaded['src.game.slot']
out[#out+1] = 'isGoldenLeverSymbol consts: ' .. consts(slotMod.isGoldenLeverSymbol)
local gls = slotMod.isGoldenLeverSymbol
local ok, a, b = pcall(gls, 'Joker')
out[#out+1] = 'isGoldenLeverSymbol("Joker") = ' .. tostring(ok) .. ' ' .. tostring(a)
return table.concat(out, '\n')
