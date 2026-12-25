---
name: case-fishingcat-ziyan
description: "「钓鱼猫」自动钓鱼客户端 v1.8.6 的 Nuitka 原生逆向：无 .pyc 可反编译，改走常量池记录 `C<3B flags>a<名>\\0` 还原 17 模块 / 13 类 / 337 方法 / 281 函数；静态「零引用」被运行期 RPM 扫描推翻，再靠本地 Flask 5000 只读收割 54 项参数与状态契约；触发词：FishingCat、钓鱼猫、自研、Nuitka、拴Q、ShuanQ、俄罗斯钓鱼4、常量池零引用"
metadata:
  version: 1
  case: "逆向/Windows/FishingCat_自研"
---

# 钓鱼猫（FishingCat）客户端 v1.8.6 — 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标 / 包名 | `FishingCat.exe`（《俄罗斯钓鱼4》自动钓鱼客户端），PE32+ / x86-64，11,308,032 B，12 段，ImageBase `0x140000000`，入口 `0x140001017` |
| SHA256 | `51C7C822947CDAAB232489C140BBAD878454385AD0A6C831B35E8D669461B027`（updater 见 `01_原始文件\SHA256SUMS.txt`） |
| 引擎 | **E04 Nuitka**（Python 3.10 → MinGW GCC 15.2.0 原生，导入 `python310.dll` 271 项） |
| 验证 | **A07 自建 HTTP REST 授权**（拴Q / ShuanQ：AES + MD5 + 参数签名 + 心跳 + 机器码 + 解绑） |
| 壳 | **P00 无壳**（无 UPX / 无 VMP / 无载荷段；保护是应用层 `backend.anti_debug`·`guard`·`anti_capture`） |
| 结果 | 符号面与常量面复原完成：**4,216 个函数 C 伪码（43.4 MB）** + **281 个函数名/形参/局部变量/中文字符串** + **34 端点** + **54 项运行期参数（含全部阈值）**；**Python 函数体不可复原（定死）** |

## 1. 流程总览

```
1 资产盘点/依赖导出(137 条) → 2 PE 画像+打包判定(NUITKA×60) → 3 REA 6.3.0+Ghidra 12.1.4 试跑(139 s/条)
→ 4 capstone xref 索引(89,638 RIP)+常量池解析(qualnames 15,482) → 5 符号面重建(13 类/337 方法/13 骨架)
→ 6 接口与常量清单(34 端点+17 授权锚点+4 网络锚点) → 7 破译代码对象记录格式(1,205 条/281 应用函数)
→ 8 REA 批量反编译 16 代表函数(12 成功) → 9 端点→处理函数对照(30 本地+4 远端+6 动态段)
→ 10 Ghidra headless 全量导出(4,216/4,476, 2,210 s, 持久工程) → 11 调用图锚点(jsonify 命中, 逐函数贴名失败)
→ 12 零引用 7 法复核 + Ghidra ReferenceManager 权威确认 → 13 查清常量访问机制(.data 148 条索引记录)
→ 14 运行期 RPM 扫描(3,262 区/2,289.7 MB) 推翻「死数据」 → 15 活体 API 收割(Flask 5000 只读)
→ 16 出报告 → 17 外围：10239 台账 ↔ peanut.db 一致性修复
```

## 2. 分步详解

### 阶段 A · 入库与打包判定（1–3）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 资产盘点、依赖导出、授权样本归档 | 遍历发行目录 55,944 文件 / 3.93 GB | 依赖条目 137 条 | `03_分析记录\资产与更新清单.md`、`02_反编译产物\requirements_from_dists.txt`、`01_原始文件\*` |
| 2 | PE 画像 + 打包器判定 | pefile / DIE / 字符串 | 导入 `python310.dll` 271、`.text` `0x140001000`–`0x14073b000`（7,577,600 B）、`.reloc` 结束即文件尾（无载荷）⇒ 非 onefile | `03_分析记录` 画像记录 |
| 3 | REA 试跑（每命令重新导入+全量分析） | `rea@6.3.0` + Ghidra `12.1.4`，provider `ghidra` | 单命令实测 138.9–139 s；`--snapshot` 仅 4.5 KB 不缓存分析库 ⇒ 不适合大批量 | `02_反编译产物\rea\analyze|inspect|decompile`（含 evidence_id） |

