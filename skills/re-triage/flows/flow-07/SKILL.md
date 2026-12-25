---
name: wx-flow-7
description: "SP 网络验证专项技能 (VMP+Safengine 双壳客户端)。两条路线: ①有真实卡 → 持卡动态路线: 用卡正常登录, 在运行中定位关键入口节点(登录跳转表/心跳判决/踢人链), 避免使用 x64dbg 附加(会拉黑登录入口/触发风控), 优先用外部内存读写 loader 式采集; ②无卡 → 硬路线: 脱双壳(VMP+SE 顺序剥离) + 去虚拟化 + 静态找关键入口节点。交付判定沿用 [OK] 铁律。触发词: SP验证/SP网络验证/双壳/VMP+SE/心跳/踢人/int29/入口节点/跳转表/有卡/没卡。前置: wx-flow-1 交接; 壳对抗铁律沿用 wx-flow-2; 碰壁自动回退 wx-flow-2 读锚点接力。"
metadata:
  compatibility: "Windows only。目标为 VMP+Safengine 双壳的网络验证客户端(实战样本: 钻石.sp.exe 类)。**禁用 x64dbg 附加目标主程序**——风控会拉黑登录入口(封机/封卡); 允许对副本/无验证模块做只读内存扫描。外部 patch 走 PowerShell/C# Win32(WPM/VirtualProtectEx/FlushInstructionCache), 模板见 references/sp-patch-template.ps1。GUI 工具由用户开, 缺工具不自动装。"
---

# wx-flow-7 — SP 网络验证专项 (VMP+Safengine 双壳)

> 定位: wx 体系专项技能。wx-flow-1 分诊检出 **SP 网络验证特征** (双壳 VMP+SE / 心跳-踢人行为 / 登录跳转表) → 交接本技能。
> 壳对抗铁律/反调试梯/dump 修复继承 wx-flow-2; 碰壁/STOP-LOSS → 自动回退 wx-flow-2 读锚点接力。
> **锚点账本**: 复用 wx-flow-1 建的 `<目标目录>/.claude/CLAUDE.md`, 进场追加「wx-flow-7」小节 (已试手段/卡点/证伪记录) — 回退接力唯一依据。

## ★ 每步写锚点 (硬性, wx 体系统一纪律)

- 每走一步 (定位/patch/dump/采集/验证), 同回合把**成功的结果**写进目标锚点 `<目标目录>/.claude/CLAUDE.md` 的本技能小节 — 只记成功的 (地址/常量/判据/产物), 失败与试错记 attempts.md。
- 锚点 = 回退接力的唯一依据 (wx-flow-2 兜底时按锚点续作) + 压缩恢复的唯一状态。


## ⚠️ 第一问: 有没有真实卡? (进场必问, 决定整条路线)

**问用户: "有没有真实有效的卡密? 有卡走动态路线(快), 没卡走硬路线(慢)。" 等回答再动手。**

| 路线 | 前提 | 速度 | 风险 |
|---|---|---|---|
| **A. 持卡动态路线** | 有真实卡 | 快 (小时级) | 低 — 用卡登录完全合法流量 |
| **B. 硬路线: 脱壳+去虚拟化** | 无卡 | 慢 (天级起) | 高 — 双壳+风控 |

## ⚠️ 铁律: 禁用 x64dbg 附加主程序 (拉黑登录入口)

**SP 风控检测到 x64dbg(及其特征窗口/进程名/调试端口)附加 → 拉黑登录入口(封机/封卡/服务器拒绝该环境)。必须避免:**

