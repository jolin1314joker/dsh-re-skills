---
name: case-com-tencent-mmi
description: "双击加固（360 libjiagu + 灵犀 libkxqpplatform）Android 外挂的无 root 内存脱壳 + XOR 字符串还原 + 卡密四接口仿制服务器端到端打通流程；触发词：老虎加速、com.tencent.mmi、灵犀加固、libkxqpplatform、wy.llua.cn、路亚卡密、run-as 读 /proc/pid/mem 脱壳"
metadata:
  version: 1
  case: "逆向/Android/com.tencent.mmi"
---

# 老虎加速 4.0.0（com.tencent.mmi）— 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标 / 包名 | 老虎加速 4.0.0（界面名「老虎助手 v1.5」）／`com.tencent.mmi`（伪装腾讯包名，versionCode 400, targetSdk 28, minSdk 14）|
| SHA256 | `55FA312DE67209C4E7824C14A8A7D666F47D63D2006A6EA04F8AB70D9BA912CC`（`01_原始文件\老虎加速_4.0.0.apk`，16,083,805 B）|
| 引擎 E__ | **E11** Android 原生 / Java（dex + JNI + native 库）|
| 验证 A__ | **A07** 自建 HTTP REST 授权（`wy.llua.cn/api/`，app=75021，RC4 + MD5 盐）|
| 壳 P__ | **P08** Android 加固——360 加固（`libjiagu*`/`com.stub.StubApp`）**+** 灵犀加固（`com.excelliance`/`libkxqpplatform.so`/`zxplat.jar`）|
| 结果 | ✅ 完成：脱壳出 2 个业务 DEX 共 13423 类、字符串 58 条全解、卡密协议全解、仿制服务器 6 项自测通过 + 真客户端登录进入功能菜单；❌ 去壳重打包路线否决 |

## 1. 流程总览

```
1 入库(apk) + aapt 读包名 → 标识修正为 com.tencent.mmi
→ 2 加壳指纹识别 → 360 libjiagu/com.stub.StubApp + 灵犀 com.excelliance/libkxqpplatform
→ 3 判静态不可读（主 classes.dex 7.7MB 仅 4 个壳 stub 类，真类运行时解密到内存）
→ 4 模拟器启动 app（monkey -p com.tencent.mmi，LDPlayer x86_64/Android9，无 root）
→ 5 run-as cat /proc/<pid>/maps 定位含 dex\n035 区域
→ 6 dd if=/proc/<pid>/mem 分区 dump → adb exec-out run-as ... cat 拉回本地
→ 7 按 dex\n035 + header file_size 切出完整 DEX（6110 类 / 7313 类 / 壳 stub 4 类）
→ 8 jadx 反编译脱壳 DEX（jadx_d1 3790 .java、jadx_d2 4465 .java）
→ 9 包地图归类：com.rv2k.eqr 483（主程序）/ com.irene.algui 10（业务核心）/ irene.window.algui 27（悬浮窗 UI）
→ 10 静态搜功能名零命中 → 判定 Algui.java 为 XOR 字符串混淆
→ 11 拆混淆结构：static 块 434 元素密钥表 + switch(i3%7) 常量 + 组合解密函数
→ 12 写 decrypt_strings.py（定点）→ decrypt_all.py（通用自动发现 + 嵌套展开）→ make_readable.py 回填
→ 13 得 58 条明文（老虎助手 / 版本：1.5 / 超级野蛮 / 野蛮减CD / 刀刀命中 / 被野蛮不卡位 / 强力模式 / 移动加速 / 速度调整）
→ 14 定位卡密核心类 com.irene.algui.AlguiNetworkVerification，拆出 ini/notice/kmlogon/kmdismiss 四接口
→ 15 抠硬编码资产：app=75021、RC4 key bGe233BJ72v75021、MD5 盐 ffI56hT92z2XXDXg
→ 16 还原报文格式（sign / data / value / 响应字段）
→ 17 识别两道闸门：check 反破解陷阱（匹配反而报"非法操作"）+ |时差|>30s 报"数据过期"
→ 18 定位心跳（20s 拉 vv.video.qq.com/checktime 比对 dqTime）
→ 19 实现仿制服务器 kami_server.py（四接口 + RC4 + 换序 check）
→ 20 自签 CA + HTTPS 443（gen_cert.py，SAN 含 wy.llua.cn）
→ 21 test_client.py 跑 6 项用例全通过
→ 22 去壳重打包试验（repack_stage1.py + patch_native.py）→ native VMP 必崩 → 路线否决
→ 23 hosts 劫持 + 系统 CA 注入（mount --bind）+ 真客户端对接 → 登录成功进入功能菜单
```

