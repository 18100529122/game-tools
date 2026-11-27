-- 观察层：对比 onWin 次数 vs 真实单位生成次数（品级函数调用数）
local parts = {}
local state = rawget(_G, '__sbSlotMod_v1')
assert(state, 'slotmod not applied')
local m = rawget(_G, 'slot')
local obs = rawget(_G, '__sbObs2')
if not obs then
  obs = {winEvents = 0, rollCalls = 0, ends = 0, log = {}}
  rawset(_G, '__sbObs2', obs)
  -- 1) 包一层当前品级 wrapper（统计真实单位生成）
  for _, t in ipairs(state.targets) do
    local _, cur = debug.getupvalue(t.fn, t.index)
    if not obs.origWrapper then obs.origWrapper = cur end
  end
  local newWrapper = function(override)
    obs.rollCalls = obs.rollCalls + 1
    obs.log[#obs.log+1] = 'ROLL#' .. obs.rollCalls
    return obs.origWrapper(override)
  end
  for _, t in ipairs(state.targets) do debug.setupvalue(t.fn, t.index, newWrapper) end
  -- 2) 包一层机器三个生命周期字段（当前值是 slotmod 的包装器）
  obs.oStart, obs.oEnd, obs.oWin = m.startSpin, m.onSpinEnd, m.onWin
  m.startSpin = function(...)
    obs.log[#obs.log+1] = 'SPIN-' .. (m.forceWinOnce and 'F' or '-')
    return obs.oStart(...)
  end
  m.onSpinEnd = function(...)
    obs.ends = obs.ends + 1
    local won = m.result and m.result.won
    local lines = m.result and m.result.winningLines and #m.result.winningLines or -1
    obs.log[#obs.log+1] = 'END(won=' .. tostring(won) .. ',lines=' .. tostring(lines) .. ')'
    return obs.oEnd(...)
  end
  m.onWin = function(...)
    obs.winEvents = obs.winEvents + 1
    obs.log[#obs.log+1] = 'ONEVENT#' .. obs.winEvents
    return obs.oWin(...)
  end
end
parts[#parts+1] = '观察层已装/累计: onWin=' .. obs.winEvents .. ' rollCalls=' .. obs.rollCalls .. ' ends=' .. obs.ends
parts[#parts+1] = 'slotmod计数: 已转=' .. tostring(state.spins) .. ' 出单位=' .. tostring(state.wins) .. ' 连空=' .. tostring(state.lossStreak) .. ' 已强制=' .. tostring(state.forced)
if #obs.log > 0 then parts[#parts+1] = '最近事件: ' .. table.concat(obs.log, ' ; ') end
return table.concat(parts, '\n')
