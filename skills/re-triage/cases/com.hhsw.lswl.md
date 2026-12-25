---
name: case-com-hhsw-lswl
description: "按键精灵「小精灵」elfin 打包脚本 App（script.lc/eflc 满熵容器）的判型、界面明文还原、卡密实跑与引擎自杀链定位；触发词：eflc、script.lc、com.cyjh.elfin、按键精灵小精灵、MQM、libmqm、虎虎_绿色武林"
metadata:
  version: 1
  case: "逆向/Android/com.hhsw.lswl"
---

# 虎虎_绿色武林（com.hhsw.lswl）— 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标 / 包名 | 虎虎_绿色武林 / `com.hhsw.lswl`，版本 6.7.0（versionCode 2024092009），minSdk 21 / targetSdk 26 |
| SHA256 | `8F26DEBD0A1D300FD7F7B2013E4F93F696125B894C12B25E13859CCA7E3EFA0F`（另见 `01_原始文件/SHA256SUMS.txt`） |
| 打包器 / 宿主 | 按键精灵「小精灵」`com.cyjh.elfin`，Launch Activity `com.cyjh.elfin.ui.activity.SplashActivity` |
| 引擎 | **E07b**（按键精灵小精灵 elfin，`script.lc` 魔数 `eflc`） |
| 验证 | **A?** —— 卡密判定在脚本层 `zcm` 控件、Java 层无校验代码；到期时间来自服务端但协议未抓包，不落 A 编号 |
| 壳 | **P09**（脚本容器型；libmqm.so 另叠 O-LLVM DataDiv 混淆，非独立壳） |
| 结果 | 界面与配置 **100% 明文还原**（1101 项 ×2）；卡密实跑进运行态；`.lc` **未解**，脚本正文零字节，主动放弃 |

## 1. 流程总览

```
1 入库+哈希（emulator-5556 拉 base.apk） → 2 aapt2 badging 判型 com.cyjh.elfin
→ 3 解包 + jadx 全量反编译（4585 类） → 4 script.lc 分块熵分析（4 种判读）
→ 5 script.ui/uip GBK 解码还原界面定义 → 6 原生库分工盘点（libmqm 10981 datadiv_decode）
→ 7 运行时进程结构确认（3575/3676/3785） → 8 三进程 rw 段 dump 1.3 GB + 多编码扫描全零
→ 9 frida 17.22.2 x86 部署（-U 列进程 OK / attach 与 spawn 全失败） → 10 改走 gdbserver + 自写 RSP 客户端
→ 11 RSP 通路打通（读寄存器/内存/写内存/设断点 OK） → 12 断点命中被 ART SIGSEGV 风暴淹没，QPassSignals 无效
→ 13 改用有效卡密 tydz098fca 实跑 → 14 toast 验证成功，moveTaskToBack 进运行态
→ 15 收割运行产物：.uip.config.json / 本地信息.txt 各 1101 项 → 16 导出 TSV，zmplugin 47 文件 lua-lockbox 归档
→ 17 Hook MQLanguageStub 全部 36 方法 / MQUipStub → 18 36 方法零调用，脚本从未进执行态
→ 19 追踪启动序列定位 onPause → … → ng.stop() 无条件自杀链
→ 20 三条绕行（不干预 / hook 末端 / 跳过 onPause）全失败
→ 21 装目标游戏 com.wlwzsnzy.tt 验证 stop 是否与游戏有关 → 22 行为无变化，否证
→ 23 .lc 双版本对比（APK 内 4,481,724 / 运行时 4,525,860）证实每次重封装换 IV
→ 24 结论定型：放弃 .lc，留 smali 删行一条硬路
```

## 2. 分步详解

