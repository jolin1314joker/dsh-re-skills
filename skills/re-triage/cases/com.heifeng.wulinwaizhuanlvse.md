---
name: case-com-heifeng-wulinwaizhuanlvse
description: "<懒人精灵 LuaN/NX 打包 APK：script.lrj 是明文 ZIP，15 个脚本用 libengine.so 的 luaZ_read + LoadFunction 抓 Proto 转标准 chunk 后 unluac 出源码；libengine.so 跨案例字节相同、先算 md5 复用偏移；脚本字符串本来就明文，判编码先看十六进制。触发词：懒人精灵、LuaN、script.lrj、libengine.so、黑风武林外传、Lua Proto dump、unluac、chunk 序列化>"
metadata:
  version: 1
  case: "逆向/Android/com.heifeng.wulinwaizhuanlvse"
---

# 黑风辅助 · 武林外传绿色版 — 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标 / 包名 | 黑风辅助 · 武林外传绿色版 / `com.heifeng.wulinwaizhuanlvse`（versionName 0.0.1 / versionCode 1，minSdk 21，targetSdk 28） |
| SHA256 | `04CB992AA695E3BC25F8387EF649D28FFCA17A4BEABDC401D3C51C53F84C0C43`（165,053,661 B，另有 `01_原始文件/SHA256SUMS.txt`） |
| 引擎 | **E07a** 懒人精灵 LuaN/NX（`script.lrj` 明文 ZIP + `libengine.so` 内嵌 Lua 5.3） |
| 验证 | **A—**（本案未做验证层判定，分析目标为脚本正文；case-index 记 `—`） |
| 壳 | **P09** 脚本容器（`.lrj` 明文 ZIP + 15 个 `脚本/*.lua` 专有容器加密） |
| 结果 | 完成：15 chunk 全出、14 个反编译成功、12 模块按名归档；chunk 内字符串与插件模块仍未对齐 |

## 1. 流程总览

```
01 入库：从 emulator-5556 拉 base.apk → 01_原始文件 + SHA256
02 判宿主：com.main.* / com.nx.assist.* / ILil.* + assets/script.lrj + libengine.so → 懒人精灵（E07a）
03 jadx 全量反编译 → 3677 文件（Java 框架 + resources）
04 Java 字符串去混淆：ILil.IL1Iii.IL1Iii(byte[],key) 逐字节 XOR 求值器 → 12,283 条 / 265 文件
05 解 script.lrj：zipfile + cp437→utf-8 改条目名 → 74 条目（15 脚本 + 2 插件 + 界面 + 1330 模板图）
06 运行期目录取证 /data/local/tmp/lrwork/… → 确认 unzip 落 script/bin
07 libengine.so 静态分析（Ghidra 19,660 函数）→ Lua 5.3 + kaguya + luaN_*；字符串为运行期解密表
08 运行期插桩（frida-server 16.7.19）：5 进程轮询 + :sc 854 MB 转储 → 无 Lua 明文
09 拉热更新包 files/script.lrj（7.53 MB）对比 APK 内 6.94 MB 包 → 插件 lua 字节级相同
10 算 libengine.so md5 = 149b006a…，与 com.xingchennzhushou 完全相同 → 直接套其偏移
11 挂钩 luaZ_read@+0x4ace0f 抓解密后字节码流 + LoadFunction@+0x4acfe3 序列化 Proto → 首轮 7 chunk
12 pkill :sc 后重新点火 → 第二轮凑齐 15 chunk → 14 个 unluac 成功
13 反汇编 LoadFunction 定 Proto.source@0x1C0 → 读模块名 → chunk_module_map.tsv
14 定 k 偏移：11 个候选各出一份 chunk 再 unluac，只有 0x168 能编译
15 抓 k 表原始 TValue：sizek=397，实测 TString len@0x10 / data@0x20 → 修正 readLuaStr
16 挂钩 luaS_newlstr@+0x49c23e 抓串 → 1102 条（132 中文 / 501 ASCII / 6 路径）
17 已知明文攻击 A0_0 表：6848 组配对，XOR key 最高频次 x4 → 判为模块自有数据表
18 按模块重命名归档 lua_source_named/ + 15 chunk 备份
19 出报告：逆向分析报告（9 KB）+ 脚本模块画像（4 KB）
```

