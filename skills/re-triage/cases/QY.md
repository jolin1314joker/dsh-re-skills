---
name: case-qy
description: "QY助手（灯笼复古180 的 996M2 PC Lua 插件注入器）从 PyInstaller onefile 逐层剥到第 6 层加密、卡密全废后靠本地 mock 服务端 + 64 位内存补丁打通授权；触发词：QY助手、灯笼复古180、DLFG180PK、qy_card.lua、resp_secret、QYOB1、ssrmain.lua、mod_fgcq、996M2 插件"
metadata:
  version: 1
  case: "逆向/Windows/QY"
---

# QY助手（灯笼复古180 PC 插件） — 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标 | QY助手 = 往 996M2 PC 客户端注入 Lua 插件的辅助工具；游戏侧项目 `DLFG180`（灯笼复古180），appid `DLFG180PK` |
| 标识 / 版本 | `QY`；V180 → V251 → V289/V290 → V296 → V301 → V303 → V304 → V315 |
| SHA256 | V180 `416BE10A0067268930B0634CF0A6E4BB63F6C2E6681AC6121296C415E217E311`；V251 `E247403955E681F7E6DEE063592C151B464C1F7F9658591E8AD397BDC06E49BB`；V296 `5A2FFFDD06D8C798871633FDE0C228E9015F227888C2AD30373D7C1948006418`；V303 `A2B6F011CF9EF8585986145B1A9AE548EC157DEA1B6083E68247B554737F4EC5`；其余见 `SHA256SUMS.txt` |
| 引擎 | E05 PyInstaller（onefile；`python312.dll` 6,916,376 B，CArchive `pyvers=312`） |
| 验证 | A07 自建 HTTP REST 授权（`8.133.176.222` → `https://qy.adg5586.icu/`，appid `DLFG180PK`，`resp_secret` HMAC/MD5 验签） |
| 壳 | P ?（壳矩阵 P01–P10 无 PyInstaller 条目；实际为 PyInstaller onefile + 自研 QYOB1 + Lua XXTEA 共 6 层容器） |
| 结果 | ✅ 六层加密全破、卡密验证全废、插件在游戏里实测生效；V304/V315 用本地 mock + 内存补丁实测「✓ 已授权」（心跳 10 s 一次连续 9 次 ok=1） |

## 1. 流程总览

```
①建项目/入库 QY.exe → ②判壳 PyInstaller onefile（CArchive MEI@0xc595e4）
→ ③手写 CArchive 提取器解 980 条目 → ④解 QYOB1（magic+zlib+XOR 27B key）
→ ⑤从 qy_launch 常量表抠服务器/appid/_QY_OB_KEY2 → ⑥还原裸 marshal code object（首字节 0xe3）
→ ⑦反汇编还原 XXTEA 解 ssrmain.lua（4meJnPyl/34UFXMgtkz） → ⑧还原 activate/hb/dlc/dl/host 全套协议 + 七段式报告
→ ⑨自更新 V180→V251 全量重解密 → ⑩宿主补丁（card_login/card_invalidate/card_recheck/_install_one/build_panel + 封自更新）
→ ⑪游戏侧补丁（allowRun→LOCALAUTH / __QY_REQUIRE_CARD→false / nextModule 等 do return end / qyBlocked 恒 false）
→ ⑫定位「装了没效果」根因 = baseDir 硬编码 stab，活动目录是 lbcq_4328 → ⑬改无 LPAK3 的 996box 客户端
→ ⑭三层验证（BOOT_marker / boot_diag / 窗口标题） → ⑮三轮隔离实验定位「跑一步卡一步」= 扫描定时器频率
→ ⑯出 deploy_new_game.py + 整套备份 22/22 → ⑰V296 节区级+模块级 diff（只 qy_launch.py +5,015 B）
→ ⑱提取 resp_secret / 两套注入方案 / 每卡水印 → ⑲建计划任务版本监控，首跑 HMAC 验签通过
→ ⑳V303 981 条目对比（4 条变动，co_code 全同） → ㉑判定域名迁移+回退到期硬闸，补丁可平移
→ ㉒V304 mock 8443 + 64 位内存补丁 SRV 全替换 → ㉓card_recheck/card_invalidate 死锁定位 → ㉔cardguard 锁只读 + hb/activate 分支对齐，90 秒 9 次心跳 ok=1
→ ㉕V315 bootloader 换 MinGW 自写，7 处 SRV 全替换，资源层逐字节相同 → 授权方案原封适用
```

