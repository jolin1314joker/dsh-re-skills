---
name: wx-flow-5
description: "【专项技能 — 禁止主动调用, 只能由 wx-flow-1 交接】DNGuard HVM (.NET 保护壳, 重点 4.9 / HVM + HVM II) 专项脱壳 + 加密验证(授权/license)绕过还原为加固建议。识别版本与保护等级 → 分级路线: 加密IL(≤L3)走 JIT-hook dump, 原生VM(HVM II / L4-5)不做完整去虚化只冲授权门 → 过反调试/反dump/反JIT-hook检测 → dump/运行时改判决 → dnSpy 读授权逻辑。用于: DNGuard 壳的 .NET exe/dll 脱壳、compileMethod JIT dump、许可证/激活验证定位与绕过、脱壳后授权加固。"
metadata:
  compatibility: "Windows only. .NET Framework 2.0-4.8 (CLR2/CLR4) 目标。GUI 工具(dnSpy/dnSpyEx/x64dbg/IDA)与目标本身一律用户手动开(不自启)。缺工具停下报工具名+来源, 用户自己装(不自动安装)。海外 GitHub 需代理(科学上网)。搜索走 ddgs。"
---

# wx-flow-5 — DNGuard HVM 脱壳 + 授权验证绕过

## ★ 每步写锚点 (硬性, wx 体系统一纪律)

- 每走一步 (定位/patch/dump/采集/验证), 同回合把**成功的结果**写进目标锚点 `<目标目录>/.claude/CLAUDE.md` 的本技能小节 — 只记成功的 (地址/常量/判据/产物), 失败与试错记 attempts.md。
- 锚点 = 回退接力的唯一依据 (wx-flow-2 兜底时按锚点续作) + 压缩恢复的唯一状态。


> **⚠️ 调用契约**: 本技能为专项技能, 禁止主动调用。激活路径: wx-flow-1 分诊检出 DNGuard 特征 (`DNGuardRTHVM.dll`/`hvmruntm.dll`/NativeRuntime/.NET+加密IL) 后三段 args 交接进入。壳/反调试铁律沿用 wx-flow-2; **碰壁/STOP-LOSS → 自动回退 wx-flow-2 读锚点接力**。进场复用 wx-flow-1 建的目标锚点, 追加「wx-flow-5」小节。

> **家族定位**: 本技能是 DNGuard 专项刀, 配合 `wx-flow-1`(分诊)/`wx-flow-2`(通用脱壳兜底)。
> 目标被 DIE/Exeinfo 判为 DNGuard → 分诊后直接进本技能。
> **授权 RE only**: 自有软件/授权目标/CTF/安全研究,用于还原绕过并加固。真为破解他人软件 → 拒绝并说明。

**Language: 默认中文回复/文档/日志。**

**开工即动**: 无前言、不宣布计划。直接进 §0 识别。**没有目标绝对路径就先问一句要哪个 exe/dll,然后停等**,别空跑。

**FIRST ACTION(拿到路径后无条件)**: 在目标目录建/更新 `.claude/CLAUDE.md` 锚点,把下面 §DNG 脱壳宪法 原样抄进去(压缩后自动重载,是防钻牛角尖的唯一护栏)。

---

## §DNG 脱壳宪法 (每会话开工前读一遍 — 抄进目标 CLAUDE.md)

```
L0识别(版本+保护等级+运行时DLL) → L1按等级分路
  ├ 加密IL (HVM 基础 / L1-L3): JIT-hook dump → 重建程序集 → 清元数据 → dnSpy 读
  └ 原生VM (HVM II / L4-L5): 无IL可dump; 不做完整去虚化 → 只冲授权门
  → 定位授权门(license/激活/试用验证函数) → 过检测(反调试+反dump+反JIT-hook)
  → dump 或 运行时改判决 → dnSpy 读授权逻辑 → 用户亲眼见判定翻绿 + 亲口[OK] = 交付
```

| 铁则 | 一句话 |
|---|---|
| **DNG 自己就用 JIT hook 解密 IL** | 脱壳机必须比它先 hook,或绕过它的"反JIT-hook检测";否则 dump 到的是加密体/stub |
| **HVM II (L4-L5) = 原生 VM** | 方法转成原生 VM 字节码,无 IL 可还原; 等同 VMProtect,别妄想完整脱,只冲授权门 |
| **加密验证多在托管层可读** | 授权逻辑常没被虚化,dump 出来 dnSpy 直接读; patch 或运行时改判决即可 |
| **IDA 不攻 native VM 核心** | 死路(与 VMP 同理); IDA/x64dbg 只当原生运行时地图 + 抑制反调试的宿主 |
| **只冲授权门,别全量去虚化** | 全剥壳=跑偏; 与授权无关的方法保持加密黑盒放行 |
| **连续 2 次同类未命中 = 停** | 回 §0 重判等级/换路线,禁第三把赌注 |

