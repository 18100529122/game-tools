-- 伪造"已连输2次"状态，测试保底强制路径
local st = rawget(_G, '__sbPityTest')
assert(st, 'hooks not installed')
st.wins = st.spins - 2
return 'faked: spins=' .. st.spins .. ' wins=' .. st.wins .. ' (loss streak=2, next spin should force)'
