-- slotbound-slotmod: 单位品级概率 + 转动保底
-- 模板变量：__ACTION__ = "apply"/"status"/"restore"；__WEIGHTS__ = 品级表；__PITY__ = 保底阈值
local action = __ACTION__
local weights = __WEIGHTS__
local pityN = __PITY__

local grades = {'normal','advanced','rare','legendary','prism'}
local constants = assert(package.loaded['src.data.constants'], 'Constants module unavailable')
local defs = assert(constants.unitGrades, 'Unit grades unavailable')
assert(type(defs.order)=='table' and #defs.order==#grades, 'Unsupported grade order')
for i,k in ipairs(grades) do assert(defs.order[i]==k, 'Unsupported grade order') end
local fu = require('jit.util')
local stateKey = '__sbSlotMod_v1'
local state = rawget(_G, stateKey)

local function report(t)
  local total, out = 0, {}
  for _,k in ipairs(grades) do total=total+(tonumber(t[k]) or 0) end
  for _,k in ipairs(grades) do
    out[#out+1]=string.format('%s: %.4g%%', k, total>0 and (tonumber(t[k]) or 0)*100/total or 0)
  end
  return table.concat(out,'\n')
end

-- 品级抽取函数识别（JIT 常量指纹：unitGrades/probabilities/order）
local function isRoll(f)
  if type(f) ~= 'function' then return false end
  for i=1,64 do
    local n,v = debug.getupvalue(f,i)
    if not n then break end
    if v == constants then
      local ok, info = pcall(fu.funcinfo, f)
      if ok and type(info)=='table' then
        local found = {}
        for c=1,(info.gcconsts or 0) do
          local s = fu.funck(f,-c)
          if type(s)=='string' then found[s]=true end
        end
        if found.unitGrades and found.probabilities and found.order then return true end
      end
    end
  end
  return false
end

local function findRollHolders()
  local bf = rawget(_G,'battlefield')
  assert(type(bf)=='table','Battlefield unavailable')
  local holders = {}
  local roots = {bf.new, bf.spawn}
  for r = 1, #roots do
    local fn = roots[r]
    if type(fn)=='function' then
      for i=1,64 do
        local n,v = debug.getupvalue(fn,i)
        if not n then break end
        if isRoll(v) then holders[#holders+1] = {fn=fn,index=i} end
      end
    end
  end
  assert(#holders>0,'Unsupported game build: grade-roll function not found')
  local _, original = debug.getupvalue(holders[1].fn, holders[1].index)
  return original, holders
end

-- 行为验证：当前函数是否仍按"权重表→(品级,概率)"工作（容忍任意包装层）
local function behavesAsRoll(f)
  if type(f) ~= 'function' then return false, 'not a function' end
  assert(type(love.math.getRandomState)=='function' and type(love.math.setRandomState)=='function', 'RNG state API unavailable')
  local rng = love.math.getRandomState()
  local ok, err = pcall(function()
    for _,k in ipairs(grades) do
      local w = {}
      for _,g in ipairs(grades) do w[g] = g==k and 100 or 0 end
      for i=1,5 do
        local grade, chance = f(w)
        assert(grade==k and chance==1, 'validation failed: '..k)
      end
    end
  end)
  love.math.setRandomState(rng)
  return ok, err
end

-- 老虎机保底挂钩
local function ensurePity(st, threshold)
  local m = rawget(_G,'slot')
  assert(type(m)=='table' and type(m.startSpin)=='function', 'Slot machine unavailable')
  -- 游戏自身的输局修正机制：连空达阈值时修正概率 = 100%（重复应用也要确保装上）
  local luck = package.loaded['src.game.luck']
  if luck and luck.hidden and type(luck.hidden.getCorrectionChance)=='function' and not st.correctionHooked then
    st.cOrigChance = luck.hidden.getCorrectionChance
    luck.hidden.getCorrectionChance = function(...)
      if st.lossStreak >= (st.pity or threshold) then return 1 end
      return st.cOrigChance(...)
    end
    st.correctionHooked = true
  end
  if st.pityInstalled and st.machine == m then return end
  st.machine = m
  st.pityInstalled = true
  st.mOrigStart, st.mOrigEnd, st.mOrigWin = m.startSpin, m.onSpinEnd, m.onWin
  m.startSpin = function(...)
    st.spins = st.spins + 1
    if st.winSeen then st.lossStreak = 0 else st.lossStreak = st.lossStreak + 1 end
    st.winSeen = false
    if st.lossStreak >= (st.pity or threshold) and m.forceWinOnce == false then
      m.forceWinOnce = true
      st.forced = st.forced + 1
    end
    return st.mOrigStart(...)
  end
  m.onWin = function(...)
    st.wins = st.wins + 1
    st.winSeen = true
    st.lossStreak = 0
    return st.mOrigWin(...)
  end
  m.onSpinEnd = function(...)
    return st.mOrigEnd(...)
  end
end

local function pityStatus(st)
  if not (st and st.pityInstalled) then return '保底未安装' end
  local m = rawget(_G,'slot')
  local live = (m == st.machine)
  return string.format('保底已安装(生效=%s) 阈值=%d 已转=%d 出单位=%d 当前连空=%d 已强制=%d 修正钩=%s',
    tostring(live), st.pity or __PITY__, st.spins or 0, st.wins or 0, st.lossStreak or 0, st.forced or 0, tostring(st.correctionHooked == true))
end

if action=='status' then
  local out = {}
  if state then
    local _,current=debug.getupvalue(state.targets[1].fn,state.targets[1].index)
    local ok = behavesAsRoll(current)
    if ok then
      out[#out+1]='Custom ordinary unit rolls enabled\n'..report(state.weights)
    else
      out[#out+1]='Grade hook was replaced; reapply after restarting the game'
    end
    out[#out+1]=pityStatus(state)
  else
    out[#out+1]='Original game unit rolls\n'..report(defs.probabilities)
    out[#out+1]=pityStatus(nil)
  end
  return table.concat(out,'\n')
end

if action=='restore' then
  if not state then return 'Already using original game unit rolls\n'..pityStatus(nil) end
  for _,t in ipairs(state.targets) do
    local _,current=debug.getupvalue(t.fn,t.index)
    assert(current==state.wrapper,'Cannot restore: another tool replaced the grade hook')
  end
  for _,t in ipairs(state.targets) do debug.setupvalue(t.fn,t.index,state.original) end
  if state.machine and state.pityInstalled then
    local m = rawget(_G,'slot')
    if m == state.machine then
      m.startSpin = state.mOrigStart
      m.onSpinEnd = state.mOrigEnd
      m.onWin = state.mOrigWin
      m.forceWinOnce = false
    end
    local luck = package.loaded['src.game.luck']
    if state.cOrigChance and luck and luck.hidden and luck.hidden.getCorrectionChance ~= state.cOrigChance then
      luck.hidden.getCorrectionChance = state.cOrigChance
    end
  end
  rawset(_G,stateKey,nil)
  return 'Restored original grade-roll function and pity hooks\n'..report(defs.probabilities)
end

if action=='apply' then
  assert(type(weights)=='table','Missing weights')
  local total=0
  for _,k in ipairs(grades) do
    local v=weights[k]
    assert(type(v)=='number' and v==v and v>=0 and v<=100,'Invalid weight: '..k)
    total=total+v
  end
  assert(math.abs(total-100)<0.00001,'Percentages must sum to 100')
  assert(type(pityN)=='number' and pityN>=1 and math.floor(pityN)==pityN,'Invalid pity threshold')
  if not state then
    local original, holders = findRollHolders()
    local targets = holders
    state={targets=targets,original=original,weights=weights,pity=pityN,spins=0,wins=0,lossStreak=0,forced=0,winSeen=false}
    state.wrapper=function(override)
      if override~=nil then return state.original(override) end
      return state.original(state.weights)
    end
    assert(type(love.math.getRandomState)=='function' and type(love.math.setRandomState)=='function', 'RNG state API unavailable')
    local rng=love.math.getRandomState()
    local ok,err=pcall(function()
      for _,k in ipairs(grades) do
        local w={}; for _,g in ipairs(grades) do w[g]=g==k and 100 or 0 end
        for i=1,20 do
          local grade,chance=original(w)
          assert(grade==k and chance==1,'Grade-roll validation failed: '..k)
        end
      end
    end)
    love.math.setRandomState(rng)
    assert(ok,err)
    for _,t in ipairs(targets) do debug.setupvalue(t.fn,t.index,state.wrapper) end
    rawset(_G,stateKey,state)
  else
    for _,t in ipairs(state.targets) do
      local _,current=debug.getupvalue(t.fn,t.index)
      local ok,err = behavesAsRoll(current)
      assert(ok,'Grade hook was replaced; restart game before reapplying ('..tostring(err)..')')
    end
    state.weights=weights
    state.pity=pityN
  end
  ensurePity(state, pityN)
  return 'Applied ordinary unit grade percentages\n'..report(state.weights)..'\n'..pityStatus(state)
end
error('Unknown action')
