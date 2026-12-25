---
name: wx-flow-6
description: "MAPO 麻婆网络验证 (麻婆云授权 / MapoEngine 麻婆壳) 专项技能。核心情报: 麻婆 = 看雪作者自研的 MapoEngine 自研虚拟机壳 (非 VMP/SE) + 云授权系统; 社区共识'市面大概就这个壳没法硬破掉, 只能靠提取dll曲线救国'。双路线: ①有真实卡 → 持卡动态路线: 用卡登录, 运行中用外部内存读写采集 (禁 x64dbg 附加防拉黑) — 专项手段 = **轨迹录制** (用户已实战过的功能: 持卡态录制 API 调用轨迹 → 无卡态重放/过滤) + mapoSafeApi 提取法 (mapo_GetProcAddress/mapo_encApiTable 特征码定位 → DLL 注入导出 mapoSafeApi.txt); ②无卡 → 硬路线: 三段 dump (dump1 压缩壳后 → dump2 EncApi 特征 patch 后 → dump3 完整) + Miasm 符号执行去虚拟化 (37 handler 循环解码架构, 循环跳转表 jmp [eax*4+表基址], 比 VMP 简单无寄存器轮换/vm_key) + mapoSafe.exe 修 IAT。触发词: MAPO/麻婆/麻婆云/MapoEngine/麻婆壳/云授权/轨迹录制/mapoSafeApi/EncApiTable/提取dll/曲线救国/去虚拟化。前置: wx-flow-1 交接; 碰壁自动回退 wx-flow-2 读锚点接力。"
metadata:
  compatibility: "Windows only, 32位为主(MapoEngine 支持 32位 exe/dll/ocx; v2.2.0+ 支持 DLL/EXE/SYS)。目标特征: MapoSDK.h / MAPO_PROTECT_START/END 标记 / MapoEngine 自研 VM / 云授权客户端。案例资料稀少(网上案例极少), 本 skill 融合 zygx8 实战脱壳教程 + 52pojie VM 架构分析 + 用户实战的轨迹录制经验。禁 x64dbg 附加登录环境(同 wx-flow-7/4); 调试只在测试机副本上做。GUI 工具用户开, 缺工具不自动装。"
---

# wx-flow-6 — MAPO 麻婆网络验证专项 (MapoEngine 麻婆壳)

> 定位: wx 体系专项技能。wx-flow-1 分诊检出 **MAPO 特征** (MapoSDK / MAPO_PROTECT 标记 / MapoEngine 壳 / 麻婆云授权客户端) → 交接本技能。
> 壳对抗铁律沿用 wx-flow-2; 碰壁/STOP-LOSS → 自动回退 wx-flow-2 读锚点接力。
> **锚点账本**: 复用 wx-flow-1 建的 `<目标目录>/.claude/CLAUDE.md`, 进场追加「wx-flow-6」小节。

## ★ 每步写锚点 (硬性, wx 体系统一纪律)

- 每走一步 (定位/patch/dump/采集/验证), 同回合把**成功的结果**写进目标锚点 `<目标目录>/.claude/CLAUDE.md` 的本技能小节 — 只记成功的 (地址/常量/判据/产物), 失败与试错记 attempts.md。
- 锚点 = 回退接力的唯一依据 (wx-flow-2 兜底时按锚点续作) + 压缩恢复的唯一状态。

> **⚠️ 资料稀少声明**: 网上 MAPO 案例极少(与 SP/QP 不同), 本 skill = 已知公开资料 + 通用方法论的映射 + **用户实战轨迹录制经验**。执行中每个新发现都要写回锚点 — 你可能是在给这个 skill 攒第一手案例。

## 进场四步（先做这个，再问卡）

> 依据：`references/kuangmo-mapocase.md` —— 恢复区里确认过一个 MAPO 目标（狂魔 kuangmo）曾走通过，
> 留下的四个文档名反向提炼出这套顺序。**注意：那四份正文已被 TRIM 抹除，这里是从文档名读出的方法信号，不是可抄的步骤。**

1. **建偏移表** —— 先产出一张「结构偏移 / 字段偏移 / 函数 RVA」表。
   依据：`_狂魔偏移表_20260916.txt`。**表建不起来，后面三段 dump 就没靶子。**
2. **控件级逐项判定** —— 把界面所有控件全量列出来（狂魔 244 项），逐个「点 → 看反应 → 定位处理函数」。
   **这条路绕开 VM**，不要求读懂 handler。本仓已有一手先例：`逆向\Windows\autoKaipao_kk2610290` 的
   `03_分析记录\主窗口控件清单.txt`（**326 项**）就是同一路数。
3. **中文串锚点 + API 声明池** —— GBK 中文界面串定位功能点；把调用的 Win32/框架 API 汇成池子反推行为。
   依据：`_狂魔中文锚点上下文.txt` + `_狂魔API声明池.txt`。
