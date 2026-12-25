---
name: case-yonghengzhengban-huiyue
description: "易语言 + MapoEngine Professional v2.2.0（.mapo/.mapo2、.text 磁盘 0 字节）无卡静态定性：DIE 认不出壳，靠段名+版本串定性；判决被 mapo 单函数虚拟化、VM 工作区读即挂死，flow-3/flow-6 特征全失效，emb_A 被证伪为 OpenSSL 错误码表。触发词：永恒正版、慧跃、game.exe、MapoEngine、mapo v2.2.0、.mapo 壳、麻婆壳、E2EE_IDR_DLL、licvip1.maposafe.com、单函数虚拟化"
metadata:
  version: 1
  case: "逆向/Windows/YonghengZhengban_Huiyue"
---

# 永恒正版（无敌版）— 逆向流程

> 证据来源：`.claude/CLAUDE.md`（19KB 接力账本，成功结果）+ `03_分析记录/attempts.md`（失败与试错）+ `README.md` + `worklogs.md`。
> `05_报告/` 与 `03_分析记录/notes/` 在本案例**为空目录**，无报告、无 E 编号笔记，全部判据取自上述两文件与 `_tmp/*.txt` 实测输出。

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标/包名 | 永恒正版(无敌版) `game.exe`；无包名（PE32 x86 / Subsystem GUI / MFC 静态链接） |
| SHA256 | `28702E1271AB6FB219B522228CC7A065E8FCF93FBE42FFCAAB573F4B655A542D`（12,001,280 B） |
| 引擎 | E01 易语言（`www.dywt.com.cn` + 「支持库」文案 + `WTWindow` @0x75A431）；壳层另载 OpenSSL 库(emb_A) 与 JS 引擎(emb_B) |
| 验证 | A03 MAPO 麻婆（`licvip1.maposafe.com` → `43.240.72.43`，DNS 缓存残留）；副判 A09 云端下发（`e量子自动更新器` + JS 引擎） |
| 壳 | P04 MapoEngine Professional v2.2.0（`.mapo`×2 + `.mapo2`；`.text` 磁盘 SizeOfRawData=0；EntryRVA 0x1441EBF 在壳内） |
| 结果 | 静态定性闭环；判决=本地零依赖 + 单函数虚拟化 + VM 工作区防读 → 未拿下。转持卡路线（flow-06 A） |

## 1. 流程总览

```
1 入库+SHA256 → 2 DIE 扫描(无壳命中) → 3 手写 PE 解析(Entry 0x1441EBF) → 4 区段指纹(.mapo/.mapo2)
→ 5 .rsrc 版本串命中 MapoEngine v2.2.0 → 6 RT_VERSION 定易语言+厂商 → 7 RT_DLL 资源提取(2,986,414 B)
→ 8 节区熵(.mapo 7.909 / .rsrc 7.992) → 9 中文字符串扫描(12296 条，全密文噪声)
→ 10 mapo 段 dump(8.8MB + 0x25000 表 + 4KB) → 11 导入表核查(每 DLL 只留 1 函数)
→ 12 无卡启动到登录框 → 13 枚举控件(7 控件 + 1 隐藏) → 14 坐标点击失败 → 15 BM_CLICK 生效出「错误」
→ 16 卡密 32 位本地先验 → 17 隐藏钮「进入软件」绕过失败 → 18 TCP/DNS 零命中定本地判决
→ 19 pe-sieve dump1(23.9MB) → 20 dump2 与 dump1 仅 6 页差异 → 21 全内存 UTF-16 扫(0x01D82952)
→ 22 可执行私有区扫描(0 区；PE 头被抹 head=98c07e74) → 23 70 PE 映像中 2 个未链接嵌入 PE
→ 24 emb_A 初判 VM 执行器 → 25 emb_B 判 JS 引擎 → 26 frida hook MessageBoxW 得 ret 0xF25BAD
→ 27 时间/文件/注册表/网络 API 全零命中 → 28 VirtualAlloc 抓 VM 工作区(58020 B RWX)
→ 29 VM 区读取挂死 → 30 MessageBox 栈快照 + 696CFF36 标记 → 31 栈回溯 0x778283E0 实为 bsearch
→ 32 flow-3 载窗派发器 0 命中 → 33 0x400084 疑似 ref 表未证实 → 34 flow-6 FF2485 156 处全误报
→ 35 emb_A 证伪为 OpenSSL 错误码表 → 36 防护手段全试尽 → 37 三条硬约束叠加定持卡路线
```

