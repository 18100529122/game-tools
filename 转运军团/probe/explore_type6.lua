-- 符号→职业名称映射 + 特殊符号 + 全局 battlefield 状态
local parts = {}
local lang = package.loaded['src.data.language']
local C = package.loaded['src.data.constants']
if lang and type(lang.translateClassType)=='function' then
  local a = {}
  for _,s in ipairs({'W','A','S','M','H','D','C','J','JOKER','JESTER'}) do
    local ok, r = pcall(lang.translateClassType, s)
    a[#a+1] = s..' -> '..(ok and tostring(r) or 'ERR')
  end
  parts[#parts+1] = 'translateClassType:\n'..table.concat(a,'\n')
end
local stone = package.loaded['src.game.stone']
if stone then
  for _,k in ipairs({'SPECIAL_SYMBOLS','BLAST_SYMBOLS'}) do
    if type(stone[k])=='table' then parts[#parts+1] = 'stone.'..k..' = '..table.concat(stone[k],',') end
  end
end
if C and C.slot and C.slot.winTiers then
  local a={}
  for k,v in pairs(C.slot.winTiers) do a[#a+1]=tostring(k)..'='..tostring(v) end
  table.sort(a)
  parts[#parts+1]='winTiers: '..table.concat(a,' ')
end
parts[#parts+1]='_G.battlefield type='..type(_G.battlefield)
if type(_G.battlefield)=='table' then
  local a={}
  for k,v in pairs(_G.battlefield) do a[#a+1]=tostring(k)..':'..type(v) end
  table.sort(a)
  parts[#parts+1]='_G.battlefield keys: '..table.concat(a,' ')
end
return table.concat(parts,'\n\n')
