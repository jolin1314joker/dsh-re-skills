---
name: wx-flow-3
nickname: 晚叙
description: "易语言(e-language)+VMProtect 客户端信任型软件的登录绕过通用配方 (wx-flow-3 = 晚叙)。核心: 不破卡密算法, UI 线程劫持借程序自己的载窗派发器直接打开主窗, 跳过登录/联网验证; 再用 PyInstaller 把 loader+原exe+DLL 封装成免调试器、可换机、双击即用的单一 exe。适用: 易语言写的、VMP 加壳的、主界面功能纯本地的授权客户端; 关键词: 易语言/e语言/WTWindow/VMProtect/客户端信任型/窗口劫持/载入窗口/绕过登录/进主界面/loader打包/换机测试。前置: 必须 xiaotao-win-flow (wx-flow-1) 分诊交接 + xiaotao-quke (wx-flow-2) 壳体系 — 本技能禁止单独调用激活, 收到直接请求时须先指引走 wx-flow-1。"
metadata:
  compatibility: "Windows only, 32位目标。GUI工具(x64dbg)与目标由用户开(quke Rule 8/9); 缺工具不自动装(Rule 5)。loader 必须 64 位 Python(操作 32 位 WOW64 目标线程上下文)。激活方式: 仅接受 wx-flow-1 分析后确认为『易语言+VMP』的交接, 三段 args 格式见交接契约节。已在 Tool_Hp_2.2(VMP3.0.0)实战通关。"
---

# wx-flow-3 (晚叙) — 易语言+VMP 客户端信任型登录绕过通用配方

## ★ 每步写锚点 (硬性, wx 体系统一纪律)

- 每走一步 (定位/patch/dump/采集/验证), 同回合把**成功的结果**写进目标锚点 `<目标目录>/.claude/CLAUDE.md` 的本技能小节 — 只记成功的 (地址/常量/判据/产物), 失败与试错记 attempts.md。
- 锚点 = 回退接力的唯一依据 (wx-flow-2 兜底时按锚点续作) + 压缩恢复的唯一状态。


> **全局昵称: 晚叙**。本文件是原 `xiaotao-elang-hijack` 的**通用化提炼版**: 案例 Tool_Hp_2.2 的写死地址已全部还原成"动态发现步骤", 使配方适用于任何易语言+VMP 目标。
> 前置: xiaotao-win-flow (wx-flow-1, 分类/铁律) + xiaotao-quke (wx-flow-2, 壳对抗/去虚化) 已激活。本 skill = 该目标族的**实操手册 + 可复用配方**。
> 交付定义: 双击单一 exe → 无黑窗 → 自动进主界面(不输卡密) → 功能真跑 = [OK]。
> 核心思想: **别破判决, 绕过判决**。判决在 VMP 虚拟化层(难啃), 但"打开主界面"是程序自己的明文机制, 劫持它即可。

## ⚠️ 激活契约(硬性, 违约即停)

- **禁止单独调用激活**。任何"直接把目标给我开工"的请求(无交接) → 不开工, 回复: 需先走 wx-flow-1 分诊, 确认『易语言+VMP』特征后按格式移交。
- **激活路径**: wx-flow-1 (xiaotao-win-flow) scan.ps1/分类完成, 确认易语言特征(WTWindow 窗体类名/静态编译形态) + VMP 壳(或同族强壳) → 移交本技能。壳/反调试对抗体系沿用 wx-flow-2 (xiaotao-quke) 铁律与资产; 本配方假设壳已由 quke 体系处理到位(解壳同步信号/检测点)。
- **交接 args 格式**(三段, 缺一段且无法从锚点/attempts.md 恢复 → 停下补齐再动):
  ```
  <目标绝对路径> | 壳检出: <VMP 版本/特征证据> | 授权边界: <已定位的模块/校验点 或 未定位-需回溯>
  外加: 易语言特征确认 (WTWindow/窗体结构命中)
  ```
