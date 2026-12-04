-- 尝试直接读取游戏源码文件
local parts = {}
local names = {'src/game/slot.lua','src/data/constants.lua','src/game/battlefield.lua','src/data/faction.lua','conf.lua','main.lua'}
for _,n in ipairs(names) do
  local ok, c = pcall(love.filesystem.read, n)
  if ok and c then
    parts[#parts+1] = n..' len='..#c
    local f = io.open('C:\\work\\github\\game-tools\\_dump_'..n:gsub('/','_'), 'wb')
    if f then f:write(c) f:close() end
  else
    parts[#parts+1] = n..' FAILED'
  end
end
return table.concat(parts,'\n')
