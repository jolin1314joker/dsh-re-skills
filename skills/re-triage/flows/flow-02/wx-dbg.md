# wx-dbg 专项 — 内核反反调试驱动系统 (工具战 SOP)

> 语言: 中文。授权逆向专用。适用: VMP/强壳/强反调试目标, 用户态手段(ScyllaHide/插件)被识别时升级到内核层。
> 工具栈 = wx-dbg.sys (内核驱动, SSDT/PTE 级钩+谎言+守护) + bp_console.exe (CLI) + MCP (Claude 直接操控)。
> 已验证战果: VMP 3.9.4 (test1) 判定绕过 + 退出安全 (v.61); VMP 3.9.6 (zenith) 待打, 骨架同源。

## 工具目录 (标准布局)

**正本 = skill 自带**: `~/.claude/skills/wx-flow-2/tools/wx-dbg/` (本技能目录内, 纯英文路径, 随 skill 分发)。给别人 = 拷这个 tools/wx-dbg 目录 (或 Desktop\wx-toolkit.zip 等价物)。

```
<工具目录>/                      # 本机 = ...skills\wx-flow-2\tools\wx-dbg\
├── wx-dbg.sys              # 驱动本体 (版本以 sha256 前 8 位为准, 当前 v.61 = 828ea8d7)
├── bp_console.exe               # CLI 控制台 (MCP 的底层执行器)
├── symbols/ntkrnlmp.pdb/        # 内核符号缓存 — 按 Windows build 绑定! 19045-only, GUID 目录结构不可拆
├── mcp/wx_mcp_server.py    # MCP server (零依赖 Python 3.10+; TOOL_DIR 按 __file__ 自动解析)
├── obs_dump.txt / detbuf.bin    # 观测输出 (运行时生成, 每轮覆盖)
└── DIST_README.txt              # 给别人的安装说明 (含 x64dbg 必配 + 故障树)
```