### 阶段 A：入库与判型

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 拉样本入库 | 雷电模拟器 emulator-5556（Android 9 x86）导出 base.apk，2026-11-07 08:46 | SHA256 `8F26DEBD…3EFA0F` 计算一致 | `01_原始文件/base.apk` + `SHA256SUMS.txt` |
| 2 | 判打包器类型 | `aapt2 dump badging` + 类名扫 | `launchable-activity: com.cyjh.elfin.ui.activity.SplashActivity`；`com/cyjh/elfin/`、`com/cyjh/mqm/`、`com/cyjh/mobileanjian/`、`com/cyjh/mq/sdk/` 共 224 类 | `03_分析记录/notes/E01` |
| 3 | 佐证工程结构 | 读 assets 小文件 | `script.info` = `{"Flags":["OcrEx"],"ScriptVersion":"1787373980"}`；`script.prop` 含 AppID `A8F0B9B2-AE73-4128-911B-83976F1D53CF`、SelID `375907`；`litepal.xml` dbname=`elfin_free` | 同 E01 |
| 4 | 全量反编译 | apktool 解包 + jadx | 4585 个类可得 Java 框架源码 | `02_反编译产物/apk_unzip/`、`jadx/` |

### 阶段 B：容器与界面

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 5 | `.lc` 熵剖面 | 4 KB 分块 Shannon 熵（python） | size 4,481,724；头 `65 66 6c 63`（`eflc`）+ `04 b8 03 25`；1095 块；min 2.75 / max 7.96 / mean 7.91；<7.0 仅 5 块（560/568/624/634/1009） | E01.2 表格 |
| 6 | 排除 zlib 压缩 | 同上 | 全段均匀满熵（first20 ≈ 7.95~7.96），压缩会留 ~7.0 局部结构 | 判读：整体强加密 + 容器内打包正文与资源 |
| 7 | 界面定义解码 | `script.ui`（运行时 283,415 B）/`script.uip`（262,590 B）按 GBK 转 UTF-8 | 直接读出「水平布局/文字框/输入框」结构化中文 JSON | `script_ui_decoded.txt`（172,176 字符）、`script_uip_decoded.txt`（184,599 字符） |
| 8 | 定位卡密入口控件 | 搜界面定义 | 输入框名 `zcm`，`提示内容:"请输入卡密·此处必填"`；Java 层无对应校验代码 | 判读：卡密判定在脚本层 |

### 阶段 C：动态通路

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 9 | 原生库分工 | `llvm-nm -D` + 符号特征 | libmqm.so 13,740,532 B / 10,981 个 `.datadiv_decode*` 导出 / 无 `Java_com_cyjh_*` / 仅 `JNI_OnLoad @0x4ccef0` 可见 / 内嵌 OpenSSL+zlib+protobuf+ANTLR（残留 `D:\brothers\codelib\ANTLR\MQMScript\MQMScript.g`） | E01.4 |
| 10 | 其余 so 归位 | 符号/大小比对 | libquikreg 30,168,684（OpenCV+TBB+MKL）、liborcck 96,344（OCR 校验）、libspeed 58,560（hook `clock_gettime`，类 `ElfSpeed`）、libsubstrate 14,008（Substrate）、libsc6/7/8/9 3,112（截屏存根） | README 原生库表 |
| 11 | 进程结构 | 运行时 `ps`/自写脚本 | 主进程 3575；`:enginfloat` 3676；随机名保活 `:com.hnzux.egobi:cshtv` 3785（root，同载 libmqm+libquikreg） | README 进程表 |
| 12 | 内存取证 | 三进程 rw 段 dump（mem2/m3676/m3785，约 1.3 GB）→ host tar 回拉 296 MB | GBK/UTF-8 `卡密`=0、ASCII `TracePrint`=0、ASCII `eflc`=0；UTF-16LE `卡密`=4（均在 256 MB anon 段，属 Java String 控件名） | E01.5 命中表 |
| 13 | frida 路线试错 | frida-server 17.22.2-android-x86 → `/data/local/tmp/fs32` | `frida-ps -U` 正常列进程（RPC OK）；`frida -U -p <任意PID>`（含 Launcher3）→ `unable to connect to remote frida-server: closed`；`-f` spawn → `need Gadget to attach on jailed Android` | E01.6 |
| 14 | frida 改直连 | `-H 127.0.0.1:27042` | 通路打通；`-D` 守护模式失败 | README 状态清单 |
| 15 | gdbserver 路线 | 系统自带 `/system/bin/gdbserver` 7.11 + 自写 GDB RSP 客户端 | host 无交叉 gdb（`<local-archive>` 是 i686 本机构建，不能远程调 Linux ELF） | `03_分析记录/scripts/rsp.py` |
| 16 | RSP 客户端校准 | 修 RLE/转义顺序、i386 `g` 包布局 | 先 `rle_decode`（`X*Y` → X 重复 **n 次**，非 n-1）再 `unescape`（`}`+c → c^0x20），顺序反了报 `non-hexadecimal`；`g` 包 16×4 字节顺序 eax…gs，校验 cs=0x23 / ss=0x2b；attach 后无初始 stop 包，先发 `qSupported` | E02.2 |
| 17 | 断点实测 | 4 个 AES 入口 = `nm -D` 符号偏移 + `/proc/<pid>/maps` r-xp 段基址 | 地址读出均为合法 x86 序言 `55 57 56 53` + `call __x86.get_pc_thunk`；`Z0` 返回 `OK` | E02.3 能力表 |

