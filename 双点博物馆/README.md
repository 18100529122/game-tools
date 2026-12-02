# 双点博物馆（Two Point Museum）存档词条编辑器

针对《双点博物馆》（Steam）的**存档员工词条编辑工具**：解析游戏存档，查看/添加/删除/复制员工词条（Traits），支持中文名与效果说明，支持多存档标签页与跨存档复制词条，附带余额修改。

纯 Python 标准库实现（零第三方依赖），本地 Web 界面。

## 使用方法

1. 环境要求：Windows + Python 3.8+
2. 双击 `启动编辑器.bat`（会自动打开浏览器 http://127.0.0.1:8460）
   - 或手动运行 `python -X utf8 server.py`
3. 把存档文件拖进网页（或点"＋ 打开存档"选择文件）
   - 支持 `.sav` / `.bak`；每个文件一个独立标签页
4. 编辑（全部在内存中进行，不写盘）：
   - 员工列表按 岗位（专家→助理→勤杂工→保安）+ 级别排序，点击选中
   - 词条卡片显示 **中文名 + 效果描述 + 适用岗位**（词条库 285 条）
   - 添加：下方词条库支持按 中文/英文/效果/岗位名 搜索、分类过滤
   - 删除 / 复制 / 粘贴 / **一键同步到同岗位员工**（只补缺失，不删已有）
   - **跨存档复制**：在 A 存档复制词条 → 切到 B 存档标签页粘贴
   - 修改银行余额（存档摘要与游戏内数据同步改）
5. 点"💾 保存当前页"：
   - 每页有独立的保存路径框，默认 `C:\Users\<你>\Downloads\<原文件名>`
   - 也可以直接填游戏存档的完整路径一键写回
   - 写入后自动核验文件字节数；覆盖已有文件前自动备份到 `backups/`
6. 把保存好的文件放到游戏存档目录（若第 5 步直接写入则跳过）：

   ```
   %USERPROFILE%\AppData\LocalLow\Two Point Studios\
     Two Point Museum\Cloud\<SteamID>\Saves\Slot1\<关卡ID>.sav
   ```

7. 开游戏读档生效

## 注意事项

- **写入前必须完全退出游戏**（游戏运行时锁定存档文件）
- **在游戏自己的最新存档上修改**：编辑器不改动 `SaveToken` / `CareerPlaythroughID`
  等一致性标识，游戏会用它们与 `career.csav` 校验，不匹配会静默回退旧数据
- 游戏实际读取的是 **AppData** 目录下的存档（不是游戏目录里的副本）
- 保安岗位自带一个"保安"职业标识词条，属正常现象

## 存档格式（逆向结论）

```
文件 = 24 字节头 + 段1(明文 MessagePack) + 段2(LZ4 块压缩的 MessagePack)
头   = 'tpml' | u32 版本=2 | u32 段1大小 | u32 未知 | u32 段2压缩大小 | u32 段2解压大小
```

- MessagePack 为游戏自研变体：map 的 key 可为任意 msgpack 值、`0xC1` 为特殊标记、多字节长度大端
- 段1：摘要（日期、余额、员工数、评分、SaveToken 等）
- 段2：关卡全量数据；`Characters`（角色）与 `Staff`（员工档案）按 ID 关联，
  角色的 `TraitsDefinitionAssetIDs = [ver, count, [词条GUID...]]` 即词条
- 词条 GUID 对应资源 `CharacterTraitDefinition._id`（int32），
  中文名/效果通过其 termID 查本地化表获得；
  岗位归属来自 `QualificationDefinition` 的 `_traits` / `_randomTraits` 池
- `career.csav`（同容器，魔数 `tpmm`）记录各关卡 token，与存档 seg1 校验一致性

## 文件说明

| 文件 | 作用 |
|---|---|
| `启动编辑器.bat` | 一键启动（自动开浏览器） |
| `server.py` | 本地 Web 服务：多标签页、HTTP API、内存编辑 |
| `index.html` | 网页界面 |
| `tpm_save.py` | 存档解析/序列化核心 |
| `lz4_codec.py` | 纯 Python LZ4 block 编解码 |
| `traits_full.json` | 词条库：GUID → 中文名/效果/分类/适用岗位 |
| `traits_map.json` | 早期词条表（补充） |
| `trait_roles.json` | 词条 → 适用岗位（按岗位随机池） |
| `roles_map.json` | 岗位资格 ID → 中文名（16 个岗位） |
| `loc_key2cn.json` / `loc_term2key.json` | 游戏本地化文本映射（员工名/词条名） |