- **职责边界**: 只做载窗链定位 + UI 线程劫持 + 双门 patch + loader 封装。不做壳对抗(回 quke)、不做 auth 架构分类(回 wx-flow-1)。
- 沿用 quke 交接契约: 锚点账本 `<目标目录>/.claude/CLAUDE.md` (复用 wx-flow-1 建过的锚点, 追加「晚叙/wx-flow-3」小节); 记录纪律/证伪必改写/写回触发器全部继承。

## 0. 适用判据(四条同时满足才走这条路)

1. 易语言静态编译, 窗体类名 = `WTWindow` (硬特征)。
2. VMProtect 加壳(或其他强壳), 登录判决在虚拟化层。
3. **客户端信任型**: 判决文本来自服务器, 但"是否进主界面"由客户端本地决定。
4. **主界面功能纯本地**(不依赖服务器实时下发数据) → 绕进去就能用。**第 4 条最关键**: 功能依赖服务器权威数据则绕进去是空壳, 本 skill 不适用(回 wx-flow-1 重新评估)。

## 1. 核心思想

登录判决在 VMP 里(月级难度), 但"载入窗口"是易语言程序自己的**明文运行时机制** —— 让程序正常走到登录窗(壳解密完成、初始化完整), 然后从 UI 线程劫持它自己的载窗派发器去开主窗。

## 2. 通用资产 = 易语言载窗链的固定形态(不变量)

任何易语言程序都长这样, 这是本配方的根基:

```
VM启动 → 应用thunk(push 窗体ref; mov ecx,app对象; call 载窗派发器)
       → 载窗派发器(用ref查表 → 窗体对象 → 调显示函数)
```

每个新目标需**动态定位**的六件套(案例 Tool_Hp_2.2 的地址就是这样找出来的):

| 资产 | 通用找法 |
|---|---|
| **载窗派发器** | 特征签名: `call 查表函数` + `mov ecx,[esp+0xC]` + `push 0,0,1,0,0; call 显示函数`。找法: 解壳后的 .text 里搜此指令组合; 或从启动流程 trace — 主窗/登录窗出现前后经过的 .text call 中筛出"参数是 ref + 返回后窗口出现"的那个 |
| **窗体 ref 表** | 平行数组结构: 前 n 个 dword = refs, 后 n 个 = objs。通过派发器内的查表函数反查: 查表函数怎么用 ref 索引 → 反推表基址指针地址与项数指针地址(项数 = dword[项数地址]>>3) |
| **主窗 ref** | = `dword[表基址+8]` (Entry1)。**静态不变** — 拿到后写死进 loader。校验规则: `ref&0xFFFFFF≠0 且 ref&0xF000000≠0` |
| **app 对象** | 载窗派发器被调用时的 `ecx`。断在派发器入口读一次 |
| **登录窗/主窗特征** | 类名 `WTWindow` + 窗口宽高 + 标题(EnumWindows 精确匹配用, 过滤僵尸进程/多窗口) |
| **UI 线程挂起点** | 劫持时线程正阻塞在 `NtUserGetMessage` 的 `ret` 桩上 — **通用形态**, 非目标特有 |

> 对照案例(地址性质 = 每目标重找): 派发器 0x4A5500 / 显示函数 0x4A4700 / 查表函数 0x4A1D30 / app 对象 0xA3BF08 / 表指针 [0xA3C01C] / 项数 [0xA3C024] / 登录窗 ref 0x52010002 / 主窗 ref 0x520122F4。

## 3. 七步流程(通用版)

### 步骤 1 — 确认架构 = 客户端信任型
活进程下断, 看登录失败弹框的调用者: 在 VMP 段(密文) = 判决虚拟化。停止硬啃判决, 转向"窗口机制"。

### 步骤 2 — 摸清载窗链(六件套)
按第 2 节方法定位派发器/ref 表/主窗 ref/app 对象/窗口特征/挂起点。此步 = 案例里那批地址的来源, 纯手工一次, 结果写进锚点账本。

### 步骤 3 — 确认"启动即开主窗"行不通
主窗启动时不存在, 登录成功后才建。直接传主窗 ref 当"启动窗口"会报"载入启动窗口失败" → 只能让程序正常到登录窗再劫持。**每个目标都假设如此, 不必再试。**