4. **出对照表** —— 一个目标啃下来的做成交叉表，方便迁移到下一个。
   依据：`_对照表_狂魔vs海鸥.md`。

**为什么这个顺序**：MAPO 的 VM 硬破是「市面大概没法破」，而控件级判定不碰 VM ——
它只要你能点到那个功能、看到它调了什么。与「曲线救国」的总基调一致。

## ⚠️ 第一问: 有没有真实卡? (进场必问, 同 wx-flow-7/4)

| 路线 | 前提 | 速度 |
|---|---|---|
| **A. 持卡动态路线 (含轨迹录制)** | 有真实卡 | 快 |
| **B. 硬路线: 三段 dump + 去虚拟化** | 无卡 | 慢 |

## 核心情报 (先读懂再动手)

1. **麻婆壳 = MapoEngine, 看雪作者自研自用虚拟机壳** (非 VMP/SE/Themida)。特点:
   - **循环解码字节码架构** (非 VMP 3.x 的线性解码): 调度器 `jmp dword ptr ds:[eax*4+指令表基址]`, **指令表只有 37 条 handler** (2018 版样本实测; 新版可能变化, 实测为准)
   - **比 VMP 简单**: 无寄存器轮换、无 vm_key; 寄存器映射 `ESI=vm_eip / EBP=vm_esp / EDI=vm_context` (同 VMP 2.x)
   - 代码膨胀 + 指令乱序 + 多字节 NOP (0f 1f c8 系) 反汇编干扰
   - 外壳保护: 反调试 / 反虚拟机 / 导入表保护 / **反 API 挂钩** / 压缩壳
2. **社区共识: "市面上大概就这个壳没法硬破掉, 只能靠提取 dll 曲线救国"** — 所以本技能的主打法不是硬啃 VM, 而是:
   - **mapoSafeApi 提取法** (曲线救国核心): 不破壳, 把壳拦截的 API 调用记录导出, 用 mapoSafe.exe 修补 dump 产物
   - **轨迹录制** (用户实战验证的功能): 持卡态录制运行轨迹 → 无卡态重放
3. **麻婆云授权** = 基于云的网络授权系统 (看雪 thread-221227 发布), 服务端在作者云端 — 服务器功能门不可客户端绕 (auth-arch 分类铁则)。

## 路线 A — 持卡动态路线 (有卡, 优先)