## 2. 分步详解

### 阶段 A · 入库、静态定性与密文段（步 1-11）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 原件入库 | SHA256 计算 | 12,001,280 B；`28702E12…655A542D` | `01_原始文件/` + `SHA256SUMS.txt` |
| 2 | 壳识别 | `diec.exe`（归档自带 v 库） | 只报 `PE32 / MS Linker 6.00 / MSVC 12.00[VS6.0] / Video for Windows`，**无壳命中** | 判 DIE 不可用于本目标 |
| 3 | PE 结构解析 | `scripts/pe_recon.py`（手写） | PE32 / ImageBase `0x400000` / EntryRVA `0x1441EBF` / Subsystem GUI | `_tmp/pe_structure.json`、`_tmp/recon_report.json` |
| 4 | 区段指纹定性 | 读 Section Header | `.mapo`(VA 0xBDE000) + `.mapo`(VA 0x1729000) + `.mapo2`(VA 0x174E000)；`.text` SizeOfRawData=**0**、VSize=0xBDD000 | `02_反编译产物/mapo_sections/` |
| 5 | 壳版本确认 | `.rsrc` 内 ASCII 搜索 | 命中 `MapoEngine Professional v2.2.0` | 壳型 P04 定案 |
| 6 | 引擎语言定性 | RT_VERSION + 标记串 | 杭州慧跃网络科技有限公司 / game Module / `1.5.2.0` / OriginalFilename=game.exe；串 `www.dywt.com.cn` + 「支持库」 | E01 易语言 |
| 7 | 嵌入资源提取 | `scripts/res_extract.py` | RT_DLL `E2EE_IDR_DLL` **2,986,414 B**，头 `05 00 00 00 5D 00 00 00 01 00 A6 86` 后即高熵，**非 MZ** | `_tmp/res/res_DLL_E2EE_IDR_DLL_ID_2052.bin` |
| 8 | 熵剖面 | `scripts/entropy_check.py` | `.mapo` **7.909** / `.rsrc` **7.992** | 证实全密文 |
| 9 | 字符串扫描 | `scripts/str_scan.py`（UTF-16LE） | 12,296 条中文，除 MFC 库文案（`0xB4A55E` 起「出现了未知的错误/打开文档失败…」）外全是密文噪声 | 判界面/授权文本在 `.mapo` 内 |
| 10 | mapo 段 dump | `scripts/dump_mapo.py` | 8.8MB 主密文 + `0x25000` 元数据表（表头 `00400000 00BDD000` + RVA 表 `0x4986A1/0x498649/0x4986A8…`）+ 4KB `.mapo2` | `.mapo_va00BDE000_8802304.bin` 等 3 个 |
| 11 | 导入表核查 | PE 导入目录解析 | 每 DLL 只留 1 函数，kernel32 仅 `LoadLibraryA`/`GetProcAddress`/`GetModuleHandleA`，其余运行时解析 | 解释步 9 静态串断链 |

