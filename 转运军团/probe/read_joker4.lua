-- 读取 __sbJokerObs4 中 LOSS 前后的日志片段
local obs = rawget(_G, '__sbJokerObs4')
if not obs then return 'no obs4' end
local out = {}
for i, line in ipairs(obs.log) do
  if line:sub(1, 4) == 'LOSS' then
    out[#out+1] = '--- idx ' .. i .. ' ---'
    for j = math.max(1, i - 3), math.min(#obs.log, i + 12) do
      out[#out+1] = obs.log[j]
    end
  end
end
return #out == 0 and ('LOSS not found; total log=' .. #obs.log) or table.concat(out, '\n')
