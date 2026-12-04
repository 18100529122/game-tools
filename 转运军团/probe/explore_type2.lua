-- 列出模块 + slot 模块细节
local parts = {}
local keys = {}
for k in pairs(package.loaded) do keys[#keys+1]=k end
table.sort(keys)
parts[#parts+1] = 'MODULES:\n'..table.concat(keys,'\n')
local slot = package.loaded['src.game.slot'] or rawget(_G,'slot')
if type(slot)=='table' then
  parts[#parts+1] = 'slot keys: '..(function() local a={} for k in pairs(slot) do a[#a+1]=tostring(k)..':'..type(slot[k]) end table.sort(a); return table.concat(a,' ') end)()
end
local sw = package.loaded['src.data.constants'] and package.loaded['src.data.constants'].slot
if type(sw)=='table' and type(sw.symbolWeights)=='table' then
  local a = {}
  for k,v in pairs(sw.symbolWeights) do a[#a+1] = tostring(k)..'='..tostring(v) end
  table.sort(a)
  parts[#parts+1] = 'symbolWeights:\n'..table.concat(a,'\n')
end
return table.concat(parts,'\n\n')
