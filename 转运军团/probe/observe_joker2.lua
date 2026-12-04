-- 观察器 v2：记录 getProtectedSpinCells 读取时的强制格内容 + 每转结束的格面
local m = rawget(_G, 'slot')
local obs = rawget(_G, '__sbJokerObs2')
if not obs then
  obs = { log = {}, n = 0 }
  rawset(_G, '__sbJokerObs2', obs)
  local og = m.getProtectedSpinCells
  obs.og = og
  m.getProtectedSpinCells = function(...)
    local t = m._coreSpinMods
    local desc = 'none'
    if type(t) == 'table' then
      local fj = t.forceJokerCells
      if type(fj) == 'table' then
        local a = {}
        for i, v in ipairs(fj) do
          if type(v) == 'table' then a[#a+1] = v.row .. ',' .. v.col else a[#a+1] = tostring(v) end
        end
        desc = 'FJ(' .. #fj .. ')[' .. table.concat(a, ' ') .. '] chance=' .. tostring(t.jokerChance)
      else
        desc = 'FJ=nil chance=' .. tostring(t.jokerChance)
      end
    end
    obs.log[#obs.log+1] = 'GETPROT: ' .. desc
    return og(...)
  end
  local oe = m.onSpinEnd
  obs.oe = oe
  m.onSpinEnd = function(...)
    obs.n = obs.n + 1
    local g = m.grid
    local desc = 'nil'
    if type(g) == 'table' then
      local rows = {}
      for ri = 1, 3 do
        local row = g[ri]
        if type(row) == 'table' then
          local cells = {}
          for ci = 1, 3 do cells[#cells+1] = tostring(row[ci]) end
          rows[#rows+1] = table.concat(cells, ' ')
        end
      end
      desc = table.concat(rows, ' | ')
    end
    obs.log[#obs.log+1] = 'SPINEND#' .. obs.n .. ' grid: ' .. desc .. ' won=' .. tostring(m.result and m.result.won)
    return oe(...)
  end
end
local parts = {}
parts[#parts+1] = '观察已装/累计 spins=' .. obs.n .. ' log=' .. #obs.log
for i = math.max(1, #obs.log - 30), #obs.log do parts[#parts+1] = obs.log[i] end
return table.concat(parts, '\n')
