-- 棋盘尺寸 + forceJokerCell 使用格式调查
local m = rawget(_G, 'slot')
local out = {}
if type(m.grid) == 'table' then
  for ri, row in pairs(m.grid) do
    if type(row) == 'table' then
      local cells = {}
      local n = 0
      for ci, cell in pairs(row) do
        n = n + 1
        if n <= 12 then cells[#cells+1] = tostring(ci) .. '=' .. tostring(cell) end
      end
      out[#out+1] = 'grid[' .. tostring(ri) .. '] (' .. n .. '): ' .. table.concat(cells, ' ')
    end
  end
end
-- getProtectedSpinCells 的常量提示 forceJokerCells 元素含 row/col
-- 看看 stone 或 cores 里怎么填充 forceJokerCells：扫含 forceJokerCell 的函数的 upvalue/常量
local bf = package.loaded['src.game.battlefield']
local cores = select(2, debug.getupvalue(bf.new, 32))
local fu = require('jit.util')
local seenF, seenT = {}, {}
local function consts(f)
  local ok, info = pcall(fu.funcinfo, f)
  local found = {}
  if ok and type(info) == 'table' then
    for c = 1, (info.gcconsts or 0) do
      local s = fu.funck(f, -c)
      if type(s) == 'string' and #s < 30 then found[#found+1] = s end
    end
  end
  return found
end
local function scanFn(label, f, depth)
  if type(f) ~= 'function' or depth > 4 then return end
  local key = tostring(f)
  if seenF[key] then return end
  seenF[key] = true
  local cs = consts(f)
  for _, c in ipairs(cs) do
    if c == 'forceJokerCell' or c == 'forceJokerCells' then
      out[#out+1] = '== ' .. label .. '  [' .. table.concat(cs, '|') .. ']'
      for i = 1, 40 do
        local n, v = debug.getupvalue(f, i)
        if not n then break end
        out[#out+1] = '   upv#' .. i .. ' ' .. n .. '=' .. type(v)
      end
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
  if type(t) ~= 'table' or depth > 3 then return end
  local tk = tostring(t)
  if seenT[tk] then return end
  seenT[tk] = true
  local cnt = 0
  for k, v in pairs(t) do
    cnt = cnt + 1
    if cnt > 200 then return end
    if type(v) == 'function' then scanFn(label .. '(' .. tostring(k) .. ')', v, depth)
    elseif type(v) == 'table' then scanTbl(label .. '[' .. tostring(k) .. ']', v, depth + 1) end
  end
end
seenT = {}
scanTbl('cores.prepareSpin', cores.prepareSpin, 0)
return table.concat(out, '\n')