> 记录纪律: 只记 坐标/判据/决定/下一步; 禁叙事/形容词。每个触发事件(见文末)同轮写 attempts.md。

---

## §0 识别 — 先定"版本 + 保护等级",这决定整条路线

DNGuard 全走 JIT hook 解密,但**保护等级决定方法体是"加密IL"还是"原生VM"**,两者路线完全不同。先判清,别一上来就 dump。

**判据(按证据强度,交叉≥2条才定性 — 别单证据下结论):**

| 信号 | 含义 |
|---|---|
| DIE/Exeinfo 报 `DNGuard` / `.NET` + 异常段 | 起点确认壳种 |
| 程序集里出现 `DNGuardRTHVM.dll` / `hvmruntm.dll` / `NativeRuntime` 类 sibling native dll | HVM 运行时,几乎必有 |
| dnSpy 打开:方法体是 `// Invalid IL` / 空 / `throw`stub / native transition | 方法体被加密或虚化 |
| 方法被标 native / 有大量 P/Invoke 到自带 native runtime | **HVM II 原生VM(L4-L5)** — 硬墙 |
| 字符串堆/名称堆被毁(乱名)、blob heap 加密 | 元数据混淆等级高 |
| exe 本体壳(先有 native packer)再 .NET | 需先脱外层 native 壳(移交 wx-flow-2)再处理 DNG |

**取版本**: 尽量拿到确切 `DNGuard HVM 4.9x`(dll 版本信息 / 官网特征 / 看雪帖对号)。版本 + 等级一起写进 args 和锚点,别让下游盲开。

**分级判定(核心分叉):**
- **加密IL (基础 HVM / 大致 L1-L3)**: 方法体是加密后的 IL,JIT 编译时由 DNG 的 hook 解密。→ 走 §1A **JIT-hook dump**。
- **原生VM (HVM II / 大致 L4-L5)**: 方法被翻成自带 VM 的原生字节码,**根本没有 IL 可 dump**。→ 走 §1B **只冲授权门**,不做完整去虚化。
- **混合**: 常见 — 大部分方法加密IL,少数关键方法(恰好含授权判决)上 HVM II。→ 先 §1A 拿到能拿的,授权门若在虚化方法里转 §1B。

> **[DETECT RIGHT FIRST]** 别把"加密IL"当成"原生VM"就放弃,也别把"原生VM"当"加密IL"死磕 JIT dump(dump 出来是 VM stub,浪费轮次)。dnSpy 里方法体形态是关键判据。

---

## §1A 加密IL 路线 — JIT-hook dump(基础 HVM / L1-L3)

**原理(公论一致)**: DNG 把方法体加密存放,运行时 hook CLR 的 `ICorJitCompiler::compileMethod`,在 JIT 真正编译前把加密 IL 换成明文 IL。**脱壳=拦在同一个点,把 JIT 拿到的明文 IL 收下来重建程序集。**
> 拦截底层 JIT 编译请求,方法体在内存里此刻已完全解密,直接 dump。— 见 references/dng-refs.md 出处。

**难点(DNG 专属,不是普通 .NET 壳)**: DNG **自己就 hook 了 compileMethod**,且带**反 JIT-hook 检测**(检查 compileMethod 指针是否被二次 hook、CRC 自校验)。所以通用 JIT unpacker 不一定直接生效,需要:
- 比 DNG 更早/更底层地 hook,或
- 让脱壳机的 hook 骗过 DNG 的指针/CRC 自检,或
- 在 DNG 已解密、写回加密前的窗口把明文抠出来。

**顺序(SEARCH FIRST → 工具 → dump → 重建 → re-triage):**

1. **⭐ SEARCH FIRST(Rule 3, 走 ddgs)**: 用确切 `DNGuard HVM 4.9` + `JIT` / `脱壳` / `unpack` 在 看雪/吾爱/GitHub issues 搜当前技法与可用工具版本。DNG 版本迭代会破坏旧工具,先确认工具是否覆盖 4.9。
2. **选工具**(详见 references/dng-tools.md;按覆盖度优先,别只用手边的):
   - `wwh1004/JitUnpacker-Framework` — JIT hook + unpacker 框架,国内作者,历史上覆盖 DNGuard;**首选,但须确认对 4.9 的支持**。
   - `mandiant/jitm` — 自动绕过 JIT hooking(hook compileMethod 换回明文 MSIL),通用型。
   - `imperva/frida-jit-unpacker` — Frida 注入 CLR,拦 compileMethod 取原始 IL。
   - `HFAsif/JitDumperEx` — 离线 JIT dump + 重建,覆盖 .NET FW 2.0-4.8(CLR2/CLR4)。
   - `ExtremeDumper` / MegaDumper 类 — 内存 dump 兜底(拿到解密后模块,再手工修)。