## 2. 分步详解

### 阶段 A · 入库与定性

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 01 | APK 入库 | adb 从 LDPlayer9 `emulator-5556` 拉取 | SHA256 `04CB992A…C0C43` / 165,053,661 B | `01_原始文件/base.apk` + `SHA256SUMS.txt` |
| 02 | 判宿主 | 看包名命名空间与 assets | `com.main.*` + `com.nx.assist.*` + `ILil.*`、`script.lrj`、`libengine.so` | 定性 E07a |
| 03 | 反编译 | jadx 1.5.5 | 3677 个文件输出 | `02_反编译产物/jadx/` |
| 04 | Java 串去混淆 | 自写求值器复现 `ILil.IL1Iii.IL1Iii(byte[], String key)`：逐字节 XOR、key 循环、嵌套 ≤4 层 | 还原 12,283 条明文 / 265 个文件 | `03_分析记录/strings_all.json` |

### 阶段 B · 静态解包

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 05 | 解 `assets/script.lrj` | `zipfile` + `filename.encode('cp437').decode('utf-8')` | 74 条目：15 脚本 + 2 插件 + `界面/`(index.html 480 KB、tailcssjs.js 407 KB、2 `.ui`、56 图) + `资源/*.rc` 3.79 MB | `02_反编译产物/lrj_extract/` |
| 06 | 运行期目录取证 | root shell 读 `/data/local/tmp/lrwork/com.heifeng.wulinwaizhuanlvse/` | `script/bin/{entry.json,脚本,界面,插件,资源}` 已解包，1300+ 模板图 | `02_反编译产物/runtime_extract/` |
| 07 | 引擎静态分析 | Ghidra headless，x86_64，19,660 函数 | 确认内嵌 Lua 5.3 + kaguya + `luaN_*`；`Lua 5.3` / `entry.json` 的 xref 全 0 = 字符串来自运行期解密表 `FUN_005accce`；`0x5907c2` 为 undump/parser 入口 | Ghidra 工程 `<local-archive>` |

### 阶段 C · 动态取证与跨案例复用

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 08 | 全量内存取证 | frida 16.7.19：5 进程轮询 + `:sc` 854 MB 转储 | 全程无 Lua 字节码头、无脚本源码文本 | E 系列笔记 |
| 09 | 热更新包对比 | 拉 `files/script.lrj`（7.53 MB）比 APK 内 6.94 MB 包 | `插件/老狼孩插件懒人ROOT版.lua` 字节级相同；15 个 `脚本/*.lua` 尺寸全变 | 密钥与构建无关的假设 |
| 10 | 跨案例复用 | `md5sum libengine.so` | `149b006a2f22347580a22928efd02e8b`（8,922,760 B），与 `com.xingchennzhushou` 完全相同 | 偏移表直接继承 |

### 阶段 D · 抓 Proto 出 chunk

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 11 | 抓解密后字节码流 | Interceptor.attach `luaZ_read = +0x4ace0f`（引擎先吃掉首字节 `0x1B`） | 取到连续字节流 | `frida/zread_dump.js`、`grab_stream3.py` |
| 12 | 序列化 Proto | hook `LoadFunction = +0x4acfe3`，按 Proto 字段偏移重打包 | `0x144 sizecode / 0x150 sizep / 0x108 maxstack / 0x170 code / 0x168 k / 0x198 p`；首轮 7 chunk → 重启后 15 chunk | `frida/serialize_proto.js`、`grab_proto.py`、`rebuild_chunks2.py` |
| 13 | 读模块名 | 反汇编 `LoadFunction`，`4ad151: movq %rbp,0x1c0(%r12)` | `Proto.source@0x1C0`（不是 `0x0`）→ 每个 chunk 都读出模块名 | `03_分析记录/chunk_module_map.tsv` |

