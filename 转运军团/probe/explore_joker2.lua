-- slot.new 闭包树：列出含 Joker 常量的函数及其 upvalue 结构
local slotMod = package.loaded['src.game.slot']
local fu = require('jit.util')
local out = {}
local seenF = {}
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
local function dumpUps(f, indent)
  for i = 1, 64 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    local d = type(v)
    if d == 'function' then
      out[#out+1] = indent .. 'upv#' .. i .. ' ' .. n .. ' = fn consts[' .. table.concat(consts(v), '|') .. ']'
    elseif d == 'table' then
      local cnt = 0
      local a = {}
      for kk, vv in pairs(v) do cnt = cnt + 1; if cnt <= 8 then a[#a+1] = tostring(kk) .. ':' .. type(vv) end end
      out[#out+1] = indent .. 'upv#' .. i .. ' ' .. n .. ' = tbl(' .. cnt .. '){' .. table.concat(a, ',') .. '}'
    else
      out[#out+1] = indent .. 'upv#' .. i .. ' ' .. n .. ' = ' .. d .. ' ' .. tostring(v):sub(1, 40)
    end
  end
end
local function scanFn(label, f, depth)
  if type(f) ~= 'function' or depth > 6 then return end
  local key = tostring(f)
  if seenF[key] then return end
  seenF[key] = true
  local cs = consts(f)
  for _, c in ipairs(cs) do
    if c:find('Joker') or c == 'Joker' then
      out[#out+1] = '== ' .. label .. ' consts[' .. table.concat(cs, '|') .. ']'
      dumpUps(f, '   ')
      break
    end
  end
  for i = 1, 64 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    if type(v) == 'function' then scanFn(label .. '.' .. i, v, depth + 1) end
  end
end
scanFn('slot.new', slotMod.new, 0)
return #out == 0 and 'NO HITS' or table.concat(out, '\n')
