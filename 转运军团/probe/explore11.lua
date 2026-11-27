local parts = {}
local slot = _G.slot
local fu = require('jit.util')
-- spin / result 当前状态
local function ser(v, depth)
  if type(v) ~= 'table' then return tostring(v) end
  if depth <= 0 then return '...' end
  local f = {}
  local keys = {}
  for k in pairs(v) do keys[#keys+1] = k end
  table.sort(keys, function(a,b) return tostring(a) < tostring(b) end)
  for _, k in ipairs(keys) do
    local v2 = v[k]
    if type(v2) == 'table' then f[#f+1] = tostring(k) .. '=' .. ser(v2, depth-1)
    elseif type(v2) == 'function' then f[#f+1] = tostring(k) .. '=fn'
    elseif type(v2) == 'string' then f[#f+1] = tostring(k) .. '="' .. tostring(v2) .. '"'
    else f[#f+1] = tostring(k) .. '=' .. tostring(v2) end
  end
  return '{' .. table.concat(f, ',') .. '}'
end
parts[#parts+1] = 'slot.spin = ' .. ser(slot.spin, 3)
parts[#parts+1] = 'slot.result = ' .. ser(slot.result, 3)
parts[#parts+1] = 'slot.forceWinOnce = ' .. tostring(slot.forceWinOnce)
parts[#parts+1] = 'slot.grid = ' .. ser(slot.grid, 2)
-- 谁引用了 forceWinOnce：扫 slot 所有函数的 upvalue
local readers = {}
for k, v in pairs(slot) do
  if type(v) == 'function' then
    for i = 1, 30 do
      local n, uv = debug.getupvalue(v, i)
      if not n then break end
      if n == 'forceWinOnce' or (type(uv) == 'table' and rawget(uv, 'forceWinOnce') ~= nil) then
        readers[#readers+1] = 'slot.' .. tostring(k) .. '(upv#' .. i .. ':' .. n .. ')'
        break
      end
    end
  end
end
parts[#parts+1] = 'forceWinOnce readers: ' .. (#readers > 0 and table.concat(readers, ', ') or 'none found')
-- evaluateWin / onSpinEnd / startSpin 的 upvalue 详情
for _, name in ipairs({'evaluateWin','evaluateGrid','onSpinEnd','onWin','onPostEvaluate','buildResultGrid'}) do
  local f = slot[name]
  if type(f) == 'function' then
    local ups = {}
    for i = 1, 30 do
      local n, v = debug.getupvalue(f, i)
      if not n then break end
      if type(v) == 'function' then
        local inner = {}
        for j = 1, 20 do
          local n2, v2 = debug.getupvalue(v, j)
          if not n2 then break end
          inner[#inner+1] = n2 .. '(' .. type(v2) .. ')'
        end
        ups[#ups+1] = n .. '=fn{' .. table.concat(inner, ',') .. '}'
      elseif type(v) == 'table' then
        local f2 = {}
        for k2, v2 in pairs(v) do if type(v2) ~= 'table' and type(v2) ~= 'function' then f2[#f2+1] = tostring(k2) .. '=' .. tostring(v2) end end
        ups[#ups+1] = n .. '=tbl{' .. table.concat(f2, ',') .. '}'
      else
        ups[#ups+1] = n .. '=' .. tostring(v)
      end
    end
    parts[#parts+1] = 'slot.' .. name .. ':\n  ' .. table.concat(ups, '\n  ')
  else
    parts[#parts+1] = 'slot.' .. name .. ': missing'
  end
end
return table.concat(parts, '\n\n')
