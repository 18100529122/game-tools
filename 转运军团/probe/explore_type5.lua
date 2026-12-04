-- 广扫：所有可达函数的 JIT 常量里含 symbol/class/type/unit 的
local fu = require('jit.util')
local seenF, seenT, hits = {}, {}, {}
local budget = {n = 0}
local function scanFn(label, f, depth)
  if type(f) ~= 'function' or depth > 4 then return end
  local key = tostring(f)
  if seenF[key] then return end
  seenF[key] = true
  budget.n = budget.n + 1
  if budget.n > 20000 then return end
  local ok, info = pcall(fu.funcinfo, f)
  if ok and type(info) == 'table' then
    local found = {}
    for c = 1, (info.gcconsts or 0) do
      local s = fu.funck(f, -c)
      if type(s) == 'string' then
        local low = s:lower()
        if low:find('symbol') or low:find('class') then found[#found+1] = s end
      end
    end
    if #found > 0 then hits[#hits+1] = label .. '  [' .. table.concat(found, '|') .. ']' end
  end
  for i = 1, 40 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    if type(v) == 'function' then scanFn(label .. '.' .. n, v, depth + 1)
    elseif type(v) == 'table' and not seenT[tostring(v)] then scanTbl(label .. '.' .. n, v, depth + 1) end
  end
end
function scanTbl(label, t, depth)
  if type(t) ~= 'table' or depth > 3 then return end
  local key = tostring(t)
  if seenT[key] then return end
  seenT[key] = true
  local cnt = 0
  for k, v in pairs(t) do
    cnt = cnt + 1
    if cnt > 200 then return end
    if type(v) == 'function' then scanFn(label .. '[' .. tostring(k) .. ']', v, depth)
    elseif type(v) == 'table' then scanTbl(label .. '[' .. tostring(k) .. ']', v, depth + 1) end
  end
end
local mods = {}
for k in pairs(package.loaded) do if k:sub(1,4) == 'src.' then mods[#mods+1] = k end end
table.sort(mods)
for _, mk in ipairs(mods) do
  seenT = {}
  scanTbl(mk, package.loaded[mk], 0)
  seenF = {}
end
return #hits == 0 and 'NO HITS' or (tostring(#hits) .. ' hits:\n' .. table.concat(hits, '\n'))
