local parts = {}
local ok, err
-- 1. pity.getState
local luck = package.loaded['src.game.luck']
ok, err = pcall(function()
  local st = luck.pity.getState()
  local function ser(v, depth)
    if type(v) == 'table' then
      local f = {}
      for k2, v2 in pairs(v) do
        if type(v2) == 'table' then
          local f2 = {}
          for k3, v3 in pairs(v2) do f2[#f2+1] = tostring(k3) .. '=' .. tostring(v3) end
          f[#f+1] = tostring(k2) .. '={' .. table.concat(f2, ',') .. '}'
        else
          f[#f+1] = tostring(k2) .. '=' .. tostring(v2)
        end
      end
      return '{' .. table.concat(f, ',') .. '}'
    end
    return tostring(v)
  end
  parts[#parts+1] = 'pity.getState() = ' .. ser(st)
  -- 2. shouldForceSpin 的几种调用方式
  local attempts = {}
  local function try(name, fn)
    local ok2, r1, r2, r3 = pcall(fn)
    attempts[#attempts+1] = name .. ' -> ' .. tostring(ok2) .. ' ' .. tostring(r1) .. (r2 ~= nil and (' | ' .. tostring(r2)) or '')
  end
  try('shouldForceSpin()', function() return luck.pity.shouldForceSpin() end)
  try('shouldForceSpin(st)', function() return luck.pity.shouldForceSpin(st) end)
  try('shouldForceSpin(nil)', function() return luck.pity.shouldForceSpin(nil) end)
  parts[#parts+1] = 'shouldForceSpin attempts:\n' .. table.concat(attempts, '\n')
end)
if not ok then parts[#parts+1] = 'pity probe error: ' .. tostring(err) end
-- 3. battlefield 模块 + spawn upvalues
local bf = package.loaded['src.game.battlefield']
local keys = {}
for k in pairs(bf) do keys[#keys+1] = tostring(k) end
table.sort(keys)
parts[#parts+1] = 'battlefield module keys: ' .. table.concat(keys, ', ')
if bf.spawn then
  local ups = {}
  for i = 1, 30 do
    local n, v = debug.getupvalue(bf.spawn, i)
    if not n then break end
    ups[#ups+1] = i .. ':' .. n .. '(' .. type(v) .. ')'
  end
  parts[#parts+1] = 'spawn upvalues: ' .. table.concat(ups, ', ')
end
-- 4. slot.new upvalues（老虎机的组成函数）
local slotmod = package.loaded['src.game.slot']
if slotmod and slotmod.new then
  local ups = {}
  for i = 1, 30 do
    local n, v = debug.getupvalue(slotmod.new, i)
    if not n then break end
    if type(v) == 'function' then
      local inner = {}
      for j = 1, 30 do
        local n2, v2 = debug.getupvalue(v, j)
        if not n2 then break end
        inner[#inner+1] = n2 .. '(' .. type(v2) .. ')'
      end
      ups[#ups+1] = i .. ':' .. n .. '=fn{' .. table.concat(inner, ',') .. '}'
    else
      ups[#ups+1] = i .. ':' .. n .. '(' .. type(v) .. ')'
    end
  end
  parts[#parts+1] = 'slot.new upvalues:\n' .. table.concat(ups, '\n')
end
-- 5. luck.hidden 状态
ok, err = pcall(function()
  local st = luck.hidden.getState()
  local f = {}
  for k2, v2 in pairs(st) do
    if type(v2) == 'table' then
      local f2 = {}
      for k3, v3 in pairs(v2) do f2[#f2+1] = tostring(k3) .. '=' .. tostring(v3) end
      f[#f+1] = tostring(k2) .. '={' .. table.concat(f2, ',') .. '}'
    else
      f[#f+1] = tostring(k2) .. '=' .. tostring(v2)
    end
  end
  parts[#parts+1] = 'hidden.getState() = {' .. table.concat(f, ',') .. '}'
end)
if not ok then parts[#parts+1] = 'hidden probe error: ' .. tostring(err) end
return table.concat(parts, '\n\n')
