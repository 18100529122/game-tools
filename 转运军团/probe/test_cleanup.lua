-- 卸载测试挂钩，恢复原函数
local st = rawget(_G, '__sbPityTest')
if not st then return 'no test hooks' end
local m = rawget(_G, 'slot')
m.startSpin = st.origStart
m.onSpinEnd = st.origEnd
m.onWin = st.origWin
m.forceWinOnce = false
rawset(_G, '__sbPityTest', nil)
return 'test hooks removed'