### 阶段 B · 运行态与触发方式（步 12-18）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 12 | 无卡启动 | 直接运行 | 5-6 s 到登录框，`MainWindowTitle=登录`，WS≈34 MB | 壳跑通、`.text` 已解密 |
| 13 | 控件枚举 | `enum_all_windows.ps1` / `login_probe*.ps1` | `#32770` 标题「登录」：`公告`/`卡密`/Edit(id=1006)/`登录`(h=36)/`登录`(h=109 背景层)/`换绑`/`进入软件`(隐藏) | `_tmp/probe7.txt` |
| 14 | 坐标点击 | `mouse_event` + `PostMessage WM_LBUTTONDOWN/UP` | **无效**，窗口无变化无网络；登录钮被前景大按钮 `(94,231)-(468,340)` 遮挡 | `_tmp/login_probe4.txt` |
| 15 | 按钮触发 | `SendMessage(btn, BM_CLICK=0xF5)` | **生效**：1.5 s 后弹「错误：该软件已停止使用」 | `_tmp/click_probe.txt`（含 Static 文本） |
| 16 | 卡密长度先验 | 空卡 + 32 位假卡各点一次 | 空卡 → 「请输入32位卡密!」；32 位 → 「该软件已停止使用」 | 32 位校验在本地 |
| 17 | 隐藏按钮绕过 | 点击 `进入软件`(vis=False) | 仅 `vis` 变 True，仍弹「错误」→ 该钮非后门 | `_tmp/bypass_probe.txt` |
| 18 | 判决来源判定 | `Get-NetTCPConnection` 80 ms 轮询 + `Clear-DnsClientCache` | **零 TCP 连接、零 `licvip1.maposafe.com` 解析** → 判决是本地 | 判 A03 授权层未参与本次流程 |

### 阶段 C · dump 与内存模块（步 19-25）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 19 | 登录框态 dump | pe-sieve 0.4.1.1 `/dmode 3 /imp 1`（pid 13800） | 23.9 MB realigned；`.text` 部分解密（尾部 5.3-5.9 熵明文，中部一批 8.00 熵页仍密文）；11 个 `.shc` 植入区段 | `_tmp/pesieve1/process_13800/400000.game.exe` |
| 20 | 点登录后 dump | 同上（pid 872） | 与 dump1 **仅 6 页差异**（`0x94F000/0x950000/0x954000/0x956000/0x959000/0xA7A000`），且 6 页均**不含**「停止使用」 | `_tmp/pesieve_login/process_872/` |
| 21 | 全内存串定位 | UTF-16 扫描 96.7 MB / 378 区 | 「该软件已停止使用」@ **0x01D82952**，落在 `0x1D70000` RW 私有区(685 KB)；同区有 `licvip`/`maposafe`/`该软件已停止使用` | `02_反编译产物/validate_sdk/region_1D70000_A7000.bin` |
| 22 | 可执行私有区扫描 | `VirtualQueryEx` 全量枚举 | **无 MEM_PRIVATE 可执行区**；主模块 `0x401000` 整块 RWX 且 PE 头被抹（head=`98c07e74`，非 MZ）；候选 E2EE 区 `0x1843000` size=0x30C000 prot=WCX 熵 **7.96** 仍密文 | 证 mapo 反 dump |
| 23 | 内存 PE 映像扫描 | `scripts/scan_pe_mem.py` | 70 个 PE 映像，2 个**未链接嵌入 PE**（base 非页对齐，LoadLibrary 不可见）：A@`0x00569292`(0x130000)、B@`0x007D06C0`(0x58000) | `02_反编译产物/embedded_pe/emb_A_569292.dll`、`emb_B_7D06C0.dll` |
| 24 | emb_A 初次定性 | `FF 24 85` 特征计数 | 命名 A 内**55 处** `jmp [eax*4+disp32]`，初判「mapo VM 执行器」 | 此判断后被步 35 证伪 |
| 25 | emb_B 定性 | 字符串提取 | 大批 JS 错误模板串（`Object.prototype.toString.call(a)` 等）→ **JS 脚本引擎**；同时含 `e量子自动更新器`、`是否要进行更新?` | 引出 A09 云端下发副判 |