## 2. 分步详解

### 阶段一 入库判型

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 建项目目录、入库原件 | intake 流程 | SHA256 `416BE10A00672689…` | `01_原始文件\QY.exe` + `SHA256SUMS.txt` |
| 2 | 判壳 | 字符串/PE 结构（IDA 9.5、pyrev） | bootloader 串 `PyInstaller`/`PYZ archive`/`_MEIPASS`；CArchive 头 `MEI@0xc595e4`；`pyvers=312` | 判定「PyInstaller onefile + 4 层内层加密」 |

### 阶段二 解包与逐层解密

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 3 | 手写 CArchive 提取器解析二进制 TOC | `extract_pyinstaller.py` | TOC 解析出 **980 条目**（后续版本 981） | `02_反编译产物\extracted\` |
| 4 | 解 QYOB1 容器 | `decompress_qyob.py`，`_qy_ob_dec2` | 首 5 字节 `QYOB1` → `zlib.decompress(blob[5:])` → 与 `QY180-Harden-2026-k9f3a7pcm`（27 B）循环异或 | `secret.bin`/`qy_card.lua.qob` 等明文 |
| 5 | 抠 qy_launch 常量表 | 字符串/常量扫描 | 得到 `8.133.176.222`、`DLFG180PK`、`PROJ_NAME=996PK`、`BUILD=pc-2026-10-01a` | 服务器与身份定位（报告 §4.1） |
| 6 | 还原 marshal 自定义 magic | `marshal.loads` | `qy_launch` 无 pyc 头、首字节 `0xe3`（`TYPE_CODE\|FLAG_REF`）；`qy_host.pyc` 带标准头 `cb 0d 0d 0a` | 可加载的 code object |
| 7 | 反汇编还原 XXTEA 解引擎格式 | `capstone` + 手写 XXTEA | 魔数 `4meJnPyl`、key `34UFXMgtkz`、payload = src + 4 对齐填充 + `pack('<I',len)` | `ssrmain.lua` 等明文；每卡 `cardKey=MD5(...)[:16]` |
| 8 | 还原完整协议并出报告 | `protocol_reconstruct.py` / 抓包 | 请求 7 类（activate / hb / dlc / dl / dlc*.lua / meta / host 自更新）；`sign=MD5(RESP_KEY\|APPID\|card\|dev\|exp\|ban\|now)[0:8].upper()` | `05_报告\QY.exe_逆向分析报告_20261008.md`（11 KB 七段式） |

### 阶段三 补丁与游戏内落地（V251）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 9 | 应用自更新 V180→V251，全量重解密 | 版本监控 + 重跑脚本 | 文件 12,986,067 B，SHA256 `E2474039…` | `02_反编译产物\v251\`（extracted + decrypted） |
| 10 | 宿主补丁：卡密全废 + 面板直开 + 封自更新 | code object 等长改动 | `card_login @574` `POP_JUMP_IF_FALSE`→`POP_TOP`；`card_invalidate/card_recheck/_install_one/host_install_selected/local_install_one/min_test_one @2`→`RETURN_CONST None`；`build_login @3496`→`build_panel` | `04_开发改造\QY_v251_patched.exe` |
| 11 | 游戏侧补丁 | Lua 源码改 + 重新用引擎格式加密 | `allowRun()`→`LOCALAUTH`/`M._status="本地授权"`；`_G.__QY_REQUIRE_CARD true→false`；`nextModule/dlModule/dlBoot` 首行 `do return end`；三模块 `qyBlocked()` 恒 `return false` | `04_开发改造\v251_patched\` |
| 12 | 定位「装了完全没效果」根因 | 观察启动时哪个 cache 被写 + `ResModlist.txt_<platformId>` | 插件 `baseDir()` 硬编码 `mod_fgcq/stab/scripts/`；实际 `modData[].subMod[].id=lbcq_4328`，`stab` 被覆盖层遮蔽 → 18 KB 引导从未被加载 | 改 baseDir 一处，19:13 首次全链路通 |
| 13 | 服务器更新致 `script.pak` 遮蔽 → 换客户端 | 对照客户端资源包 | 新包为 LPAK3（`AES-256-GCM`，头 49 B，密钥两次 HMAC-SHA256 派生），HMAC#1 的 16 B key 静态爆破 5000+ 组合未命中 | 改用无 LPAK3 的 996box `cache_204810` |
| 14 | 三层验证 | 读文件 + `Get-Process` | ① `qy_BOOT_marker.txt` 出现（19:47 首次）② `qy_boot_diag.txt` 全绿：三模块 `require ok=true Install ok=true ERR=nil`、`__QY_CARD/__QY_PICK/__QY_YM` 全 true ③ 窗口标题 `v251 · 火云邪神 · ym-2026-10-21v`，`127.0.0.1:38880` Established | 实测卡顿前的可用态 |
| 15 | 三轮隔离实验定位「跑一步卡一步」 | 变量隔离 | ①三模块 Install+start 全空 → 不卡 ②start 空、Install 恢复 → 不卡 ③定时器恢复 0.05/0.06 s → 卡 ④降到 0.15 / 0.25 → 不卡 | 结论：真凶 = 扫描定时器频率（每秒 20 / 16.7 次 + 每次分配表对象） |
| 16 | 出部署器与整套备份 | `deploy_new_game.py` / `restore.bat` | `SHA256SUMS.txt` 22 条，22/22 校验通过 | `deploy_new_game.py`、`HOWTO_switch_game.md`、`verified_working_20261009\` |

### 阶段四 版本跟踪（V296）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 17 | 节区级 + 模块级 diff | `qy_compare_new.py` / `qy_overlay_parse2.py` / `qy_module_diff.py` | `.text` md5 `5c1d0671232b` 与 V251/V290 完全相同；overlay **1,232 个 zlib 流**；1,227 模块相同，唯一改动 `qy_launch.py` 337,202→342,217（+5,015 B） | `05_报告\QY新版本对比报告_20261010.md` |
| 18 | 提密钥与情报 | `qy_secrets.py` / `qy_deep313.py`（深挖 265 模块） | 103 B QYOB1 块解出 `{"api":"http://8.133.176.222","appid":"DLFG180PK","resp_secret":"DLFG_RESP_2026_7a3f9c1e5b8d2046"}`；两套注入方案（ssrmain 引导 / DataRePortProxy 挂载）；每卡水印 `QYBuild <卡标识>` | `05_报告\QY新版本深度分析_情报篇_20261010.md` |
| 19 | 建版本监控并首跑验签 | `qy_update_watch.py` + 计划任务 `QY_Version_Watch` | 拉回 V296，`296\|5a2fffdd…\|7b1226b4…` 的 HMAC 用 `resp_secret` **验签通过** | `01_原始文件\QY_updates\qy_app_296.exe` |

### 阶段五 V303 差异定级

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 20 | 981 条目逐条对比 | `qy_newver_triage.py` / `qy_newver_deepdiff.py` | 相同 977，不同 4（`qy_launch`/`qy_host.bin`/`qy_card.lua.qob`/`base_library.zip`）；185 + 196 个 code object 的 `co_code` 逐字节相同，只换常量 | `05_报告\QY_V303_更新差异_20261023.md` |
| 21 | 定级与补丁平移判定 | 常量集合 + 函数表对照 | 更新仅三件：`http://8.133.176.222/`→`https://qy.adg5586.icu/`（4 处同步）、版本 `301`→`303`、回退 10-16 到期硬闸（-33 行）；`auto_ym`(453,227 B)/`auto_pick_tp`(54,719 B) 与 v301 逐字节相同 | 结论：零功能更新，V301 宿主补丁偏移一致可重放 |

