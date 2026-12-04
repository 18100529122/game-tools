-- 查看老虎机实例的 _coreSpinMods（最近一次转动的核心修正参数）
local m = rawget(_G, 'slot')
local out = {}
local function dump(t, name, depth)
  if type(t) ~= 'table' or depth > 2 then return end
  local a = {}
  for k, v in pairs(t) do
    local d = type(v)
    if d == 'table' then
      local cnt = 0
      local b = {}
      for kk, vv in pairs(v) do cnt = cnt + 1; if cnt <= 10 then b[#b+1] = tostring(kk) .. '=' .. tostring(vv):sub(1, 30) end end
      a[#a+1] = tostring(k) .. '=tbl(' .. cnt .. '){' .. table.concat(b, ',') .. '}'
      dump(v, name .. '.' .. tostring(k), depth + 1)
    else
      a[#a+1] = tostring(k) .. '=' .. tostring(v):sub(1, 50)
    end
  end
  table.sort(a)
  out[#out+1] = name .. ':\n  ' .. table.concat(a, '\n  ')
end
dump(m._coreSpinMods, '_coreSpinMods', 0)
if not m._coreSpinMods then
  -- 也许字段在别处，扫描实例表中含 jokerChance 键的表
  for k, v in pairs(m) do
    if type(v) == 'table' and v.jokerChance ~= nil then
      out[#out+1] = 'found jokerChance in field ' .. tostring(k)
    end
  end
end
return table.concat(out, '\n')
