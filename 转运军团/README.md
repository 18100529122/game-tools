# 转运军团（Slotbound）工具集

针对 LÖVE 引擎游戏《转运军团 / Slotbound》（Steam）的 MOD 工具。

## slotmod/ —— 品级概率 + 种类概率 + 转动保底修改器

- 单位品级概率自定义（默认：普通 30% / 高级 30% / 稀有 20% / 传说 10% / 凌彩 10%）
- 单位种类概率自定义：战士 / 弓箭手 / 枪兵 / 法师 / 骑兵 / 决斗者
  （对应转盘符号 W/A/S/M/H/D，就地改写运行时权重表 `constants.slot.symbolWeights`，
  六项合计需为 100%；游戏内的"符号概率"实时投影会立即跟随）
- 小丑（Joker 特殊符号）出现概率可选覆盖（默认 0 = 不修改，沿用游戏原逻辑）
- 转动保底：连续 N 次转动没有出单位时，下一次转动必出单位（默认 N=2，可调）
- 图形界面 + 命令行（--apply / --status / --restore / --watch 自动生效模式）
- 详见 slotmod/使用说明.txt

### 原理

通过远程线程向游戏注入 slotbound_lua.dll（Lua 桥，IAT 挂钩 lua_pushnumber，
桥在游戏主线程的 Lua 状态里执行 mod.lua）：

1. 品级：定位 battlefield 的品级抽取函数（JIT 常量指纹
   unitGrades / probabilities / order），用 debug.setupvalue
   替换为固定权重表的包装器（游戏原函数本身就接受权重表参数）。
2. 种类：单位种类由转盘符号决定（W/A/S/M/H/D）。直接就地修改
   constants.slot.symbolWeights 的数值（保留表对象不变），游戏每次
   转动的符号抽取与实时概率显示都会读取该表；小丑走独立的
   getJokerChance（核心系统实例），按配置包装覆盖。
3. 保底：包装老虎机实例的 startSpin / onWin 生命周期函数；
   连空计数达到阈值时置机器的 forceWinOnce 标志，并把游戏自身
   输局修正机制（luck.hidden.getCorrectionChance）的概率改为 100%，
   双保险保证下一次转动出单位。

## probe/ —— 游戏内 Lua 探针（开发/诊断用）

probe.exe <dll> <lua脚本>：向运行中的游戏注入 Lua 桥并执行任意 Lua，
用于探索游戏内部结构、验证挂钩机制。附带本项目开发过程中的探索脚本。
需要与游戏相同的权限（报"权限不足"请以管理员身份运行）。

## 构建与依赖

- 构建使用 Windows 自带 .NET Framework C# 编译器（无需 Visual Studio）：
  powershell -NoProfile -ExecutionPolicy Bypass -File slotmod/build.ps1
- slotbound_lua.dll 来自开源项目
  GGGLHHH/slotbound-trainer (https://github.com/GGGLHHH/slotbound-trainer)
  的公开构建产物（未修改）。该上游仓库未附带 LICENSE 文件，本仓库不替上游声明额外许可。
- 本仓库的其余代码（C# 客户端、Lua 脚本、构建脚本）为原创。

## 免责声明

仅供学习研究，请勿用于破坏其他玩家的游戏体验。使用本工具产生的任何后果由使用者自行承担。