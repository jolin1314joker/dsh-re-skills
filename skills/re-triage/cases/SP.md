---
name: case-sp
description: "易语言 exe 套 SVMProtect 双壳（.svmp1-5、.text/.rdata/.data 全 RawSize=0）时，先用 pe-sieve realigned dump 代替脱壳、再用全内存 dump 里 SDK 明文结果码目录反推验证判定分支；触发词：SProtect、SVMProtect、.svmp1、35-38统战、pk789aaxx、hackerinvasion.f3322.net"
metadata:
  version: 1
  case: "逆向/其他/SP"
---

# 35-38统战.sp.exe（易语言 + SVMProtect）— 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标 | `35-38统战.sp.exe`（PE32 i386 / GUI，无包名，64,159,744 字节） |
| SHA256 | `883259A9C5415DF93C8736A03A758C2722255D204C089620D8CE194A62CD45FC`（MD5 `0698AC48E84B5B506CF4E4D7F6D9A34D`） |
| 引擎 | E01 易语言（RT_VERSION + manifest `E.App` + 导出 `e2ee_*`） |
| 验证 | A02 SP 网络验证 = SProtect 自带卡密系统（非易游/万捷/飘零/QProtect） |
| 壳 | P02 SVMProtect/SProtect，段名 `.svmp1`–`.svmp5`，含 Themida 系反调试模块 |
| 结果 | 壳型 / 验证归属 / 破坏性行为三项确证；**绕过未闭环**——卡密登录链未触发，`05_报告\` 为空 |

## 1. 流程总览

```
01 入库建目录（脚手架 01_–05_ + README 索引卡）
 → 02 原件归档 + 计算 SHA256/MD5 → 01_原始文件\SHA256SUMS.txt
 → 03 PE 结构分析（pe_report.py）→ PE32 / VC6 / 9 节 / .text.RawSize=0
 → 04 身份确认（dump_rsrc_text.py）→ RT_VERSION 明写易语言 + E2EE_IDR_DLL 2.9MB
 → 05 壳型定性 → .svmp1-5 命名 + 熵 7.7–8.0 + EntryRVA 落 .svmp3 = SVMProtect 系
 → 06 pe-sieve 进程内存 realigned dump（103MB）
 → 07 启动 + UI 取证 → WTWindow 410x241，卡密框 + 禁止登陆(禁用) + 解绑，无登录按钮
 → 08 dumpcap 抓包（capture_attrib.ps1）→ DNS→CNAME→121.11.204.21:8815
 → 09 tcp_streams.py 还原应用层明文头 → <len8> 09 00 00 01 04 <16B token> <密文>
 → 10 全内存 MiniDumpWithFullMemory（203MB，pid 16988）
 → 11 扫 dump 明文区（gbk_region.py）→ 偏移 0x06895000–0x0689B000
 → 12 旁路进程取到同一套验证 API 的请求/应答结构（op=hb / ok,exp,ban,sign…）
 → 13 三路交叉判归属（服务端表结构 / 协议字段 / UI 控件名）→ SProtect 自带卡密系统（E02）
 → 14 结果码目录 → 35 条 SDK 分支文案 + 「卡密过期时间:」（E03）
 → 15 定位并提取内嵌 PE（find_embedded_pe.py）→ SProtect_Update（E03）
 → 16 API 面：活进程 IAT + 必缺清单 → 无格式化/磁盘直写入口（E04）
 → 17 字符串面：27 组模式全量扫 → 零命中（E04）
 → 18 句柄面：MiniDumpWithHandleData 268 句柄 → 无 Run/Services/IFEO 写入（E04）
 → 19 落盘面：运行后比对 → 无 .lic、无残留、无自删除（E04）