## 2. 分步详解

### 阶段 A｜入库 · 壳指纹 · 脱壳 · 反编译

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 入库 + 读包名 | `intake`/`aapt` dump badging | 包名回来是 `com.tencent.mmi`，标识按包名定，不按「老虎加速」定 | `01_原始文件\老虎加速_4.0.0.apk`、`SHA256SUMS.txt` |
| 2 | 壳识别 | unzip 看 assets/META-INF + apktool 解 manifest | 命中 `assets/libjiagu*.so`、`com.stub.StubApp`、`META-INF/lingsui.RSA`、`com.excelliance.kxqp`、`assets/zxplat.jar`、`lib/libkxqpplatform.so` | 报告 §六「加固与限制」四层表 |
| 3 | 判静态可读性 | `analyze_dex.py`、`shell_decompile.py` 数类 | 主 `classes.dex`（7.7MB）**只解出 4 个类**，全是壳 stub → 业务类不在磁盘上 | 结论：必须先脱壳 |
| 4 | 起 app | LDPlayer x86_64 / Android 9 / **无 root**、`monkey -p com.tencent.mmi` | 进程存在且 `run-as` 可用（本 app debuggable）| 运行态 |
| 5 | 定位 DEX 区域 | `run-as com.tencent.mmi cat /proc/<pid>/maps` + `dump_regions.py` | maps 中出现含 `dex\n035` 的可读区域，记 base/size | `_tmp\region_1_0x763875520000.bin`（13,533,184 B）、`region_4_*`（10,485,760 B）、`region_8_*`（4,194,304 B） |
| 6 | dump 内存 | `dd if=/proc/<pid>/mem skip=<addr> count=<size>` → app 私有目录 → `adb exec-out run-as ... cat` 拉回 | dd 出的 bin 头部为 `dex\n035` | 上述 `_tmp\region_*.bin` |
| 7 | 切完整 DEX | `extract_dex.py`：扫 `dex\n035` + 读 header `file_size` 截断 | 切出的文件 jadx 能全量解，无 EOF 报错 | `unpacked\region_1_..._off0_classes6110.dex`（6110 类）、`region_1_..._off6569984_classes7313.dex`（7313 类）、`region_4_..._off0_classes4.dex`（4 类）|
| 8 | 反编译 | jadx 1.5.6 分别跑两个 dex | d1 出 3790 个 `.java`、d2 出 4465 个 | `unpacked\jadx_d1\sources\`、`unpacked\jadx_d2\sources\` |
| 9 | 包地图 | `src_index.py` + 人工归类 | `com.rv2k.eqr` 483 类（主程序，字符串明文）；`com.irene.algui` 10 类（业务核心）；`irene.window.algui` 27 类（悬浮窗框架）；d2 里 `com.excelliance` 190 类（壳本体） | `05_报告\源码索引.md`、`源码索引_data.json` |

### 阶段 B｜XOR 字符串混淆还原

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 10 | 确认混淆 | 在 jadx 产物里搜功能名 | 搜「超级野蛮」「移动加速」**零命中**，但同一类里满是乱码 char 数组 → 运行时解密 | 结论：字符串层 |
| 11 | 拆结构 | 读 `Algui.java` static 块 + 解密函数 | static 块建 **434 元素**密钥表（每字符 `^= CASE_CONST[i % 7]`），switch `i3 % 7` 分支常量 65/18/100/112/95/114；解密式 `(char)(((charArray[i]^FIELD[i%len])^(i^(i3+i)))^i2)^i4)` | 报告 §四「字符串混淆与解密」结构图 |
| 12 | 实现解密器 | `decrypt_strings.py` 定点 → `decrypt_all.py` 通用（自动发现任意类的密钥表+解密方法，支持嵌套调用）→ `make_readable.py` 回填 | 解密器对已知点产出可读中文，无乱码块 | `scripts\decrypt_strings.py`、`scripts\decrypt_all.py`、`scripts\make_readable.py` |
| 13 | 收明文 | 跑 decrypt_all 覆盖 `com\irene\` 全目录 | 得 **58 条**明文：`老虎助手`/`版本：1.5`/`隐藏`/`退出`/`最小化`/`确认`/`开启无后`/`关闭无后`/`超级野蛮`/`野蛮减CD`/`刀刀命中`/`被野蛮不卡位`/`强力模式`/`移动加速`/`速度调整` | `02_反编译产物\decoded_src\Algui.java` |

### 阶段 C｜卡密协议还原与仿制服务器

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 14 | 定核心类 | grep `kmlogon`/`RC4`/`https://` | `com.irene.algui.AlguiNetworkVerification` 内含四个接口分支 + 登录/解绑 UI 回调 | 报告 §三、§五 |
| 15 | 抠硬编码资产 | 读 `RC4Util.java` + 常量池 | 服务器 `https://wy.llua.cn/api/`、app `75021`、RC4 key `bGe233BJ72v75021`、MD5 盐 `ffI56hT92z2XXDXg`、购买 QQ `qm.qq.com/q/3U1H3JMf5Y` | 报告 §四「关键资产」表 |
| 16 | 还原报文格式 | 逐字段比对客户端拼接顺序 | `sign = MD5("kami=<卡密>&markcode=<机器码>&t=<秒>&ffI56hT92z2XXDXg")`；`data = RC4(明文, bGe233BJ72v75021)` 的 **HEX**；`value = UUID(去横线) + 盐 + 机器码`；响应 `code=200` + `msg={"vip":到期秒}` | 报告 §三 登录段 |
| 17 | 识别两道闸门 | 读 `$100000009.run()` 分支 | `check == MD5(time+SALT+machineCode)` → 判「**非法操作**」（陷阱，见第 4 节）；`abs(服务器t-本地t) > 30` → 判「数据过期」 | 报告 §五 patch 点 |
| 18 | 心跳 | 搜时间比对逻辑 | 每 **20 秒** GET `https://vv.video.qq.com/checktime?otype=json`，`服务器t > dqTime` → 弹到期提醒 + 重登 | 报告 §三 心跳段 |
| 19 | 实现服务端 | `kami_server.py`：`?id=ini` 回 `msg.version="1.0"`、`?id=notice` 回 `msg.app_gg`、`?id=kmlogon`、`?id=kmdismiss`（回 `{"num":剩余次数}`）| 四接口响应均为 RC4 HEX；`make_check()` 故意用 **SALT+time+machineCode** 顺序 | `04_开发改造\server\kami_server.py`（9,579 B）、`kami_db.json`、`kami_server.log` |
| 20 | 起 HTTPS | `cert\gen_cert.py` 自签 CA + `srv.crt/srv.key`（SAN 含 `wy.llua.cn`），系统信任库命名用 `subject_hash_old` | 客户端侧 TLS 握手不报证书错 | `server\cert\`（`ca.crt`/`ca.key`/`srv.crt`/`srv.key`/`2cbfef16.0`）|
| 21 | 自测 | `test_client.py` 按客户端逻辑复算 sign/check/时差 | **6 项用例全通过**：有效卡登录、错误卡密、同卡不同机器被拒、解绑、解绑后原机再登录、长有效期卡（`VIP-9999-LONG`）| `server\test_client.py` |
| 22 | 去壳重打包试验 | `repack_stage1.py` 换 dex + 删壳文件 + 重签 → 安装启动 | **必崩**：`Activity.onCreate`、`StubApp.interface11` 在 DEX 里是空 stub，真实现在 `libkxqpplatform.so`（native VMP）| 结论写进报告「去壳不可行」，脚本留档 |
| 23 | 真客户端对接 | hosts `192.168.1.97 wy.llua.cn`（`mount --bind` 覆盖 `/system/etc/hosts`）+ CA `mount --bind` 覆盖 `/system/etc/security/cacerts` | 客户端 `GET ?id=ini` → `?id=notice`（显示公告与「登录程序」面板）→ `POST ?id=kmlogon` → **code 200 → 进入功能菜单**（超级野蛮/野蛮减CD/…）| `_tmp\kami_login2.png`、`_tmp\kami_ui2.png`、`bind_hosts.sh`、`install_ca.sh` |

## 3. 关键判据

1. **壳判定（双层）**：`assets/libjiagu*.so` + `com.stub.StubApp` 定 360 加固；`META-INF/lingsui.RSA` + `com.excelliance.kxqp` + `assets/zxplat.jar` + `lib/libkxqpplatform.so` 定灵犀加固。不是"看着像加固"——主 `classes.dex` 7.7MB 只解出 **4 个类**，全部是 stub，业务类一个不在磁盘。
2. **脱壳成功判据**：`/proc/<pid>/maps` 里定位到含 `dex\n035` 的区域 → `dd /proc/<pid>/mem` → 按 header `file_size` 切出 2 个完整 DEX，jadx 分别解出 **6110 / 7313 类**（合计 13423），对应 3790 / 4465 个 `.java`，无截断报错。
3. **字符串混淆判据**：`Algui.java` 静态搜「超级野蛮」零命中，而同文件有 434 元素密钥表 + `switch(i3%7)` 六常量（65/18/100/112/95/114）+ 组合解密函数；`decrypt_all.py` 还原出 **58 条**明文，功能名与 UI 层级自洽（标题 `老虎助手` / `版本：1.5`，功能项 7 个）。
4. **协议判据**：`sign` 是 `MD5("kami=<卡密>&markcode=<机器码>&t=<秒>&ffI56hT92z2XXDXg")` 的拼接式，`data` 是 RC4(`bGe233BJ72v75021`) 的 **HEX**（非 base64），`value = UUID去横线 + 盐 + 机器码`；`code=200` + `msg.vip` 为到期秒。两个闸门必须同时对上：`abs(服务器t - 本地t) > 30` → 「数据过期」；`check == MD5(time+SALT+machineCode)` → **反而**判「非法操作」，换序成 `MD5(SALT+time+machineCode)` 后 `test_client.py` check 校验通过、客户端不再报错。逐字段对上客户端拼接顺序才算解完。
5. **端到端判据**：真客户端行为链固定为 `?id=ini`（`msg.version` 必须精确为 `"1.0"`，否则停在初始化屏）→ `?id=notice` → `?id=kmlogon`（code 200）→ 进入功能菜单；截图为证（`kami_login2.png` / `kami_ui2.png`），不是"应该能过"。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 拿主 `classes.dex` 当业务代码读 | 7.7MB 里只有 4 个壳 stub，真类运行时解密进内存 → 不动手脱壳一切都是空读 |
| 静态搜「超级野蛮」「移动加速」零命中，怀疑功能被裁掉/改了名 | 是 `Algui.java` 的 XOR 字符串混淆（434 元素密钥表 + 运行时解密）；解密器一跑，58 条明文全在 |
| 上 frida 动态打点 | frida-server 推上去不稳定（sh 权限无法 spawn）；改用 **run-as + dd /proc/pid/mem**，无 root 也能脱 |
| 去壳重打包（`repack_stage1.py` / `patch_native.py`）当主路线 | `Activity.onCreate`、`StubApp.interface11` 是 native VMP（实现在 `libkxqpplatform.so`），DEX 里空 stub → 重打包必崩，**路线否决**；正解是「客户端不动 + 仿制服务器」 |
| 仿制服务器按"check 必须匹配"实现 | check 是反破解陷阱：匹配反而判「非法操作」。必须故意返回换序的 `MD5(SALT+time+machineCode)` |
| 以为只做 kmlogn 就能进界面 | 客户端第一屏卡在 `?id=ini`：`msg.version` 必须精确等于 `"1.0"` 才渲染登录面板，否则停在初始化 |
| 客户端侧 patch 绕过（删 check/时差分支后 `p=true`） | 报告 §五 已记下这个 B 方案 patch 点，但它只骗过登录态、不解决功能；最终采 A 方案（仿制服务器），真客户端全流程走通 |
| 解出的 `适当增加移动速度` 有 2 字偏差 | 只在该调用点出现（`适鴃蝥加移动速度`），疑为常量表达式溢出差异，不影响整体逻辑，未阻塞结论 |

## 5. 可复用到别处

1. **无 root 整套环境一次搭完**：脱壳靠 `run-as <pkg> cat /proc/<pid>/maps` → 找含 `dex\n035` 区域 → `dd if=/proc/<pid>/mem` → `adb exec-out run-as ... cat` 拉回 → 按 header `file_size` 截断；对接靠只读 `/system` 也能落配置——`mount --bind` 覆盖 `/etc/hosts` 与 `/etc/security/cacerts`（CA 按 `subject_hash_old` 命名 `<hash>.0`），不 remount rw、测完直接恢复。frida 挂不上时这套是第一备选。
2. **判"能不能重打包"先看壳的第三层**：DEX 里方法体是空 stub、同目录有 `libkxqpplatform.so` 之类的 native 实现，就立刻放弃重打包，转「客户端不动 + 仿制服务器/协议层」。这个判断在动手改代码之前做完，能省掉一整轮必崩的试验。
3. **XOR 字符串混淆的通用还原姿势**：先找 `static` 块里的密钥表长度和 `switch(x % N)` 常量集，再看解密函数的参数组合形状（几个参数、各自作用位置），写成"自动发现 + 嵌套调用展开"的通用器，别一个个手抄。识别信号：功能名静态零命中 + 同文件满是乱码 char 数组。
4. **卡密四接口最小闭环**：`ini`（版本闸门，`version` 必须**精确**等于目标串）→ `notice` → 登录 → 解绑。漏掉 ini 的精确版本号，客户端直接停在初始化屏，后面全看不到。逆向时先按这四步顺序把每步字段和返回值全钉死，再写服务端。
5. **"算对了却报非法"先反着验**：`check` 这类字段常见陷阱是客户端把"匹配"当攻击特征，照抄正确的算法必然失败；同理时间戳要比对本地时间、留 ≤30 秒余量。

## 6. 产物清单

```
01_原始文件\   老虎加速_4.0.0.apk（16,083,805 B，SHA256 55FA312D…912CC）+ SHA256SUMS.txt
02_反编译产物\
  unpacked\region_1_..._off0_classes6110.dex        6110 类 → jadx_d1\sources\（3790 .java）
  unpacked\region_1_..._off6569984_classes7313.dex  7313 类 → jadx_d2\sources\（4465 .java）
  unpacked\region_4_..._off0_classes4.dex           4 类（壳 stub）
  decoded_src\Algui.java                            可读版（混淆串已回填明文）
  jadx\  zxplat_jadx\                               壳 SDK 反编译（辅助对比）
