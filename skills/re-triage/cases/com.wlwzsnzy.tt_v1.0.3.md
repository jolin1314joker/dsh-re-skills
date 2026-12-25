---
name: case-com-wlwzsnzy-tt-v1-0-3
description: "《武林外传：十年之约》tt 渠道包（com.wlwzsnzy.tt v1.0.3，Unity IL2CPP + tolua + Themis）服务端接管流程：先判「服务器地址从哪来」四类来源并逐一证伪（内置 serverList.txt 是研发测试表 / PlayerPrefs 是服务端下发的结果缓存 / 裸 IP 直连 40s 零 DNS），再用模拟器内 iptables NAT 不带端口的 DNAT 做透明重定向，零改包零重打包捕获固定 16B 首包并读出下行 float 坐标，最后把「能不能连」翻案成「登录应答格式」一个瓶颈。触发词：com.wlwzsnzy.tt、武林外传十年之约、裸IP重定向、iptables DNAT 接管、无 DNS 目标、Unity IL2CPP 游戏服接管、tolua 热更登录链、首包硬编码。"
metadata:
  version: 1
  case: "逆向/Android/com.wlwzsnzy.tt_v1.0.3"
---

# 武林外传：十年之约（tt 渠道包）— 服务端接管逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 包名 | `com.wlwzsnzy.tt`，versionName 1.0.3 / versionCode 103 |
| SHA256 | `F485E32556B4AC311E67143A8E6525AF05CAAD4C9DB35B7F1AD1AECA33AF1833`（`01_原始文件\SHA256SUMS.txt`） |
| 引擎 | **E08 Unity IL2CPP**——Unity 2019.4.40f1 + `global-metadata.dat`（magic `0xFAB11BAF` / version 24）+ `libil2cpp.so`；业务逻辑挂在 **E07f tolua**（`libtolua.so` + `LuaEngine:CallHotFixFunc`） |
| 验证 | **A08 自建 TCP / 裸协议**（裸 IP `111.230.45.230:9001/9003`，全程无 DNS）；服务器地址本身走 **A09 云端下发** |
| 壳 | **P00 无壳**——dex 三个文件可直接读，无 `libjiagu`/`libshella`/`libDexHelper`/`libnesec`/`libkxqpplatform` 任一指纹；伴随保护仅 `libthemis.so`（加密库）+ `libkanxd_emulator_check.so`（反模拟器，实测未拦截） |
| 结果 | ⚠️ 部分达成：**重定向接管机制跑通**（客户端零改动连入本地，首包已捕获×2）；登录应答未实现，卡在应答格式 |

## 1. 流程总览

```
1 入库建目录+SHA256(90,683,996B)
 → 2 APK 结构侦察(Unity 2019.4.40f1 / metadata v24 / tolua / Themis / libkanxd / 渠道 欢娱+聚核39sdk+TapTap / 单 base.apk 无 split)
 → 3 提取 assets/serverList.txt 14 条 → 判研发测试表(12/14 内网，zoneid=11047 不在表内)
 → 4 运行态定位实际连接 netstat 双轮(热态 9001 / 冷启 9003，同 IP) + tcpdump 40s / tshark DNS 查询为空
 → 5 PlayerPrefs 对照实验(theIP/thePort/GrayServerId，改后被服务端下发值覆盖)
 → 6 logcat 还原代码链路(MyTcpClient:ReConnect → NetWorkEngine:Connect → NetWorkConnecter:ConnectLoginServer → 9003=登录服；解析侧 MsgReciveer → LuaEngine:CallHotFixFunc → LuaScript:ParseScriptMsg)
 → 7 宿主机监听器就绪 + 连通性前置验证(模拟器→192.168.1.97:9001 收 12B "wlwztestsig\n")
 → 8 iptables NAT DNAT(按目标 IP 整段、不带端口)
 → 9 首包捕获×2(16B 字节完全一致) + 同时刻客户端日志仍报连官方 IP
 → 10 下行包结构解析(1c000000 长度前缀 + float 坐标明文)
 → 11 地址来源有效性矩阵六类对照(仅 iptables NAT 与 Frida hook 可行)
 → 12 环境还原(iptables -D / PlayerPrefs 复原 / 临时文件清理) + 出报告
```

## 2. 分步详解

