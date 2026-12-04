local bf = package.loaded['src.game.battlefield']
local cores = select(2, debug.getupvalue(bf.new, 32))
local st = rawget(_G, '__sbSlotMod_v1')
return 'spinHooked=' .. tostring(cores.prepareSpin == st.spinWrapper) .. ' jokerHooked=' .. tostring(cores.getJokerChance == st.jokerWrapper) .. ' joker=' .. tostring(st.joker)