> 旧目录 `Desktop\去检测vmp工具\` = 历史运行现场 (deploy.sh/recover.sh/DbgView/dump 产物), 已退役不再维护; 路径有冲突时以本目录为准。

## 前置硬条件 (目标机器安装检查单)

0. **★ MCP/客户端重启铁律 (给人装机时必讲)**: 注册完 wx-dbg MCP (或动过 x64dbg 插件) 后, **必须重启客户端 (VSCode/桌面端) 才生效** — MCP 桥在客户端启动时绑定, 运行中注册不出现。装机后 MCP 不好使的第一反应 = **提醒用户重启, 禁止盲目重试命令** (重试解决不了绑定问题, 只烧时间)。

1. **Windows build 严格匹配符号**: `winver` 必须 = 符号缓存对应 build (19045)。不一致 → 符号解析失败, 驱动装上也瞎。解法: 联网(翻墙)拉对应版本符号, 或拿对应机器的 pdb。
2. **测试签名**: `bcdedit /set testsigning on` + 重启 (自签驱动不开直接加载失败)。
3. **VM 内使用强烈建议** + 内存 ≥16G + pagefile ≥8G (内核工具蓝屏概率不为零, 别裸机赌)。
4. **dump 取证预配** (推荐): `reg add "HKLM\SYSTEM\CurrentControlSet\Control\CrashControl" /v CrashDumpEnabled /t REG_DWORD /d 1 /f` + `/v FilterPages /d 1` — 蓝屏后 C:\Windows\MEMORY.DMP 完整转储可字节级定案 (minidump 只能看栈)。

## 开战前置流程 (每会话必走, MCP: xstatus)

```
xstatus → 按结果分支:
├─ 服务 STOPPED        → xload (装符号+引擎就绪)
├─ 服务 不存在         → 安装流程 (见下)
├─ 引擎无响应          → xload; 仍无响应 → 服务重装
├─ commit > 8G         → 止战, 先清理内存
├─ test1/标本残留      → xclean (杀不掉 = 重启机器, 0xCE 铁律)
└─ 全绿 → 开战
```

安装流程 (新机器): 复制工具目录 → 检查 build/testsigning → 创建服务:
`sc create WxDbg type= kernel binPath= "<路径>\wx-dbg.sys"` → `sc start WxDbg` → xload → xstatus 全绿。

## x64dbg 必配 (首次一次性, 配好存 x64dbg.ini 永久生效)

> 不配的后果: VMP 大量"故意踩异常+SEH 接"的流程被首轮中断打断, keep 轮进程被调试器误杀。

1. **选项 → 首选项 → 事件页**:
   - 勾: **系统断点** (debug_init 后停在系统断点 = 我们的登记窗口, 必需)
   - 全不勾: 入口断点 / 线程入口 / 线程结束 / **DLL 加载 / DLL 卸载** / 调试字符串 / TLS 回调 / 其他事件
2. **选项 → 首选项 → 异常页**:
   - 异常过滤范围保留默认 **00000000-FFFFFFFF 全覆盖**
   - 编辑该范围: **中断时机 = 次轮异常** (首轮异常全 pass 给程序 — 上游"忽略未知异常"同款)
   - **异常处理 = 调试目标** (次轮异常也交回程序 — 选"调试器" = x64dbg 直接终止进程, keep 轮闪退帮凶)

### ★ ini 重置坑 (蓝屏血训, 2026-09-13): 每次重启 x64dbg 后必须核对配置

**蓝屏会把 x64dbg.ini 砸回默认值** — [Exceptions] 变成 `first` (首轮中断), [Events] 的入口断点/TLS 回调变回勾选。症状 = "F9 后停在 VMP 区任意指令, 放行挪一小段又停" (VMP 的故意异常被逐个拦下, 程序永远走不完 init)。**这个形态极易误诊成"插件劫持/断点残留" (2026-09-13 实际误诊一次, 错怪 v2.13 插件)。**

核对法 (无需 GUI): `grep -A1 '\[Exceptions\]' <x64dbg目录>\x64dbg.ini` — 必须含 `FFFFFFFF:second`, 且含 `debuggee` (交回调试目标)。看到 `first` = 配置已重置, 立即按上面 GUI 步骤重配。

**黄金配置备份 (首次配好后做一次)**: 正常退出 x64dbg (让 ini 落盘) → `cp <x64dbg目录>\x64dbg.ini <工具目录>\x64dbg.ini.golden`。以后 ini 被砸 = 关 x64dbg → 拷回 golden → 重开, 免 GUI 重配。

## 遇到什么 → 怎么搞 (故障树)

| 症状 | 原因 | 处置 |
|---|---|---|
| F9 后立刻停在异常 (int3 / 80000003 / 访问违规) | 异常范围配成"首轮中断" | 异常页改"**次轮异常**", 重跑 |
| 进程突然消失 (keep 1 开着也死) | 异常处理 = **调试器** (次轮异常被调试器终止) | 改"**调试目标**", 重跑 |
| init 走一半卡死 (call rax → ntdll int3 填充) | 首轮异常被调试器吃了 → SEH 没接住 | 同上, 异常必须 pass 给程序 |
| 弹 "A debugger has been found" | 保护没生效 | xstatus 查服务/引擎 → 确认 xadd/xdbg 登记了 → xobs 看 HARDERR 行 |
| **无字空白错误框** | **正常! 壳 init 走完的正常终点** (= 判定绕过成功) | 点掉即可, 程序继续 |
| debug_init 后没停 (直接 running) | 事件页"系统断点"没勾 | 勾上, 重新 debug_init |
| DLL 加载时到处停 | 事件页 DLL 事件没关 | 不勾 DLL 加载/卸载 |
| 停在系统断点 (ntdll) | **正常!** = 登记窗口 | 正常流程: xadd + xdbg + xkeep 后 F9 |
| F9 后长时间无反应也没框 | init 在慢跑 (VMP 解密数 G) | 等 1-3 分钟, 再 xobs 看事件流 |
| **F9 后停在 VMP 区任意指令, 放行挪一小段又停** (逐异常交付形态) | **x64dbg.ini 被蓝屏重置 = 异常变首轮中断** | 按「ini 重置坑」核对 ini + GUI 重配 (次轮异常+调试目标); **别误诊成插件/断点残留** |

## 标准作战流程 (人只提供路径, 其余 Claude 全自动)

**人提供两样**:
1. **工具目录绝对路径** — 默认 = skill 自带 `~/.claude/skills/wx-flow-2/tools/wx-dbg/` (一般不用问); 只有用户明说工具装在别处才采用用户的路径, 并先跑 xstatus 核对 sys hash
2. 目标 exe 路径 (人开好 x64dbg + VSCode 已重启使 MCP 上线 — 这步无法自动化, 桥在 VSCode 启动时绑定)

**Claude 自动执行** (全部 MCP, 人只看):
```
xstatus (绝对路径下) → 全绿? → debug_init <目标exe> → debug_get_state 确认 paused
→ xadd <目标pid> + xdbg <x64dbg pid> + xkeep 1
→ debug_run (F9) → 等空白框/观察 → xobs 拉事件流 → 按故障树解读
```
1. 人开 x64dbg → MCP debug_init 目标 exe → **debug_get_state 确认 paused** (铁律: 未停稳不登记)
2. `xadd <目标pid>` (隐身链+装钩) + `xdbg <x64dbg pid>` (隐藏调试器进程) + `xkeep 1` (学习模式, 拦死退出)
3. MCP debug_run (F9) → 判定绕过应触发: 空白错误框 (VMP init 正常终点) 或无框
4. `xobs` 拉 OBS 全文 — 看 PROBE/TERM/HARDERR 行序 = 引擎侧全部事件
5. 学习模式解剖: 标本死不掉 (keep 拦死全部终止入口), 挂着慢慢查
6. **收尾**: `xkeep 0` → `xclean` → x64dbg debug_stop → 全部死透才能 xstop

## 观测数据解读 (xobs 输出)

- `PROBE QIP class=7/30` = 调试端口/句柄探测 (谎言应答) / `st=C0000005/80000002` 异常试探 = **透传真值** (v.55 修)
- `NtQueryObject class=2 TO=/TH=` = DebugObject 计数探测 (归一 1/1, v.52)
- `HARDERR swallow` = VMP 判定触发后的 csrss 代弹被吞 (v.27); 零 HARDERR = 判定从未触发 = 全过
- `TERM BLOCKED / THREAD-TERM BLOCKED` = 终止拦截生效; `int3/EXC 80000003` = 自毁链
- `dc` → detbuf.bin = HARDERR 瞬间 caller 前 64KB 代码 (capstone 分析判定引擎)

## 铁律 (全部血训, 违反即蓝屏/0xCE)

1. **stop 驱动前标本必须死透** (tasklist 确认; 杀不掉 = 重启) — 否则 0xCE
2. **add 前目标必须 paused** (debug_get_state 确认)
3. **弹窗留给用户点** (硬错误框属主 = csrss, 不是目标进程)
4. **部署只用 deploy.sh / MCP xdeploy 流程** (清场→hash→stop→部署→load), 禁手工散敲
5. **崩溃取证**: CrashDumpEnabled=1 + pagefile ≥16G → MEMORY.DMP → `cdb -z + ln/db + 本机 ntoskrnl 对位法` (base=0x140000000) 字节级定案
6. **钩未文档化函数前先考 ABI**: 本机 ntoskrnl 静态反汇编看参数使用 (历史教训: PspTerminateProcess 原生 4 参, 2 参钩 passthrough 把退出码当线程指针 → 0x3B 八连)
7. **每轮实验隔离一个变量** — 盲打重试 = 烧蓝屏次数

## ☠️ 僵尸标本清理 (独立铁律 — 0913 深夜双僵尸血训, 用户点名重点)

- **清理窗口只有一个 = 每轮收尾时立刻杀**: `keep 0 → debug_stop` 之后**马上** `taskkill //F //IM <标本>`。此刻终止状态机未锁死,能杀掉。**拖到下一轮 = 僵尸** — 内核终止状态机锁死后 taskkill/Stop-Process/wmic 全部静默失败 ("没有此实例在运行"但 tasklist 还显示),用户态无解,只能重启 VM
- **keep 1 是僵尸制造机**: 拦截退出 = 标本不死 = 终止流卡死风险。开 keep 1 前想清楚"这轮结束标本怎么死"; 用完立刻 keep 0 + 杀,绝不带着活标本开下一轮实验
- **僵尸 = 部署闸门**: 僵尸线程仍穿驱动钩子页,带僵尸 stop/换驱动 = 0xCE 蓝屏 (实锤)。部署前 `tasklist` 必查全部标本名,有僵尸 = 先重启 VM
- **xclean 只清 test1** (内置匹配名单) — zenith 等其他标本要手动 `tasklist //FI` + `taskkill //F`,验证以 tasklist 消失为准
- **判定成功≠可以不清**: "程序还活着留着有用"是错觉 — 锁死后的僵尸不产生任何观测价值,只产生蓝屏风险

## 代码规范 (v.63 起)

- 池 tag 一律走 `Common/PoolTags.h` 集中登记 (禁语义可读 tag / 禁裸字面量 / alloc-free 同常量) — BigPool 扫描器可按 tag 点名驱动
- 暴露面定期自审: 池 tag / 服务注册表键 / 设备名 / 系统线程起始地址 / 对象类型名 — Python ctypes 可从用户态模拟目标视角枚举

## 已知天花板 / 备案

- keep-alive × 长寿标本 = PatchGuard 迟早抓 (0x109 实锤) — 标本活了 >1h 心里有数
- PTE 补丁写穿全局 nt 页 (dump 实锤) = PG 长期风险备案, v.55 时代长期实测无 0x109
- KiDispatchException 钩已撤 (v.42, PG 核心监控成员) — BpIntercept #DB 通道失效中, 需要 PG-safe 重接
- MCP server 输出 UTF-8; bp_console 自身横幅版本 ≠ 驱动版本 (驱动以 sys hash 为准)