### 阶段六 V304 授权打通（本地实测）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 22 | mock 服务端 + 内存补丁 | `mock_server.py`（8443）+ `qy_mempatch64.py` | `SRV` 常量在内存有 **5~6 个副本且每次启动地址变**，需全替换：`https://qy.adg5586.icu/`(23) → `http://127.0.0.1:8443/x`(23)；`qy_app_304.exe` machine=`0x8664`，须 64 位 Python | UI 出现 `✓ 已授权  到期: 2036-10-23` |
| 23 | 定位掉授权死锁 | 读 `qy_host` 反编译逻辑 | `card_recheck`（20/60 s）：`f=card_load(); if norm_body(f)!=norm_body(cur) → card_invalidate()`，而 `card_invalidate` 内部 `card_save('')` 会清空 `card.txt` → 不可自愈；`_qy_exp_watch` 8~10 s 心跳 `_badn>=2` 也调 `card_invalidate` | 判为「30 秒左右掉授权」真因 |
| 24 | 稳定方案五步 | `cardguard.py` 每 0.3 s 检查并锁只读 | 启动前 `card.txt` **必须不存在**（预置会 f≠cur 首轮即失效）；`hb` 与 `activate` 走同一分支、字段一个不能少、`EXP=4102444800`；实测 15:23:05 activate ok=1，之后 9 次 hb 全 ok=1 连续 90 秒 | `03_分析记录\notes\v304_stable_20261026.md` |