### 阶段 D · frida 动态追踪（步 26-31）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 26 | 判决点定位 | `frida_msg.py` hook `MessageBoxW` | 精确返回地址 = **0xF25BAD**，落在 `0xF25B50-0xF25BC0` 的 `eb 03`/`eb d7`/`e9 xx` 密集区 → **判决函数整体在 VM 内，无明文 x86 分支可 patch** | `_tmp/` frida 脚本组（12 个 .py + 6 个 _run.ps1） |
| 27 | 排除外部输入源 | hook 时间/文件/注册表/网络 API | `GetLocalTime`/`GetSystemTime`/`GetSystemTimeAsFileTime`/`GetTickCount`/`CreateFileW`(非 system32)/`RegOpenKeyExW`/`RegQueryValueExW` **全部零命中** | 判据=编译进 VM 的常量或 VM 内临时解密数据 |
| 28 | VM 工作区捕获 | hook `VirtualAlloc` + 分配点回溯 | 点登录瞬间 `VirtualAlloc(0x5670000/0x5750000, 58020 B, PAGE_EXECUTE_READWRITE)`；分配点 ret=`0xD38B65`；bt=`0xD38B65 → 0xD3ADD7 → 0x778283E0` | `_tmp/probe7.txt` 时间线 t3 出框 |
| 29 | VM 区读取尝试 | frida `Memory.readByteArray` / 外部 RPM | **两条路都挂死**；弹窗结束后该区 state=65536（MEM_FREE） | 微观抓取此路不通 |
| 30 | 弹窗参数与栈快照 | hook 内读寄存器+栈 | `esp=0x19B458`；`[sp]=0xF25BAD`（**前 5 字节非 call，为 VM 伪造压栈**）`[sp+4]=0` `[sp+8]=0x19D300`(栈上构造正文) `[sp+0xC]=0xD199F4`(caption「错误」，主模块数据段)；`ESI=0x57500C5` `EBX=0x5750000`；栈标记 **`696CFF36`** 出现 2 次 @sp+0x70/sp+0x90，与 mapo 元数据表 TimeDateStamp 一致 | VM 上下文结构关键锚 |
| 31 | 调用链澄清 | 反汇编 `0x778283E0` | `imul eax,[ebp+0x14]` + `add eax,ebx` + `call [ebp+0x18]` + `pop ecx`×2 → 是 **bsearch 内部返回点**，此前「易语言支持库派发 VM」判断作废 | 修正后的栈帧图 |

### 阶段 E · 证伪与回退（步 32-37）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 32 | flow-3 载窗派发器搜索 | 特征 `6A006A006A016A006A00` + `8B4C240C` | 前者全内存 **0 命中**；后者 402 处按「≥4 push 常量 + ≥1 push 1 + call」筛出 `0x5E5F11`/`0x5FF1D2`，反汇编确认均为字符串处理 | 载窗链找不到，疑同被虚拟化 |
| 33 | 窗体 ref 表候选 | 强约束扫描（≥5 连续 dword，高字节同且非 0） | `0x400084` 命中 **33 个连续 `0x32xxxxxx`**，位于 DOS stub(`0x400078`) 与 PE 签名(`0x400128`) 之间；表前 `0x400080=0x6155015D`；flow-3 Entry1=dword[基址+8]→`0x323B6019` | **未证实**：无派发器交叉验证 |
| 34 | flow-6 VM 调度器特征 | `FF 24 85` 逐项取 disp32 读表 | 全进程 **156 处**、emb_A 内 55 处，disp32 **全部落在 `0x100xxxxx` 未映射区**；按「表项同段」筛选 **0 个候选** | 2018 版 37-handler 特征在 v2.2.0 不成立 |
| 35 | emb_A 身份证伪 | 静态反汇编 RVA `0x91210` | `cmp eax,0x43`(68 项) + `jmp [eax*4+0x100913CC]`；68 项 6 字节桩 `mov eax,<imm32>; ret`，imm32 落 `0xF1D28/0xF1D48…` 处为 ASCII `proxysubjname violation`/`Issue Certificate`/`Invalid certificate`；default 分支 `push eax; push 0x100F1D14; push 0x64; push 0x10122E00; call 0x10057120` = snprintf 风格错误格式化 | **emb_A = OpenSSL 错误码→字符串查表，不是 VM 执行器** |
| 36 | 防护/旁路全试尽 | 逐一实测 | `MemoryAccessMonitor` 监控 0x1843000/0xBDE000 → 进程挂死（page guard 风暴）；`MessageBoxW` 改返回 6 → 不弹窗但也不继续，无 `CreateWindowExW`；扫 `68 F4 99 D1 00` → 0 命中；搜 7 处落 `0xF25000-0xF25FFF` 的 dword → 全密文误报；`Set-Date` → `A required privilege is not held`（无 SeSystemtimePrivilege），未验证；`HKCU\Software\Maposafe` 两个数字子键 `2523307647`/`2523308239` **无值** | attempts.md #6-#15 + CLAUDE.md 旁路表 |
| 37 | 收尾判定 | 三约束叠加 | ①壳：mapo v2.2.0 全函数虚拟化，flow-3/flow-6 特征全失效，VM 区防读；②卡：无真实卡 → 无法验证任何 patch、拿不到云端协议样本；③功能：疑云端下发 JS → 破判决也是空壳 | 转持卡路线（flow-06 A：轨迹录制 + `mapoSafeApi` 提取） |

