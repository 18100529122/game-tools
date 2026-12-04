-- 观察器 v6：追踪 _coreSpinMods 表地址变化 + prepareSpin 调用
local bf = package.loaded['src.game.battlefield']
local cores = select(2, debug.getupvalue(bf.new, 32))
local m = rawget(_G, 'slot')
local obs = rawget(_G, '__sbJokerObs6')
if not obs then
  obs = { log = {}, n = 0 }
  rawset(_G, '__sbJokerObs6', obs)
  local ops = cores.prepareSpin
  obs.ops = ops
  cores.prepareSpin = function(...)
    local before = m._coreSpinMods
    local r1, r2, r3 = ops(...)
    local after = m._coreSpinMods
    obs.log[#obs.log+1] = 'PREP: before=' .. tostring(before) .. ' after=' .. tostring(after) .. ' ret=' .. type(r1) .. ':' .. tostring(r1)
    if type(after) == 'table' then
      local fj = after.forceJokerCells
      obs.log[#obs.log+1] = '  after.FJ=' .. (type(fj) == 'table' and ('tbl#' .. #fj .. '@' .. tostring(fj)) or tostring(fj)) .. ' chance=' .. tostring(after.jokerChance)
    end
    if type(r1) == 'table' and r1 ~= after then
      local fj = r1.forceJokerCells
      obs.log[#obs.log+1] = '  ret.FJ=' .. (type(fj) == 'table' and ('tbl#' .. #fj) or tostring(fj))
    end
    return r1, r2, r3
  end
  local function addr(t) return t == nil and 'nil' or tostring(t):match('0x%x+') end
  local opre = m.onPreRevealOutcome
  obs.opre = opre
  m.onPreRevealOutcome = function(...)
    obs.n = obs.n + 1
    obs.log[#obs.log+1] = 'PRE#' .. obs.n .. ' mods=' .. addr(m._coreSpinMods)
    return opre(...)
  end
  local oe = m.onSpinEnd
  obs.oe = oe
  m.onSpinEnd = function(...)
    obs.log[#obs.log+1] = 'END#' .. (obs.n) .. ' mods=' .. addr(m._coreSpinMods)
    return oe(...)
  end
end
local out = {}
out[#out+1] = '累计=' .. obs.n .. ' log=' .. #obs.log
for i = math.max(1, #obs.log - 25), #obs.log do out[#out+1] = obs.log[i] end
return table.concat(out, '\n')
