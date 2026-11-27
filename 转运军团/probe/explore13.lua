local parts = {}
-- 1. 语言模块：找单位名称
local lang = package.loaded['src.data.language']
if lang and type(lang) == 'table' then
  local function findIn(t, path, depth, out)
    if depth <= 0 or type(t) ~= 'table' then return end
    for k, v in pairs(t) do
      local ks = tostring(k)
      if type(v) == 'string' and (#ks <= 4) and ks:match('^[A-DH-MW]$') then
        out[#out+1] = path .. '.' .. ks .. ' = "' .. v .. '"'
      elseif type(v) == 'table' and (ks:lower():find('unit') or ks:lower():find('name') or ks:lower():find('sym') or ks:lower():find('lang')) then
        findIn(v, path .. '.' .. ks, depth-1, out)
      end
    end
  end
  local out = {}
  for k, v in pairs(lang) do
    if type(v) == 'table' then findIn(v, tostring(k), 3, out) end
  end
  parts[#parts+1] = 'lang hits:\n' .. (#out > 0 and table.concat(out, '\n') or '(none)')
else
  parts[#parts+1] = 'no language module'
end
-- 2. faction 模块的单位定义
local fac = package.loaded['src.data.faction']
if type(fac) == 'table' then
  local keys = {}
  for k in pairs(fac) do keys[#keys+1] = tostring(k) .. ':' .. type(fac[k]) end
  table.sort(keys)
  parts[#parts+1] = 'faction keys: ' .. table.concat(keys, ', ')
end
-- 3. battlefield.rosterSymbols（活实例里的符号表）
local bf = rawget(_G, 'battlefield')
if type(bf) == 'table' and type(bf.rosterSymbols) == 'table' then
  local f = {}
  for k, v in pairs(bf.rosterSymbols) do
    if type(v) ~= 'table' and type(v) ~= 'function' then f[#f+1] = tostring(k) .. '=' .. tostring(v)
    elseif type(v) == 'table' then
      local f2 = {}
      for k2, v2 in pairs(v) do if type(v2) ~= 'table' and type(v2) ~= 'function' then f2[#f2+1] = tostring(k2) .. '=' .. tostring(v2) end end
      f[#f+1] = tostring(k) .. '={' .. table.concat(f2, ',') .. '}'
    end
  end
  parts[#parts+1] = 'rosterSymbols: ' .. table.concat(f, ', ')
end
-- 4. slot.buildResultGrid 的符号表 upvalue（之前见过 {W,A,S,M,H,D}）
local slotmod = package.loaded['src.game.slot']
if slotmod and slotmod.new then
  for i = 1, 30 do
    local n, v = debug.getupvalue(slotmod.new, i)
    if not n then break end
    if type(v) == 'table' then
      local f = {}
      for k2, v2 in pairs(v) do if type(v2) ~= 'table' and type(v2) ~= 'function' then f[#f2+1] = tostring(k2) .. '=' .. tostring(v2) end end
      if #f > 0 then parts[#parts+1] = 'slot.new upv#' .. i .. ' (' .. tostring(n) .. '): {' .. table.concat(f, ',') .. '}' end
    end
  end
end
return table.concat(parts, '\n\n')
