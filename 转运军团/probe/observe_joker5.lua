-- 观察器 v5：包装 onPreRevealOutcome，记录 _coreSpinMods 快照与格面前后
local m = rawget(_G, 'slot')
local obs = rawget(_G, '__sbJokerObs5')
if not obs then
  obs = { log = {}, n = 0 }
  rawset(_G, '__sbJokerObs5', obs)
  local function modsDesc()
    local t = m._coreSpinMods
    if type(t) ~= 'table' then return 'mods=nil' end
    local fj = t.forceJokerCells
    local a = {}
    if type(fj) == 'table' then
      for i, v in ipairs(fj) do
        if type(v) == 'table' then a[#a+1] = tostring(v.row) .. ',' .. tostring(v.col) else a[#a+1] = tostring(v) end
      end
    end
    local fc = t.forceJokerCell
    local fcd = 'nil'
    if type(fc) == 'table' then
      local p = {}
      for k, v in pairs(fc) do p[#p+1] = tostring(k) .. '=' .. tostring(v):sub(1, 12) end
      fcd = '{' .. table.concat(p, ',') .. '}'
    else
      fcd = tostring(fc)
    end
    return 'chance=' .. tostring(t.jokerChance) .. ' FJs(' .. (type(fj) == 'table' and #fj or -1) .. ')[' .. table.concat(a, ' ') .. '] FJ=' .. fcd
  end
  local function gridDesc()
    local g = m.grid
    if type(g) ~= 'table' then return 'nil' end
    local rows = {}
    for ri = 1, 3 do
      local row = g[ri]
      if type(row) == 'table' then
        local cells = {}
        for ci = 1, 3 do cells[#cells+1] = tostring(row[ci]) end
        rows[#rows+1] = table.concat(cells, ',')
      end
    end
    return table.concat(rows, ' | ')
  end
  local opre = m.onPreRevealOutcome
  obs.opre = opre
  m.onPreRevealOutcome = function(...)
    obs.n = obs.n + 1
    local mark = #obs.log + 1
    obs.log[#obs.log+1] = 'P'
    local g0 = gridDesc()
    local md0 = modsDesc()
    local r1, r2 = opre(...)
    obs.log[mark] = 'PRE#' .. obs.n .. ' IN ' .. md0 .. ' | before: ' .. g0 .. ' | after: ' .. gridDesc() .. ' ret=' .. tostring(r1)
    return r1, r2
  end
end
local out = {}
out[#out+1] = '累计=' .. obs.n .. ' log=' .. #obs.log
for i = math.max(1, #obs.log - 12), #obs.log do out[#out+1] = obs.log[i] end
return table.concat(out, '\n')