### A1. 采集环境
同 wx-flow-7/4: 外部内存读写 (RPM/WPM, PowerShell/C# 模板复用 `wx-flow-7/references/sp-patch-template.ps1` 骨架), 全程不开 x64dbg, 测试机与登录机隔离。

### A2. 轨迹录制 (核心专项手段, 用户已实战)
持卡登录成功态, 录制"从启动到主功能可用"的完整运行轨迹:

1. **录什么**:
   - **API 调用轨迹**: 目标调用被壳拦截/加密的 API 序列 (mapo 壳的反 API 挂钩意味着 API 调用走壳的 EncApiTable 中转 — 录下中转前后的真实地址+参数)
   - **网络轨迹**: 验证服务器应答 (抓包交用户手动做, Rule 8/9; 或 hook 预加密明文)
   - **关键跳转/判决点**: 登录成功后的跳转表/状态标志 (外部 RPM 轮询对比持卡态 vs 期望态)
2. **怎么录** (免调试器): 注入记录 DLL 或外部 RPM 轮询 (复用 wx-flow-7 模板骨架); 壳的反 API 挂钩针对 inline hook — **记录走 int3 硬件断点/VECTORED_HANDLER 或纯读模式, 避免被反挂钩检测**
3. **录完干什么**:
   - 无卡态**重放**: 重放 API 调用序列/网络应答 → 让程序以为验证已过 (需判: 重放是否过 CRC/时序校验, 2 次失败 = 此路不通, 转 A3)
   - **过滤出关键节点**: 从全量轨迹中筛出"登录判决"的最小调用集 → 填进 patch 模板做无卡复用

### A3. mapoSafeApi 提取法 (曲线救国, zygx8 实战流程)
1. **定位 mapo_GetProcAddress / mapo_encApiTable**: 在解压壳后的 dump1 里搜特征码:
   ```
   8B F8 5F 5E 5D 5B 81 C4 10 01 00 00 C3 03 FE 8B C7 5F 5E 5D 5B 81 C4 10 01 00 00 C3 CC
   ```
   (两条 API 解析路径的收尾序列; 案例地址 0x4F1F22/0x4F1F3B, 基址 0x400000 — 每目标重找)
2. **patch 引流**: 把第一路径尾部 `5F` (pop edi) 改成 `EB <rel8>` jmp 到第二路径收尾 (案例: 004F1F22 处改 jmp 004F1F31) → 保存 dump2
3. **断 EncApi 解密点**: 在第二路径地址下断, 执行到 `mov eax,[0xXXXXX]; push xxxx` 形态 (案例 mov eax,[0x5148CB]) → 此内存地址 = **EncApiTable 存储地址** (案例 0x5148CB, RVA 0x1148CB)
4. **DLL 注入提取**: 注入工具选 dump2.exe + 提取 DLL, 填 GetProcAddressRet (=特征码地址-基址) + EncApi 地址 → 等授权窗出现后保存 → 目标目录生成 **mapoSafeApi.txt** (壳解密后的真实 API 表)
5. 产物用途: mapoSafeApi.txt + dump3 → mapoSafe.exe 修复 (见 B4) — 也可直接读出关键 API 地址辅助路线 A2 的轨迹分析

### A4. 路线 A 验证
用户亲见: 无卡 → 主界面 → 功能真跑 = `[OK]`。

## 路线 B — 硬路线 (无卡: 三段 dump + 去虚拟化)

### B1. 剥压缩壳 → dump1
外层压缩壳 (UPX 系或 mapo 自带) 先解: OEP 三板斧 (wx-flow-2 GSOP ④) → 到 mapo 入口后 dump (**不需重建输入表**) = dump1, 能运行即合格。

### B2. dump1 → 特征 patch → dump2
按 A3 步骤 1-2 (EncApi 特征码定位 + 引流 patch) → 保存 = dump2。

### B3. dump2 → 完整 dump3
OD/x64dbg (测试机副本) 开 dump2, 在 0x4F1F3B 同类地址下断, 执行+F8 直至 `mov eax,[mem]; push imm` 形态 → 内存窗口已见明文 = 完整解密态 → **直接 dump 选重建** = dump3。

### B4. 修 IAT (mapoSafe.exe 流程, zygx8 实战)
dump3 有缺失导入, 处理:
1. CFF Explorer 找 `user32.dll` 里的 `NtdllDefWindowProc_A` (实际在 ntdll, user32 的引用是错的) → 修正后不报缺失
2. **MapoSafe.exe 修户工具**: 填 dump3 路径 + mapoSafeApi.txt 路径 + 区段大小 (CFF 实测) → 开始修改 → 保存 = new_mapo.exe
3. **逐条核对修复日志**: 出现 `N-RVA_Patch>>jmp_xxx:地址-变更` 且未修的条目 → 查 mapoSafeApi.txt 对应序号 API (如 69 号 = ntdll.RtlSizeHeap) → dump3 缺这个导出就在 CFF 手工加再重修 → 直到日志无未修项
4. ≥2/4 验证 (wx-flow-2 标准) + provenance 写锚点

### B5. 去虚拟化 (仅当判决在 VM 内才做, 范围裁剪)
授权判决若在 MapoEngine VM 内 (先静态确认, 别默认):
1. **架构优势**: 37 handler 循环解码 + 无寄存器轮换/vm_key = 比 VMP 低一个量级的难度
2. **流程** (52pojie 实战方法):
   - 运行后 dump 明文态样本 → 先用脚本把多字节 NOP (0f 1f c8/d8/d0/e8/f0 系) 替换成单字节 90 (Miasm 无法反汇编多字节 NOP, 会分析失败)
   - OD/x64dbg trace 统计执行次数 → 定位指令表 (调度器 `jmp [eax*4+表基址]`)
   - **Miasm 符号执行批量还原 37 个 handler**: 只关心 ESI/EBP/EDI/内存读写 → 输出符号式 → 手动命名 (VM_PushI8/PopR32/Imul32/Nor32/ReadDs8/PopRealfd/Retn...)
   - VM_Retn handler = 寄存器还原点 (EDI 偏移映射全部真实寄存器) — 先分析它确定映射关系
3. **产物**: 37 条 handler 语义表 + VM 字节码反编译 = 授权判决明文 → patch/边界攻击
4. **停损**: Miasm 批量还原 2 次失败 (handler 语义不明) → 回退 wx-flow-2 (unicorn 模拟体系接力, MapoEngine 同为循环解码架构, xiaotao-unicorn 的零交接思路可迁移) — 回退时注明"MapoEngine 自研 VM, 指令表 37 条, 寄存器映射 ESI/EBP/EDI"

## 风控规避 (同 wx-flow-7/4 全表)

- 麻婆壳**反 API 挂钩** = 特有检测: 记录/hook 用硬件断点或纯读, 禁 inline hook
- 反调试/反虚拟机: 测试机副本调试 + ScyllaHide; 登录环境禁 x64dbg (同 wx-flow-7 铁律)
- 云授权服务端在作者云端: 服务器功能门不可客户端绕 (先 auth-arch 分类)

## 交付判定

`[gate]` 判决翻转/轨迹重放成功 < `[alive]` 主界面存活 < `[OK]` 用户亲见"无卡 → 主界面 → 功能真跑"。`[OK]` 后写加固: 判决服务端化 / mapoSafeApi 提取法之防 (EncApiTable 动态化) / 轨迹重放检测 (nonce/时序) / VM handler 多样化。

## 强制写回触发器

(a) `[OK]`/`[X]`; (b) 新特征码/EncApi 地址/指令表基址确认; (c) handler 语义表新增/修正; (d) 轨迹录制方案验证结果; (e) dump 产物落地; (f) 压缩恢复 → 同轮写锚点「wx-flow-6」小节 + attempts.md 再回复。
**特别纪律**: 本技能资料稀少, 每个一手发现 (新版本特征码变化/handler 数量/新检测点) 都是孤本情报 — 必须写回锚点, 下次案例直接复用。

## Pointer index

- 外部 patch 模板骨架 (RPM/WPM/Launch) → `wx-flow-7/references/sp-patch-template.ps1`
- 壳对抗 (OEP 三板斧/IAT 修复/反调试梯/unicorn 模拟) → `wx-flow-2` (SKILL.md GSOP / anti-debug.md / unicorn-devirt.md)
- 分诊/交接 → `wx-flow-1`; 碰壁回退 → wx-flow-2 读锚点接力

## 联网情报 (ddgs 实搜沉淀, 2026-01; 案例稀少, 按可信度分级)

**MapoEngine 壳本体**:
- [看雪 thread-218965: 作者发布 MapoEngine v1.3 beta](https://bbs.kanxue.com/thread-218965.htm) — 自研虚拟机加密壳, 12 年开写
- [看雪 thread-221227: 麻婆云授权发布](https://bbs.kanxue.com/thread-221227.htm) — 自研 MapoEngine 高强度代码加密系统, 基于代码虚拟化; 楼层质疑: 授权服务器被打死则全产品失效 (云授权单点风险)
- [看雪 thread-223123: 麻婆云授权新版发布](https://bbs.kanxue.com/thread-223123.htm) — 同上续
- [52pojie thread-773387: 简单分析 MapoEngine 虚拟化架构](https://www.52pojie.cn/thread-773387-1-1.html) — **最核心技术资料**: 37 handler 循环解码架构 / 指令表 jmp [eax*4+0x41A606] / Miasm 符号执行还原 handler 全流程 (多字节 NOP 替换脚本 + 符号执行代码 + 命名法) / ESI=vm_eip EBP=vm_esp EDI=vm_context
- CSDN 文库: MapoEngine v2.2.0 (DLL/EXE/SYS 多格式) / 支持 32位 exe/dll/ocx; 代码虚拟化+混淆+乱序; 外壳: 反调试/反虚拟机/导入表保护/反API挂钩

**脱壳实战 (zygx8 thread-9740, 唯一公开全流程教程)**:
- [麻婆云授权网络验证脱壳破解教程 (附工具及源码)](https://www.zygx8.com/thread-9740-1-1.html) — 三段 dump (dump1 压缩壳后/dump2 EncApi 特征 patch 后/dump3 完整) + mapo_GetProcAddress 特征码 `8BF8 5F5E5D5B 81C410010000 C3 03FE 8BC7 5F5E5D5B 81C410010000 C3 CC` + DLL 注入提取 mapoSafeApi.txt + MapoSafe.exe 修 IAT (含 NtdllDefWindowProc_A 错位修复 + 逐号补导出) — 本技能 B1-B4 的母本 (教程附件在站内, 需注册; 执行时用户自行获取工具)

**可行性共识**:
- [知乎: 麻婆云验证为什么这么难破掉?](https://www.zhihu.com/question/338042808) — "市面上大概就这个壳没法硬破掉, 只能靠提取 dll 曲线救国" → 印证本技能主打法 = 提取法 + 轨迹录制, 不硬啃 VM
- 源码流通: 挂海论坛 117333 (界面源码, 已对接易游) / 135463 (全套源码开源分享) — 有源码样本 = 接入逻辑直接读, 优先找

**情报空白 (执行时注意)**:
- 轨迹录制 + MAPO 组合无公开案例 — A2 节是用户实战经验的首次文档化, 执行中验证并完善
- MapoEngine 新版 (v2.2.0+) handler 数量/特征码是否变化未知 — 特征码不中时按 52pojie 的架构分析法重新定位, 结果写回锚点
- 麻婆云授权的 SDK DLL 名/通讯协议特征未公开 — wx-flow-1 分诊时若未见 MapoSDK 特征, 按"未知壳+云授权行为"先交 wx-flow-2, 其 dump 后再回溯定性