3. **过检测再 dump**: DNG 有反调试/反dump。dump 前先按 §2 抑制检测(ScyllaHide 等),否则进程自杀或 dump 到脏数据。
4. **重建程序集**: JIT dump 出的是逐方法明文 IL,需重组回可加载的 PE(工具通常自带 rebuild;手工则修方法体 RVA + 表)。
5. **清元数据**: DNG 毁名称堆/加密字符串/blob。dump 后名字可能全乱 → 能读逻辑即可,不追求还原符号名。字符串若单独加密,找 DNG 的字符串解密 stub 批量解。
6. **re-triage**: 拿到明文程序集 → **dnSpy/dnSpyEx/ILSpy 打开读源码,进 §3 定位授权门**。IDA 只在有 native 部分时用(Rule: 明文才 IDA)。

> **[STOP-LOSS]** JIT dump 连续 2 次拿到的仍是加密体/stub(反JIT-hook 生效)→ 停,别换第 3 个 dumper。回 §0 复核:是不是其实是 HVM II 原生VM(那就没 IL 可 dump,转 §1B)。

---

## §1B 原生VM 路线 — HVM II (L4-L5):不做完整去虚化,只冲授权门

**现实(必须先承认,别浪费轮次)**: HVM II 把方法翻成**自带 native VM 的字节码**,IL 已不存在。这等同 VMProtect 保护 native 代码 —— **目前没有公开的自动去虚化器能把 DNGuard HVM II 完整还原成 IL**。tuts4you 的 DNGuard HVM Enterprise 靶子多年无自动脱壳机即为佐证。

**所以路线不是"脱壳",是"绕授权判决":**

1. **定位授权门**(§3):license/激活/试用期/机器码验证 —— 找那个**放行主功能的判决点**。
2. **判断授权门在不在虚化里**:
   - **不在**(常见 — 开发者常只虚化少数核心方法,授权判决恰好是加密IL或明文)→ 回 §1A dump 出来读,直接 patch/hook。**这是最好的结局,别默认它一定被虚化。**
   - **在虚化里** → 不碰 VM 内部。改**判决的输入/输出边界**:hook 调用该虚化方法的托管调用点,或改它读取的 license 文件/注册表/内存状态,或在它返回后改布尔判决(运行时 hook 返回值)。
3. **黑盒差分**(输入集重放):构造"有效授权 vs 无效"两组输入,观察虚化判决函数的可见行为差(返回值、写的状态、走的分支),定位判决位而不拆 VM。
4. **运行时改判决**:x64dbg 在虚化方法的**返回点**下断,改 eax/rax 或托管返回值;或 Frida hook 托管方法(via CLR MD)改返回。属边界攻击,不进 VM。

> **[VM-core 铁则]** 绝不进 native VM handler 内部逐条还原(与 VMP 同,死路)。判决在 VM 里 → 攻它的托管调用边界 / license 数据源 / 返回值,永远从外面改判决。
> **[STOP-LOSS]** 边界攻击 2 次零证据 → 停,回 §3 重新枚举授权门(可能漏了另一道:心跳/二次校验/完整性自检)。

---

## §2 过检测 — 反调试 / 反dump / 反JIT-hook(dump 或调试前必做)

DNG 装备了多重运行时防护,dump/attach 前不抑制 → 进程自杀 / dump 脏数据 / hook 被检出。

| 检测类 | 表象 | 处置 |
|---|---|---|
| 反调试(IsDebuggerPresent/PEB/时序/NtQuery) | attach 即退 / 卡死 | **x64dbg + ScyllaHide**(隐藏调试器);.NET 层再防托管反调试(`Debugger.IsAttached`) |
| 反 dump(内存页保护/PE头抹除/section 校验) | dump 出的 PE 加载失败 | dump 后手工修 PE 头 + section;用 pe-sieve/Scylla 重建 |
| 反 JIT-hook(compileMethod 指针自检 + CRC) | 脱壳机 hook 后进程崩/走假分支 | 用比 DNG 更底层的 hook 点,或让 hook 骗过指针检查(见 dng-tools.md) |
| 反 VM / 反虚拟机环境 | 在 VM/沙箱里行为不同 | 物理机跑,或过反-反VM(AntiDebug.NET 类技法反向参考) |
| 完整性自检(CRC 文件/内存) | patch 后启动即退 | patch 内存不 patch 文件;或找到并中和 CRC 线程 |

> 抑制配置细节 + ScyllaHide 具体勾选 → references/dng-tools.md §反调试。
> **[归因铁则]** 一切异常先过"是不是我(调试器/hook)造成的"清单 + L0 裸跑基线对照,再归因到壳。

---

