-- offer 是表：遍历其中函数并行为测试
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
local offerTbl = select(2, debug.getupvalue(bf.new, 32))
out[#out+1] = 'upv32 type=' .. type(offerTbl)
if type(offerTbl) ~= 'table' then return table.concat(out, '\n') end
for k, v in pairs(offerTbl) do
  out[#out+1] = 'field ' .. tostring(k) .. ' = ' .. type(v)
end
local function test(f, w)
  local rng = love.math.getRandomState()
  local ok, x, y, z = pcall(f, w)
  pcall(love.math.setRandomState, rng)
  if ok then return tostring(x) .. '|' .. tostring(y) .. '|' .. tostring(z) end
  return 'ERR:' .. tostring(x)
end
local function scanFn(label, f, depth)
  if type(f) ~= 'function' or depth > 4 then return end
  for i = 1, 64 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    local tv = type(v)
    if tv == 'function' then
      local hasW = false
      for j = 1, 64 do
        local n2, v2 = debug.getupvalue(v, j)
        if not n2 then break end
        if isSymWeightTable(v2) then hasW = true end
      end
      out[#out+1] = label .. ' fn#' .. i .. '(' .. n .. ') hasW=' .. tostring(hasW) .. ' noarg=' .. test(v) .. ' warg=' .. test(v, select(2, (function() for j = 1, 64 do local n2, v2 = debug.getupvalue(v, j) if not n2 then break end if isSymWeightTable(v2) then return j, v2 end end end)()))
      scanFn(label .. '.' .. i, v, depth + 1)
    end
  end
end
for k, v in pairs(offerTbl) do
  if type(v) == 'function' then
    scanFn('offerTbl(' .. tostring(k) .. ')', v, 0)
  end
end
return table.concat(out, '\n')