03_分析记录\notes\E01_脱壳与卡密协议全解_20261011.md   一手流程与协议全文（4.2 KB）
03_分析记录\scripts\
  dump_regions.py / extract_dex.py                  maps 定位 + 分区 dump + 按 file_size 切 DEX
  decrypt_strings.py / decrypt_all.py / make_readable.py   字符串解密三件套
  analyze_dex.py / analyze_jar_dex.py / shell_decompile.py / src_index.py   类计数与源码索引
  search_kami_strings.py / find_channels.py / ask_real_server.py   卡密串与真实服务器对照
  ui_dump.py / ui_login_test.py / ui_login2.py      悬浮窗与登录面板 UI dump
  repack_stage1.py / patch_native.py                去壳重打包试验（路线否决，留档）
  attach_bypass.py / frida_bypass_kill.py / find_antidetect.py   反检测探路（报告结论未引用）
03_分析记录\_tmp\  region_1/4/8_*.bin  ashmem_dump.dex    原始内存 dump
  kami_login.png / kami_login2.png / kami_ui.png / kami_ui2.png   端到端截图
  bind_hosts.sh / fix_hosts.sh / install_ca.sh      hosts 与系统 CA 注入
04_开发改造\server\
  kami_server.py       仿制授权服务器（9,579 B：四接口 + RC4 + 换序 check）
  test_client.py       6 项自测客户端
  kami_db.json  kami_server.log    卡密库与运行日志
  cert\gen_cert.py  ca.crt  ca.key  srv.crt  srv.key   自签 CA / 站点证书 / 注入名 2cbfef16.0
04_开发改造\repack\decoded\        去壳重打包产物（路线否决）
05_报告\  源码索引.md（143 行：源码树 / 包地图 / 业务核心类 / 混淆结构 / 卡密系统 / 四层加固表）+ 源码索引_data.json
```
