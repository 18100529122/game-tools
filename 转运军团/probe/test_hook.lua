-- 活体测试：包装 startSpin / onSpinEnd / onWin，验证拦截与 forceWinOnce
local m = rawget(_G, 'slot')
assert(type(m) == 'table' and type(m.startSpin) == 'function', 'slot machine not ready')
local st = rawget(_G, '__sbPityTest')
if not st then
  st = {spins = 0, wins = 0, ends = 0, log = {}, origStart = m.startSpin, origEnd = m.onSpinEnd, origWin = m.onWin}
  rawset(_G, '__sbPityTest', st)
  m.startSpin = function(...)
    st.spins = st.spins + 1
    st.log[#st.log+1] = 'spin#' .. st.spins .. ' force=' .. tostring(m.forceWinOnce)
    if st.spins - st.wins >= 2 then m.forceWinOnce = true end
    return st.origStart(...)
  end
  m.onWin = function(...)
    st.wins = st.wins + 1
    st.log[#st.log+1] = 'WIN#' .. st.wins
    return st.origWin(...)
  end
  m.onSpinEnd = function(...)
    st.ends = st.ends + 1
    local won = m.result and m.result.won
    st.log[#st.log+1] = 'end#' .. st.ends .. ' won=' .. tostring(won)
    return st.origEnd(...)
  end
end
return 'hooked spins=' .. st.spins .. ' wins=' .. st.wins .. ' ends=' .. st.ends .. ' | ' .. table.concat(st.log, ' ; ')
