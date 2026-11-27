local parts = {}
local bf = rawget(_G, 'battlefield')
local fu = require('jit.util')
parts[#parts+1] = 'battlefield type=' .. type(bf)
if type(bf) ~= 'table' then return table.concat(parts, '\n') end
local C = package.loaded['src.data.constants']
parts[#parts+1] = 'has spawn=' .. tostring(bf.spawn ~= nil) .. ' has new=' .. tostring(bf.new ~= nil)
local function scanFn(label, f)
  if type(f) ~= 'function' then parts[#parts+1] = label .. ': not function'; return end
  local out = {}
  for i = 1, 64 do
    local n, v = debug.getupvalue(f, i)
    if not n then break end
    local tv = type(v)
    if tv == 'function' then
      local hasConst = false
      for j = 1, 64 do
        local n2, v2 = debug.getupvalue(v, j)
        if not n2 then break end
        if v2 == C then hasConst = true break end
      end
      local constNames = ''
      if hasConst then
        local ok, info = pcall(fu.funcinfo, v)
        if ok and type(info) == 'table' then
          local found = {}
          for c = 1, (info.gcconsts or 0) do
            local s = fu.funck(v, -c)
            if type(s) == 'string' and #s < 30 then found[#found+1] = s end
          end
          constNames = ' consts=' .. table.concat(found, '|')
        end
      end
      out[#out+1] = i .. ':fn' .. (hasConst and '[HAS-CONSTS]' .. constNames or '')
    elseif tv == 'table' then
      out[#out+1] = i .. ':tbl'
    else
      out[#out+1] = i .. ':' .. tv .. '=' .. tostring(v)
    end
  end
  parts[#parts+1] = '-- ' .. label .. ' upvalues:\n' .. table.concat(out, '\n')
end
scanFn('bf.spawn', bf.spawn)
scanFn('bf.new', bf.new)
-- 再扫一层：spawn 的函数 upvalue 的函数 upvalue
if type(bf.spawn) == 'function' then
  for i = 1, 64 do
    local n, v = debug.getupvalue(bf.spawn, i)
    if not n then break end
    if type(v) == 'function' then
      for j = 1, 64 do
        local n2, v2 = debug.getupvalue(v, j)
        if not n2 then break end
        if type(v2) == 'function' then
          local hasConst = false
          for j2 = 1, 64 do
            local n3, v3 = debug.getupvalue(v2, j2)
            if not n3 then break end
            if v3 == C then hasConst = true break end
          end
          if hasConst then
            local ok, info = pcall(fu.funcinfo, v2)
            local found = {}
            if ok and type(info) == 'table' then
              for c = 1, (info.gcconsts or 0) do
                local s = fu.funck(v2, -c)
                if type(s) == 'string' then found[#found+1] = s end
              end
            end
            parts[#parts+1] = 'DEEP: spawn.upv[' .. i .. '].upv[' .. j .. '] has consts: ' .. table.concat(found, '|')
          end
        end
      end
    end
  end
end
return table.concat(parts, '\n\n')
