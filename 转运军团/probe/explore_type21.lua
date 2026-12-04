-- 检查 Joker 概率机制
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
      if type(s) == 'string' and #s < 40 then found[#found+1] = s end
    end
  end
  return table.concat(found, '|')
end
local gj = cores.getJokerChance
if type(gj) == 'function' then
  for i = 1, 64 do
    local n, v = debug.getupvalue(gj, i)
    if not n then break end
    local tv = type(v)
    if tv == 'table' then
      local a = {}
      local cnt = 0
      for kk, vv in pairs(v) do cnt = cnt + 1; if cnt <= 10 then a[#a+1] = tostring(kk) .. ':' .. type(vv) end end
      out[#out+1] = 'getJokerChance upv#' .. i .. ' ' .. n .. ' = tbl(' .. cnt .. '){' .. table.concat(a, ',') .. '}'
    else
      out[#out+1] = 'getJokerChance upv#' .. i .. ' ' .. n .. ' = ' .. tv .. ' ' .. tostring(v)
    end
  end
  out[#out+1] = 'consts: ' .. consts(gj)
  local ok, r = pcall(gj)
  out[#out+1] = 'getJokerChance() = ' .. (ok and tostring(r) or ('ERR ' .. tostring(r)))
end
-- Joker 相关：joker_grin 核心
local jg = cores.joker_grin
if type(jg) == 'table' then
  local a = {}
  for k, v in pairs(jg) do a[#a+1] = tostring(k) .. '=' .. (type(v) == 'table' and 'tbl' or tostring(v):sub(1, 30)) end
  table.sort(a)
  out[#out+1] = 'joker_grin: ' .. table.concat(a, ', ')
end
return table.concat(out, '\n')
