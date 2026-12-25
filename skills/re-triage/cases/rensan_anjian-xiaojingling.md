---
name: case-rensan-anjian-xiaojingling
description: "忍三脚本（按键小精灵 mymacro 引擎 + 自研整文件加密壳）逆向流程案例。19 步：PE 结构普查与 overlay 熵剖面判 P06 → 引擎日志定 E07c → TEMP 独占 tmp 不可复制改走内存映射 → 提权 dump 43 MB 映射区 → 切出 43.4 MB ZIP → qmcfile ZipCrypto 密码全量排除 → 按 0x08088405 定位 update_keys/decrypt_byte 三函数 → hook DLL 注入失败搁置 → 主进程扫不到脚本后修正为扫引擎子进程 Runner.exe → 命中 18 区 → 三层混淆还原（字符数组 → 52 种 token 符号化 → Chr(N Xor K) 高字节前导 GBK）→ 403 条图像模板抽取。用于教学『壳内脚本容器 + 内存找明文 + 自研三层混淆』的完整闭环。触发词：忍三脚本、按键小精灵、mymacro 2014.06.19549、qmcfile、ZipCrypto 0x08088405、Runner.exe 扫内存、52 种 token、Chr(N Xor K) 高字节、图像模板 ARRAY。"
metadata:
  version: 1
  case: "逆向/Windows/rensan_anjian-xiaojingling"
---

