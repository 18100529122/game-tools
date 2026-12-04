-- 探索单位种类（type/class）相关数据
local parts = {}
local constants = package.loaded['src.data.constants']
if constants then
  for k,v in pairs(constants) do
    local t = type(v)
    local hint = ''
    if t=='table' then
      local n = 0
      local sample = {}
      for kk in pairs(v) do n=n+1; if #sample<14 then sample[#sample+1]=tostring(kk) end end
      hint = ' table('..n..') keys: '..table.concat(sample,',')
    elseif t=='string' or t=='number' or t=='boolean' then
      hint = ' = '..tostring(v)
    end
    parts[#parts+1] = k..' ('..t..')'..hint
  end
end
return table.concat(parts, '\n')
