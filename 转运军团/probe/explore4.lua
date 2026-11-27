local function dump(t, name, depth)
  local out = {}
  out[#out+1] = '== ' .. name .. ' =='
  if type(t) ~= 'table' then return name .. ' is ' .. type(t) end
  local keys = {}
  for k in pairs(t) do keys[#keys+1] = k end
  table.sort(keys, function(a,b) return tostring(a) < tostring(b) end)
  for _, k in ipairs(keys) do
    local v = t[k]
    local desc
    if type(v) == 'function' then
      local ups = {}
      for i = 1, 30 do
        local n, val = debug.getupvalue(v, i)
        if not n then break end
        if type(val) == 'function' or type(val) == 'table' then n = n .. ':' .. type(val) end
        ups[#ups+1] = n
      end
      desc = 'fn(' .. table.concat(ups, ',') .. ')'
    elseif type(v) == 'table' then
      desc = 'table(' .. #k .. ')' 
      if depth and depth > 0 then
        local ok, inner = pcall(dump, v, tostring(k), depth-1)
        if ok then desc = 'table ->\n' .. inner end
      end
    elseif type(v) == 'string' then
      desc = 'str "' .. tostring(v) .. '"'
    else
      desc = type(v) .. ' ' .. tostring(v)
    end
    out[#out+1] = tostring(k) .. ' = ' .. desc
  end
  return table.concat(out, '\n')
end
local C = package.loaded['src.data.constants']
local parts = {}
parts[#parts+1] = dump(C.slot, 'constants.slot', 3)
parts[#parts+1] = dump(C.hiddenLuck, 'constants.hiddenLuck', 2)
local luck = package.loaded['src.game.luck']
parts[#parts+1] = dump(luck, 'src.game.luck', 1)
return table.concat(parts, '\n\n')
