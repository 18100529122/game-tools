-- 行为测试 offer 内层函数 + 打印权重表内容
local out = {}
local bf = package.loaded['src.game.battlefield']
local love_math_ok = type(love.math.getRandomState) == 'function'
local seenF = {}
local rolls = {}
local function isSymWeightTable(t)
  if type(t) ~= 'table' then return false end
  local n = 0
  for k, v in pairs(t) do
    n = n + 1
    if not (type(k) == 'string' and (k:match('^[A-Z]$') or k == 'Joker') and type(v) == 'number') then return false end
  end
  return n >= 3
end
local function scanFn(label, f, depth)
  if type(f) ~= 'function' or depth > 6 then return end
  local key = tostring(f)
  if seenF[key] then return end
  seenF[key] = true
  local hasW = false
  for i = 1, 64 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    if isSymWeightTable(v) then hasW = true end
  end
  if hasW then
    local w
    for i = 1, 64 do
      local n, v = debug.getupvalue(f, i)
      if not n then break end
      if isSymWeightTable(v) then w = v break end
    end
    local a = {}
    for kk, vv in pairs(w) do a[#a+1] = kk .. '=' .. vv end
    table.sort(a)
    rolls[#rolls+1] = label .. ' WEIGHTS{' .. table.concat(a, ',') .. '} @' .. tostring(w)
    rolls[#rolls+1] = label .. ' noarg -> ' .. (function() local rng = love_math_ok and love.math.getRandomState() local ok,x,y = pcall(f) if love_math_ok then pcall(love.math.setRandomState, rng) end return ok and (tostring(x)..'/'..tostring(y)) or ('ERR:'..tostring(x)) end)()
    rolls[#rolls+1] = label .. ' warg -> ' .. (function() local rng = love_math_ok and love.math.getRandomState() local ok,x,y = pcall(f, w) if love_math_ok then pcall(love.math.setRandomState, rng) end return ok and (tostring(x)..'/'..tostring(y)) or ('ERR:'..tostring(x)) end)()
    rolls[#rolls+1] = label .. ' wargx5 -> ' .. (function()
      local rng = love.math.getRandomState()
      local acc = {}
      for i = 1, 5 do
        local ok, x = pcall(f, w)
        acc[i] = ok and tostring(x) or 'E'
      end
      love.math.setRandomState(rng)
      return table.concat(acc, ',')
    end)()
  end
  for i = 1, 64 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    if type(v) == 'function' then scanFn(label .. '.' .. i, v, depth + 1) end
  end
end
local function walk(label, t, depth)
  if type(t) ~= 'table' or depth > 3 then return end
  for k, v in pairs(t) do
    if type(v) == 'function' then
      seenF = {}
      scanFn(label .. '(' .. tostring(k) .. ')', v, 0)
    end
  end
end
walk('spawn', bf.spawn and bf or bf, 0)
-- bf.spawn 是实例方法
if type(bf.spawn) == 'function' then
  seenF = {}
  scanFn('bf.spawn', bf.spawn, 0)
end
return table.concat(rolls, '\n')
