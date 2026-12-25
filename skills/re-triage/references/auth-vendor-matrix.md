# 验证轴矩阵（Auth Vendor Matrix）— A00…A11

> **用途**：判完引擎，第二刀必须切在"**这软件靠什么管授权**"。这决定槽位、决定能不能硬破、决定要不要真实卡。
> **为什么必须分清**：同一个引擎配不同验证，打法完全相反。易语言+VMP 但**无网络验证**能靠窗口劫持绕过去；易语言+Themida 但**卡密全在服务端**则本地根本没有判定点，patch 哪行都没用。
> **来源**：H 盘归档的一手结论。

---

## 三句话先定性

```
① 判定点在哪一层？   客户端本地 / 客户端内嵌 VM / 网络服务端 / 内核
② 判据是什么？       序列号(RSA) / 卡密+机器码 / 会话对象 / 心跳踢人 / 云端数据
③ 服务端可仿制吗？   能仿 → 走仿制服务器; 不能仿 → 只能客户端侧拿判定或改协议
```

**先答这三问，再谈工具。** 答不出来就说明还没分清，别动手。

---

## A00 无网络验证（客户端信任型）

| 项 | 内容 |
|---|---|
| **硬指纹** | 无登录窗、无心跳域名、无卡密输入；功能纯本地代码；界面一开就能用 |
| **判定位置** | 本地（常见于 VMP 虚拟化层内，静态难睹） |
| **打法** | **别破判定，绕判定**。判定在 VM 里难睹，但"打开主界面"是程序自己的明文机制——劫持 UI 线程 / 借载窗派发器直接派发主窗 |
| **槽位** | 易语言+VMP → `wx-flow-03`；其他 → `wx-flow-01` |
| **H 盘案例** | `逆向\Windows\FishingOrange`（授权服务器改成自有后台 + 大漠码替换即可，功能不依赖云端） |

## A01 QP 量子 / QProtect

| 项 | 内容 |
|---|---|
| **硬指纹** | `VMProtectBeginUltraLockByKey` + `VMProtectSetSerialNumber`；RSA-4096/8192 序列号锁定代码；`VMPSerialData`；伴随 `dllbox`（VMP 授权锁辅助 DLL，可干接）；通讯常带 `HPSocket` |
| **最大的认知纠正** | **QP ≠ 自研壳，QP 的验证层就是 VMProtect。** 真正的攻坚点是 **VMP 本地授权锁**，不是网络验证层 —— 验证部分社区共识"没多少分析的必要，ret 掉即可" |
| **双路线** | ①**有真实卡** → 持卡动态：卡正常登录，运行中定位 `EnterRVA` / `TEB+0x100` 序列号槽 / 授权锁保护标记。**禁 x64dbg 附加主程序登录环境**（风控拉黑）<br>②**无卡** → 硬路线：VMP 授权锁 keygen（patch 模数）/ patch 解密结果（`VMPSerialData` 重新生成）+ DLL 辅助注入（`RtlAllocateHeap` Hook + salt 提取 + 大数解密） |
| **落地判定** | 卡密有效级闭环 = 有卡能登录 + 无卡能出有效授权数据，两条各验一遍 |
| **槽位** | `wx-flow-04` |
| **H 盘案例** | 参考 `开发\CLI工具\wanxu-flow`（2.2 分诊手册）；QP 家族实战原始样板见 wx-flow-04 SKILL |

## A02 SP 网络验证

| 项 | 内容 |
|---|---|
| **硬指纹** | `SProtect` / `SVMProtect`，段名 `.svmp1`–`.svmp5`；**VMP + Safengine 双壳**；登录跳转表 + **心跳踢人**；`int29` 反调试 |
| **禁区** | **禁止 x64dbg 附加主程序**——风控会拉黑登录入口（封机/封卡）。可以只读扫描副本。外部 patch 走 PowerShell/C# Win32（WPM / VirtualProtectEx / FlushInstructionCache），模板 `wx-flow-07\references\sp-patch-template.ps1` |
| **双路线** | ①有卡 → 持卡动态：运行中定位关键入口节点（登录跳转表/心跳判决/踢人链），外部内存读写 loader 采集<br>②无卡 → 硬路线：剥双壳（VMP+SE 顺序剥离）→ 去虚拟化 → 静态找入口节点 |
| **槽位** | `wx-flow-07` |
| **H 盘案例** | `逆向\其他\SP`（`35-38统战.sp.exe`：易语言 + SVMProtect `.svmp1-5`，私有协议 `121.11.204.21:8815` + `hackerinvasion.f3322.net`）· `逆向\Windows\35-38_.sp`（同一目标的散件入口）· `逆向\Windows\Tongzhan_sp` |

## A03 MAPO 麻婆

