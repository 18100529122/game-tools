-- 对照实验：直接置 forceWinOnce + 调用原生 SbPityForce，验证强制机制
local parts = {}
local m = rawget(_G, 'slot')
local luck = package.loaded['src.game.luck']
-- 1. 置强制标志
m.forceWinOnce = true
parts[#parts+1] = 'forceWinOnce = true (set)'
-- 2. 调用原生 pity 函数
local ok, fnTable = debug.getupvalue(luck.pity.shouldForceSpin, 2)
if type(fnTable) == 'table' then
  local names = {}
  for k, v in pairs(fnTable) do names[#names+1] = tostring(k) end
  parts[#parts+1] = 'native pity fns: ' .. table.concat(names, ',')
  if fnTable.SbPityEligible then
    local ok2, r = pcall(fnTable.SbPityEligible)
    parts[#parts+1] = 'SbPityEligible() = ' .. tostring(ok2) .. ' ' .. tostring(r)
  end
  if fnTable.SbPityForce then
    local ok3, r2 = pcall(fnTable.SbPityForce)
    parts[#parts+1] = 'SbPityForce() = ' .. tostring(ok3) .. ' ' .. tostring(r2)
  end
end
-- 3. 强制状态（battlefield 层）
local bf = rawget(_G, 'battlefield')
if type(bf) == 'table' then
  parts[#parts+1] = 'comebackPending=' .. tostring(bf._comebackGuaranteedSpinPending) .. ' comebackUsed=' .. tostring(bf._comebackGuaranteedSpinUsed)
  parts[#parts+1] = 'wave1Armed=' .. tostring(m._wave1GuaranteeArmed)
end
return table.concat(parts, '\n')
