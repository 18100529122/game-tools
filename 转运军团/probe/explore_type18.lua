-- slot.new 闭包树：找 upvalue 名为 symbolWeights 的函数并测试
local out = {}
local seenF = {}
local function test(f, w)
  local rng = love.math.getRandomState()
  local ok, x, y, z = pcall(f, w)
  pcall(love.math.setRandomState, rng)
  if ok then return tostring(x) .. '|' .. tostring(y) .. '|' .. tostring(z) end
  return 'ERR:' .. tostring(x):sub(1, 80)
end
local function dumpW(t)
  local a = {}
  for k, v in pairs(t) do a[#a+1] = tostring(k) .. '=' .. tostring(v) end
  table.sort(a)
  return '{' .. table.concat(a, ',') .. '} @' .. tostring(t)
end
local function scanFn(label, f, depth)
  if type(f) ~= 'function' or depth > 6 then return end
  local key = tostring(f)
  if seenF[key] then return end
  seenF[key] = true
  for i = 1, 64 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    local tv = type(v)
    if tv == 'table' and n == 'symbolWeights' then
      out[#out+1] = label .. ' upv#' .. i .. ' symbolWeights = ' .. dumpW(v)
    elseif tv == 'table' and (n == '_baseSymbolWeights' or n == 'weights') then
      out[#out+1] = label .. ' upv#' .. i .. ' ' .. n .. ' = ' .. dumpW(v)
    elseif tv == 'function' then
      scanFn(label .. '.' .. i .. ':' .. n, v, depth + 1)
    end
  end
end
local slotMod = package.loaded['src.game.slot']
scanFn('slot.new', slotMod.new, 0)
-- 也扫 offerTbl.prepareSpin
local bf = package.loaded['src.game.battlefield']
local cores = select(2, debug.getupvalue(bf.new, 32))
if type(cores) == 'table' and type(cores.prepareSpin) == 'function' then
  seenF = {}
  scanFn('cores.prepareSpin', cores.prepareSpin, 0)
  scanFn('cores.baseSymbolWeights', cores.baseSymbolWeights, 0)
  scanFn('cores.finishSpinModifiers', cores.finishSpinModifiers, 0)
  scanFn('cores.offer', cores.offer, 0)
end
return #out == 0 and 'NO HITS' or table.concat(out, '\n')
