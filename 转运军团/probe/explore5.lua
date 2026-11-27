local parts = {}
local fu = require('jit.util')
-- 关键函数的源码位置
local targets = {
  {'battlefield.spawn', _G.battlefield and _G.battlefield.spawn},
  {'luck.pity.shouldForceSpin', nil},
  {'luck.pity.noteSpinResult', nil},
  {'luck.pity.finishWave', nil},
  {'luck.pity.getState', nil},
  {'luck.hidden.beginPaidSpin', nil},
  {'luck.hidden.finalizePaidSpinOutcome', nil},
  {'luck.hidden.tryCorrection', nil},
}
local luck = package.loaded['src.game.luck']
if luck and luck.pity then
  targets[2][2] = luck.pity.shouldForceSpin
  targets[3][2] = luck.pity.noteSpinResult
  targets[4][2] = luck.pity.finishWave
  targets[5][2] = luck.pity.getState
end
if luck and luck.hidden then
  targets[6][2] = luck.hidden.beginPaidSpin
  targets[7][2] = luck.hidden.finalizePaidSpinOutcome
  targets[8][2] = luck.hidden.tryCorrection
end
for _, t in ipairs(targets) do
  local name, f = t[1], t[2]
  if type(f) == 'function' then
    local info = fu.funcinfo(f)
    parts[#parts+1] = string.format('%s: src=%s line=%d..%d nups=%d params=%d', name, tostring(info.source), info.linedefined or -1, info.lastlinedefined or -1, info.nups or -1, info.nparams or -1)
  else
    parts[#parts+1] = name .. ': nil'
  end
end
-- winTiers 内容
local C = package.loaded['src.data.constants']
local wt = C.slot.winTiers
for i, v in ipairs(wt) do
  if type(v) == 'table' then
    local fields = {}
    for k2, v2 in pairs(v) do fields[#fields+1] = tostring(k2) .. '=' .. tostring(v2) end
    parts[#parts+1] = 'winTiers[' .. i .. '] = {' .. table.concat(fields, ',') .. '}'
  else
    parts[#parts+1] = 'winTiers[' .. i .. '] = ' .. tostring(v)
  end
end
-- luck.pity 模块的 upvalue（模块内部状态）
if luck and luck.pity then
  local ups = {}
  for i = 1, 20 do
    local n, v = debug.getupvalue(luck.pity.getState, i)
    if not n then break end
    local tv = type(v)
    if tv == 'table' then
      local fields = {}
      for k2, v2 in pairs(v) do
        if type(v2) ~= 'function' and type(v2) ~= 'table' then fields[#fields+1] = tostring(k2) .. '=' .. tostring(v2)
        elseif type(v2) == 'table' then
          local f2 = {}
          for k3, v3 in pairs(v2) do f2[#f2+1] = tostring(k3) .. '=' .. tostring(v3) end
          fields[#fields+1] = tostring(k2) .. '={' .. table.concat(f2, ',') .. '}'
        end
      end
      ups[#ups+1] = n .. ' = table {' .. table.concat(fields, ',') .. '}'
    else
      ups[#ups+1] = n .. ' = ' .. tv
    end
  end
  parts[#parts+1] = 'pity.getState upvalues:\n' .. table.concat(ups, '\n')
end
return table.concat(parts, '\n\n')