| 项 | 内容 |
|---|---|
| **硬指纹** | `MapoEngine Professional v2.2.0`（`.rsrc` 里直接写着）；段名 `.mapo` ×2 + `.mapo2`；**`.text` 磁盘 0 字节，入口在壳内**；`MapoSDK.h` / `MAPO_PROTECT_START`/`END`；`mapoSafeApi` / `mapo_encApiTable` / `mapo_GetProcAddress` |
| **最难的一类** | 自研 VM（非 VMP/SE）+ 云授权。社区共识：市面这个壳硬破不了，只能靠"提取 DLL 曲线救国" |
| **双路线** | ①有卡 → 持卡动态：**轨迹录制**（用户已实战过的功能，持卡态录 API 调用轨迹 → 无卡态重放/过滤）+ `mapoSafeApi` 提取（DLL 注入导出 `mapoSafeApi.txt`）<br>②无卡 → 硬路线：三段 dump（dump1 压缩壳后 → dump2 EncApi 特征 patch 后 → dump3 完整）+ Miasm 符号执行去虚拟化（37 handler 循环解码，跳转走 `jmp [eax*4+表基址]`，比 VMP 简单、无寄存器轮换/vm_key）+ `mapoSafe.exe` 修 IAT |
| **槽位** | `wx-flow-06` |
| **H 盘案例** | `逆向\Windows\YonghengZhengban_Huiyue`（`game.exe` 1.5.2.0 / 杭州慧跃；DIE 认不出壳，靠 `.mapo`/`.mapo2` 段指纹 + `.rsrc` 版本串才确认；内含 2.99 MB 加密嵌入 DLL 资源 `E2EE_IDR_DLL`） |

## A04 DNGuard HVM

| 项 | 内容 |
|---|---|
| **硬指纹** | `DNGuardRTHVM.dll` / `hvmruntm.dll` / `NativeRuntime`；`.NET` + 加密 IL；HVM II |
| **分级** | ≤L3 加密 IL → **JIT-hook dump**（hook `compileMethod`）；L4/5 原生 VM → **不做全量去虚化，只冲授权门** |
| **反制** | 反调试 / 反 dump / 双 JIT-hook 检测 |
| **槽位** | `wx-flow-05` |
| **H 盘案例** | 无独立归档项目（2.5 知识来自 wx-flow-05 SKILL 与 2.2 分支手册） |

## A05 万捷 WJ

| 项 | 内容 |
|---|---|
| **硬指纹** | `WJ_Chushihua`（初始化，建**内部会话对象**）；`Denglu`（登录，返回 1 表示通过）/`Jiemi`（解密，返回 base64）/`Zifu`（按 n 取值）；加密 = **RC4 + 动态随机字符串密钥**（`0x1005a780` 生成）；Up 编码链 = `RC4 → Base64 → +128 → 3 位十进制`；脚本容器 `qmcfile.zip` |
| **最大的坑（必须记）** | 脚本的登录状态机**不只看返回值**，它靠 `WJ_Chushihua` 建的内部会话对象走「会员」分支。**光换外部返回值永远到不了会员态。**要接管就得把 `Chushihua` 也拿下，自己构造假会话对象——工作量按天算 |
| **另一个坑** | 第一个 `Jiemi` 返回的是**会话密钥串**，不是日期。按顺序瞎给会全线错位，必须加计数器分清哪个 `Jiemi` 该给什么 |
| **槽位** | `wx-flow-01` 分诊 → 万捷小节；数据层配 `wx-flow-08` |
| **H 盘案例** | `逆向\其他\chaoke-baipiao-client`（万捷 RC4 + 随机密钥 + Up 链，已复现；`wjpatch5→9` 版本链，最终窗口标题 `Ck白票 - 会员`）· `研究\样本\chaoke-baipiao`（H 盘抢救复核） |

## A06 WebZCM 私有 TCP 卡密

| 项 | 内容 |
|---|---|
| **硬指纹** | 帧头 `a5a6` / 帧尾 `b1b2`；端口常为 `65500`；载荷 AES-ECB；SDK DLL 名 `mnq.dll` = `WebZCM.dll`（88 个导出） |
| **判定位置** | **全在服务端。客户端本地没有任何明文判定点** → 本地 patch 绝对打不动，这是"分清验证"最典型的反面教材 |
| **打法** | ①抓 22 帧登录成功样本建协议规格 → ②仿制服务器（判帧头帧尾 + AES 解密 + 回包）→ ③或客户端改接口指向自有后端 |
| **槽位** | `wx-flow-01`（协议还原）/ `wx-flow-08`（数据层） |
| **H 盘案例** | `逆向\Windows\autoKaipao_kk2610290`（`47.97.193.19:65500`，协议规格已落 `03_分析记录\协议\WebZCM_65500_协议.md`，原始 22 帧在 `_tmp\dynamic\proto_login_ok.txt`） |

