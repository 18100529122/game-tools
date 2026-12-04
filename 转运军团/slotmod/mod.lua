-- slotbound-slotmod: 单位品级概率 + 单位种类概率 + 转动保底
-- 模板变量：__ACTION__ = "apply"/"status"/"restore"；__WEIGHTS__ = 品级表；
--           __PITY__ = 保底阈值；__CLASS_WEIGHTS__ = 种类表(W/A/S/M/H/D, 百分比)；__JOKER__ = 小丑概率(百分比, 0=不改)
local action = __ACTION__
local weights = __WEIGHTS__
local pityN = __PITY__
local classWeights = __CLASS_WEIGHTS__
local jokerPct = __JOKER__

local grades = {'normal','advanced','rare','legendary','prism'}
local classes = {'W','A','S','M','H','D'}
local constants = assert(package.loaded['src.data.constants'], 'Constants module unavailable')
local defs = assert(constants.unitGrades, 'Unit grades unavailable')
assert(type(defs.order)=='table' and #defs.order==#grades, 'Unsupported grade order')
for i,k in ipairs(grades) do assert(defs.order[i]==k, 'Unsupported grade order') end
-- 种类符号表：游戏运行时实际使用的权重源（就地修改，不替换表对象）
local symWeights = assert(constants.slot and constants.slot.symbolWeights, 'Symbol weights unavailable')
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

local function reportClasses(t)
  local total, out = 0, {}
  for _,k in ipairs(classes) do total=total+(tonumber(t[k]) or 0) end
  for _,k in ipairs(classes) do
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

-- 定位核心系统实例（含 getJokerChance / getProjectedSymbolWeights）
local function findCores()
  local bf = package.loaded['src.game.battlefield']
  if type(bf) ~= 'table' or type(bf.new) ~= 'function' then return nil end
  for i=1,64 do
    local n,v = debug.getupvalue(bf.new,i)
    if not n then break end
    if type(v)=='table' and type(v.getJokerChance)=='function'
       and type(v.getProjectedSymbolWeights)=='function' and type(v.prepareSpin)=='function' then
      return v
    end
  end
  return nil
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

-- 小丑（Joker 特殊符号）概率挂钩：
-- getJokerChance 的返回值会被核心系统的 prepareSpin 折算/封顶（实测 1 会被压到 ~1.5%），
-- 因此除了包装 getJokerChance，还要包装 prepareSpin，直接把每次转动的
-- _coreSpinMods.jokerChance（以及 getJokerChance 返回值）覆盖为配置比例。
local function ensureJoker(st, pct)
  local cores = findCores()
  st.coresSeen = cores
  if not cores then return end
  if st.coresHooked ~= cores then
    st.jokerWrapper = nil
    st.spinWrapper = nil
    st.coresHooked = cores
  end
  st.joker = pct or 0
  -- getJokerChance 包装（原函数捕获为闭包局部变量，重复应用不会叠层/递归）
  if cores.getJokerChance ~= st.jokerWrapper then
    local jorig = cores.getJokerChance
    st.jokerOrig = jorig
    local jw
    jw = function(...)
      if (st.joker or 0) > 0 then return st.joker / 100 end
      return jorig(...)
    end
    st.jokerWrapper = jw
    cores.getJokerChance = jw
  end
  -- prepareSpin 包装：在其返回的修正表上写入 jokerChance / forceJokerCells
  if cores.prepareSpin ~= st.spinWrapper then
    local sorig = cores.prepareSpin
    st.spinOrig = sorig
    local sw
    sw = function(...)
      local before = rawget(_G, 'slot') and rawget(_G, 'slot')._coreSpinMods
      local r1, r2, r3 = sorig(...)
      local m = rawget(_G, 'slot')
      local t
      if type(r1) == 'table' then
        t = r1
      elseif m and m._coreSpinMods ~= before then
        t = m._coreSpinMods
      else
        t = m and m._coreSpinMods
      end
      if type(t) == 'table' and (st.joker or 0) > 0 then
        t.jokerChance = st.joker / 100
        if st.joker >= 100 then
          -- 100%：用游戏自带的强制小丑格机制，把 3x3 全部格子强制为小丑
          t.forceJokerCells = t.forceJokerCells or {}
          for ri = 1, 3 do
            for ci = 1, 3 do
              t.forceJokerCells[#t.forceJokerCells+1] = { row = ri, col = ci }
            end
          end
        end
      end
      return r1, r2, r3
    end
    st.spinWrapper = sw
    cores.prepareSpin = sw
  end
  st.jokerInstalled = true
  st.spinInstalled = true
end

local function pityStatus(st)
  if not (st and st.pityInstalled) then return '保底未安装' end
  local m = rawget(_G,'slot')
  local live = (m == st.machine)
  return string.format('保底已安装(生效=%s) 阈值=%d 已转=%d 出单位=%d 当前连空=%d 已强制=%d 修正钩=%s',
    tostring(live), st.pity or __PITY__, st.spins or 0, st.wins or 0, st.lossStreak or 0, st.forced or 0, tostring(st.correctionHooked == true))
end

local function classStatus(st)
  local live = {}
  local cores = findCores()
  local srcName = '符号权重表'
  if cores and type(cores.getProjectedSymbolWeights)=='function' then
    local ok, r = pcall(cores.getProjectedSymbolWeights)
    if ok and type(r)=='table' then
      for _,k in ipairs(classes) do live[k] = r[k] end
      srcName = '实时投影权重'
    end
  end
  if not next(live) then for _,k in ipairs(classes) do live[k] = symWeights[k] end end
  local line = '种类权重已生效(' .. srcName .. ')\n'..reportClasses(live)
  local cores = findCores()
  if cores and type(cores.getJokerChance)=='function' then
    local ok, r = pcall(cores.getJokerChance)
    if ok then line = line .. string.format('\n小丑概率(游戏当前值): %.4g%%', (tonumber(r) or 0)*100) end
  end
  return line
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
    if state.classApplied then out[#out+1]=classStatus(state) end
  else
    out[#out+1]='Original game unit rolls\n'..report(defs.probabilities)
    out[#out+1]=pityStatus(nil)
    out[#out+1]='当前使用游戏原始种类概率\n'..reportClasses(symWeights)
  end
  return table.concat(out,'\n')
end

if action=='restore' then
  if not state then
    -- 即使没有状态，也把种类权重还原为游戏默认（若被外部改过无法识别，按常量表原始值还原）
    return 'Already using original game unit rolls\n'..pityStatus(nil)..'\n'..reportClasses(symWeights)
  end
  for _,t in ipairs(state.targets) do
    local _,current=debug.getupvalue(t.fn,t.index)
    assert(current==state.wrapper,'Cannot restore: another tool replaced the grade hook')
  end
  for _,t in ipairs(state.targets) do debug.setupvalue(t.fn,t.index,state.original) end
  if state.classOrig then
    for _,k in ipairs(classes) do symWeights[k] = state.classOrig[k] end
  end
  if state.coresHooked and state.jokerOrig and state.coresHooked.getJokerChance == state.jokerWrapper then
    state.coresHooked.getJokerChance = state.jokerOrig
  end
  if state.coresHooked and state.spinOrig and state.coresHooked.prepareSpin == state.spinWrapper then
    state.coresHooked.prepareSpin = state.spinOrig
  end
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
  return 'Restored original grade-roll function and pity hooks\n'..report(defs.probabilities)..'\n种类权重已还原\n'..reportClasses(symWeights)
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
  assert(type(classWeights)=='table','Missing class weights')
  local ctotal=0
  for _,k in ipairs(classes) do
    local v=classWeights[k]
    assert(type(v)=='number' and v==v and v>=0 and v<=100,'Invalid class weight: '..k)
    ctotal=ctotal+v
  end
  assert(math.abs(ctotal-100)<0.00001,'Class percentages must sum to 100')
  for _,k in ipairs(classes) do assert(symWeights[k]~=nil,'Unsupported symbol set: missing '..k) end
  for k in pairs(symWeights) do
    local known=false
    for _,c in ipairs(classes) do if k==c then known=true end end
    assert(known,'Unsupported symbol set: extra '..tostring(k))
  end
  assert(type(jokerPct)=='number' and jokerPct==jokerPct and jokerPct>=0 and jokerPct<=100,'Invalid joker percent')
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
  -- 种类权重：就地写入运行时权重表（首次备份原始值）
  if not state.classOrig then
    state.classOrig = {}
    for _,k in ipairs(classes) do state.classOrig[k] = symWeights[k] end
  end
  for _,k in ipairs(classes) do symWeights[k] = classWeights[k] / 100 end
  state.classApplied = true
  ensurePity(state, pityN)
  ensureJoker(state, jokerPct)
  return 'Applied ordinary unit grade percentages\n'..report(state.weights)..'\n'..pityStatus(state)..'\n'..classStatus(state)
end
error('Unknown action')