### 阶段 D：实跑与证据收割

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 18 | 有效卡密实跑 | 输入 `tydz098fca` 点「运行脚本」 | toast 原文：`验证成功!` / `到期时间:验证码已激活`；应用 `moveTaskToBack` 转后台，脚本进运行态 | README 卡密章节 |
| 19 | 运行产物收割 | 内部存储根目录拉取 | `.uip.config.json` 30,821 B / `本地信息.txt` 30,830 B，各 **1101 项明文**（含 `zcm`、`配置名`、摆摊/Boss/引怪参数）；`zmplugin/` 47 个 lua-lockbox 实现；`heartbeatCheckFree.txt` 31 B = `onStopScript - callback code:0`；`tr.ocr` 36 B 设备会话 UUID | `uip_config_all.tsv`（1101 行）、`local_info_all.tsv`（1101 行） |
| 20 | 证明 zmplugin 与容器无关 | 比对解密路径 | zmplugin 是脚本自带通用加密库（`ALLOW_INSECURE=true`），`.lc` 容器解密在 libmqm.so 内走 OpenSSL | 判读结论，写进 README |

### 阶段 E：执行态证伪与止损

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 21 | Hook 引擎 JNI 入口 | frida hook `MQLanguageStub`（36 方法，含 `Run`/`Debug`/`InitRunner`/`enginInit`/`Compile`）、`MQUipStub.StartLoop` | **36 个方法零调用**；`MQUipStub.StartLoop` 有调用（UI 渲染） | `03_分析记录/scripts/hook_*.js` |
| 22 | 启动序列追踪 | `trace_start.js` 逐层打点 | 点「运行脚本」→ `moveTaskToBack()` → `ElfinFreeActivity.onPause` → `z2.ia.onPause` → `z2.oa.OooOo0o` → `z2.i7.Oooo0o0` → `z2.hi.OooOo0` → `z2.gi.OooOOo` → `z2.fi.OooOO0o` → `ng.stop()`；`onPause` 中该行**无条件**，无 if | `trace_start.js` + 调用栈记录 |
| 23 | 绕行 1：不干预 | 观察 | `GeneralMqRunner stop` 正常杀引擎，脚本不执行 | 负结果 |
| 24 | 绕行 2：hook 链末端 `z2.fi.OooOO0o` | frida | **SIGSEGV**（`eip` 跳无效地址）——该链有返回值被下游使用 | 负结果 |
| 25 | 绕行 3：跳过整个 `z2.ia.onPause` | frida | **进程终止** | 负结果 |
| 26 | 装目标游戏否证外部依赖 | 装 `com.wlwzsnzy.tt` 武林外传 v1.0.3 后重跑 | 仍 `GeneralMqRunner stop`，行为无变化 | 负结果 |
| 27 | `.lc` 双版本对比 | APK 内 vs 运行时三份 | APK 内 4,481,724（头 `eflc 04b80325`）、`files/assets/script.lc` 4,525,860（头 `eflc 295ed5cf`，+44,136）、`files/script.lc` 4,481,724（与 APK 内一致）；三份全满熵 7.906~7.911；两份密文互 XOR 熵 7.999、同位置字节相等率 **0.39%**（= 随机期望） | E02.6 表 |
| 28 | 结论定型 | — | `.lc` 未解、脚本正文零字节；剩余硬路只有重打包删 `onPause` 那一行并处理签名校验 | README「最终结论」 |

