-- 定位持有符号权重表的 offer 函数并行为测试
local out = {}
local bf = package.loaded['src.game.battlefield']
local fu = require('jit.util')
local seenF = {}
local target
local function isSymWeightTable(t)
  if type(t) ~= 'table' then return false end
  local n = 0
  for k, v in pairs(t) do
    n = n + 1
    if not (type(k) == 'string' and (k:match('^[A-Z]$') or k == 'Joker') and type(v) == 'number') then return false end
  end
  return n >= 3
end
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
local function scanFn(label, f, depth)
  if type(f) ~= 'function' or depth > 5 then return end
  local key = tostring(f)
  if seenF[key] then return end
  seenF[key] = true
  for i = 1, 64 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    local tv = type(v)
    if tv == 'table' and isSymWeightTable(v) then
      out[#out+1] = 'HIT: ' .. label .. ' upv#' .. i .. ' consts=' .. consts(f)
    elseif tv == 'function' then
      scanFn(label .. '[' .. i .. ']', v, depth + 1)
    end
  end
end
for k, v in pairs(bf) do
  if type(v) == 'function' then scanFn('bf.' .. tostring(k), v, 0) end
end
-- 行为测试：找到的那个函数
local function behaviorTest(f, w)
  local ok, a, b, c = pcall(f, w)
  return ok and (tostring(a) .. '/' .. tostring(b) .. '/' .. tostring(c)) or ('ERR:' .. tostring(a))
end
for _, line in ipairs(out) do
  if line:find('HIT') then out[#out+1] = 'NOTE ' .. line end
end
return table.concat(out, '\n')
