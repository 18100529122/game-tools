-- 读取当前格面 + _coreSpinMods 状态
local m = rawget(_G, 'slot')
local out = {}
if type(m.grid) == 'table' then
  for ri, row in pairs(m.grid) do
    if type(row) == 'table' then
      local cells = {}
      for ci, cell in pairs(row) do cells[#cells+1] = tostring(ci) .. '=' .. tostring(cell) end
      out[#out+1] = 'grid[' .. tostring(ri) .. ']: ' .. table.concat(cells, ' ')
    end
  end
end
local t = m._coreSpinMods
if type(t) == 'table' then
  local fj = t.forceJokerCells
  if type(fj) == 'table' then
    local a = {}
    for i, v in ipairs(fj) do
      if type(v) == 'table' then a[#a+1] = '{row=' .. tostring(v.row) .. ',col=' .. tostring(v.col) .. '}' else a[#a+1] = tostring(v) end
    end
    out[#out+1] = 'forceJokerCells(' .. #fj .. '): ' .. table.concat(a, ' ')
  else
    out[#out+1] = 'forceJokerCells: ' .. type(fj)
  end
  out[#out+1] = 'jokerChance=' .. tostring(t.jokerChance) .. ' forceJokerCell=' .. tostring(t.forceJokerCell)
end
local st = rawget(_G, '__sbSlotMod_v1')
if st then out[#out+1] = 'mod: spins=' .. tostring(st.spins) .. ' wins=' .. tostring(st.wins) end
return table.concat(out, '\n')