### 步骤 4 — UI 线程劫持(核心手段, 完全通用)
程序跑到登录窗(初始化完整)后:
1. 找 UI 线程(拥有登录窗的线程, GetWindowThreadProcessId)。
2. VirtualAllocEx 分配 RWX cave, 写 stub: `mov ecx,app对象; push 主窗ref; push LOOP; jmp 载窗派发器`, 尾部 `LOOP: jmp $`。
3. Wow64SuspendThread → Wow64GetThreadContext 保存上下文(**from_buffer_copy 真拷贝**) → EIP 改到 cave → Wow64SetThreadContext → ResumeThread → PostMessage(WM_NULL) 唤醒。
4. 主窗载入后(EIP 落 LOOP), 恢复原上下文, **关键: 强制 eax=1**(坑①)。

### 步骤 5 — 双门明文 patch(让主界面功能按钮可用)
主界面功能按钮(如"开始执行")常带本地校验门: **明文分支 + VMP 判决 call**。分支在明文 .text 可 patch: 把失败跳转(je/jne)改成无条件跳转到真动作 `E9 <rel32> + NOP 补齐`。**每目标重新找地址, 但形态永远一样。** (案例: 0x418A7A→`E9 14 00 00 00 90`、0x418A9F→`E9 2C 00 00 00 90`。)

### 步骤 6 — 封装 loader(脱离调试器)
把步骤 4-5 写成独立 64 位 Python loader, 自己做原来 x64dbg 干的事: CreateProcess 启动 exe → 轮询登录窗(解壳同步信号, 最长 90s) → 验证检测点首字节已解密 → VirtualProtectEx+WriteProcessMemory 打门 patch → VirtualAllocEx cave → 劫持 → 恢复上下文(eax=1) → 隐藏登录窗。
骨架函数: `base_dir()/out()(双写 print+loader_diag.log)/resolve_exe()/launch()/find_win(pid,类名,宽高)/rpm()/wpm()/main()/hijack()` — 换目标只改顶部静态常量:
```
EXE_NAME / GATE1,GATE2+BYTES / TARGET_FN(载窗派发器) / APP_OBJ /
TABLE_PTR_ADDR / COUNT_ADDR / CHK_ADDR(解密检测点) / LOGIN_W,H / MAIN_W,H
```
WOW64_CONTEXT + Wow64SuspendThread/Wow64GetThreadContext/Wow64SetThreadContext = 64 位 Python 操作 32 位 WOW64 目标的唯一通路。

### 步骤 7 — PyInstaller 打包单一 exe(换机)
`--onefile --noconsole --uac-admin`, `--add-data` 内置原 exe + 所有依赖 DLL。**必须**把内置文件释放到 launcher 旁固定目录(非 _MEIPASS 临时目录), 从那启动(坑④)。

## 4. 坑位清单(全部实战踩过, 全部通用, 换目标照样踩 — 直接内置进 loader)

### 坑① — 恢复上下文必须强制 eax=1 (最隐蔽, 通用性最强)
UI 线程挂起点 = `NtUserGetMessage` 系统调用桩的 `ret`, 此刻 `eax` = GetMessage 返回值。恢复上下文写回**陈旧 eax=0** → 消息循环判 `GetMessage 返回 0 = WM_QUIT` → 主窗出现几秒后"正常退出"。
- **假象**: 会被误诊为"VMP 反调试自退门", 去追退出链/销毁链 — 全是 WM_QUIT 后正常清理, **追幽灵, 月级浪费**。
- **修复**: 恢复段 `saved2 = WOW64_CONTEXT.from_buffer_copy(saved); saved2.Eax = 1`。任何易语言目标必踩, 内置。
- 附带坑: 保存上下文用 `saved = ctx`(ctypes 引用别名) → 恢复时线程送回 cave 自旋泵死 UI 冻结。必须 `from_buffer_copy` 真拷贝(**保存+恢复两处都要**)。

### 坑② — 高线程数把 UI 线程压垮死锁(不是绕过失败)
主界面功能按钮线程数设太高(如 50) → worker 风暴 + 控件加载触发 AMSI 扫描 → 软件自身重入死锁。**规避: 用户执行前线程数调 5~10。这是软件自身缺陷, 不是绕过问题。**

