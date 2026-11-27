-- 深挖 src.game.slot
local function dump(t, name, depth)
  local out = {}
  name = name or tostring(t)
  out[#out+1] = '== ' .. name .. ' =='
  if type(t) ~= 'table' then return 'not a table: ' .. type(t) end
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
      local n = 0
      for _ in pairs(v) do n = n + 1 end
      desc = 'table(' .. n .. ')' .. (depth and depth > 0 and ' -> ' .. dump(v, tostring(k), depth-1) or '')
    elseif type(v) == 'string' then
      desc = 'str "' .. tostring(v) .. '"'
    else
      desc = type(v) .. ' ' .. tostring(v)
    end
    out[#out+1] = tostring(k) .. ' = ' .. desc
  end
  return table.concat(out, '\n')
end
local slot = package.loaded['src.game.slot']
return dump(slot, 'src.game.slot', 1)
