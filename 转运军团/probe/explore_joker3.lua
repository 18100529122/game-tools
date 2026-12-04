-- 全模块扫描：含 'Joker' 字符串常量的函数（含 battlefield/stone/slot 实例）
local fu = require('jit.util')
local out = {}
local seenF, seenT = {}, {}
local function consts(f)
  local ok, info = pcall(fu.funcinfo, f)
  local found = {}
  if ok and type(info) == 'table' then
    for c = 1, (info.gcconsts or 0) do
      local s = fu.funck(f, -c)
      if type(s) == 'string' and #s < 50 then found[#found+1] = s end
    end
  end
  return found
end
local function scanFn(label, f, depth)
  if type(f) ~= 'function' or depth > 5 then return end
  local key = tostring(f)
  if seenF[key] then return end
  seenF[key] = true
  local cs = consts(f)
  for _, c in ipairs(cs) do
    if c:find('Joker') then
      out[#out+1] = '== ' .. label .. '  [' .. table.concat(cs, '|') .. ']'
      break
    end
  end
  for i = 1, 64 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    if type(v) == 'function' then scanFn(label .. '.' .. i, v, depth + 1)
    elseif type(v) == 'table' then scanTbl(label .. '.t' .. i, v, depth + 1) end
  end
end
function scanTbl(label, t, depth)
  if type(t) ~= 'table' or depth > 4 then return end
  local tk = tostring(t)
  if seenT[tk] then return end
  seenT[tk] = true
  local cnt = 0
  for k, v in pairs(t) do
    cnt = cnt + 1
    if cnt > 150 then return end
    if type(v) == 'function' then scanFn(label .. '(' .. tostring(k) .. ')', v, depth)
    elseif type(v) == 'table' then scanTbl(label .. '[' .. tostring(k) .. ']', v, depth + 1) end
  end
end
local bf = package.loaded['src.game.battlefield']
local cores = select(2, debug.getupvalue(bf.new, 32))
seenT = {}
scanTbl('slotInst', rawget(_G, 'slot'), 0)
seenT = {}
scanTbl('cores', cores, 0)
seenT = {}
scanTbl('stone', package.loaded['src.game.stone'], 0)
return #out == 0 and 'NO HITS' or table.concat(out, '\n')