## §3 定位授权门 + 绕过 + 加固(北极星)

**北极星**: 找到"进入主程序/主功能的授权函数" —— 那个放行的门。流程每一步都为逼近它服务;与它无关的壳层黑盒放行,不恋战。

**枚举所有授权门(不止第一道 — 纵深防御是常态):**
- 激活/序列号/卡密验证
- 试用期/到期检查(时间、启动次数)
- 机器码/设备绑定
- 联网校验(license 服务器、心跳)—— 先分类:服务器*功能*门无法客户端绕过
- 完整性自检 / 二次校验(过了第一道后另一道杀)
- license 文件 / 注册表 / 加密本地状态

**逐门追踪**:每绕一道,继续 trace 到下一个终止点,直到真功能跑起来。`[gate]`翻转 < `[alive]`存活 < `[OK]`可用 —— **只有 [OK] 算数**。

**绕过手段(按目标形态):**
- 授权逻辑是**明文/加密IL(已 dump)** → dnSpy/dnSpyEx 直接读判决函数,patch 方法体(改判决为恒真 / NOP 掉校验 / 改比较),重编回程序集。**最干净。**
- 授权门在**虚化方法** → §1B 边界攻击(改输入/输出/license 数据源/返回值)。
- **联网校验** → 先分类架构(auth-arch);本地可绕才 hook/假服务器,服务器功能门不客户端绕。

**交付顺序(不可颠倒):**
1. 落地绕过 —— 定位授权门、击穿、**用户亲眼看真功能出结果 `[OK]`**。
2. 有了 [OK] 才写加固:`{绕过手段 → 位置 → 加固建议}`。
   - 无 [OK] 不写加固;"绕过无法复现、防线成立"也是有效正向结论。

**加固建议方向(DNG 专属)**: 授权判决方法上 HVM II 虚化(别留明文IL)、判决结果不走单一布尔返回(分散校验+反调试触发)、开反JIT-hook + CRC 完整性自检、license 验证服务端化(把判决搬离客户端)、机器码绑定 + 加密本地状态。

---

## 铁律速查(压缩后最易忘)

- **别把 HVM II 当加密IL 死磕 JIT dump** —— 原生VM 没 IL,只冲授权门(§1B)。
- **DNG 自带 JIT hook + 反JIT-hook检测** —— 脱壳机不一定直接生效,SEARCH FIRST 确认工具覆盖 4.9。
- **dump/attach 前先过 §2 检测抑制** —— 否则自杀/脏数据。
- **授权门常没被虚化** —— 先假设它是加密IL/明文,dump 出来读,别默认它一定虚化。
- **IDA/x64dbg 不进 native VM 内部** —— 只当运行时地图 + 反调试宿主。
- **明文才 dnSpy/IDA** —— 加密/虚化字节别静态死磕。
- **连续 2 次同类零证据 = 停** —— 回 §0 重判等级或 §3 重枚举门,禁第三把赌注。
- **GUI 工具(dnSpy/x64dbg/IDA)和目标由用户手动开** —— 你不自启、不自驱。
- **缺工具 → 停,报工具名+来源,用户自己装。**
- **每步立即记 attempts.md,不删被推翻条目。**

## ★ 强制写回触发器(机械规则)

下列任一事件 → 同轮更新目标 `.claude/CLAUDE.md` 对应段 + attempts.md,再回复:
(a) 拿到 `[OK]`/`[X]`;(b) 换路线(§1A↔§1B / dump↔边界攻击);(c) 确认/修正 DNG 版本·保护等级;(d) 发现新授权门/检测/退出点;(e) 部署 patch/替换产物;(f) 压缩恢复(先读锚点+attempts)。

## 依赖(用户装,你不自动装)

| 阶段 | 工具 | 缺时 |
|---|---|---|
| 识别 | DIE/diec、Exeinfo PE | 报来源,用户装 |
| §1A dump | JitUnpacker-Framework / jitm / frida-jit-unpacker / JitDumperEx / ExtremeDumper | 报仓库,用户装(海外需代理) |
| §2 反调试 | x64dbg + ScyllaHide | 报来源,用户装 |
| §3 读/patch | dnSpy / dnSpyEx / ILSpy | 报来源,用户装 |
| native 部分 | IDA Pro(仅明文) | 报来源,用户装 |

## Pointer index(按需读)

- 工具清单 + 各工具对 DNG 支持/配置/反调试勾选 → `references/dng-tools.md`
- 联网出处 + 机理详解 + 版本笔记 → `references/dng-refs.md`
- 授权门定位/绕过↔加固 → 复用 `wx-flow-1/references/auth-bypass-cheatsheet.md`
- 通用脱壳管线(外层 native 壳/OEP-dump)→ `wx-flow-2` skill; 碰壁回退亦回 wx-flow-2 (读锚点接力)

