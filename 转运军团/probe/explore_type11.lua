-- 缁嗙湅 bf.new / prepareSpin / slot.new 鐨?upvalue 缁撴瀯
local seenF, out = {}, {}
local function dumpTbl(t, name)
  local a = {}
  local n = 0
  for kk, vv in pairs(t) do
    n = n + 1
    if n <= 12 then a[#a+1] = tostring(kk) .. '=' .. (type(vv) == 'table' and ('tbl(' .. (function() local c=0 for _ in pairs(vv) do c=c+1 end return c end)() .. ')') or tostring(vv)) end
  end
  return name .. ' tbl(' .. n .. '){' .. table.concat(a, ',') .. '} @' .. tostring(t)
end
local function scanFn(label, f, depth)
  if type(f) ~= 'function' or depth > 4 then return end
  local key = tostring(f)
  if seenF[key] then return end
  seenF[key] = true
  for i = 1, 64 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    local tv = type(v)
    if tv == 'table' then
      out[#out+1] = label .. ' upv#' .. i .. ' ' .. n .. ' = ' .. dumpTbl(v, '')
    elseif tv == 'function' then
      scanFn(label .. '[' .. i .. ':' .. n .. ']', v, depth + 1)
    else
      out[#out+1] = label .. ' upv#' .. i .. ' ' .. n .. ' = ' .. tv .. ' ' .. tostring(v)
    end
  end
end
local bf = package.loaded['src.game.battlefield']
for i = 1, 64 do
  local n, v = debug.getupvalue(bf.new, i)
  if not n then break end
  out[#out+1] = 'bf.new upv#' .. i .. ' ' .. n .. ' = ' .. type(v)
end
local ps
for i = 1, 64 do
  local n, v = debug.getupvalue(bf.new, i)
  if not n then break end
  if n == 'prepareSpin' and type(v) == 'function' then ps = v end
end
if ps then scanFn('bf.new[prepareSpin]', ps, 0) else out[#out+1] = 'prepareSpin not found as upvalue' end
local slotMod = package.loaded['src.game.slot']
scanFn('slotMod.new', slotMod.new, 0)
return table.concat(out, '\n')
