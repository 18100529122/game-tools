-- 找出 upvalue 引用 constants.slot / symbolWeights 的函数
local C = package.loaded['src.data.constants']
local slotConst = C.slot
local sw = slotConst.symbolWeights
local fu = require('jit.util')
local seen = {}
local hits = {}
local function scanFn(label, f, depth)
  if type(f) ~= 'function' or depth > 3 then return end
  local key = tostring(f)
  if seen[key] then return end
  seen[key] = true
  for i = 1, 64 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    if v == sw then
      hits[#hits+1] = label .. ' upv#' .. i .. ' name=' .. n .. ' -> symbolWeights'
    elseif v == slotConst then
      local ok, info = pcall(fu.funcinfo, f)
      local found = {}
      if ok and type(info) == 'table' then
        for c = 1, (info.gcconsts or 0) do
          local s = fu.funck(f, -c)
          if type(s) == 'string' and #s < 24 then found[#found+1] = s end
        end
      end
      hits[#hits+1] = label .. ' upv#' .. i .. ' name=' .. n .. ' -> constants.slot consts: ' .. table.concat(found, '|')
    end
    if type(v) == 'function' then scanFn(label .. '.upv[' .. i .. ':' .. n .. ']', v, depth + 1) end
  end
end
local mods = {}
for k in pairs(package.loaded) do
  if k:sub(1,4) == 'src.' then mods[#mods+1] = k end
end
table.sort(mods)
for _, mk in ipairs(mods) do
  local m = package.loaded[mk]
  if type(m) == 'table' then
    for fn, v in pairs(m) do
      if type(v) == 'function' then scanFn(mk .. '.' .. tostring(fn), v, 0) end
    end
  end
end
return #hits == 0 and 'NO HITS' or table.concat(hits, '\n')
