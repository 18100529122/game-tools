local parts = {}
local fu = require('jit.util')
local slot = _G.slot
if not slot then return 'no live slot' end
local keys = {}
for k in pairs(slot) do keys[#keys+1] = tostring(k) .. ':' .. type(slot[k]) end
table.sort(keys)
parts[#parts+1] = 'slot instance keys:\n' .. table.concat(keys, '\n')
-- dump spin 类函数的 upvalue
for _, name in ipairs({'spin','doSpin','pull','startSpin','trySpin','beginSpin','rollSpin'}) do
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
    parts[#parts+1] = 'slot.' .. name .. ' upvalues:\n' .. table.concat(ups, '\n')
  end
end
return table.concat(parts, '\n\n')