### 阶段 E · 偏移校准

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 14 | 定 `k` 偏移 | 11 个候选偏移各序列化一份 chunk 再跑 unluac | 只有 `k=0x168` 能反编译，其余 `sizek=0` | 候选排除记录 |
| 15 | 定 TString 布局 | 抓 `k` 表原始 TValue | `sizek=397`；`Sa1sUM8TVu==`（长度 12）落在 `0x10` → `len@0x10(u64)`、`data@0x20` | 修正后的 `readLuaStr` |

### 阶段 F · 字符串定性与归档

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 16 | 抓运行期串 | hook `luaS_newlstr = +0x49c23e`（`(L, const char*, size_t)` 直接给明文） | 一次运行 1102 条：132 中文 / 501 ASCII / 6 路径；主入口 `…/脚本/黑风武林外传绿色版.lua` | `frida/probe_newlstr.js`、`strings_cjk.txt`、`strings_ascii.txt`、`strings_path.txt` |
| 17 | 已知明文攻击 | 6848 组配对求 XOR key | 最高频次仅 4 次 = 偶然 → 225 条 base64 是模块自有数据表，不是 UI 文案 | 排除记录 |
| 18 | 按模块归档 | `normalize_and_profile.py` + unluac | 12 模块 785,350 字符 / 34,347 行 / 500 函数 | `02_反编译产物/lua_source_named/` + 15 chunk 备份 |
| 19 | 出报告 | 手写 | 两份 md 落 `05_报告/` | `黑风武林外传绿色版_逆向分析报告_20261107.md`、`脚本模块画像_20261107.md` |

## 3. 关键判据

1. **同族 so 复用成立**：`libengine.so` md5 = `149b006a2f22347580a22928efd02e8b`，与 `com.xingchennzhushou` 字节完全相同；套用其 `luaZ_read=+0x4ace0f` / `LoadFunction=+0x4acfe3` 后一次点火即出 chunk，不是"看着像同一个壳"。
2. **`k` 在 `0x168`**：11 个候选偏移各产一份 chunk 再 unluac，只有 `k=0x168` 能反编译成功，其余 `sizek=0` —— 单变量排除，不是猜。
3. **TString 布局**：抓 `k` 表原始 TValue 得 `sizek=397`，常量 `Sa1sUM8TVu==` 长度 12 出现在偏移 `0x10` → `len@0x10(u64)`、`data@0x20`；按真实长度读串，`readUtf8String(24)` 超长会返回 null。
4. **脚本无字符串加密**：hook `luaS_newlstr(+0x49c23e)` 一次运行捕获 1102 条串，132 条含中文（`被人嘎次数`/`清除缓存`/`主线时间`），并直接给出主入口路径 `…/脚本/黑风武林外传绿色版.lua`。
5. **密文差异 ≠ 换密钥**：`插件/老狼孩插件懒人ROOT版.lua` 在 APK 内 6.94 MB 包与热更新 7.53 MB 包之间字节级相同，而 15 个 `脚本/*.lua` 尺寸全部变化 → 差异来自脚本内容更新。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 报告定稿写「L3 脚本正文**未取得**，解密在 native 且瞬态」，并给了三条待选路线 | 不是拿不到：`luaZ_read`/`LoadFunction` 一处挂钩就出 chunk。轮询扫内存 + 854 MB 全量转储抓不到，是因为 Lua 只要 Proto、字节码缓冲马上释放 |
| 首轮只抓到 7 个 chunk，当成全部 | `:sc` 常驻且**同一 chunk 只 read 一次**，二次运行不再有流；`pkill :sc` 后主进程自动重建，20 ms 轮询重新点火才凑齐 15 个 |
| 判「脚本字符串被二次加密」，还做了 6848 组已知明文配对找统一 key | 字符串本来就是明文；那 225 条 base64 是模块自带的二进制数据表，跟 UI 文案无关 —— 先证伪"加密"假设再花力气破 |
| 两次「搜索汉字」判中文字面量 = 0，据此认为字符串缺失 | 双重假阴性：① PowerShell `java … 1> file` 把输出写成 UTF-16LE，按 UTF-8 读全乱码；② unluac 把非 ASCII 输出成十进制转义 `\230\150\185`（= 「新」）。判内容先看十六进制 |
| 试 `data@0x20` 读到堆垃圾，一度又怀疑有二次加密 | 偏移本来就对，是读法错：必须先按 `len@0x10` 取真实长度再读 `0x20` |
| `zipfile` 解 `script.lrj` 得到 cp437 乱码、含非法路径字符导致解包中断 | ZIP 条目名是 UTF-8 但**未置 UTF-8 标志**，必须 `filename.encode('cp437').decode('utf-8')` |
| Ghidra 里 `Lua 5.3` / `entry.json` 的 xref 全是 0，疑为符号被 strip | 不是 strip：这些串在**运行期解密表**里（`FUN_005accce`，key 从 `.rodata 0x6789c0` 起 30 字节循环 XOR） |
| 规模数据两套：1,589,126 字符 / 60,512 行 vs 785,350 字符 / 34,347 行 | 前者是 UTF-16LE 字节数（1,570,728 B ÷ 2 = 785,350 字符），**以 785,350 / 34,347 为准** |
| 插件模块 `serialized_24318_1` 反编译抛 `IllegalStateException` | 未解决：需按 chunk 校准 maxstack / upvalue 数 |
| `工具.lua`、`任务怪.lua`、`event2.lua` 三个模块本次未触发加载 | 模块加载由脚本运行路径决定，点火顺序不变就不会出现 |

