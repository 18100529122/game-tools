-- bf.new 的 upvalue 表内容 + 递归找 A..W 权重表
local out = {}
local bf = package.loaded['src.game.battlefield']
local seenF = {}
local function isSymWeightTable(t)
  if type(t) ~= 'table' then return false end
  local n = 0
  for k, v in pairs(t) do
    n = n + 1
    if not (type(k) == 'string' and (k:match('^[A-Z]$') or k == 'Joker') and type(v) == 'number') then return false end
  end
  return n >= 3
end
local function dumpTbl(t)
  local a, n = {}, 0
  for kk, vv in pairs(t) do
    n = n + 1
    if n <= 14 then a[#a+1] = tostring(kk) .. '=' .. (type(vv) == 'table' and 'tbl' or tostring(vv):sub(1, 24)) end
  end
  return 'tbl(' .. n .. '){' .. table.concat(a, ',') .. '} @' .. tostring(t)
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
    if tv == 'table' then
      if isSymWeightTable(v) then out[#out+1] = label .. ' upv#' .. i .. ' name=' .. n .. ' SYMWEIGHTS ' .. dumpTbl(v)
      end
    elseif tv == 'function' then
      scanFn(label .. '[' .. i .. ':' .. n .. ']', v, depth + 1)
    end
  end
end
for i = 1, 64 do
  local n, v = debug.getupvalue(bf.new, i)
  if not n then break end
  local tv = type(v)
  if tv == 'table' then
    if isSymWeightTable(v) then out[#out+1] = 'bf.new upv#' .. i .. ' SYMWEIGHTS ' .. dumpTbl(v)
    else out[#out+1] = 'bf.new upv#' .. i .. ' ' .. dumpTbl(v) end
  elseif tv == 'function' then
    scanFn('bf.new[' .. i .. ']', v, 0)
  end
end
return table.concat(out, '\n')
