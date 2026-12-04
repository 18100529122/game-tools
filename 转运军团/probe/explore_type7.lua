-- 在 battlefield/slot/stone/machines/luck 的闭包树里找"符号权重表"upvalue
local C = package.loaded['src.data.constants']
local swConst = C.slot and C.slot.symbolWeights
local seenF, seenT, hits = {}, {}, {}
local function isSymWeightTable(t)
  if type(t) ~= 'table' then return false end
  local n = 0
  for k,v in pairs(t) do
    n = n + 1
    if not (type(k)=='string' and k:match('^[A-Z]$') and type(v)=='number') then return false end
  end
  return n >= 3
end
local function scanFn(label, f, depth)
  if type(f) ~= 'function' or depth > 5 then return end
  local key = tostring(f)
  if seenF[key] then return end
  seenF[key] = true
  for i = 1, 64 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    if type(v) == 'table' then
      local tk = tostring(v)
      if isSymWeightTable(v) then
        hits[#hits+1] = label .. ' upv#' .. i .. ' name=' .. n .. ' table=' .. tk .. (v == swConst and ' ==C.slot.symbolWeights' or ' (copy)')
        seenT[tk] = true
      end
      if not seenT[tk] then scanTbl(label .. '.' .. n, v, depth + 1) end
    elseif type(v) == 'function' then
      scanFn(label .. '[' .. i .. ':' .. n .. ']', v, depth + 1)
    end
  end
end
function scanTbl(label, t, depth)
  if type(t) ~= 'table' or depth > 5 then return end
  local tk = tostring(t)
  if seenT[tk] then return end
  seenT[tk] = true
  local cnt = 0
  for k, v in pairs(t) do
    cnt = cnt + 1
    if cnt > 300 then return end
    if type(v) == 'function' then scanFn(label .. '[' .. tostring(k) .. ']', v, depth)
    elseif type(v) == 'table' then scanTbl(label .. '[' .. tostring(k) .. ']', v, depth + 1) end
  end
end
for _, mk in ipairs({'src.game.battlefield','src.game.slot','src.game.stone','src.game.machines','src.game.luck'}) do
  local m = package.loaded[mk]
  seenF, seenT = {}, {}
  if type(m) == 'table' then
    for k, v in pairs(m) do
      if type(v) == 'function' then scanFn(mk .. '.' .. tostring(k), v, 0)
      elseif type(v) == 'table' then scanTbl(mk .. '.' .. tostring(k), v, 1) end
    end
  end
end
return #hits == 0 and 'NO HITS' or table.concat(hits, '\n')