## A07 自建 HTTP REST 授权

| 项 | 内容 |
|---|---|
| **硬指纹** | REST 路径可读（`/87server/rest_post`、`/api/`、`/tool/card`）；AES-256-ECB / RC4 + MD5 盐；请求里带卡密 + 机器码 + 心跳；域名为自建二级域 |
| **打法** | ①静态把 URL/盐/密钥全抠出来 → ②仿制服务器（Python/Flask 即可）→ ③客户端改指向或 hosts<br>能不能破先看**盐和密钥是否硬编码在客户端**（多数是，那就完事） |
| **机器码算法常见式** | `MD5(CPUID + 磁盘卷序列号 + 主板 BIOS + MAC)` |
| **槽位** | `wx-flow-01` |
| **H 盘案例** | `逆向\Windows\87_Freeman`（`a.bq87.cc/87server`，AES256-ECB + uMd5）· `逆向\Android\com.tencent.mmi`（`wy.llua.cn/api/`，appId 75021，MD5 盐 `ffI56hT92z2XXDXg`，RC4 key `bGe233BJ72v75021`，仿制服务器端到端跑通）· `逆向\Windows\QY`（`qy.adg5586.icu`，`resp_secret` 验签）· `逆向\Windows\FishingCat_GeekCat`（仿制后端 `ShuanQ仿制服务器.py` @19044/9782） |

## A08 自建 TCP / 裸协议卡密

| 项 | 内容 |
|---|---|
| **硬指纹** | **裸 IP:PORT 直连、全程无 DNS**（改 hosts/配置/缓存都无效）；自定义 greeting（如 91 B / proto 10 / `70830-log`）；或直接套 **MySQL 协议**做卡密腿 |
| **打法** | ①iptables NAT 透明重定向（模拟器里最灵）→ ②协议指纹对齐生产（hot-standby 也要一致才能过客户端自检）→ ③haproxy `mode tcp` 主备热切换 |
| **槽位** | `wx-flow-07`（外部内存采集）/ `wx-flow-08`（数据层） |
| **H 盘案例** | `逆向\Android\com.wlwzsnzy.tt_v1.0.3`（裸 IP `111.230.45.230:9001`，冷启变 9003，无 DNS；iptables NAT 重定向成功接管）· `逆向\其他\chaoke-quanneng-wudao`（卡密腿 `43.137.113.202:7664` **MySQL 协议**，错误登录回 `Access denied`；与白票唯一区别是 daima 表名 `zx_qn4`/`zx_wd4`）· `逆向\其他\chaoke-baipiao-client`（haproxy TCP 热备 + 60 s 同步） |

## A09 云端下发数据（功能数据层，不是授权层）

| 项 | 内容 |
|---|---|
| **硬指纹** | 授权已过但功能空壳；`SetScriptCode`/`SetScriptPage`；`X.lua`/`ws_login.lua`/`qmcfile.zip` 每次启动重下；脚本/配置/功能开关/远程列表 |
| **定位** | 与 A01–A08 处理"**授权进门**"不同，这类处理"进门之后的功能数据" |
| **硬前置** | **必须有真实卡**。没有卡拿不到原始下发的数据形态，硬造就是猜数据 |
| **五步** | 抓取 → 落地（存本地副本）→ 拦截重放（断网后接管下发点）→ 本地校验适配（签名/解密自洽）→ 验证无卡跑功能 |
| **槽位** | `wx-flow-08` |
| **H 盘案例** | `逆向\Windows\Huo`（`env.dll` 导出 `SetScriptCode`/`SetScriptPage`，NLua 云端下发 Lua 改包）· `逆向\Android\com.wlwzsnzy.tt_v1.0.3`（服务器地址远端下发）· 超克系（`qmcfile.zip`） |

## A10 内核 / 反作弊底座

| 项 | 内容 |
|---|---|
| **硬指纹** | 驱动 `.sys`（`wx-dbg.sys` / `WanxuHide.sys` / nProtect GameGuard 驱动）；`EfiGuard`（关 PatchGuard，SSDT hook / live 调试的前置）；HVCI/testsigning |
| **定位** | 这是**基础设施**，不是验证。装好就回交，不参与具体脱壳 |
| **已知边界** | `WanxuHide.sys` `sc start` 报 1168（`NtLoadDriver` → `STATUS_NOT_FOUND`），排查证实**是驱动自身缺陷**（manifest `live_acceptance: pending_debugger_handoff`，从未实测验收），不是签名或 183 僵尸链问题。内核级反反调试**唯一有效通道是 `wx-flow-02` 的 `wx-dbg.sys`** |
| **槽位** | `wx-flow-09` |
| **H 盘案例** | `研究\协议\nprotect-opensource`（nProtect GameGuard 逆向代码，游戏加载的是 DLL 不是驱动） |

## A11 无验证 Web / 纯协议目标