## 5. 可复用到别处

1. **先算 md5 再动手**：懒人精灵类目标第一件事是 `libengine.so` 的 md5。同族 so 字节相同，偏移表、hook 脚本、chunk 头长度（69 字节，标准 Lua 5.3 只有 31）全部可继承，省掉一轮 Ghidra。
2. **抓流挂读取口，不挂解密函数**：`luaZ_read` 拿的是解密**之后**的字节，比定位解密算法便宜一个数量级；序列化点选在引擎重建 Proto 之后，直接得到可 unluac 的标准 chunk。
3. **偏移用单变量排除法定**：候选字段一个个换、其余保持，只认"能反编译成功"这一个判据。多变量一起动，出问题分不清是谁的错。
4. **常驻进程的抓取要循环点火**：`:sc` 类宿主常驻但 chunk 只 read 一次，必须 `pkill` + 轮询重建 + 重放启动序列，一次运行不代表全集。
5. **判"有没有明文"只认十六进制**：文本搜索在 PowerShell 重定向（UTF-16LE）和 unluac 的 `\ddd` 转义面前会连续假阴性。先 `xxd`/`Format-Hex` 看字节，再谈编码。

## 6. 产物清单

```
02_反编译产物/jadx/                      Java 全量 3677 文件 + AndroidManifest + resources
02_反编译产物/apk_unzip/                 assets / libs / res
02_反编译产物/lrj_extract/               script.lrj 74 条目全量（脚本/界面/插件/资源）
02_反编译产物/runtime_extract/           运行期解包（含 资源/res/ 1330 张模板图）
02_反编译产物/lua_source_named/          12 模块源码（785,350 字符，UTF-8）+ 15 chunk 备份
03_分析记录/strings_all.json             12,283 条去混淆字符串
03_分析记录/strings_cjk.txt              132 条中文串
03_分析记录/strings_ascii.txt            501 条 ASCII 串
03_分析记录/strings_path.txt             6 条路径串
03_分析记录/chunk_module_map.tsv         15 chunk → 模块名映射
03_分析记录/manifest_artifacts.json      105 个产物 size + sha256
03_分析记录/notes/E01-E14_分析笔记.md    证据编号笔记 + 4 张运行截图
03_分析记录/scripts/                     15 个可复现脚本
03_分析记录/scripts/frida/zread_dump.js      抓解密后字节码流
03_分析记录/scripts/frida/serialize_proto.js  Proto → 标准 chunk
03_分析记录/scripts/frida/serialize_proto2.js
03_分析记录/scripts/frida/probe_newlstr.js   luaS_newlstr 抓明文串
03_分析记录/scripts/grab_stream3.py
03_分析记录/scripts/grab_proto.py
03_分析记录/scripts/rebuild_chunks2.py
03_分析记录/scripts/normalize_and_profile.py
05_报告/黑风武林外传绿色版_逆向分析报告_20261107.md
05_报告/脚本模块画像_20261107.md
```