## 3. 关键判据

1. **打包器判定**：`aapt2 dump badging` 的 `launchable-activity` 直接给出 `com.cyjh.elfin.ui.activity.SplashActivity`，再加 `script.prop` 的 AppID/SelID 字段结构与小精灵工程文件一致、`litepal.xml` 的 dbname=`elfin_free`——三条独立证据同指一个打包器。
2. **`.lc` 是强加密而非压缩**：1095 个 4 KB 块 mean=7.91、<7.0 只有 5 块、first20 全 7.95~7.96；zlib 压缩不会这样均匀。
3. **每次启动重换密钥**：APK 内 4,481,724 B 头 `04b80325`，运行时 `files/assets/script.lc` 4,525,860 B 头 `295ed5cf`；两份密文互 XOR 熵 7.999、同位置字节相等率 0.39%，与随机期望一致——不是追加、不是固定 IV。
4. **脚本从未进入执行态**：hook `MQLanguageStub` 全部 36 个方法（含 `Run`/`Compile`/`InitRunner`/`enginInit`）后，调用计数为 0；同时 `MQUipStub.StartLoop` 有调用，说明 hook 本身有效、只有脚本逻辑入口没来。这一条把「内存里没有明文」从「解不开」重新定性成「根本没加载」。
5. **自杀链是无条件执行**：`onPause` 里 `this.o00Oo0.OooOo0o()` 无任何条件分支包裹，反编译原文可见；三条绕行分别给出「引擎正常被杀」「SIGSEGV」「进程终止」三种确定性后果，没有第四条运行时路径。
6. **卡密确实能进运行态**：`tydz098fca` → toast `验证成功!` / `到期时间:验证码已激活` → `moveTaskToBack` → 落盘 `heartbeatCheckFree.txt` 内容 `onStopScript - callback code:0`（脚本自己停，不是被杀）。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 把 `LuaAuxLib.RandomTap(%1, %2, %3, %4):::` 当成命令协议层，据此画「可拦可改可伪造返回值」的表 | 它只是 libmqm.so 里的一句**字符串模板**，全库仅 1 处，运行时从未验证被使用；不能据此推断存在协议层 |
| 把游戏界面的角色移动当作「脚本在跑」的证据 | 那是游戏自带的挂机/自动寻路；实测装上 `com.wlwzsnzy.tt` 后 `GeneralMqRunner stop` 行为无变化，脚本一次没执行 |
| 内存 dump 里搜不到明文，判为「解密后不是文本形态（字节码/AST）」 | 更基本的解释先成立：脚本**压根没加载**（36 方法零调用）。先证执行态，再谈编码形态 |
| 认为 `AES_set_decrypt_key`/`AES_cbc_encrypt` 零命中是「`.lc` 不走 OpenSSL AES」 | 该结果**不可采信**：gdbserver 7.11 的 `QPassSignals` 回 `OK` 但行为不变，100 秒内 1177 次 SIGSEGV（全在 `eip=0x7168b84f`，ART 空指针检查/read barrier）+ `sig=14`（SIGTSTP，SuspendAll）淹没断点命中，进程只在噪声中间歇推进 |
| frida-server 版本对齐、`-U` 能列进程，就以为 attach 也能成 | Android 9 x86 jailed + 非 debuggable：列进程走 RPC 通道，attach/spawn 需 helper 注入，`closed` 与 `need Gadget` 是两回事；最终可行的是 `-H 127.0.0.1:27042` 直连，`-D` 守护模式不通 |
| 以为装目标游戏就能让脚本继续跑 | 引擎停止与游戏无关，是自身生命周期 `onPause → ng.stop()` 的无条件调用 |
| 拿 `zmplugin/` 的 lua-lockbox 当作 `.lc` 解密库去套 | 它只是脚本内部逻辑用的通用加密库（`ALLOW_INSECURE=true`），容器解密在 libmqm.so 内核走 OpenSSL，两者不交叉 |