## 3. 关键判据

1. **壳是 MapoEngine v2.2.0，不是靠 DIE 定的**——`diec.exe` 只报 `PE32/MS Linker 6.00/MSVC 12.00/VS6.0/Video for Windows`，零壳命中；定性靠两条独立证据 + 一条结构证据：Section Header 里 `.mapo`×2 + `.mapo2` 三段名，以及 `.rsrc` 内 ASCII 直接写着 `MapoEngine Professional v2.2.0`。同一份文件里 `.text` 的 `SizeOfRawData=0` 而 `VirtualSize=0xBDD000`，`EntryRVA=0x1441EBF` 落在 `.mapo` 尾部——三条一起才闭环。
2. **「该软件已停止使用」是本地判决，且不在主模块任何已解密页**——TCP 80 ms 轮询零连接、清 DNS 缓存后 `licvip1.maposafe.com` 零解析；dump1 与 dump2 相差仅 6 页且 6 页全不含该串；串实体只在 `0x01D82952`（`0x1D70000` RW 私有区 685 KB）。配合 hook 时间/文件/注册表 API 全零命中，判据只能是「编译进 VM 的常量或 VM 内临时解密数据」。
3. **判决点被单函数虚拟化，可直接验证**——`MessageBoxW` 的返回地址精确是 `0xF25BAD`，而该地址前 5 字节是 `eb 03/eb d7/eb eb/02 eb/84 eb/00 eb/00 e9` 这类无意义跳转，**不是 `call`**，说明返回地址由 VM 伪造压栈；该地址位于 `0xF25B50-0xF25BC0` 的桩链密集区，没有明文 x86 分支可 patch。
4. **emb_A 不是 VM 执行器，是被 OpenSSL 撞脸的**——`0x10091210` 处 `cmp eax,0x43` 后 `jmp [eax*4+0x100913CC]`，表 68 项、每项 `mov eax,<imm32>; ret`，imm32 全部指向 ASCII 错误串（`proxysubjname violation`/`Issue Certificate`/`Invalid certificate`），default 分支走 `push 0x100F1D14; push 0x64; push 0x10122E00; call 0x10057120` 的 snprintf 格式化。这是「错误码→错误串」查表，与 VM handler 表形态不同。
5. **VM 工作区被主动防护**——`VirtualAlloc(0x5750000, 58020 B, PAGE_EXECUTE_READWRITE)` 分配点 ret=`0xD38B65`；frida 同进程 `Memory.readByteArray` 与外部 RPM 两条读取路线都令目标挂死，弹窗后该区变 `MEM_FREE`(state=65536)。读不到 = 无法直接 dump handler 语义，这是本案例唯一没绕过的物理障碍。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 用 DIE 定壳 | `diec.exe` 对 mapo v2.2.0 **零命中**（不在其特征库）。必须改走「段名 + `.rsrc` 版本串」双指纹 |
| 用真实鼠标点击登录（`mouse_event`）/ `PostMessage WM_LBUTTONDOWN` | 全部无效。易语言登录按钮被前景大按钮 `(94,231)-(468,340)` 遮挡，坐标点击落到底层大钮。唯一生效方式是 `SendMessage(btn, BM_CLICK=0xF5)` |
| 以为隐藏按钮「进入软件」是后门 | 实测点击后仅 `vis` 变 True，仍弹「错误：该软件已停止使用」，无主界面。不是绕过点 |
| 以为 `.text` 解密后能静态扫到授权串 | dump1 里 `.text` 只部分解密（尾部明文、中部一批 8.00 熵页仍密文），「停止使用」在主模块两个 dump 里 **0 命中** |
| **emb_A = mapo VM 执行器**（基于 A 内 55 处 `FF2485` 的初判） | **已证伪**。`0x100913CC` 那张 68 项表是 **OpenSSL 错误码→错误字符串查表**，emb_A 是网络/加密库，不是 VM 执行器 |
| 「易语言支持库在派发 VM」（栈回溯 `0x778283E0`） | **已修正**。反汇编确认 `imul/add/call [ebp+0x18]/pop ecx` 是 **bsearch 内部返回点**，栈回溯把 bsearch 的比较回调帧混进来了 |
| flow-3「劫持载窗派发器」路线 | 核心资产找不到：`6A006A006A016A006A00` 全内存 0 命中；`8B4C240C` 402 处筛出的 `0x5E5F11`/`0x5FF1D2` 反汇编均为字符串处理。且 flow-3 第 4 条判据（主界面功能纯本地）不成立 |
| flow-6「`FF 24 85` = VM 调度器」特征 | v2.2.0 上**全部失效**：全进程 156 处、emb_A 内 55 处，disp32 全落 `0x100xxxxx` 未映射区，按「表项同段」筛 0 个候选。flow-6 原文已预警过版本差异 |
| `0x400084` 的 33 个连续 `0x32xxxxxx` = 窗体 ref 表 | **未证实**。位于 DOS stub 与 PE 签名之间的 header 空隙，形态像「把表藏进空隙」，但没有派发器可交叉验证，不能当结论用 |
| `MemoryAccessMonitor` 监控 `0x1843000`/`0xBDE000` 抓解密瞬间 | 目标进程**挂死**（page guard 风暴）。page guard 在 mapo 下不可用 |
| 把 `MessageBoxW` 换成「直接返回 6」跳过判决 | 程序不再弹窗，但**也不继续**，无 `CreateWindowExW` 调用 → 弹窗是阻断式设计，返回码伪造无效 |
| 改系统时间绕过时间校验 | `Set-Date` 报 `A required privilege is not held`（token 无 SeSystemtimePrivilege），**未验证**，不能记为已排除 |
| 以为注册表里存着授权态 | `HKCU\Software\Maposafe` 两个数字子键 `2523307647`/`2523308239` **无值**；`HKCU\Software\360Game5` 的 `LastUninstallTime=2026-11-01 16:42:02`、`pid_cmd=se_pack` 与本目标关系待定 |

