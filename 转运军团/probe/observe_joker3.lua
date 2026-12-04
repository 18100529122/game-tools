-- 观察器 v3：在 onSpinEnd 记录完整 result（含 winningLines 每条线的格子与符号）
local m = rawget(_G, 'slot')
local obs = rawget(_G, '__sbJokerObs3')
if not obs then
  obs = { log = {}, n = 0 }
  rawset(_G, '__sbJokerObs3', obs)
  local oe = m.onSpinEnd
  obs.oe = oe
  m.onSpinEnd = function(...)
    obs.n = obs.n + 1
    local desc = ''
    local r = m.result
    if type(r) == 'table' then
      desc = 'won=' .. tostring(r.won)
      local wl = r.winningLines
      if type(wl) == 'table' then
        for i, line in ipairs(wl) do
          if type(line) == 'table' then
            local parts = {}
            for k, v in pairs(line) do
              if type(v) ~= 'table' and type(v) ~= 'function' then parts[#parts+1] = tostring(k) .. '=' .. tostring(v):sub(1, 20) end
            end
            desc = desc .. ' L' .. i .. '{' .. table.concat(parts, ',') .. '}'
          end
        end
      end
    end
    local g = m.grid
    if type(g) == 'table' then
      for ri = 1, 3 do
        local row = g[ri]
        if type(row) == 'table' then
          local cells = {}
          for ci = 1, 3 do cells[#cells+1] = tostring(row[ci]) end
          desc = desc .. ' |r' .. ri .. ':' .. table.concat(cells, ',')
        end
      end
    end
    obs.log[#obs.log+1] = 'SPIN#' .. obs.n .. ' ' .. desc
    return oe(...)
  end
end
local parts = {}
parts[#parts+1] = '累计=' .. obs.n
for i = math.max(1, #obs.log - 12), #obs.log do parts[#parts+1] = obs.log[i] end
return table.concat(parts, '\n')