```

## 2. 分步详解

### A 建档与静态身份

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 入库 | 规范脚手架 | 三级路径 + 五子目录生成 | `README.md` |
| 2 | 归档原件 | SHA256/MD5 | 哈希写入清单 | `01_原始文件\SHA256SUMS.txt` |
| 3 | PE 结构 | `scripts\pe_report.py` | PE32、Subsystem=GUI、9 节、`SizeOfImage=0x6304000`、时间戳 `0x6A7B3E43`=2026-08-16 19:26:59 | `_tmp\pe_report.txt` |
| 4 | 语言身份 | `dump_rsrc_text.py` | RT_VERSION 串 "本程序使用易语言编写(http://www.eyuyan.com)"、manifest name=`E.App`、导出 `e2ee_*`、资源 `E2EE_IDR_DLL` 2.9MB | E01 §1 表 |
| 5 | 壳型定性 | 节表 + 熵 + 入口落点 | `.text/.rdata/.data` Raw=0；`.svmp1`–`.svmp5`；熵 7.991/7.886/7.737；`EntryRVA=0x04A01ED9` 落 `.svmp3` | E01 §2 节表 |

### B 动态与内存取证

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 6 | 进程内存 dump | pe-sieve realigned | 输出 103MB realigned，`400000.35-38统战.sp.exe` 可直接静态读 | `02_反编译产物\pesieve_dump_20261020\process_15032\` |
| 7 | UI 取证 | `launch_and_snap.ps1` / `enum_windows.ps1` / `cap_window.ps1` | 窗口 class=`WTWindow`、410x241；控件 = 卡密框 + 「禁止登陆」(禁用) + 「解绑」(可用)，**无「登录」按钮** | `_tmp\dynamic\mainwin_0xE0C9A.png` |
| 8 | 抓包 | dumpcap（`capture_attrib.ps1`，网卡 index 12） | `3.pk789aaxx.xyz`→CNAME `97txe5p3.cdndns.vip`→`9tjguk26.cdndns.vip`→`121.11.204.21:8815`；2 条并发（t=2.758 / 3.028）；请求 24B 全 0，响应 2336 / 2348B；另 DNS 查 `hackerinvasion.f3322.net` 3 次 | `_tmp\dynamic\cap_attr_20261020-133630.pcapng` |
| 9 | 应用层还原 | `tcp_streams.py` | 明文头 `<len8> 09 00 00 01 04 <16字节 token 59552A64AB030F0D…> <2.3KB 密文>` | E01 §4 |
| 10 | 全内存 dump | `full_mem_dump.py`（MiniDumpWithFullMemory） | 203,402,546 字节 | `02_反编译产物\fulldump_16988_20261020.dmp` |
| 11 | 明文消息区扫描 | `gbk_region.py` / `scan_dump_keywords.py` | dump 偏移 `0x06895000`–`0x0689B000` 为 GB18030 明文区 | E03 §2 |

### C 验证归属与内嵌模块

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 12 | 协议结构还原 | 旁路进程（UA `Python-urllib/3.12`）对 `8.133.176.222:80` 的 10s 心跳 | 请求 `op=hb&appid=DLFG180PK&card=DLFG180PK&dev=60D6218D3951`；应答 `{"ok":0,"exp":0,"ban":0,"code":"bad_card","msg":"卡密长度不对","sign":"867A3CD7","sign2":"2C68F1E2","now":1792474494}` | E01 §4 |
| 13 | 归属三路交叉 | 对照 `SProtectAgentWeb` 表结构 | `exp`↔`CardInfo.ExpiredTime__`、`ban`↔`BanTime`、`dev`↔`PCSign2`、`appid`↔`MultiSoftware.SoftwareName`；UI「解绑」↔`UnBindCount`、「禁止登陆」↔`ForbidLogin`、心跳↔`op=hb` | `notes\E02_网络验证归属判定.md` |
| 14 | 结果码目录 | 明文区整段提取（顺序原样保留） | 35 条分支文案：卡密长度错误/卡密错误/卡密到期/卡密被封停/已在另一台设备绑定/代理商被禁用/当前在线客户端数量已达上限/试用功能未开启/长时间未操作已掉线/服务器连接失败…「卡密过期时间:」 | `notes\E03_SDK消息目录与内嵌模块.md` |
| 15 | 内嵌 PE 提取 | `find_embedded_pe.py` / `extract_va.py` | 偏移 `0x06895FD5`，0xE6000 字节，MSVC 4 节无导出，导入 `WS2_32` 等 12 DLL；VS_VERSIONINFO `ProductName/FileDescription = SProtect_Update`、`LegalCopyright = SProtect版权所有` | `02_反编译产物\embedded_pe\embedded_00_0x06895FD5_m332_n4.bin` |

### D 破坏性行为评估

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 16 | API 面 | `dump_handles.py` 取活进程 IAT | 命中 CreateFileW/DeleteFileW/CreateProcessA/ShellExecuteA/WinExec/FindFirstFileA/RegSetValueExA；**缺** `SHFormatDrive`、`DeviceIoControl`、`GetLogicalDrives`/`GetDriveType`、`MoveFileEx`/`RemoveDirectoryW`/`SHFileOperation` | E04 §1 |
| 17 | 字符串面 | 203MB dump + 原文件全文搜索 | 27 组模式（`format.com`、`del /f /s /q`、`rd /s /q`、`vssadmin`、`bcdedit`、`PhysicalDrive`、`schtasks`、`takeown`、`icacls`、`mshta`、`certutil` 等）**全部零命中**；唯一 mbr 命中是 4 字节随机碰撞 | E04 §2 |
| 18 | 句柄面 | MiniDumpWithHandleData，268 句柄 | 文件句柄仅 1 个且对象名为空；注册表句柄全为 WinSock2/Nls/Ole/Tcpip 读取；**无** `CurrentVersion\Run`、无 Services 写入、无 IFEO 写入 | E04 §3 |
| 19 | 落盘面 | 运行后比对 | `D:\SP` 无新增、`%APPDATA%`/`%TEMP%` 无该进程产物、无 `.lic` 落地、无自删除 | E04 §4 |

## 3. 关键判据

1. **壳型不是靠 DIE 命名的**：`.text` VSize=0x14646D 而 Raw=0、`.rdata` VSize=0x112FFCC 而 Raw=0，同时 `.svmp2/3/4` 熵 7.991 / 7.886 / 7.737，`EntryRVA=0x04A01ED9` 正好落进 `.svmp3` —— 四条一起才构成"代码被抽空 + 壳段接管入口"的硬证据。
2. **语言身份三处独立指向易语言**：RT_VERSION 串含 `eyuyan.com`、manifest `name=E.App`、导出表出现 `e2ee_*` 且资源含 `E2EE_IDR_DLL`（2.9MB）。任一条单独都可能误判，三条同源才定。
3. **验证归属用表结构对字段名，不对行为**：应答里的 `{appid, ban, card, code, exp, msg, now, ok, sign, sign2}` 逐个对上 `MultiSoftware.SoftwareName`、`CardInfo.BanTime`、`CardInfo.ExpiredTime__`、`CardInfo.PCSign2`——没有第三方验证系统用这套命名；再加 UI 控件名（解绑 / 禁止登陆 / 卡密框）与 `UnBindCount` / `ForbidLogin` 对齐，三路一致。
4. **内嵌模块版本信息是产品指纹**：`0x06895FD5` 处 PE 的 VS_VERSIONINFO 直接写 `ProductName=SProtect_Update`、`LegalCopyright=SProtect版权所有`，与 E02 的表结构结论互为独立证据。
5. **"没有破坏性行为"由缺失证据成立**：`SHFormatDrive`（唯一 shell 格式化入口）、`DeviceIoControl`（拿不到 `\\.\PhysicalDriveX`）、`GetLogicalDrives`/`GetDriveType`（无法枚举盘符）、`MoveFileEx`/`RemoveDirectoryW`/`SHFileOperation`（无法递归删除）五项同时缺失，配 27 组字符串零命中、268 句柄里文件句柄对象名为空、运行后三处落盘位无产物。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 把 `8.133.176.222:80` 的明文 JSON 心跳当成样本通道 | 该流量来自机器上另一进程（UA `Python-urllib/3.12`），样本自身出站是 `121.11.204.21:8815` 私有二进制协议。字段结构可借用，通道归属不能借用 |
| 见到 IAT 里的 CreateFileW/DeleteFileW/WinExec/FindFirstFileA 就往"删盘"方向判 | 这些是易语言 krnln 内核库的标准导入集（易语言自带"文件操作/运行/注册表"命令），IAT 出现≠会调用。改判为"缺失哪些关键 API + 字符串零命中 + 句柄面"三路否定 |
| 认为 UI 上那个「禁止登陆」是登录按钮 | E01 记录其为**禁用态**控件，窗口内无可用登录入口，登录动作可能由输入框回车或外部按钮触发；由此直接导致"卡密登录链至今未触发"，8815 通道只录到心跳帧，没录到登录帧 |
| 把 `0x10000000 size=0xF000` 模块项当成证据 | 名称串指向 `chaoke.ini`（易语言 IDE 打包路径残留），实为解析 `MINIDUMP_MODULE` 名称 RVA 时错位；对应提取件 `region_mod10000000.bin` 落盘 0 字节，自我否证。未复现前不进结论 |
| 同一目标三处独立建档（`SP` / `35-38_.sp` / `Tongzhan_sp`） | 重复建档，独立分析等于白干。结论合并到 `SP`，另两处只留原件 |
| 想靠静态读 `.text` 恢复 p-code | 壳未脱时 `.text/.rdata/.data` 三段全 RawSize=0，中文 UI 串在文件里各只有 1–2 处，其余运行时才解密。必须先靠 dump 或脱壳才有可读内容 |

## 5. 可复用到别处

1. **先 dump 再谈脱壳**：pe-sieve realigned dump 拿到的 103MB 直接当静态样本用，绕开"反复跑动态触发反调试/服务端风控"的代价。有 dump 就别重复跑动态。
2. **明文结果码目录 = 判定分支清单**：SDK 把结果码→界面文案的映射以明文留在内存里，把这段扫出来就等于拿到客户端全部分支（到期 / 封停 / 绑定冲突 / 在线数上限 / 试用开关 / 心跳掉线）。比去 VM 里找时间比较指令省一个量级。
3. **归属判定交叉三路**：服务端表结构字段名、协议字段名、UI 控件名，三路对齐才下归属结论；单看协议字段或单看 UI 都能被仿造。
4. **破坏性行为评估用"缺失 API"**：格式化/批量删除/磁盘直写/MBR 覆写各有不可绕过的入口函数，列一张必缺清单逐项排除，比"扫到了可疑 API"可靠得多。
5. **双壳环境把禁止动作写在前面**：SProtect 服务端带 `DbgBanCard` / `DbgBanPCSign` / `DbgBanIP` / `AutoBanSecond`，客户端能检测调试器并上报。先黑洞验证域名或全程断网，再进调试；不要在主力机上用正式卡密登录。

## 6. 产物清单

```
01_原始文件\35-38统战.sp.exe                         原件 64,159,744 字节
01_原始文件\SHA256SUMS.txt                           哈希清单
02_反编译产物\pesieve_dump_20261020\process_15032\   realigned dump 103MB（静态分析主样本）
02_反编译产物\fulldump_16988_20261020.dmp            全内存 MiniDump，203MB
02_反编译产物\embedded_pe\embedded_00_0x06895FD5_m332_n4.bin   SProtect_Update 内嵌模块
03_分析记录\notes\E01_建档与首轮侦察.md               PE 结构 / 壳段表 / 流量归属 / 阻塞项
03_分析记录\notes\E02_网络验证归属判定.md             SProtect 表结构对照 + 风险与调试禁令
03_分析记录\notes\E03_SDK消息目录与内嵌模块.md        35 条结果码文案 + 内嵌 PE 版本信息
03_分析记录\notes\E04_破坏性行为评估.md               API/字符串/句柄/落盘 四面否定
03_分析记录\scripts\pe_report.py                      节表与 PE 头结构化
03_分析记录\scripts\dump_rsrc_text.py                 RT_VERSION / manifest / 资源串
03_分析记录\scripts\tcp_streams.py                    私有协议明文头还原
03_分析记录\scripts\gbk_region.py                     内存明文区定位（GB18030）
03_分析记录\scripts\find_embedded_pe.py               内嵌 PE 定位
03_分析记录\scripts\extract_va.py                     VA→文件偏移提取
03_分析记录\scripts\dump_handles.py                   MiniDump 句柄枚举
03_分析记录\scripts\scan_dump_keywords.py             dump 关键词批量扫
03_分析记录\scripts\launch_and_snap.ps1 / cap_window.ps1 / enum_windows.ps1 / capture_attrib.ps1  UI 取证与抓包
03_分析记录\_tmp\dynamic\cap_attr_20261020-133630.pcapng   抓包留底
03_分析记录\_tmp\dynamic\mainwin_0xE0C9A.png              登录窗截图
```

**下一步唯一动作**：有卡 → 持卡正常登录，用外部内存读写采登录跳转表与心跳判决（禁 x64dbg 附加主进程）；无卡 → 先剥 `.svmp1`–`.svmp5` 双壳到"能看见授权位"为止，不全量脱。