- ❌ 禁止: x64dbg/x32dbg attach 目标主程序; 目标机器上开着 x64dbg 进程时跑目标
- ❌ 禁止: 常规调试器特征(OD/x64dbg 窗口类名)出现在目标运行期间
- ✅ 允许: **外部内存读写** (PowerShell/C# Win32: OpenProcess+RPM/WPM+VirtualProtectEx+FlushInstructionCache) — 无调试器特征, 风控看不到
- ✅ 允许: 对**无验证模块的副本**或 dump 出的明文用 IDA 静态分析
- ✅ 允许: x64dbg 分析**脱壳后的明文产物**(非活体目标)

## 路线 A — 持卡动态路线 (有卡, 优先)

**核心思想: 用真卡正常登录(合法流量, 风控全过), 在运行过程中用外部内存读写采集关键入口节点, 之后脱离卡复用。**

### A1. 采集环境准备
1. 起一个 **loader 式采集脚本**(模板: `references/sp-patch-template.ps1` 的 Launch-Exe/Read-Mem/Find-Ws2Base 部分): 外部启动目标 → 等待窗口 → OpenProcess 只读扫描
2. **全程不开 x64dbg**。采集手段 = RPM 扫内存 + 模块枚举 + 导出表解析(Get-RemoteExportAddr 已在模板内, 远端 PE 导出表解析, 不需要调试器)

### A2. 运行中定位关键入口节点 (核心采集)
持卡登录成功状态下, 按序采集:

| 采集项 | 方法 | 用途 |
|---|---|---|
| **验证 DLL 基址** | EnumProcessModulesEx 枚举非系统模块, 按名字/大小/熵筛 (模板 Find-Ws2Base 同法) | 所有后续 patch 的锚 |
| **登录跳转表** | 登录成功后扫验证 DLL 内的函数指针表(如案例 DLL_BASE+0x3DE0/0x3DF0/0x4678 三组); 成功态的表项值 = SUCCESS 常量 | 无卡时直接把表项覆写成 SUCCESS 值 (模板步骤2: 38 个 dword patch) |
| **PROCEED/SUCCESS 常量** | 登录成功态读跳转表拿到的 dword 值 | 覆写源 |
| **心跳/踢人链** | 卡有效时抓心跳应答周期; 断网复测观察: 弹窗关键词(心跳/登陆/新客户端/即将) + 退出路径 | 无卡时防自毁 (模板步骤4/5) |
| **自毁点 (int 29h)** | 扫 committed executable memory 的 `CD 29` 字节序 (模板 Scan-Int29); **SE 懒解密 → 需周期性复扫**(模板每 30s) | 全部 NOP→Sleep(∞) 防自毁 |
| **过期显示串地址** | 登录成功后内存搜"有效期"GBK 串 | 改有效期显示 (模板 Patch-Expiry) |

**采集纪律**: 每个发现 → 同轮写锚点(地址+判据)。所有地址带"卡有效态"标注 — 无卡态内存布局可能不同(解壳进度差)。

### A3. 无卡复用 (采集完成后)
把采集到的地址/常量填进模板, 生成无卡 patch 脚本, 流程 = 模板 Main 的 6 步:
1. 屏蔽网络 connect/WSAConnect(**UDP 放行** — 心跳收发要通, 全堵触发 abort 自毁; 实战结论见模板注释) → 2. 等跳转表出现 → 3. 38 处 dword 覆写成 SUCCESS → 4. 禁用强制退出(ExitProcess/TerminateProcess/RtlExitUserProcess/NtTerminateProcess → **Sleep(∞) stub 而非 return** — return 会让调用方 noreturn 语义崩 0x4000001F; ntdll VM 缓存的终止地址(mid-stub)单独 jmp self 挂起) → 5. ucrtbase int29 全量→Sleep(∞)+看护复扫 → 6. 踢人弹窗看护(枚举标题+子控件文本关键词 → SW_HIDE+WM_CLOSE, 24h 循环)
7. **过期显示串要周期性重写**(登录应答会覆盖, 模板每 10s×前 10 分钟)

### A4. 路线 A 验证
用户亲见: 双击脚本 → 软件启动 → 不输卡 → 主界面可用 → 功能真跑 = `[OK]`。**卡登录不再被需要 = 路线 A 成功。**

## 路线 B — 硬路线 (无卡: 脱壳 + 去虚拟化 + 找入口节点)

### B0. 双壳判定 (VMP + SE, 先定剥离顺序)
- 特征交叉(wx-flow-2 置信度标签): VMP = `.vmp0/.vmp1/.vmp2` + VM 入口 pushad 重序言; SE = `.sedata/.se` + IAT 近空 + `SPBegin/SPEnd` + 同目录 sprotect.sys + CRC 线程(≈166s 杀)
- **判加壳顺序**: 外层壳先解密内层。用 wx-flow-2 的 dump 对比法: 早期 dump 与晚期 dump 的 section 变化定内外。**经验: SE 外层(先处理) → VMP 内层(后处理)居多, 但必须实测判定, 不许默认**
- **SE 铁律(继承 wx-flow-2/sprotect.md): 永不 patch 壳字节(CRC 杀); 禁软断点, 只硬断/内存断**

### B1. 脱外层 (按实测顺序)
1. ScyllaHide 高隐蔽 + 用户开 x64dbg(**只附加副本/测试机样本, 绝不碰用户的登录环境** — 拉黑铁律: 分析用机器与日常登录用机器隔离)
2. SE 反调试梯: anti-debug.md L1→L3 (ScyllaHide → TitanHide/VMPHide → pte-dbg/VT; 内核级 → wx-flow-2 的 xiaotao-dbg MCP 体系)
3. OEP 三板斧(ESP 定律/VirtualAlloc 硬断/.text 执行断) → dump → Scylla/pe-sieve IAT 修复(SE 的 IAT 暴力修复见 wx-flow-2 sprotect.md)
4. ≥2/4 验证 + provenance 写锚点

### B2. 脱内层 VMP
1. 对 B1 产物 re-triage(确认 VMP 段还在/范围)
2. wx-flow-2 `vmp.md` 决策树: L2 加密部分 dump 修复; **L3 虚拟化 → xiaotao-unicorn 模拟去虚化(wx-flow-2 unicorn-devirt.md, VMP 3.8/3.9.x 零交接实战)或 Triton**; 范围裁剪铁则: **只还原授权位置(登录/心跳/判决), 其余黑盒放行**
3. 产物 ≥2/4 验证

### B3. 明文找关键入口节点 (IDA 只开明文, Rule 30)
对最终明文 dump 静态定位(与路线 A 采集表同一清单):
- 登录跳转表(搜 SUCCESS 常量的写入者/xref)
- 心跳判决/踢人链(exit 调用 xref)
- 网络初始化(connect/WSAConnect 调用点)
- 产出 = 一张「地址+常量+patch 方案」表 → 填入模板生成 patch 脚本 → 走 A3 同款无卡 patch 流程

### B4. 路线 B 停损
- 双壳剥离任一层 2 次同类零证据 → 回退 **wx-flow-2**(读锚点接力, 它有 SE/VMP 专项手册)
- 去虚拟化穷尽仍还原不了判决 → 如实报告"卡在 L3, 判决在 VM 内", 转 A3 边界攻击思路(外部 patch 运行时态, 不进 VM) — 这是有效结论, 不许硬凑

## 风控规避总表 (双路线通用)

| 行为 | 判定 |
|---|---|
| x64dbg attach 主程序/登录环境 | ❌ 拉黑 |
| x64dbg 分析脱壳明文/测试机副本 | ✅ |
| 外部 RPM/WPM patch (无调试器特征) | ✅ 主力手段 |
| 测试机与登录用机隔离 | ✅ 必须(分析行为不污染日常环境) |
| 无卡状态反复联网尝试登录 | ❌ 触发风控 — 无卡路线先断网/屏蔽 connect 再跑 |
| patch 后进程死亡误判"壳杀" | 先查模板注释四类假象(WM_QUIT/return 崩/int29/VM 缓存地址) |

## 交付判定

`[gate]` 跳转表翻转 < `[alive]` 进程+主窗存活(看护弹窗已处理) < `[OK]` 用户亲见"无卡 → 主界面 → 功能真跑"。`[OK]` 后才写加固建议(服务端化判决/心跳签名/环境指纹/反外部内存读写)。

## 强制写回触发器

(a) `[OK]`/`[X]`; (b) 新入口节点地址/常量确认; (c) 壳层判定/剥离进度变化; (d) 新自毁点/退出路径发现; (e) patch 脚本部署; (f) 压缩恢复 → 同轮写锚点「wx-flow-7」小节 + attempts.md 再回复。

## Pointer index

- patch 模板(实战通关脚本, 零依赖 PowerShell) → `references/sp-patch-template.ps1` — Launch-Exe/Read-Mem/Get-RemoteExportAddr/Scan-Int29/跳转表 patch/退出禁用/int29 复扫/弹窗看护 全套可复用
- 壳对抗(SE 反调试/IAT 修复/VMP 去虚化) → `wx-flow-2` (sprotect.md / vmp.md / anti-debug.md / unicorn-devirt.md)
- 分诊/交接 → `wx-flow-1`; 碰壁回退 → wx-flow-2 读锚点接力

## 联网情报 (ddgs 实搜沉淀, 路线 B 参考)

**SP 特征确认**: SP/QP 是国产网络验证家族, 客户端标配 VMP+SE(+Themida 变种)壳, 易语言 32/64 位皆有; SE 系同目录常伴 Safengine licensor / NetLicensor SDK DLL。

**SE 壳脱壳资料链**:
- [浅谈Safengine系列脱壳 (52pojie)](https://www.52pojie.cn/thread-383781-1-1.html) — SE 系全壳型方法 + IAT 修复脚本
- [Safengine Shielden 2.40 IAT修复及脚本编写 (52pojie)](https://www.52pojie.cn/thread-1232936-1-1.html) — x64dbg 脚本修 IAT
- [Safengine Shielden 2.3.8.0 脱壳+修复IAT (看雪)](https://bbs.kanxue.com/thread-219292.htm)
- [UnSafengine64 (GitHub/holycall)](https://github.com/holycall/UnSafengine64) — 注意版本代差会崩(实战: Pin 3.31 vs 目标 3.18 级别问题), 优先 ScyllaHide+x64dbg dump 路线
- [乐见Safengine licensor 终于有了脱壳脚本 (CSDN)](https://blog.csdn.net/stereohomology/article/details/9050281) — SE licensor(即本技能的验证 SDK 层)专项

**VMP 层资料链**:
- [VMProtect3.5.1脱壳临床指南 (看雪)](https://bbs.kanxue.com/thread-286780.htm) / [知乎镜像](https://zhuanlan.zhihu.com/p/1914019456646092136)
- [对VMProtect_v3.x加壳后的软件进行脱壳 (知乎)](https://zhuanlan.zhihu.com/p/714338045)
- [VMP3.x一键脱壳机 (看雪)](https://bbs.kanxue.com/thread-280278.htm) — **关键情报: 只脱 VMP 入口区段壳(自建调试+特征码硬件断点), 对函数级虚拟化脱不掉(opcode+乱序花+膨胀), 须走去虚化** — 印证本技能 B2 步"范围裁剪"铁则
- IAT 修复可参考 Themida 修法(基址+重定位)

**网络验证层思路链**:
- [实战某商业网络验证(带VMP)的多维破解 (52pojie)](https://www.52pojie.cn/thread-1884158-1-1.html) — 查壳→多维打法总纲
- [某端游外挂网络验证的分析与破解思路 (看雪)](https://bbs.kanxue.com/thread-286748.htm) — **关键情报: 看 `vmp begin/end` 标记, 标记内代码可能并未真加密, 别被 VMP 段名吓退先静态读**; 云端文件清空时用模拟数据+注入方案
- [大多数网络验证的通用解决思路 (腾讯云/Eswlnk)](https://cloud.tencent.com/developer/article/1917691) — 验证 API 截包改包转本地; 注意: 服务器 key 权威的功能门不可客户端绕
- 网络验证转本地验证 + Socket 欺骗 (CSDN 文库) — 假服务器思路, 仅限本地可判定的验证

**对本技能路线的印证**:
1. 双壳顺序: 社区主流 = 先 SE 后 VMP(SE 在外居多), 但必须实测判定(B0)
2. SE 的 licensor/验证 SDK DLL 可单独 LoadLibrary+dump(印证 wx-flow-1 ★ 强技法)
3. VMP 段名 ≠ 必虚拟化 — 先看 vmp begin/end 内是否明文, 能静态读就不脱壳(B3 前置检查)
4. 心跳/踢人链 = 客户端自毁行为, 外部 patch 退出路径是社区通用打法(印证模板步骤4/5)
