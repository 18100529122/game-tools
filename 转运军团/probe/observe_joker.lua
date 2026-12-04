-- 小丑观察器：记录转盘生成期间的随机数调用 + buildResultGrid 输入输出
local m = rawget(_G, 'slot')
assert(type(m) == 'table', 'slot instance unavailable')
local obs = rawget(_G, '__sbJokerObs')
if not obs then
  obs = { log = {}, spin = 0 }
  rawset(_G, '__sbJokerObs', obs)
  local orand = love.math.random
  obs.orand = orand
  love.math.random = function(a, b)
    local r1, r2 = orand(a, b)
    obs.log[#obs.log+1] = string.format('RAND(%s,%s)->%s', tostring(a), tostring(b), tostring(r1))
    return r1, r2
  end
  local obuild = m.buildResultGrid
  obs.obuild = obuild
  m.buildResultGrid = function(...)
    obs.spin = obs.spin + 1
    obs.log[#obs.log+1] = '=== BUILD#' .. obs.spin .. ' args: ' .. (function(... )
      local a = {}
      for i = 1, select('#', ...) do
        local v = select(i, ...)
        local d = type(v)
        if d == 'table' then
          local parts = {}
          for k, vv in pairs(v) do
            if type(vv) ~= 'table' and type(vv) ~= 'function' then parts[#parts+1] = tostring(k) .. '=' .. tostring(vv):sub(1, 24) end
          end
          a[#a+1] = '{' .. table.concat(parts, ',') .. '}'
        else
          a[#a+1] = tostring(v):sub(1, 30)
        end
      end
      return table.concat(a, ' | ')
    end)()
    local g = obuild(...)
    if type(g) == 'table' then
      for ri, row in pairs(g) do
        if type(row) == 'table' then
          local cells = {}
          for ci, cell in pairs(row) do cells[#cells+1] = tostring(ci) .. '=' .. tostring(cell) end
          obs.log[#obs.log+1] = '  row' .. tostring(ri) .. ': ' .. table.concat(cells, ' ')
        end
      end
    end
    obs.log[#obs.log+1] = '=== END BUILD#' .. obs.spin
    return g
  end
end
if #obs.log > 400 then
  -- 只保留最近 400 条
  local tail = {}
  for i = #obs.log - 399, #obs.log do tail[#tail+1] = obs.log[i] end
  obs.log = tail
end
local parts = {}
parts[#parts+1] = '已转(观察)=' .. obs.spin .. ' 日志条数=' .. #obs.log
for i = math.max(1, #obs.log - 200), #obs.log do parts[#parts+1] = obs.log[i] end
return table.concat(parts, '\n')