### 坑③ — CJK 路径炸批处理 + --noconsole 后无 print
- 中文路径进 .bat/.cmd 会解析错乱 → **.cmd 保持全英文**, 中文路径塞进 Python 常量。
- `--noconsole` 打包后 print 无处可见 → **必须文件日志** `loader_diag.log`, 否则换机出问题无从诊断。

### 坑④ — PyInstaller onefile 的 _MEIPASS 临时目录会被删(闪退根因)
`--onefile` 把内置文件解压到 `sys._MEIPASS`, **launcher 一退出就删整个目录** → 从 _MEIPASS 启动目标 = launcher 退出后目标文件被删 = **闪退** + 账号配置丢失。
- **修复**: frozen 态把 exe+全部依赖 DLL 释放到 launcher 旁固定目录(如 `<名>_data\`, 已存在不覆盖保用户数据), 从那启动。
- `--uac-admin` 必加(目标提权运行, 非提权 loader 的 WPM/SuspendThread 对提权目标 Access Denied)。

### 坑⑤ — 别碰登录窗
登录窗隐藏后**绝不能点/触发**: 登录失败路径会把主窗一起关掉。隐藏用 `ShowWindowAsync(SW_HIDE)`(异步投递, 提权后 UIPI 不挡) + 兜底同步 `SetWindowPos` 移屏外; 跨线程同步 SetWindowPos 可能无效(打印成功但没生效)。

## 5. 换目标差异表(常量 vs 每目标重找)

| 项 | 性质 |
|---|---|
| WOW64_CONTEXT + Wow64* 三件套 | **常量**, 任何 32 位目标直接用 |
| 劫持 stub 结构、eax=1、坑①-⑤ 处置 | **常量**, 内置进模板 |
| 载窗链六件套(派发器/表/app/ref) | **每目标重找**(第 2 节方法), 形态固定 |
| 双门 patch 地址与字节 | **每目标重找**, 形态固定(明文 je/jne → E9) |
| 窗口类名/尺寸/标题 | 每目标读一次 |
| ref 校验规则 `ref&0xFFFFFF≠0 且 ref&0xF000000≠0` | **常量** |

## 6. 交付判定(照抄 xiaotao-win-flow 铁律)

`[gate]` 门翻转 < `[alive]` 主窗存活 < `[OK]` 用户亲见主界面功能真跑。只有用户在正常交互桌面亲测"双击 → UAC → 主窗自动出现 → 登录窗隐藏 → 功能跑"= `[OK]`。headless/schtasks 自动化测 GUI 劫持时序不可靠, 不算数。拿到 `[OK]` 后按 xiaotao-win-flow/references/auth-bypass-cheatsheet.md 写加固建议。

## ★ 强制写回触发器(机械规则, 继承 wx-flow-1/quke)

下列任一事件 → 同轮更新目标锚点 `.claude/CLAUDE.md`「晚叙/wx-flow-3」小节 + attempts.md, 再回复:
(a) 拿到 `[OK]`/`[X]`; (b) 载窗链六件套任一定位/修正; (c) 发现新坑/新检测/新退出点; (d) 双门 patch 部署; (e) loader 打包/替换产物; (f) 压缩恢复(先读锚点+attempts)。
证伪必改写: 锚点里已有结论被证伪 → 同回合标 `[X 已证伪 <证据>]` + 修正 `[OK ...]`, 不删旧条目。

## Pointer index

- 壳对抗/反调试铁律体系 → `xiaotao-quke` skill (wx-flow-2)
- 分诊/分类/auth 架构 → `xiaotao-win-flow` skill (wx-flow-1), 其 references/auth-bypass-cheatsheet.md 为加固对照表
- 原始案例(写死地址版, 已被本文件通用化取代) → 同目录上级 `xiaotao-elang-hijack/SKILL.md`; 完整逆向文档: 交付包_20260914_215405\04_报告\Tool_Hp_2.2_逆向全过程详细文档.md