### 阶段 A — 静态侦察与画像（步 1–3）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 入库、算哈希、建五子目录 | 归档规范 `intake` 流程 | `SHA256SUMS.txt` 单行 `F485E325…AF1833 *com.wlwzsnzy.tt_v1.0.3_base.apk` | `01_原始文件\` |
| 2 | APK 结构体征采集 | 解包 + 头字段读取 + logcat | `global-metadata.dat` 头 `0xFAB11BAF` / `24`；`lib\arm64-v8a\` 下同时存在 `libil2cpp.so` `libtolua.so` `libthemis.so` `libkanxd_emulator_check.so`；`globalgamemanagers` 内 `2019.4.40f1`；`assets\channel_config.xml` + `juhe_config.xml` | `02_反编译产物\apk_extract\`（metadata / libil2cpp.so 73,994,544B / libtolua.so 667,968B / libthemis.so 853,816B / 3 个 dex） |
| 3 | 内置区服表提取与判废 | 读 `assets\serverList.txt`（UTF-8） | 14 条记录中 12 条为 `192.168.10.x` / `192.168.20.x` 内网；仅 2 条公网 `123.60.173.91:8001`、`124.71.129.1:8001`；线上实连 `zoneid=11047` **不在表内** → 研发测试遗留 | `serverList.txt` 原件 + E01 第 2 节表 |

### 阶段 B — 地址来源判定（步 4–6）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 4 | 运行态真实连接定位 + DNS 存在性判定 | 模拟器内 `netstat -anp`（过滤进程 `com.wlwzsnzy.tt`）；`tcpdump` 40s + `tshark` | 热态 `172.16.1.4:45662 → 111.230.45.230:9001 ESTABLISHED`；冷启 `172.16.1.4:39714 → 111.230.45.230:9003 ESTABLISHED`；`tshark -Y "dns.flags.response==0" -T fields -e dns.qry.name` **输出为空** | `_tmp\wlwz_cap_20261021_1.pcap`（50,393B） |
| 5 | PlayerPrefs 缓存性质对照实验 | 读 `shared_prefs\com.wlwzsnzy.tt.v2.playerprefs.xml` → 改 `theIP=192.168.1.97`、`thePort=9001` → `force-stop` 重启 | 改后客户端**仍连 `111.230.45.230:9003`**，且 `thePort` 被自动改写 `9001 → 9003` → 该字段是服务端下发后写回的**结果缓存**，不是输入 | `_tmp\playerprefs_backup_20261021.xml` |
| 6 | 代码链路还原（不定 IL2CPP 也能先出链路） | `logcat` 抓运行日志按调用顺序串联 | 连接侧 6 行链：`MyTcpClient:ReConnect` → `NetWorkEngine:Connect` → `NetWorkConnecter:ConnectLoginServer()` → `[MyTcpClient]Connect suc,ip=111.230.45.230,port=9003,SocketError=Success` → `[NetWorkConnecter]服务器连接成功,isConnected=True` → `[ReLinkControl]StopReconnect=1`；解析侧 `MsgReciveer:OnReceiveMsg` → `doClientQuestCmd:msgParse` → `stQuestClientData:OnScripts` → `LuaEngine:CallHotFixFunc` → `LuaScript:ParseScriptMsg(String)` | `03_分析记录\notes\E01_连接链路与地址来源.md` 第 5 节 |

### 阶段 C — 透明重定向接管（步 7–11）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 7 | 宿主机监听器就绪 + 连通性前置验证 | `redirect_listen.py <port> [dump_limit] [logfile]`（纯取证，不回任何业务响应，只记 源地址/字节数/hex/时间戳） | 自测：模拟器 → `192.168.1.97:9001` 收到 **12B**，hex `776c777a746573747369670a` = `wlwztestsig\n` → 链路本身是通的，排除"网络不通导致的假成功" | `scripts\redirect_listen.py`（51 行）+ `_tmp\redirect_listen_9001.log` |
| 8 | iptables NAT 透明重定向 | 模拟器内 root：`iptables -t nat -A OUTPUT -p tcp -d 111.230.45.230 -j DNAT --to-destination 192.168.1.97`（**不带端口**） | nat 表规则生效；客户端无感知、无需改包重打包 | 规则命令（报告第 5 节） |
| 9 | 首包捕获 + 与客户端日志对照 | 重启游戏两次，比对两次抓到的字节 | 两轮 `RECV 16B  0a000000000002014985365400000000`（10:31:34 与 10:33:34）**字节完全一致**；同一时刻客户端日志仍打印 `ip=111.230.45.230, port=9003, SocketError=Success` → 客户端认为在连官方服 | `_tmp\redirect_listen_9003.log` |
| 10 | 下行包结构解析 | 首轮抓包里的玩家位置广播，按小端逐字段解 | `1c 00 00 00`(长度 28) + `00 00` + `03 05` + `88780200` + `0000` + `5046`；`ffff98c2` = `-76.499748f`、`d4573741` = `11.459797f`、`7947e341` = `28.409655f`、`2800` = short 40、`9a999f40` = `4.987500f`、`4df1ef41` = `29.994284f`、`2800` = short 40 | 报告第 4.2 节字段表 |
| 11 | 地址来源有效性矩阵 | 对照 `client-address-sources.md` 六类来源逐项实测/推定 | 改 `serverList.txt` ❌ 测试表；改 PlayerPrefs ❌ 结果缓存被覆盖；hosts/DNS ❌ 零 DNS；二进制 patch ⚠️ 需先 dump 定位赋值点；Frida hook `MyTcpClient:Connect` ✅ 类名已确认；**iptables NAT ✅ 已验证**（root 可用、端口漂移也能覆盖） | 报告第 6 节矩阵 |

### 阶段 D — 收尾（步 12）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 12 | 环境还原 + 出报告 | `iptables -t nat -D OUTPUT 1`；改写过的 `theIP` 改回 `111.230.45.230`；删设备临时文件；停监听进程 | nat 表 OUTPUT 链为空；`theIP` 恢复官方值；pcap/prefs 备份/截图设备侧删除 | `05_报告\com.wlwzsnzy.tt_服务端接管可行性验证_20261021.md`（7,806B） |

## 3. 关键判据

1. **地址来源不是本地配置**：冷启动时 `thePort` 从 9001 被**自动改写为 9003**——只有服务端下发值回写才能解释这一改写；同时把 `theIP` 手工改成 `192.168.1.97` 后实际连接目标仍为 `111.230.45.230:9003`，输入假设与结果不符，缓存假设成立。
2. **不可能是 DNS/hosts 层**：40 秒 tcpdump 全量抓包里 `tshark -Y "dns.flags.response==0"` 查询记录**为空**，且 netstat 直接显示 IP:PORT 连接态——域名层手段在此目标上无落点。
3. **重定向确实生效而非"网络不通"**：先做连通性前置验证拿到 12B `wlwztestsig\n`，再在重定向后于宿主机侧捕到 16B 首包；同一时刻客户端日志仍是 `SocketError=Success` 且打印官方 IP——两侧证据同时指向"透明接管成功"。
4. **首包可硬编码**：两轮独立启动（间隔约 2 分钟、不同源端口 18295 / 18453）捕获的 16 字节**逐字节相同**（`0a000000000002014985365400000000`），首 4 字节 `0a000000` 为小端长度 10 → 无时间戳、无随机数。
5. **主链路未加密**：下行包中 `ffff98c2`/`d4573741`/`7947e341` 按小端 float 解读为 `-76.499748` / `11.459797` / `28.409655`，量级与游戏坐标一致 → Themis 未作用于游戏服主链路，主协议为明文/弱混淆。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 把 `assets\serverList.txt` 当区服地址表，准备改表指路 | 14 条里 12 条内网，线上 `zoneid=11047` 根本不在表内——研发测试遗留，改了不读 |
| 认为改 PlayerPrefs 的 `theIP`/`thePort` 就能换服 | 这是服务端下发地址后写回的**结果缓存**，改完全被覆盖（`thePort` 9001→9003） |
| hosts / DNS 劫持方案 | 裸 IP 直连，40s 抓包 DNS 查询为空，域名层彻底无效 |
| 以为 Themis 加密了游戏主协议，先要解密码 | 下行包 float 明文可读，Themis 不在这条链路上——先解包结构再谈解密，省一轮 |
| 准备按 `9001` 或 `9003` 分别写重定向规则 | 端口随冷/热启动漂移；正确做法是**按目标 IP 整段 `-j DNAT --to-destination`，不带 `--dport`** |
| "客户端连上了"就当作接管成功 | 单向连通可能是网络故障假象；必须补**连通性前置验证**（对端主动访问宿主机收回已知字节）+ 两轮首包一致性，才能把"连上"升级成"接管" |
| 想直接进 IL2CPP dump 找地址赋值点 | 该路线可行但成本高（⚠️），logcat 已把那 6 个类名与方法名白送，先拿链路再决定要不要 dump |

## 5. 可复用到别处

1. **先回答"地址从哪来"，再谈重定向**。四类来源：内置配置 / 本地缓存 / DNS / 服务端下发。区分"缓存"与"输入"的硬办法是**改一个变量看它是否被回写覆盖**——覆盖了就是缓存，别在这层浪费时间。
2. **一句 tshark 决定整个方案分支**：`tshark -r x.pcap -Y "dns.flags.response==0" -T fields -e dns.qry.name` 空输出 = 裸 IP 目标 = hosts/DNS/伪 DNS 全废，直接上流量层。
3. **透明重定向不带端口**：`iptables -t nat -A OUTPUT -p tcp -d <原IP> -j DNAT --to-destination <我方IP>`，天然覆盖 9001/9003 这类启动期端口漂移；root 模拟器内一条命令即可，零改包零重打包。
4. **"连上"要证伪三次**：连通性前置验证（对端能主动打到我方）+ 首包字节抓到 + 同时刻客户端日志仍显示官方 IP。三条齐了才叫接管，缺一条都可能是网络假象。
5. **抓两轮独立启动比首包**：字节一致即说明无时间戳/随机数/会话 nonce，后续可直接硬编码应答；不一致就说明有随机因子，需先定位其生成点。
6. **logcat 比 dump 便宜**：Unity + tolua 的组合里，C# 收发（`MyTcpClient`/`MsgReciveer`）与 Lua 业务解析（`LuaEngine:CallHotFixFunc`）分界能直接从日志顺序读出来，省掉一次 `Il2CppDumper` 全量。

## 6. 产物清单

```
01_原始文件\com.wlwzsnzy.tt_v1.0.3_base.apk              90,683,996B  原件
01_原始文件\SHA256SUMS.txt                                F485E325…AF1833
02_反编译产物\apk_extract\assets\serverList.txt           14 条内置区服表（研发测试表）
02_反编译产物\apk_extract\assets\bin\Data\global-metadata.dat   11,464,104B  metadata v24
02_反编译产物\apk_extract\lib\arm64-v8a\libil2cpp.so      73,994,544B
02_反编译产物\apk_extract\lib\arm64-v8a\libtolua.so       667,968B
02_反编译产物\apk_extract\lib\arm64-v8a\libthemis.so      853,816B
02_反编译产物\apk_extract\lib\arm64-v8a\libkanxd_emulator_check.so   6,816B
03_分析记录\scripts\redirect_listen.py                    取证监听器（端口/字节/hex/时间戳，无业务响应）
03_分析记录\_tmp\redirect_listen_9001.log                 前置验证 12B  wlwztestsig\n
03_分析记录\_tmp\redirect_listen_9003.log                 首包 16B ×2 两轮一致
03_分析记录\_tmp\wlwz_cap_20261021_1.pcap                 50,393B  40s 抓包（零 DNS 的证据）
03_分析记录\_tmp\playerprefs_backup_20261021.xml          20,001B  PlayerPrefs 对照备份
03_分析记录\notes\E01_连接链路与地址来源.md                7,626B   证据链
05_报告\com.wlwzsnzy.tt_服务端接管可行性验证_20261021.md    7,806B   七段式报告
```

> 下一步（报告第七节「后续四步」原样）：Il2CppDumper（metadata v24）出 `dump.cs` 定位 `NetWorkConnecter`/`MsgReciveer`/`MyTcpClient` 的拆包与首包应答期望字段 → 提取 tolua 保护的 Lua 脚本拿登录/进服流程 → 按 `game-client-to-server-reverse` 的 `server/` 骨架实现最小登录服 → 按 `login-chain.md` 补包循环（登录 → 区服 → 角色 → 进场景 → 心跳）。
