-- 实验：改 C.slot.symbolWeights 后 getProjected 是否跟随
local bf = package.loaded['src.game.battlefield']
local cores = select(2, debug.getupvalue(bf.new, 32))
local C = package.loaded['src.data.constants']
local sw = C.slot.symbolWeights
local out = {}
local function dumpW(t) local a={} for k,v in pairs(t) do a[#a+1]=k..'='..string.format('%.3f',v) end table.sort(a) return table.concat(a,',') end
out[#out+1] = 'before canonical: ' .. dumpW(sw)
out[#out+1] = 'before projected: ' .. dumpW(cores.getProjectedSymbolWeights())
local backup = {}
for k, v in pairs(sw) do backup[k] = v end
-- 实验1：直接改规范表
sw.D = 0.9
sw.A = 0.02
out[#out+1] = 'after mutate canonical, projected: ' .. dumpW(cores.getProjectedSymbolWeights())
-- 实验2：调用 baseSymbolWeights（重置）后再看
local ok = pcall(cores.baseSymbolWeights)
out[#out+1] = 'baseSymbolWeights() ok=' .. tostring(ok) .. ' projected: ' .. dumpW(cores.getProjectedSymbolWeights())
-- 还原
for k, v in pairs(backup) do sw[k] = v end
out[#out+1] = 'restored projected: ' .. dumpW(cores.getProjectedSymbolWeights())
return table.concat(out, '\n')