## 5. 可复用到别处

1. **DIE 认不出壳不是「无壳」，是特征库过期**。壳定性走三段替身证据：Section Header 段名形态 → `.rsrc`/`.rdata` 内厂商版本 ASCII → 关键节 `SizeOfRawData=0` 且入口 RVA 落在该节内。这三条同时成立即可定性，不必等 DIE 更新。
2. **按钮点不动先怀疑遮挡，不是怀疑反自动化**。枚举子控件时把每个 `Button` 的 `rect` 打印出来，就能看见「h=109 的前景大钮」压在「h=36 的真按钮」上。坐标点击必然失效，`BM_CLICK` 直达事件处理。这一条对所有易语言/资源对话框壳都成立。
3. **判「是否联网判决」要连 DNS 缓存一起清**。只看 TCP 连接会漏掉「域名解析过一次就缓存」的情形；反过来，`licvip1.maposafe.com → 43.240.72.43` 这类 DNS 缓存残留只能说明历史配置，不能说明本次请求，两件事要分开记。
4. **同名调度器特征（`FF 24 85` / `jmp [eax*4+disp32]`）在编译器产物里满地都是**。看到计数高先别定性，逐项取 disp32 去读表：表项落在未映射区 = 误报；表项内容是 `mov eax,imm32; ret` 桩 + imm32 指向 ASCII 串 = 查表函数（OpenSSL 错误表、错误码映射都长这样）。emb_A 就是被这条撞脸的。
5. **VM 工作区被防读时，价值最高的不是硬 dump，是「VM 出口+栈标记」**。`MessageBoxW` 的 ret 伪造值、`ESI/EBX` 指向工作区、栈上两次出现的 `696CFF36`（与壳元数据表 TimeDateStamp 同值），组合起来足以画出 VM 帧边界，比盲目扫可执行私有区高效得多——本案例扫出来 0 个 MEM_PRIVATE 可执行区，主模块还整块 RWX 且 PE 头被抹（head=`98c07e74`）。

