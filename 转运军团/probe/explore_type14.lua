-- 全路径扫描：模块表 + 实例表，找符号权重表持有者
local out = {}
local fu = require('jit.util')
local seenT, seenF = {}, {}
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
  if type(f) ~= 'function' or depth > 6 then return end
  local key = tostring(f)
  if seenF[key] then return end
  seenF[key] = true
  for i = 1, 64 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    local tv = type(v)
    if tv == 'table' then
      if isSymWeightTable(v) then out[#out+1] = 'HIT ' .. label .. ' upv#' .. i .. ' name=' .. n .. ' @' .. tostring(v) .. ' consts=' .. consts(f) end
      scanTbl(label .. '.upv' .. i, v, depth + 1)
    elseif tv == 'function' then
      scanFn(label .. '.' .. i .. ':' .. n, v, depth + 1)
    end
  end
end
function scanTbl(label, t, depth)
  if type(t) ~= 'table' or depth > 6 then return end
  local tk = tostring(t)
  if seenT[tk] then return end
  seenT[tk] = true
  local cnt = 0
  for k, v in pairs(t) do
    cnt = cnt + 1
    if cnt > 400 then out[#out+1] = 'TRUNC ' .. label; return end
    local tv = type(v)
    if tv == 'table' then
      if isSymWeightTable(v) then out[#out+1] = 'TBLW ' .. label .. '[' .. tostring(k) .. '] @' .. tostring(v) end
      scanTbl(label .. '[' .. tostring(k) .. ']', v, depth + 1)
    elseif tv == 'function' then
      scanFn(label .. '(' .. tostring(k) .. ')', v, depth)
    end
  end
end
for _, root in ipairs({package.loaded['src.game.battlefield'], rawget(_G, 'battlefield')}) do
  if type(root) == 'table' then
    seenT, seenF = {}, {}
    scanTbl(tostring(root):match('0x%x+'), root, 0)
  end
end
return #out == 0 and 'NO HITS' or table.concat(out, '\n')
