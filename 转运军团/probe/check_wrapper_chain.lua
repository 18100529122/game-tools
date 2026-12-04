-- 检查 prepareSpin 包装器链与 slotmod 状态
local bf = package.loaded['src.game.battlefield']
local cores = select(2, debug.getupvalue(bf.new, 32))
local st = rawget(_G, '__sbSlotMod_v1')
local out = {}
local f = cores.prepareSpin
local depth = 0
while type(f) == 'function' and depth < 6 do
  local ups = {}
  for i = 1, 16 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    local d = type(v)
    if d == 'function' then
      ups[#ups+1] = n .. '=fn'
    elseif d == 'table' then
      local joker = v.joker
      ups[#ups+1] = n .. '=tbl' .. (joker ~= nil and ('(joker=' .. tostring(joker) .. ')') or '')
    else
      ups[#ups+1] = n .. '=' .. tostring(v):sub(1, 20)
    end
  end
  out[#out+1] = 'L' .. depth .. ': ' .. table.concat(ups, ' ')
  -- 深入第一个函数 upvalue
  local nf
  for i = 1, 16 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    if type(v) == 'function' then nf = v break end
  end
  f = nf
  depth = depth + 1
end
if st then
  out[#out+1] = 'st.joker=' .. tostring(st.joker) .. ' spinOrig=' .. type(st.spinOrig) .. ' spinInstalled=' .. tostring(st.spinInstalled) .. ' coresHooked=' .. tostring(st.coresHooked == cores)
end
return table.concat(out, '\n')
