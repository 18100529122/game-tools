-- 包装 cores.onVisibleSpinLoss：记录入参、随机数调用、格面前后变化
local bf = package.loaded['src.game.battlefield']
local cores = select(2, debug.getupvalue(bf.new, 32))
local m = rawget(_G, 'slot')
local obs = rawget(_G, '__sbJokerObs4')
if not obs then
  obs = { log = {}, n = 0 }
  rawset(_G, '__sbJokerObs4', obs)
  local orand = love.math.random
  love.math.random = function(a, b)
    local r1, r2 = orand(a, b)
    obs.log[#obs.log+1] = '  RAND(' .. tostring(a) .. ',' .. tostring(b) .. ')->' .. tostring(r1)
    return r1, r2
  end
  local function gridDesc()
    local g = m.grid
    if type(g) ~= 'table' then return 'nil' end
    local rows = {}
    for ri = 1, 3 do
      local row = g[ri]
      if type(row) == 'table' then
        local cells = {}
        for ci = 1, 3 do cells[#cells+1] = tostring(row[ci]) end
        rows[#rows+1] = table.concat(cells, ',')
      end
    end
    return table.concat(rows, ' | ')
  end
  local ovl = cores.onVisibleSpinLoss
  obs.ovl = ovl
  cores.onVisibleSpinLoss = function(...)
    obs.n = obs.n + 1
    local args = {}
    for i = 1, select('#', ...) do
      local v = select(i, ...)
      local d = type(v)
      if d == 'table' then
        local parts = {}
        for k, vv in pairs(v) do
          if type(vv) ~= 'table' and type(vv) ~= 'function' then parts[#parts+1] = tostring(k) .. '=' .. tostring(vv):sub(1, 24) end
        end
        args[#args+1] = '{' .. table.concat(parts, ',') .. '}'
      else
        args[#args+1] = d .. ':' .. tostring(v):sub(1, 24)
      end
    end
    local mark = #obs.log + 1
    obs.log[#obs.log+1] = 'PLACEHOLDER'
    local before = gridDesc()
    local r1, r2 = ovl(...)
    obs.log[mark] = 'LOSS#' .. obs.n .. ' args[' .. table.concat(args, ' ; ') .. '] before: ' .. before .. ' after: ' .. gridDesc() .. ' ret=' .. tostring(r1) .. ',' .. tostring(r2)
    return r1, r2
  end
end
local parts = {}
parts[#parts+1] = '累计=' .. obs.n .. ' log=' .. #obs.log
for i = math.max(1, #obs.log - 40), #obs.log do parts[#parts+1] = obs.log[i] end
return table.concat(parts, '\n')
