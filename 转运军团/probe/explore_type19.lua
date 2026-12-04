-- 实验：收集运行时权重表引用 + 观察 getProjectedSymbolWeights
local bf = package.loaded['src.game.battlefield']
local cores = select(2, debug.getupvalue(bf.new, 32))
local out = {}
local seenF, tables = {}, {}
local function isW(t)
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
  for i = 1, 64 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    local tv = type(v)
    if tv == 'table' and isW(v) then
      tables[tostring(v)] = { t = v, via = label .. '#upv' .. i }
    elseif tv == 'function' then
      scanFn(label .. '.' .. i, v, depth + 1)
    end
  end
end
for _, nm in ipairs({'prepareSpin','baseSymbolWeights','getProjectedSymbolWeights','finishSpinModifiers','offer','prepareFinalOutcome','onSpinResult','onVisibleSpinLoss','getJokerChance'}) do
  local f = cores[nm]
  if type(f) == 'function' then scanFn(nm, f, 0) end
end
for addr, info in pairs(tables) do
  local a = {}
  for k, v in pairs(info.t) do a[#a+1] = k .. '=' .. v end
  table.sort(a)
  out[#out+1] = 'WTBL ' .. addr .. ' via ' .. info.via .. '  ' .. table.concat(a, ',')
end
-- getProjectedSymbolWeights 尝试
local gp = cores.getProjectedSymbolWeights
if type(gp) == 'function' then
  local ok, r = pcall(gp)
  out[#out+1] = 'getProjected noarg ok=' .. tostring(ok) .. ' -> ' .. (ok and type(r) == 'table' and (function() local a={} for k,v in pairs(r) do a[#a+1]=tostring(k)..'='..tostring(v) end table.sort(a) return table.concat(a,',') end)() or tostring(r))
  local ok2, r2 = pcall(gp, 1)
  out[#out+1] = 'getProjected(1) ok=' .. tostring(ok2) .. ' -> ' .. tostring(r2)
end
return table.concat(out, '\n')
