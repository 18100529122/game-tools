local parts = {}
local bf = _G.battlefield
if bf and type(bf) == 'table' then
  local keys = {}
  for k in pairs(bf) do keys[#keys+1] = tostring(k) .. ':' .. type(bf[k]) end
  table.sort(keys)
  parts[#parts+1] = 'global battlefield keys: ' .. table.concat(keys, ', ')
end
local found = {}
local function scan(t, path, depth)
  if depth > 2 or type(t) ~= 'table' then return end
  local ok = pcall(function()
    for k, v in pairs(t) do
      if type(v) == 'table' then
        local has = false
        for _, key in ipairs({'grid','reels','spins','spin','machine','slot','lever'}) do
          if rawget(v, key) ~= nil then has = true end
        end
        if has then found[#found+1] = path .. '.' .. tostring(k) end
        scan(v, path .. '.' .. tostring(k), depth+1)
      end
    end
  end)
end
scan(_G, '_G', 0)
parts[#parts+1] = 'spin-like objects: ' .. (#found > 0 and table.concat(found, ', ') or 'none')
local luck = package.loaded['src.game.luck']
local ok, st = pcall(luck.pity.getState)
parts[#parts+1] = 'pity state: ' .. tostring(ok) .. ' ' .. tostring(st)
ok, st = pcall(luck.hidden.getState)
if ok then
  local f = {}
  for k, v in pairs(st) do
    if type(v) ~= 'table' then f[#f+1] = tostring(k) .. '=' .. tostring(v) end
  end
  parts[#parts+1] = 'hidden state: {' .. table.concat(f, ',') .. '}'
else
  parts[#parts+1] = 'hidden err: ' .. tostring(st)
end
return table.concat(parts, '\n\n')
