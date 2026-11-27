local parts = {}
local luck = package.loaded['src.game.luck']
local fu = require('jit.util')
local function ups(f, label)
  local out = {}
  for i = 1, 30 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    if type(v) == 'function' then
      local info = fu.funcinfo(v)
      local inner = {}
      for j = 1, 30 do
        local n2, v2 = debug.getupvalue(v, j)
        if not n2 then break end
        inner[#inner+1] = n2 .. '(' .. type(v2) .. ')'
      end
      out[#out+1] = string.format('%d:%s=fn[%s]', i, n, table.concat(inner, ','))
    elseif type(v) == 'table' then
      local fields = {}
      for k2, v2 in pairs(v) do
        if type(v2) ~= 'table' and type(v2) ~= 'function' then fields[#fields+1] = tostring(k2) .. '=' .. tostring(v2) end
      end
      out[#out+1] = string.format('%d:%s=tbl{%s}', i, n, table.concat(fields, ','))
    else
      out[#out+1] = string.format('%d:%s=%s', i, n, tostring(v))
    end
  end
  parts[#parts+1] = '-- ' .. label .. '\n' .. table.concat(out, '\n')
end
ups(luck.hidden.beginPaidSpin, 'hidden.beginPaidSpin')
ups(luck.hidden.finalizePaidSpinOutcome, 'hidden.finalizePaidSpinOutcome')
ups(luck.hidden.tryCorrection, 'hidden.tryCorrection')
ups(luck.hidden.getCorrectionChance, 'hidden.getCorrectionChance')
ups(luck.pity.shouldForceSpin, 'pity.shouldForceSpin')
ups(luck.pity.noteSpinResult, 'pity.noteSpinResult')
ups(luck.grade.boostedProbs, 'grade.boostedProbs')
return table.concat(parts, '\n\n')
