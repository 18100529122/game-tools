-- 行为测试 offer(upv#32 of bf.new) 的内层函数
local bf = package.loaded['src.game.battlefield']
local out = {}
local function isSymWeightTable(t)
  if type(t) ~= 'table' then return false end
  local n = 0
  for k, v in pairs(t) do
    n = n + 1
    if not (type(k) == 'string' and (k:match('^[A-Z]$') or k == 'Joker') and type(v) == 'number') then return false end
  end
  return n >= 3
end
local offer = select(2, debug.getupvalue(bf.new, 32))
out[#out+1] = 'offer type=' .. type(offer)
if type(offer) ~= 'function' then return table.concat(out, '\n') end
for i = 1, 64 do
  local n, v = debug.getupvalue(offer, i)
  if not n then break end
  out[#out+1] = 'offer upv#' .. i .. ' ' .. n .. ' = ' .. type(v)
end
local function test(f, w)
  local rng = love.math.getRandomState()
  local ok, x, y, z = pcall(f, w)
  pcall(love.math.setRandomState, rng)
  if ok then return tostring(x) .. '|' .. tostring(y) .. '|' .. tostring(z) end
  return 'ERR:' .. tostring(x)
end
for i = 1, 64 do
  local n, v = debug.getupvalue(offer, i)
  if not n then break end
  if type(v) == 'function' then
    local hasW = false
    for j = 1, 64 do
      local n2, v2 = debug.getupvalue(v, j)
      if not n2 then break end
      if isSymWeightTable(v2) then hasW = true end
    end
    out[#out+1] = 'offer[' .. i .. '] fn hasW=' .. tostring(hasW) .. ' noarg=' .. test(v, nil) .. ' warg=' .. test(v, select(2, (function() for j = 1, 64 do local n2, v2 = debug.getupvalue(v, j) if not n2 then break end if isSymWeightTable(v2) then return j, v2 end end end)()))
  end
end
return table.concat(out, '\n')