### 阶段 B · 常量池与符号面（4–7）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 4 | capstone 自建 xref 索引 + Nuitka 常量池解析 | `scripts\build_xrefs.py`、`scripts\parse_const_pool.py`，按「tag 1 字节 + 控制字节续剥」对齐条目流 | RIP 引用 89,638 / 函数 4,453 / 8 字节指针 1,217；NUL 块 46,125 → 限定名 15,482（唯一名 7,460）；8 个探针全命中（`backend.fishing_controller`/`ShuanQApiClient.sendRequest`/`CloudCore._verify_envelope` 等） | `02_反编译产物\xrefs\`、`03_分析记录\qualnames.tsv` |
| 5 | 符号面重建 + 骨架生成 | `scripts\build_symbol_artifacts.py` | 应用类 13 / 方法 337 / 模块 17 | `02_反编译产物\符号\`（应用符号表 86 KB、`methods.tsv`、`classes.tsv`、`modules.tsv`、13 个 `class_*.py`、`app_modules.py`） |
| 6 | 接口与常量清单（含授权链） | `scripts\build_api_manifest.py` | 34 端点 + 17 授权锚点 + 4 网络锚点，逐条带文件偏移与 VA（例 `/api/start` @ file `0xa1d0c3` / VA `0x140a1e6c3`） | `03_分析记录\接口与常量清单.md` |
| 7 | 破译 Nuitka 代码对象记录格式 | `scripts\build_function_manifest.py`：`C<3B flags>a<函数名>\0` + `a`/`u`/`T<n>`/`D<n>` 项（`D<n>` = Flask 返回 JSON 结构） | 记录 1,205 条 / 895 唯一名 → 281 个应用函数带名+变量+中文串（`api_start` 串 `系统未初始化`/`钓鱼已经在运行中`；`save_user_config` 含 77 个配置键） | `03_分析记录\nuitka_records.tsv`、`函数清单.tsv`、`02_反编译产物\符号\函数清单.md`（135 KB） |

### 阶段 C · 反编译与对位（8–11）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 8 | REA 批量反编译 16 个代表函数 | `rea decompile <VA>` | **12 成功 / 2 失败（函数过大，如 `0x140457b90` = 105,173 B → `execution_failure`）/ 2 未完成**；输出 UTF-16LE + BOM | `02_反编译产物\rea\c\`（最大 3.6 MB 伪 C） |
| 9 | 端点 → 处理函数对照 | 交叉 `方法名 ↔ api_* 记录` | 30 个本地 Flask 路由 + 4 个客户端外呼远端路径（`/api/card_app/*`）+ 6 个动态段（`api_route_create/_update/_delete/_replay`、`api_trolling_routes_save/_delete`） | `03_分析记录\端点处理函数对照表.md` |
| 10 | Ghidra headless 全量导出（持久工程） | `scripts\ExportAll.java`（真 Ghidra，非 REA） | `total=4476 ok=4216 fail=5 skipped=255 elapsed=2210 s`，43.4 MB，最大单文件 901,643 B；`pool_xrefs.tsv` 仅表头 | `03_分析记录\ghidra_proj\`、`02_反编译产物\ghidra_export\`（`index.tsv` + `functions\*.c`） |
| 11 | 调用图锚点 + 贴名实验 | `scripts\call_graph_anchors.py` | `FUN_1406b83b0` = `jsonify`，被 32 函数调用，其中 **31 个密集落在 `0x1406c91d0`–`0x1406fb280`**（间距中位 2,048 B、最小 144 B）⇒ API 层连续编译；**逐函数贴名失败**（ρ=0.432 ≈ 噪声） | `03_分析记录\调用图锚点.tsv`、`API层贴名.md` |

### 阶段 D · 零引用复核与运行期（12–17）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 12 | 应用常量池零引用，7 法复核 | capstone RIP / LEA-RIP / reg+disp / 8B 指针 / `.reloc` / REA `xrefs` / 全量伪 C 前缀计数 + Ghidra `ReferenceManager.getReferencesTo()` | 扫 `0x1409f0000`–`0x140a58fff` → **`addresses_with_refs=0 total_refs=0`**；对照组 `0xa59000`–`0xa6ffff` RIP 10,575 / `&DAT_` 456 / `DAT_` 7,070 / `PTR_DAT_` 5,826 ⇒ 不是工具失明 | 报告 §4；`pool_xrefs.tsv` 空表头 |
| 13 | 查清常量到底怎么访问 | `scripts\enum_const_tables.py` | `.data` 内 **148 条 16 字节 `{ptr,id,size}` 索引记录**：147→`0xa5xxxx`、1→`.bss`、**→app 池 0 条** ⇒ 常量经索引表间接访问 | `03_分析记录\常量表.tsv` |
| 14 | 运行期内存扫描（推翻静态结论） | `scripts\scan_proc_memory.py`，操作者授权启动、**不挂调试器**，仅 `OpenProcess`+`ReadProcessMemory` | 3,262 个可读区域 / 2,289.7 MB：`/api/start` 14 处**全在堆、映像内 0 处**；`FishingController` 280 处；`backend.fishing_controller` 命中 RVA `0xA1C553` **与磁盘同偏移**（原样映射未解密） | `03_分析记录` 扫描记录 |
| 15 | 活体 API 收割（规格原文） | `scripts\harvest_api.py`，`127.0.0.1:5000` 只读 GET；13 个破坏性接口只探 HTTP 方法不调用 | `/api/status` 2,183 B、`/api/config` **54 项参数含全部阈值**（`arrival_radius=500`、`fight_check_interval=0.005`、`repair_threshold=30`）、`/api/methods` 5 模式、`/api/routes` 7,140 B | `02_反编译产物\live_api\` |
| 16 | 出报告 | — | — | `05_报告\FishingCat_v1.8.6_REA反编译报告_20261012.md`（44 KB） |
| 17 | 外围：卡密台账 ↔ 客户端库一致性（README C28–C43，未进工作日志表） | 改 `ck_server.py` + 部署脚本（备份 + 自动回滚） | 面板「已激活」7→19 张、8/8 观察卡 device 已填；`peanut.db` 钓鱼猫 66→18 与台账逐张一致；客户端 `/tool/card` 回 `剩余 7.0 天` | `04_开发改造\patches\patch_ck_server_peanut_sync.py`、`purge_orphan_cards.py`、`clean_unused_cards.py` |

## 3. 关键判据

1. **Nuitka 而非 PyInstaller**：`NUITKA`×60、`__nuitka`×5、`https://nuitka.net/info/segfault.html`；**无** `PYZ-00.pyz`、**无** CArchive 魔数 `MEI\x0c\x0b\x0a\x0b\x0e`、**无** `base_library.zip`；`.reloc` 原始数据结束即文件尾（排除 onefile）。`_MEIPASS` 只作应用自身标识符出现，不能当打包证据。
2. **函数体不可复原（定死，三重证据）**：① 无 `.pyc`/PYZ/frozen；② 常量池记录不含 `co_code` —— `api_bind_key_result` 整条记录仅 58 B，全是符号；③ 池内 `s<int32 len><bytes>` 形态的 3.10 字节码扫描 **0 条**。
3. **零引用 = 静态不可寻址，不是死数据**：Ghidra 权威扫 `0x1409f0000`–`0x140a58fff` 得 `total_refs=0`，但同一次扫描的相邻区 `0xa59000`–`0xa6ffff` 有 10,575 次 RIP 引用（对照组）；运行期 RPM 又在堆里查到 `/api/start` 14 处副本 ⇒ 池在用，只是走 `.data` 148 条 `{ptr,id,size}` 索引表间接访问。
4. **API 层可用结构锚点定位**：`FUN_1406b83b0` 被 32 个函数调用，31 个落在 `0x1406c91d0`–`0x1406fb280` 的连续区（间距中位 2,048 B、最小 144 B），公共锚点 `FUN_1406a1e00` 被 29/31 调用 ⇒ 这就是 Flask 处理层，不必依赖字符串 xref。
5. **逐函数贴名不成立（有量化）**：顺序对齐 + `DAT_` 引用数相关，穷举 5,984 种丢弃 3 个的方案，最优 Spearman **ρ=0.432**，随机中位 0.085 / p99 0.378，且函数侧 `DAT_` 数方差过小 ⇒ 判为噪声，**不产出映射表**。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 旧记录写「Nuitka 反编译不可行」 | 只对了一半：**符号面与常量面可复原**（17 模块/13 类/337 方法/281 函数），不可复原的仅是**函数体** |
| 早期把零引用区间上界写成 `0xa59000` | 精确上界 **`0xa58fff`**；`0xa59000` 起是**另一段有引用**的运行时数据区（CPython 错误串 / 模块名注册表 / `0xa6e610` 指针表），混进去会把对照组当反例 |
| 按 UTF-8 读 REA 输出的 `.md`，统计 `DAT_` 得 0 | REA 输出是 **UTF-16LE + BOM**；重做后 13 个产物共 5,652 个 `DAT_` 引用，落进应用池的仍是 0（结论不变，过程差点误判） |
| 判定「池未被使用 / 是死数据」 | 运行期扫描推翻：堆上有大量副本、映像内同偏移原样映射；**静态不可寻址 ≠ 运行期不用** |
| 用模块标记做分模块归因（`分模块函数清单.md`） | 该标记是**注册表不是分节头**：`backend.vision` 段吞掉 330 条、`backend.fishing_controller` 只剩 32 条，与 337 条方法表分布矛盾 ⇒ 归因作废，只保留不归属的函数清单 |
| 顺序对齐 + `log` 特征给每个 `api_*` 贴名 | 仅对出 2 对；ρ=0.432 属噪声 ⇒ 不产出映射表，改留「相邻记录对 + 单调用者」签名判据 |
| 把 `FUN_1406a4fb0` 当"运行时助手" | 实为 **Python 调用参数编组器**（对 `'o'/'O'/'N'/'L'/'c'/'b'` 逐个 switch + 引用计数）；`0x140a5b971` 处 `oooo\0\0\0catching classes…` 印证：伪 C 里的 `&DAT_140a5xxxx` 是格式串，不是名字 |
| 同步线程拿 `card_norm()` 的 `upper()` 当 peanut.db 的 key | 库里卡号大小写混合 ⇒ 对不上，把同批 18 张插成大写重复（总数 21→39）；改「原样卡号写入 + UPPER 比对」后复查零新增 |
| 未激活卡塞占位到期 `2100-01-01` | 客户端当真实到期，首用提示「到期时长：26743 天」（≈73 年）；改为插入时写「现在+N 天」，激活后再校准 |

## 5. 可复用到别处

1. **E04 目标别找 pyc**：直接解 `C<3B flags>a<名>\0` 记录，一次拿到函数名 + 形参/局部变量 + 中文字符串 + Flask JSON 结构，产规格比反编译快得多。
2. **「静态零引用」先设对照组再下结论**：同一次扫描把相邻的「有引用区」一起扫（本例 10,575 vs 0），能立刻区分「池真的没被引用」和「工具看不见引用」。
3. **零引用多半是间接索引**：查 `.data` 里定长 `{ptr,id,size}` 记录（本例 148 条 × 16 B），比继续加扫描方法有效。
4. **字符串锚点没了就换结构锚点**：用「被同一函数调用的密集簇」定位 API 层——32 个调用者里 31 个落在 2 KB 间距的连续区，比任何命名启发式都硬。
5. **规格常在运行期接口**：本地 Flask `127.0.0.1:5000` 只读 GET 就拿到 54 项参数含全部阈值、5 模式注册表、状态契约；破坏性接口只探 HTTP 方法不调用，零副作用。
6. **别用 REA 跑批量**：单命令 139 s（每次重导入全量分析）；自建 Ghidra headless 一次 2,210 s 出 4,216 个函数，工程持久化后可 `-process` 复用。

## 6. 产物清单

```
02_反编译产物\符号\函数清单.md                       281 个应用函数（名/形参/局部变量/中文字符串，135 KB）
02_反编译产物\符号\应用符号表.md                     13 类 337 方法（86 KB）
02_反编译产物\符号\methods.tsv                       337 行 class/method/qualname_va
02_反编译产物\符号\skeleton\class_*.py               13 个骨架，方法带 VA 注释
02_反编译产物\ghidra_export\functions\*.c            4,216 个函数 C 伪码，43.4 MB
02_反编译产物\ghidra_export\index.tsv               函数索引
02_反编译产物\live_api\                              /api/status /api/config /api/methods /api/routes 原始响应
02_反编译产物\xrefs\                                capstone 索引（89,638 RIP / 4,453 函数 / 1,217 指针）
03_分析记录\qualnames.tsv                            15,482 条 Nuitka 限定名
03_分析记录\nuitka_records.tsv                       1,205 条代码对象记录 / 895 唯一名
03_分析记录\函数清单.tsv                             1,150 行（VA/flags/名字/变量/字符串）
03_分析记录\接口与常量清单.md                         34 端点 + 17 授权锚点 + 4 网络锚点（带 VA）
03_分析记录\端点处理函数对照表.md                      30 本地路由 + 4 远端 + 6 动态段
03_分析记录\模块注册表.md                             模块 → 主类/主入口（含注册条目 VA）
03_分析记录\常量表.tsv                               .data 148 条 {ptr,id,size} 索引记录
03_分析记录\调用图锚点.tsv                            2,031 被调 × 调用者
03_分析记录\ghidra_proj\                             持久 Ghidra 工程（-process 可复用，不必重分析）
03_分析记录\scripts\parse_const_pool.py             常量池 → 限定名
03_分析记录\scripts\build_function_manifest.py      记录格式 → 函数清单
03_分析记录\scripts\scan_proc_memory.py             运行期只读内存扫描
03_分析记录\scripts\harvest_api.py                  本地 API 只读收割
03_分析记录\scripts\enum_const_tables.py            .data 索引表枚举
04_开发改造\patches\patch_ck_server_peanut_sync.py   台账 ↔ peanut.db 绑定并入
04_开发改造\patches\purge_orphan_cards.py           孤儿卡回收（台账删了客户端仍有效）
05_报告\FishingCat_v1.8.6_REA反编译报告_20261012.md  44 KB 主报告（§9 含运行期规格）
```