# 忍三脚本（按键小精灵 mymacro）— 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标 / 包名 | `rensan_忍三脚本_20261105.exe`（桌面目录「杀死忍者」）；目标游戏包名 `com.pandadastudio.ninjamustdie3` |
| 大小 / SHA256 | 81,071,061 B（77.3 MB）/ `FB66F2895DA32946B5C11014D214276EDEDC9FF7C7F2729ED47275C6EBFD8003` |
| 引擎 | **E07c 按键小精灵 mymacro**（`2014.06.19549 / 1.1.0.19486`，日志 `%TEMP%\QMLog\`） |
| 验证 | **A07?**（脚本层卡密 + 异地登录 + 试用卡 + 到期时间 + HTTP `APILIST` 随机轮询；未取出接口路径，矩阵硬指纹未命中，未落地验证） |
| 壳 | **P06 自研整文件加密**（6 个 RWX 节、overlay 熵 8.00）+ **P09 qmcfile 脚本容器** |
| 结果 | ✅ 脚本三层混淆全破 + 403 条图像模板还原；`qmcfile` ZipCrypto 密码未破（不影响，明文从引擎内存拿到） |

## 1. 流程总览

```
①入库（81,071,061 B / SHA256 落盘） → ②PE 结构普查（x86 PE32 / 6 节全 RWX / 入口桩）
→ ③overlay 熵剖面（78,224,853 B，8.00/8.00/7.99）→ 判 P06
→ ④运行 + 读 %TEMP%\QMLog\20261106.log → 引擎定 E07c
→ ⑤TEMP\73e6686.tmp（41.3 MB 进程独占）复制失败 → 改内存映射
→ ⑥提权 OpenProcess（非提权返回 5）+ 内存区域枚举 → ⑦dump 映射区 0x06755000（43.44 MB）
→ ⑧偏移 0x20 起切 ZIP → 单条目 qmcfile 50,593,172 B / flags 0x0009 / method 8
→ ⑨密码全量排除（20 候选 + 1,212,583 串，0 命中） → ⑩按 0x08088405 定位 ZipCrypto 三函数
→ ⑪Hook DLL 构建与注入（UCRT → -nostdlib）→ 注入失败，搁置
→ ⑫主进程全内存扫描（129.8 MB / 8 区）→ 脚本不常驻 ← 错判点
→ ⑬修正：扫引擎子进程 Runner.exe（57.7 MB / 18 区）→ 命中 → ⑭按可打印比例 >95% 抽 VBS（1,963 KB）
→ ⑮第1层：Split(Space(19413)) 字符数组拼回 19,414 字符 → ⑯第2层：52 种 token（962 处）→ F/V/S/P 编号
→ ⑰第3层：Chr(N Xor K) + 高字节前导 GBK → 可读 VBS → ⑱图像模板 403 条抽出（CSV + TXT）
→ ⑲内容定性：插件依赖 / 模拟器检测 / 授权模型
```

## 2. 分步详解

### 静态段（①–④）：先定壳，再从引擎日志反推脚本语言

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| ① | 入库 | intake + SHA256 | 81,071,061 B，`FB66F289…FD8003` | `01_原始文件\` + `SHA256SUMS.txt` |
| ② | PE 结构普查 | PE 头解析 | x86 PE32；6 节，节名随机化（`ktyamuls`/`izqvpvaf`），**全部 RWX**；入口 RVA `0x747000` 在最后一节、raw 仅 512 B；镜像基址 `0x400000`；导入表仅 `kernel32.dll`+`comctl32.dll`；时间戳 `0x61B629CE`(2021-12-12) | 判定自研壳 |
| ③ | overlay 熵剖面 | 分区熵计算 | PE 数据 2,846,208 B；overlay **78,224,853 B**，三段熵 **8.00 / 8.00 / 7.99**；overlay 头 `01 00 00 00 \| 48 01 00 00 \| 密文` | **P06 定性** |
| ④ | 引擎定性 | 运行 + 读 `%TEMP%\QMLog\20261106.log` | `PROTOCOL_VER:002` / `CORELIB_HOST_ID:003` / `ProductName: mymacro` / 版本 `2014.06.19549/1.1.0.19486` | **E07c 定性**（主进程 pid 17956 → 子进程 `Runner.exe` pid 21448） |

入口首指令（位置无关桩，自研 packer loader）：
`83 EC 04 50 53 E8 01 00 00 00 CC 58 89 C3 40 2D 00 F0 15 00`
= `sub esp,4 / push eax / push ebx / call $+5 / int3 / pop eax / mov ebx,eax`。

### 动态取包（⑤–⑨）：tmp 拿不到，就从映射区切

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| ⑤ | 追运行时解包落点 | 进程文件句柄观察 | `TEMP\73e6686.tmp` 41.3 MB，进程独占锁，`Copy-Item` 与 `FileShare.ReadWrite` 均失败 | 排除直接复制 |
| ⑥ | 提权打开进程 | `OpenProcess` | 非提权返回 **5（拒绝访问）**（目标高权限运行） | 提权 dump 前提确立 |
| ⑦ | dump 映射区 | `rensan_region_dump.py` | 文件映射到内存 RW 区 **0x06755000**，43.44 MB | `rensan_region_06755000_43MB.bin`（45,547,520 B） |
| ⑧ | 切 ZIP | 搜 `PK\x03\x04` | 偏移 **0x20** 起，单条目 `qmcfile` 50,593,172 B（压缩 45.5 MB），`flags=0x0009`、`method=8` deflate | `rensan_package.zip`（45,547,046 B） |
| ⑨ | 密码全量排除 | `rensan_zipcrypto_scan3.py` | 20 个候选（`&h8PwdX`/`qmcfile`/`mymacro`/`rensan`/版本号…）**0 命中**；再从 15 个 dump 提 **1,212,583** 个候选串（ASCII+UTF-16LE），12 字节头校验 + 64 KB inflate 验证 **0 命中** | 密码不在内存 ASCII |

加密头实测 `06 23 ed 75 79 0f 2d 68 ef 38 88 7e`，`dosTime=0x0AFA` → 校验字节 `0x0A`。

### ZipCrypto 函数定位 + hook（⑩–⑪）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| ⑩ | 定位三函数 | 搜常量 `0x08088405`(134775813) | 命中文件偏移 **0x2F876** → `update_keys` VA `0x00B3083C`；`decrypt_byte` VA `0x00B3088E`；`decrypt_byte_and_update` VA `0x00B308B0`；CRC 表基址 `0x00A78AB8`（`0xEDB88320`/`0x77073096` 均命中） | 定位结论（见 E02） |
| ⑪ | hook 抄初始密钥 | ctypes 注入（`OpenProcess→VirtualAllocEx→WriteProcessMemory→CreateRemoteThread`） | 计划：`0x00B3088E` 首调时抄 `[eax]`/`[eax+4]`/`[eax+8]`；实测 `LoadLibrary` 返回 **0**（先 UCRT 依赖、后 `-nostdlib` 版仍失败） | `04_开发改造\rensan_keydump*.dll` 至第 12 版，**无密钥产物** |

### 找明文（⑫–⑭）：扫错进程 → 改正

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| ⑫ | 主进程全私有内存扫描 | `rensan_fullscan.py` | 129.8 MB，8 区命中；但 `QMLibrary`/`PluginCall`/`UIPackage` **0 命中** | 判定「脚本非常驻主进程」 |
| ⑬ | **改扫引擎子进程 Runner.exe** | 同上，pid 12712，工作集 56 MB | 57.7 MB 私有内存，**18 区命中**；`0x06740000`(1.00 MB) 与 `0x0E7E0000`(4.74 MB) 同时含 `Dim`/`End Sub`/`End Function`/`QMLibrary`/`PluginCall`/`HotkeyMode` | 命中区落盘 |
| ⑭ | 抽 VBS 文本 | `rensan_extract_script.py`，按可打印比例 **>95%** 过滤 | 1,618,213 字符 | `rensan_script_text_20261106.txt`（2,009,734 B） |

### 三层混淆还原（⑮–⑰）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| ⑮ | 字符数组还原 | `rensan_join_chars.py` | `Data = Split(Space(19413))` + `Data(n)="x"` 逐字符；按序号拼接得 **19,414 字符，0 缺失** | `rensan_script_joined_20261106.txt`（24,014 B） |
| ⑯ | token 符号化还原 | `rensan_survey_tokens.py` + `rensan_deobfuscate.py` | **52 种 token，962 处**（`` [＾！＾] ``/`` [(＾C＾)] ``/`` [］`a`［] ``…）→ 替换为 F/V/S/P 编号 | `rensan_token_legend.txt`（1,466 B）、`rensan_script_readable_20261106.vbs`（16,638 B / 178 行） |
| ⑰ | XOR + GBK 解码 | `rensan_final_clean.py` | `Chr(N Xor Sxx)`，`S01..S21 = 0-9`；`v>0xFF` 拆 `(v>>8)&0xFF`+`v&0xFF` 追加，**最后整体 GBK 解码** | `rensan_script_final_20261106.vbs`（15,373 B / **207 行**） |

### 资源与定性（⑱–⑲）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| ⑱ | 图像模板抽取 | `rensan_extract_templates.py` | **403 条** `ARRAY("描述", 相似度, x1,y1,x2,y2, "主色-偏色", "偏色表", 类型)`；相似度 `0.9:296 / 1.0:55 / 0.95:23 / 0.8:13`；坐标 x 2..1263 / y 1..684（1280×720） | `rensan_image_templates_20261106.csv`(82,230 B) + `.txt`(50,511 B) |
| ⑲ | 内容定性 | 读还原脚本 | 插件 `A_DM`(大漠)/`A_OPENCV`，`QMLibrary.PluginCall` 包装、`dx.graphic.2d`；模拟器检测读 `HKCU\Software\ChangZhi2\dnplayer` 与 `leidian\ldplayer` 的 `dnconsole.exe`，写 `DimEnv_VM_Dir`；授权 = 卡密 + 异地登录 + 试用卡 + 到期时间；网络 `APILIST` 随机取址（抗封）；泄漏原始路径 `F:\按键精灵2014(去广告而已)\…\QMScript\忍者必须死3\忍三脚本1.Q` | 见 E03/E04 |

## 3. 关键判据

1. **P06 的三条硬证据**：overlay 78,224,853 B 三段熵 **8.00 / 8.00 / 7.99**；节数 6 且**全部 RWX**、节名随机化；入口 RVA `0x747000` 落在最后一节而该节 raw 仅 **512 B**，入口首指令是 `call $+5 / int3 / pop eax` 取 EIP 桩。
2. **ZipCrypto 函数定位可复现**：全局搜 int 常量 `0x08088405` → 唯一命中文件偏移 `0x2F876`；`decrypt_byte` 的 12 字节特征 `8B 48 08 81 E1 FD FF 00 00 83 C9 02` 唯一；CRC 表基址 `0x00A78AB8`。
3. **密码结论反向证明**：1,212,583 个候选全部过 12 字节 ZipCrypto 头校验 + 64 KB inflate 实测，**0 命中**；早期两次「命中」（`Zis|}`、`(-t`）被真实解压否定 → 密码不是 dump 里现成的字符串。
4. **扫错进程的反证**：主进程 129.8 MB 私有内存 8 区命中却 `QMLibrary`/`PluginCall`/`UIPackage` **0 命中**；换成 Runner.exe 后 57.7 MB 内 18 区命中且 `0x06740000`/`0x0E7E0000` 同含 `Dim…QMLibrary/PluginCall` → 脚本由引擎子进程解密并常驻。
5. **第 3 层解码的硬验证**：`0xC9F1 0xC3CE 0xB8A8 0xD6FA` → 字节 `C9 F1 C3 CE B8 A8 D6 FA` → GBK「**神梦辅助**」；另三种解法（`chr(v)` 直拼→`짱쏎뢨훺`、`v&0xFF`→`裎`、`v>>8`→`擅钢`）均被实测排除。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| E01/E02 一直扫主进程找脚本明文 | 脚本由引擎子进程 **Runner.exe** 解密并常驻；扫子进程立刻命中（18 区 vs 主进程 0 处 PluginCall） |
| 第 3 层先试 `chr(v)` 直拼 | 得韩文乱码 `짱쏎뢨훺`；正解是拆双字节、**高字节在前**再整体 GBK |
| 取 `v & 0xFF` 当字节流 | 仍是乱码（`裎`），字节序反了 |
| 取 `v >> 8` 当字节流 | 仍是乱码（`擅钢`），高位单字节丢信息 |
| 20 个候选密码直接试 ZipCrypto | 全未命中，含疑似串 `&h8PwdX`；后续 1,212,583 串全量试算也是 0 命中 |
| 两次「密码命中」`Zis|}`、`(-t` | **假阳性**，被真实解压否定 |
| MinGW gcc 默认构建 hook DLL | 依赖 5 个 `api-ms-win-crt-*` API-set，目标进程 `LoadLibrary` 返回 **0**；改 `-nostdlib -nostartfiles -Wl,-e,_DllMain@12` + 只用 `CreateFileA/WriteFile/lstrlenA`，导入表仅 `KERNEL32.dll`（11,620 B） |
| 以为 `-nostdlib` 版就能注入 | 注入端 `LoadLibrary` 仍返回 0；补 `--dynamicbase:no`/`--disable-reloc-section`/`-static` 共 12 版 DLL（最大 45,825 B），目录内**无密钥产物** → 密钥路线搁置，改从引擎内存取明文 |
| 直接复制 TEMP 的 41.3 MB tmp | `Copy-Item` 与 `FileShare.ReadWrite` 全失败（进程独占）→ 只能读内存映射区 |
| 非提权跑 dump 脚本 | `OpenProcess` 返回 **5**；bat 必须 **GBK 编码**且 PID 与命令行同一行（分行则 python 只收到脚本路径） |
| E04 记 `rensan_script_final` 为「193 行」 | 实际文件 **207 行**，README 的 207 行才正确（同文件 15,373 B） |

## 5. 可复用到别处

1. **独占 tmp 不要硬抢**：`TEMP\*.tmp` 被进程独占时，改定位它的**文件映射 RW 大区**（本例 0x06755000 / 43.44 MB），dump 一次即得完整包，比抢句柄稳。
2. **脚本类目标先问「谁执行脚本」**：主 exe 往往只负责壳+UI+解包，明文在引擎子进程（Runner.exe / 模拟器进程）。扫内存前先看子进程树与引擎日志（`%TEMP%\QMLog\`）。反证法可用「PluginCall/QMLibrary 命中数」区分壳进程与引擎进程。
3. **ZipCrypto 不必破密码**：用 `0x08088405` + `0xEDB88320` 定位 `update_keys`/`decrypt_byte`，在 `decrypt_byte` 首调抄 `key0..key2` 即可离线解全量；密码穷举只在「候选串规模化 + 12 字节头校验 + inflate 实测」三重验证下才有意义，否则全是假阳性。
4. **混淆解码先做小样本双向验证**：先拿 4 个已知字符（`0xC9F1 0xC3CE 0xB8A8 0xD6FA`）确认字节序与编码，再跑全量；字节序一旦猜错，全量输出全是乱码、排查成本极高。
5. **提权 dump 三件套**：提权 shell + bat 用 GBK 写 + PID 与命令行同一行；缺任一条脚本静默收不到参数。

## 6. 产物清单

```
01_原始文件\rensan_忍三脚本_20261105.exe          81,071,061 B   SHA256 FB66F289…FD8003
01_原始文件\SHA256SUMS.txt
02_反编译产物\rensan_script_final_20261106.vbs    15,373 B / 207 行  ★ 最终反混淆脚本
02_反编译产物\rensan_script_readable_20261106.vbs 16,638 B / 178 行  中间产物（变量名已换、字符串未解）
02_反编译产物\rensan_script_joined_20261106.txt   24,014 B           第1层 19,414 字符
02_反编译产物\rensan_script_text_20261106.txt     2,009,734 B        内存抽出的原始文本
02_反编译产物\rensan_script_rebuilt_20261106.txt  12,551 B
02_反编译产物\rensan_token_legend.txt             1,466 B            52 种 token 对照表
02_反编译产物\rensan_image_templates_20261106.csv 82,230 B + .txt 50,511 B   403 条图像模板
02_反编译产物\rensan_package.zip                  45,547,046 B       从映射区切出的 ZIP
02_反编译产物\qmcfile_dec_raw.bin                 45,546,892 B       02_反编译产物\忍三脚本1.Q 2,886 B
03_分析记录\dump\rensan_region_06755000_43MB.bin  45,547,520 B       映射区整块
03_分析记录\dump\rensan_region_00B01000_2888KB.bin 2,957,312 B      解包后模块（含 ZipCrypto 三函数）
03_分析记录\dump\rensan_hit_*.bin (23 个) / rensan_mem_*.bin (12 个)  命中区与大区镜像
03_分析记录\notes\E01_静态普查与动态解包 / E02_ZipCrypto定位与密钥hook尝试 / E03_脚本明文到手 / E04_脚本完全还原（均 _20261106.md）
03_分析记录\scripts\rensan_fullscan.py ★ 必须扫 Runner.exe / rensan_join_chars.py / rensan_deobfuscate.py / rensan_final_clean.py / rensan_extract_templates.py
04_开发改造\rensan_keydump*.c / *.dll              12 版 hook（注入失败，仅存档）
```