### 阶段七 V315 容器重写复核

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 25 | 新版本防绕性评估 | 内存补丁 + 解包目录读取 | bootloader 由 PyInstaller 换成 MinGW-W64 自写（11 节区、overlay 0、解包目录 `%TEMP%\onefile_<pid>_…`）；内部仍是 PyInstaller 归档 967 文件 / 41.34 MB；`qy_host.py` 250,696 B、`qy_card.lua` 34,573 B、`secret.bin` 116 B 与 304 **逐字节相同** → 7 处 SRV 全替换后程序正常 | `03_分析记录\notes\v315_diff_20261026.md` |

## 3. 关键判据

1. **判壳靠 CArchive 头不是文件名**：`python312.dll` = 6,916,376 B、归档尾部 88 B CArchive 头（4 字节大端字段，`pyvers=312`）、`MEI@0xc595e4`、TOC 二进制条目 980 条 —— 四条同时成立才算 PyInstaller onefile。
2. **QYOB1 解密可逐字节复现**：首 5 字节 `QYOB1` → `zlib.decompress` → 与 `b'QY180-Harden-2026-k9f3a7pcm'`（27 B）循环异或；`sample` 与代码同长度才能对上（报告 §4.5 的 `_qy_ob_dec2` 原文）。
3. **Lua 引擎格式判定**：`MAGIC='4meJnPyl'` + `KEY='34UFXMgtkz'` + 标准 XXTEA，`encode = pad4 → pack('<I',len) → XXTEA → MAGIC+密文`；解出的 `.lua` 能被游戏 require 执行即闭环。
4. **版本差异定级只认 code object**：V303 的 977/981 相同、4 条不同，而 `qy_host` 185 个 + `qy_launch` 196 个 code object 的 `co_code` 逐字节相同 → 才能断言「只换常量的运维版，补丁可平移」，而不是靠体积或时间戳。
5. **活动目录靠运行时写入行为判**：启动游戏后 30 秒内哪个 `cache*\` 被写 + `ResModlist.txt_<platformId>` 里 `modData[].subMod[].id`，二者一致才作数（烈火封神 `lbcq_4328` 一致；996box `dlcq_204810` 与实际目录 `stab` 不一致，必须以「含 `ssr\ssrgame` 的那个目录」为准）。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 用「把 `ssrmain.lua` 还原成原版」当卡顿对照组 | 无效对照 —— 挂载器 `DataRePortProxy.lua` 同样 `require` 三个模块，模块仍在跑；必须用「Install 恢复 / start 空操作」分离钩子与定时器才定位到频率 |
| 给 `nextModule` 插裸 `return -- 注释` | 报 `ssrmain.lua:314: unexpected symbol near 'if'`，整条引导加载失败；`return` 必须是块最后一句 → 统一写 `do return end` |
| 顺手把 `_do_install` 的 `POP_JUMP_IF_TRUE` 也改掉 | 直接报「请先登录」；该跳转**不能动**（`CARD['card']` 非空时原检查本来就通过） |
| 模块 `diag()` 写死 `E:\灯笼复古180\qy_*_diag.txt` | 目录不存在 → 写入静默失败，永远看不到模块日志；改成 `cc.FileUtils:getInstance():getWritablePath()` |
| 自己改 Lua 改坏文件 3 次 | 每改必跑括号/圆括号/引号平衡校验；PowerShell 内联 Python 含引号会被吞，一律写成 `.py` 再跑 |
| 用自制卡打真服务器验证 | 真服务器回 `{"code":"bad_card","msg":"签名错误（卡密与本项目不匹配）"}` —— 客户端只做格式校验、服务端用主密钥验签 → 只能走全离线 |
| 重打包 exe 换 `qy_host.bin` | PE 头/checksum/节区 md5/`archive_start+toc_off==toc_start`/MAGIC 距末尾 88 B/983 条目解压长度全对，bootloader 仍报 `Could not read full TOC`，改 toc_offset 后变成 `Failed to load Python DLL` → PyInstaller 6.x 有未识别校验，放弃重打包 |
| hosts + 443 自签证书接管授权 | CA 装进两个 Root、hosts ✅、证书链 ✅、TLSv1.3 握手 ✅，但 HTTP 层恒 0 字节（RemoteDisconnected）、mock 无请求；同一脚本在 8443 正常 → 改走 8443 + 内存补丁 |
| 启动前预置 `card.txt`（以为更稳） | 反而首轮即失效：`f='QY-…' ≠ cur=''`；正解是启动前**删掉**，登录时 `card_save()` 写入后由 `cardguard.py` 0.3 s 内锁只读 |
| 早期 mock 让 `hb` 和 `activate` 走不同分支 | 缺 `code`、`exp` 语义不同 → `_badn` 两轮累加到 2 → 30 秒左右掉授权；两者必须同分支同字段 |
| 只替换 1 处 `SRV` 常量 | 只有 1 个副本生效，`card_post` 仍用旧地址；每次启动地址都变，必须扫全进程命中 5~7 处全替换 |
| 用 32 位工具扫 `qy_app_304.exe` | 进程是 x64（machine `0x8664`），32 位 `ReadProcessMemory` 全 `err=5`；必须 64 位 Python |
| 桌面那个 13,599,077 B 的 `QY.exe` 当成新版 | 实际是自己做的 `QY_v290_patched.exe`；版本判定必须走模块级 diff，别看体积 |
| 想用 `tshark` 实时抓包 | 本机无 Npcap；改 Windows 内置 `pktmon start --capture --pkt-size 0` → `pktmon etl2pcap`，免驱动抓到 65,150 包 |

## 5. 可复用到别处

1. **先判容器层数再动手**：PyInstaller → 自研 magic 容器 → 脚本 XXTEA → 裸 marshal，每层给一个独立可复现的 `decrypt(blob)` 函数并单测一条样本；层没数清就 patch，后面全部返工。
2. **「补丁全生效但游戏里没反应」永远先怀疑路径遮蔽**：硬编码的 `baseDir` 与运行时实际写入目录不一致是这类客户端通病；判定方法固定为「启动后 30 s 内哪个 cache 被写 + ResModlist 的 subMod id + 目标目录必须含 `ssr\ssrgame`」。
3. **性能类症状用变量隔离三轮定因**：全空 → 只恢复 Install → 只恢复定时器，每轮只动一个变量。比读代码猜快得多，也能推翻「钩子开销」这类直觉结论。
4. **网络验证打不动就换层**：客户端只校验格式、服务端持密钥时，客户端侧无解；本案例的最终路径是「本地 mock 服务端 + 把域名常量在内存里全量替换」，配合业务状态的本地一致性（`card.txt` 锁只读）维持长期会话。
5. **授权会话是被本地一致性检查杀掉的，不是被服务器杀的**：先把 `*_recheck` / `*_invalidate` 的自清逻辑读透（本例 `card_invalidate` 内部 `card_save('')` 会死锁），再谈 mock 应答字段对齐。

## 6. 产物清单

```
02_反编译产物\v251\decrypted\        全部解密源码（Lua + qy_host.py 明文）
02_反编译产物\v251\extracted\        980 / 981 条目 TOC
02_反编译产物\v303_lua\              qy_card.lua / auto_ym.lua / auto_pick_tp.lua 明文
02_反编译产物\v303_host\             qy_host_v303.pyc、toc_v303.json
04_开发改造\QY_v251_patched.exe      宿主补丁版（卡密全废 + 面板直开 + 封自更新）
04_开发改造\v251_patched\            游戏侧补丁模块（LOCALAUTH / qyBlocked / 引导诊断）
04_开发改造\v304_local\mock_server.py        本地授权服务端（8443）
04_开发改造\v304_local\qy_mempatch64.py      64 位 SRV 常量全量替换
04_开发改造\v304_local\cardguard.py          card.txt 锁只读守护
04_开发改造\deploy_new_game.py      换游戏部署器（--dry 空跑）
04_开发改造\verified_working_20261009\restore.bat   整套回滚（22/22 校验通过）
03_分析记录\scripts\                提取/解密/对比/诊断脚本 80+
03_分析记录\scripts\qy_update_watch.py + qy_watch.cmd   版本监控（计划任务 QY_Version_Watch）
03_分析记录\notes\v304_stable_20261026.md   授权稳定运行完整方案
03_分析记录\notes\v315_diff_20261026.md     V315 容器重写评估
05_报告\QY.exe_逆向分析报告_20261008.md
05_报告\QY_V251_逆向与补丁报告_20261009.md
05_报告\QY_V303_更新差异_20261023.md
05_报告\QY新版本对比报告_20261010.md
05_报告\QY新版本深度分析_情报篇_20261010.md
```