## 5. 可复用到别处

1. **先判执行态，再判加密强度**。任何「满熵 / 搜不到明文」的结论，配一次引擎入口方法级的 hook 计数（全方法 hook，看调用是否为 0）来验伪。零调用时，加密强度讨论全部作废——这一步能省掉整轮解密尝试。
2. **把「无条件自杀行」当独立攻击面来读**。生命周期里的 `onPause`/`onStop`/`onDestroy` 若有一条无 if 的 stop 调用，运行时 hook 端点必被下游用返回值（SIGSEGV 就是证据），只能重打包删行。判断方式：反编译看该行上下文有没有分支，再分别测「不干预 / hook 末端 / 跳过整段」三种后果。
3. **容器重封装识别配方**：同一文件 APK 内 vs 运行时两次取，比 size delta、头 8 字节 IV、两份互 XOR 的熵（7.999）与同位置字节相等率（≈随机期望 0.39%）。三个数一起出，就能断言「每次换密钥」，直接排除「静态 key 可以硬解」这条线。
4. **打包器指纹优先级**：`launchable-activity` 里的作者包名（如 `com.cyjh.elfin`）> assets 工程描述文件字段结构 > 数据库名/配置名常量。任何一条命中就定 E 编号，别据「有 script 文件」猜语言。
5. **无交叉 gdb 时自写 RSP 客户端**比找现成工具快：注意 RLE 与转义顺序（先 `rle_decode` 再 `unescape`）、i386 `g` 包 16×4 字节布局、attach 后先发 `qSupported`。校准用真实符号序言（`55 57 56 53`）验证断点地址正确性，再谈命中。
6. **另一侧永远先收割**：卡密走通后立刻把运行目录全量拉回。本案界面与 1101 项配置全明文，业务语义（摆摊/Boss/引怪参数、`zcm` 控件）全部到手——脚本正文没拿到，需求清单照样还原了。

## 6. 产物清单

```
01_原始文件/
  base.apk                        APK 原件
  SHA256SUMS.txt                  8F26DEBD0A1D300FD7F7B2013E4F93F696125B894C12B25E13859CCA7E3EFA0F

02_反编译产物/
  apk_unzip/                      APK 解包全量（assets/script.lc .ui .uip .prop .info、ocrex.zip 9.7 MB、app-release.apk 1.4 MB）
  jadx/                           jadx 反编译（4585 类）
  scripts/script_ui_decoded.txt   GBK→UTF-8 界面定义（172,176 字符）
  scripts/script_uip_decoded.txt  GBK→UTF-8 界面定义（184,599 字符）
  scripts/uip_config_all.tsv      运行态 .uip.config.json 全量 1101 行
  scripts/local_info_all.tsv      运行态 本地信息.txt 全量 1101 行
  scripts_decoded/                有道词典 Auto.js bundle 拆出的 67 个 webpack 模块

03_分析记录/
  notes/E01-类型判定与容器分析.md  判型证据 + .lc 熵表 + 内存扫描命中表 + frida 失败记录
  notes/E02-动态调试尝试.md        gdbserver/RSP 校准 + SIGSEGV 风暴数据 + .lc 双版本熵对比
  scripts/rsp.py                  GDB Remote Serial Protocol 客户端（读寄存器/内存/写内存/断点）
  scripts/hook_*.js               MQLanguageStub/MQUipStub 方法级 hook
  scripts/trace_start.js          启动序列追踪（onPause → ng.stop 定位）
  _tmp/runtime/                   运行时拉出的 script.lc/.ui/.uip/.cfg
  _tmp/sdcard/                    运行产物原件（本地信息.txt、heartbeatCheckFree.txt、zmplugin 相关）

04_开发改造/                      （空）
```