## 6. 产物清单

```
02_反编译产物/mapo_sections/.mapo_va00BDE000_8802304.bin      8.8MB 主密文
02_反编译产物/mapo_sections/.mapo_va01729000_151552.bin       0x25000 元数据表（00400000 00BDD000 + RVA 表）；另 4KB .mapo2_va0174E000_4096.bin
02_反编译产物/embedded_pe/emb_A_569292.dll (+.raw.bin)         0x130000，OpenSSL 网络/加密库（勿当 VM 执行器）
02_反编译产物/embedded_pe/emb_B_7D06C0.dll (+.raw.bin)         0x58000，JS 脚本引擎 + e量子自动更新器 文案
02_反编译产物/validate_sdk/region_1D70000_A7000.bin            685KB 堆区，含「该软件已停止使用」/licvip/maposafe（附 8KB region_1F6E000_2000.bin）
02_反编译产物/emb_c_1843000/region_1843000_30C000.bin          3.1MB 候选 E2EE 密文区（熵 7.96，无 MZ 头）
03_分析记录/_tmp/pesieve1/process_13800/ + pesieve_login/process_872/    dump1 登录框态(23.9MB realigned + 11 个 .shc) / dump2 点登录后（差 6 页）
03_分析记录/_tmp/res/res_DLL_E2EE_IDR_DLL_ID_2052.bin          RT_DLL 2,986,414 B（头 05 00 00 00 5D …，非 MZ）
03_分析记录/_tmp/{click,bypass,login,probe7,probe8,time}_probe.txt    触发方式与时间线实测存档
03_分析记录/_tmp/{recon_report,pe_structure}.json              PE 结构与段表
03_分析记录/scripts/{pe_recon,res_extract,dump_mapo,entropy_check,str_scan,scan_pe_mem}.py   静态解析与段/资源/熵
03_分析记录/scripts/frida_*.py (12 个) + frida_*_run.ps1 (6 个)       MessageBoxW/API hook、栈帧、VM 区捕获
03_分析记录/scripts/login_probe{,2,3,4}.ps1 bypass_probe.ps1 enum_all_windows.ps1
.claude/CLAUDE.md                                               wx 体系接力账本（成功结果唯一权威副本）
03_分析记录/attempts.md                                         失败与试错清单（#1-#15）
```
