-- 检查老虎机实例关键函数的 upvalue：找符号权重表
local seenF, out = {}, {}
local function isSymWeightTable(t)
  if type(t) ~= 'table' then return false end
  local n = 0
  for k, v in pairs(t) do
    n = n + 1
    if not (type(k) == 'string' and (k:match('^[A-Z]$') or k == 'Joker') and (type(v) == 'number' or type(v) == 'table')) then return false end
  end
  return n >= 3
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
      if isSymWeightTable(v) then
        local a = {}
        for kk, vv in pairs(v) do a[#a+1] = tostring(kk) .. '=' .. tostring(vv) end
        table.sort(a)
        out[#out+1] = label .. ' upv#' .. i .. ' name=' .. n .. ' SYMWEIGHTS{' .. table.concat(a, ',') .. '} @' .. tostring(v)
      end
    elseif tv == 'function' then
      scanFn(label .. '[' .. i .. ':' .. n .. ']', v, depth + 1)
    end
  end
end
local m = rawget(_G, 'slot')
local names = {'startSpin','initGrid','update','onSpinEnd','onWin','buildResultGrid','evaluateGrid','advanceManualReels','onPreRevealOutcome','onPostEvaluate'}
for _, nm in ipairs(names) do
  if type(m[nm]) == 'function' then scanFn('slot.' .. nm, m[nm], 0) end
end
return #out == 0 and 'NO HITS' or table.concat(out, '\n')
