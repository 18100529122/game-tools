local function dump(t, name, depth, maxstr)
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
      local n = 0
      for _ in pairs(v) do n = n + 1 end
      desc = 'table(' .. n .. ')'
      if depth and depth > 0 then
        local ok, inner = pcall(dump, v, tostring(k), depth-1)
        if ok then desc = desc .. '\n' .. inner end
      end
    elseif type(v) == 'string' then
      local s = tostring(v)
      if #s > (maxstr or 60) then s = s:sub(1, maxstr or 60) .. '...' end
      desc = 'str "' .. s .. '"'
    else
      desc = type(v) .. ' ' .. tostring(v)
    end
    out[#out+1] = tostring(k) .. ' = ' .. desc
  end
  return table.concat(out, '\n')
end
local C = package.loaded['src.data.constants']
local parts = {}
parts[#parts+1] = dump(C.unitGrades, 'unitGrades', 2)
parts[#parts+1] = dump(C, 'constants', 0)
-- 全局 battlefield 存在吗
parts[#parts+1] = 'global battlefield: ' .. type(_G.battlefield)
-- 搜索 hero 关键字
local heroHits = {}
for k, v in pairs(C) do
  if type(k) == 'string' and k:lower():find('hero') then heroHits[#heroHits+1] = 'constants.' .. k end
end
parts[#parts+1] = 'hero keys in constants: ' .. table.concat(heroHits, ', ')
return table.concat(parts, '\n\n')
