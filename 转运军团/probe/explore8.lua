-- 探活的老虎机实例：从 battlefield 实例 / slot 实例入手
local parts = {}
local fu = require('jit.util')
local function ser(v, depth, seen)
  seen = seen or {}
  if seen[v] then return '<cycle>' end
  local t = type(v)
  if t == 'table' then
    seen[v] = true
    local f = {}
    local keys = {}
    for k in pairs(v) do keys[#keys+1] = k end
    table.sort(keys, function(a,b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do
      local v2 = v[k]
      if depth <= 0 then
        f[#f+1] = tostring(k) .. '=' .. type(v2)
      elseif type(v2) == 'table' then
        f[#f+1] = tostring(k) .. '=' .. ser(v2, depth-1, seen)
      elseif type(v2) == 'function' then
        f[#f+1] = tostring(k) .. '=fn'
      elseif type(v2) == 'string' then
        local s = tostring(v2)
        if #s > 40 then s = s:sub(1,40) .. '..' end
        f[#f+1] = tostring(k) .. '="' .. s .. '"'
      else
        f[#f+1] = tostring(k) .. '=' .. tostring(v2)
      end
    end
    return '{' .. table.concat(f, ',') .. '}'
  elseif t == 'cdata' then
    return 'cdata:' .. tostring(fu.funcinfo and 'x' or '') .. tostring(v)
  end
  return tostring(v)
end
-- 全局里找 battlefield 实例（含 grid / spins / machine 的对象）
local bf = _G.battlefield
if bf and type(bf) == 'table' then
  local keys = {}
  for k in pairs(bf) do keys[#keys+1] = tostring(k) .. ':' .. type(bf[k]) end
  table.sort(keys)
  parts[#parts+1] = 'global battlefield keys: ' .. table.concat(keys, ', ')
end
-- 遍历 registry/globals 找含 reel/spin/grid 的对象
local found = {}
local function scan(t, path, depth)
  if depth > 2 or type(t) ~= 'table' then return end
  for k, v in pairs(t) do
    if type(v) == 'table' then
      local has = false
      for _, key in ipairs({'grid','reels','spins','spin','machine','slot','lever'}) do
        if v[key] ~= nil then has = true end
      end
      if has then found[#found+1] = path .. '.' .. tostring(k) end
      scan(v, path .. '.' .. tostring(k), depth+1)
    end
  end
end
scan(_G, '_G', 0)
parts[#parts+1] = 'spin-like objects: ' .. (#found > 0 and table.concat(found, ', ') or 'none')
-- luck 状态（进了对局应该有数据了）
local luck = package.loaded['src.game.luck']
local ok, st = pcall(luck.pity.getState)
parts[#parts+1] = 'pity state: ' .. tostring(st)
ok, st = pcall(luck.hidden.getState)
local f = {}
for k, v in pairs(st) do
  if type(v) ~= 'table' then f[#f+1] = tostring(k) .. '=' .. tostring(v) end
end
parts[#parts+1] = 'hidden state: {' .. table.concat(f, ',') .. '}'
return table.concat(parts, '\n\n')
