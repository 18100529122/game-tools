-- _G.slot 实例字段全览
local parts = {}
local m = rawget(_G, 'slot')
if type(m) ~= 'table' then return 'no _G.slot instance' end
local a = {}
for k, v in pairs(m) do
  local d = type(v)
  if d == 'table' then
    local n = 0
    local sample = {}
    for kk, vv in pairs(v) do
      n = n + 1
      if #sample < 10 then sample[#sample+1] = tostring(kk) .. ':' .. type(vv) end
    end
    d = d .. '(' .. n .. ') {' .. table.concat(sample, ',') .. '}'
  elseif d == 'string' then
    d = d .. ' "' .. tostring(v):sub(1, 40) .. '"'
  else
    d = d .. ' ' .. tostring(v)
  end
  a[#a+1] = tostring(k) .. '=' .. d
end
table.sort(a)
parts[#parts+1] = table.concat(a, '\n')
return table.concat(parts, '\n')