| 项 | 内容 |
|---|---|
| **硬指纹** | 前端 ES Module 未压缩未混淆；401/403 覆盖完整；wasm 识别引擎；Spring Boot 后端；接口清单可从 JS 直接抽 |
| **打法** | 前端还原 → 端点清单 → 鉴权模型 → 实测探测 → 复刻。注意"要求用户提交第三方长期登录态 token"这类设计风险 |
| **H 盘案例** | `逆向\其他\lieyanjuexing.ziyuanjia.cc`（21 个 ES Module，51 端点）· `研究\协议\aios.wbjmoj.cn`（wasm 识别 + 三层服务端加密 wm→rm→明文 + 407 条玩法字典，复刻版 12 项自检通过）· `研究\样本\wbjmoj.cn`（Vue2 + Spring Boot，`token = YYYYMMDD_UUIDv4`）· `逆向\其他\xuz6.com`（H5 黑盒） |

---

## 保护壳矩阵（跨引擎，P01…P10）

> 壳不属于验证轴，但决定"能不能看见验证"。**见到下列壳，先交 `wx-flow-02`。**

| 编号 | 壳 | 硬指纹 | 备注 |
|---|---|---|---|
| P00 | 无壳 | 明文导入表、正常熵 | — |
| P01 | VMProtect | `VMProtect begin/end` 标记、VM 段 | 见 `wx-flow-02\vmp.md` |
| P02 | Safengine / SVMProtect | `.svmp1`–`.svmp5`、Safengine 签名 | 常与 VMP 叠成双壳 |
| P03 | Themida / WinLicense | 高熵、反调试强、`WinLicense` 串 | 卡密判定常被推到服务端 |
| P04 | MapoEngine | `.mapo`/`.mapo2`、`.text` 磁盘 0 字节 | 自研 VM |
| P05 | DNGuard | `DNGuardRTHVM.dll`/`hvmruntm.dll` | .NET 专属 |
| P06 | 自研壳（整文件加密） | 熵 7.99+、无 magic、循环指数≈1/256、**6 个 RWX 节**、编译时间戳伪值（如 2013） | 目标：定位授权位置，不全量还原 |
| P07 | UPX | `UPX!` 签名 | 脱壳即完事 |
| P08 | Android 加固 | `libjiagu` / `com.excelliance`+`libkxqpplatform` / `libshella` / `libDexHelper` / `libnesec` | 可叠加 |
| P09 | 脚本容器 | `script.lc`(eflc) / `script.lrj` / `qmcfile` / `.lrj` ZIP | 归 E07 |
| P10 | 内核驱动 | `.sys` + IOCTL；`sc start` 报 1168 = 驱动自身缺陷 | 归 A10 / `wx-flow-09` |

---

## A12 · 候选体系（恢复区发现，本仓无样本，**未验证**）

> 来源：`<local-archive>` 被删项目的路径表。**只确证"存在过"，没有可对照的指纹。**
> 遇到下列名字时，**不要按名字归到已知体系，必须先抓结构指纹**（详见 `recovery-h-20261004.md`）。

| 体系 | 已知信息 | 归属待判 |
|---|---|---|
| **天盾** | 文档名 `_对接天盾.md`、`对接天盾_实测_20260918.md` | 独立卡密平台，可能 A07 或 A08 |
| **WGCMS** | 目录 `WGCMS加密授权工具\`、`完整WGCMS_EG新端_-mu.com\` | "加密授权工具"——可能是**发卡/授权管理端**而非客户端壳 |
| **闲鱼发卡 / xianyu-super-butler** | `_数据\闲鱼发卡验证系统\`、`02_桌面\xianyu-super-butler\` | 发卡验证系统，可能是 A07 |
| **kauth** | `报告\13_验证方案\kauth\pan\_x\`：**C 语言核心源码 SDK（含使用示例）+ python 卡密 SDK 20260616** | **有源码就不用猜协议** —— 直接读 SDK 即得协议规格；对应本仓 `研究\样本\kauth.cn`（18.4 MB，无 README） |
| **祥瑞 0921s1** | 目录 `02_桌面\祥瑞0921s1.sp\` | 后缀 `.sp` → 疑 **A02 SP**，需与 `逆向\其他\SP` 对照 |
| **麒麟同步器 V9.3** | `麒麟同步器_逆向包.zip`(45.76 MB)、`_数据\麒麟同步器V9.3_干净版\` | 同步器类，可能是协议逆向（A11） |

**验证纪律**：这六个名字都**不能按名字定性**。
本仓已有反例：`Yujian_Miaokai` 的 "Yujian/御剑" 是裸词命中，`com.tencent.mmi` 是伪装包名。
找指纹的入口永远是：`01_` 原件 → DIE/段名 → 导入表 → 伴随 DLL 名 → 抓包。
