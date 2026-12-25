---
name: case-fishingorange
description: "双版本字节差分定位语义改动（4 字符串 + 1 处 je→nop）、超克 /v3 HTTP 授权链与大漠 dm.Reg 注册码改写、补丁器自定位与越界护栏的完整交付流程；触发词：FishingOrange、路亚、大漠注册码、je→nop、0x362EF、dm.Reg vtable 0x564、超克 /v3/obtainSoftware"
metadata:
  version: 1
  case: "逆向/Windows/FishingOrange"
---

# FishingOrange 路亚（2.83 原版 → 2.86 逆向版）— 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标/包名 | FishingOrange 路亚 钓鱼辅助客户端（`FishingOrange_路亚2.83.exe` 原版 / `…2.86.exe` 对照版） |
| SHA256 | 2.83 `CBFBFCA7DA9C44073865DC46719074E4071EF0886B04E5A923CEDBBD665CD182`<br>2.86 `CE04BC57949083056F8796D2D937D9B0B6CC1BE36DBDDBC34AF0D1932A08778D`<br>补丁产物 `D5E321777D2DC2CD4BD66B6115C1A982B2A0CD390B9D08344264C32E3B8B3D83` |
| 引擎 | **E01** 易语言静态编译 + **E12** 大漠 COM / 驱动附着体 |
| 验证 | **A07**（超克/2018k `/v3/*` HTTP REST 卡密；归档 case-index 记作 A00，冲突见 §4） |
| 壳 | **P00** 主程序无壳（内嵌载荷含 UPX 节与 `.vmp` 字符串，不构成主程序壳） |
| 结果 | 已交付：2.83 → 换大漠注册码/附加码 + 强制走自有后台 + 版本串改 2.86，6 个改动点全部落地 |

## 1. 流程总览

```
1 建目录/入库原件(2.83) + SHA256
   → 2 全量归档两版目录(104/105 文件, 541.7/555.9 MB) + SHA256SUMS
   → 3 PE 画像 + 字节差分 + 字符串差集（→ 差集=4）
   → 4 配置块转储 + 内嵌 PE 扫描 + 常量定位（softwareId/aesPass 明文）
   → 5 位移映射 + 字符串 xref + 伴随文件画像
   → 6 NOP 补丁点枚举（→ 全文仅 1 处）
   → 7 唯一锚点位移测定 + 差异性质分类（→ 0x2DBC9 之后逐字节相同）
   → 8 dm.Reg 调用点反汇编还原 + slack 校验
   → 9 服务端端口联通性实测（20180/8080/80 全 OPEN）
   → 10 语言定性（易语言静态编译，7 项结构证据）
   → 11 写补丁器 patch_283_redirect.py 并出补丁版
   → 12 交叉验证：补丁版 vs 2.86 四站点逐字节一致
   → 13 后台只读实测 /v3/obtainSoftware（Server: Chaoke/3.0(py)）
   → 14 上机崩溃 0x427FE2 → 定位补丁器 off-by-one → 改按串 VA 自定位 + 越界护栏
   → 15 版本串改 2.86（2 处，各改 1 字节）
   → 16 大漠两条加载路径证实 → 合并出唯一入口 一键启动.bat + 沙箱 3 用例
   → 17 打成品目录并补齐 qdsz\dm.dll
   → 18 客户包脱敏 + 构建期硬门禁（工程文档/包内 bat 数/exe 数）
   → 19 ZIP 可复现（条目时间戳固定，连跑两次同哈希）
   → 20 驱动 HashMismatch 根因取证（填充改坏 Security 目录 Size）
   → 21 服务端加固（/admin 免认证 + adminToken 轮换）+ 交付归档
```

## 2. 分步详解

### 阶段 A：画像与差分（步 1–7）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 入库原件 | intake 脚手架 | 2.83 SHA256 `CBFBFCA7…182` | `01_原始文件\` |
| 2 | 全量归档两版 | robocopy + 哈希清单 | 104 / 105 文件，541.7 / 555.9 MB | `v2.83_原版\`、`v2.86_逆向版\`（含 `SHA256SUMS.txt`） |
| 3 | PE 画像 + 字节差分 + 字符串差集 | `pe_profile.py`（pefile/lief） | i386/PE32、Linker 6.0、ImageBase `0x400000`、`Characteristics 0x010F`(RELOCS_STRIPPED)、无 CLR、无 TLS；**字符串差集 = 4** | `FishingOrange_pe_profile_20261015.log` |
| 4 | 配置块转储 + 内嵌 PE 扫描 + 常量定位 | `deep_scan.py` | `.data` 10.8 MB / 熵 **7.454**；全文件内嵌 **10 个 PE**；`softwareId=48D5A30A…`、`aesPass=C4714F62…` 两版皆明文 | `FishingOrange_deep_20261015.log` |
| 5 | 位移映射 + 字符串 xref + 伴随文件画像 | `xref_shift.py` | 伴随件：`dm.dll`/`DmReg.dll`(x86)、`ec2h1.dll`(x64 10.5 MB)、`qd\bhqd.sys`(x64 + 501.4 MB 填充)、`TP\`/`TP1680\` 找图模板 | `FishingOrange_xref_20261015.log` |
| 6 | NOP 补丁点枚举 | `patch_enum.py` | 全文 `0F 84 1A 00 00 00` 型候选**仅 1 处**，file `0x362EF` | `FishingOrange_patch_20261015.log` |
| 7 | 唯一锚点位移测定 + 差异性质分类 | `align_verify.py` | `0x2DBC9` 之后两版**逐字节相同**；前段有净零插入/删除 → 判定为重编译 | `FishingOrange_align_20261015.log` |

### 阶段 B：授权与大漠链路还原（步 8–10）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 8 | `dm.Reg` 调用点反汇编 + slack 校验 | capstone 静态还原 | `call dword ptr [eax+0x564]`（IDispatch vtable）@`.text 0x2815D`；注册码 VA `0x5D7ACB`、附加码 `0x5D7AF6`；`.rdata` 尾部全零 slack 可用 3702 B（VA `0x63318A`） | `FishingOrange_final_20261015.log` |
| 9 | 服务端端口实测 | HTTP 只读探测 | `:20180`/`:8080`/`:80` 全 OPEN；`Server: Chaoke/3.0(py) Python/3.10.12`；`GET /v3/obtainSoftware` → 200 `{"code":0,"success":true}`，`data` 前缀 `U2FsdGVkX1`(=CryptoJS `Salted__`) | `05_报告` §0.5 |
| 10 | 语言定性 | 结构证据七项 | Linker 6.0 + RELOCS_STRIPPED + 内置命令分发表 `0x474A60`(“mov eax,0x63; call; jmp eax”) + 字符串堆单例 `0x1092BE0` + VC6 `TEXTINCLUDE` + `krnln` 串 0 命中 | 报告 §8 |

### 阶段 C：补丁与交付（步 11–19）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 11 | 补丁器改造原版 | `patch_283_redirect.py`，改前校验 4 站点原始字节 | URL 原位 26B 替换 `0x20A4CC`；`0F 84 1A 00 00 00`→`90`×6 @`0x362EF`；注册码/附加码写 slack 并重定向 4 处 `push imm32` | `…_patched_20261015.exe`（中间件已清理） |
| 12 | 交叉验证 | 逐字节比对 | 补丁版 vs 2.86 在 ①②③④ 四站点**逐字节一致**，余差为重编译噪声 | 报告 §7.1 |
| 13 | 后台只读实测 | curl / HTTP 客户端 | 任意 `machineCode` 均 `code:0`，`data` 为 CryptoJS AES 密文 → 后台可接管、无需改动 | 报告 §0.5 |
| 14 | 崩溃修复 | 反汇编复核 + 护栏断言 | 修后全文件差异 **87 字节**，每处 `push imm32` 只动 3 字节；`add byte ptr [ecx],al` 计数 **0** | 补丁版 `D5E32177…B3D83` |
| 15 | 版本串升级 | 等长原位替换 | `versionNumber` token @`0x1D6287`、显示串 @`0x2118BB`，各只改 1 字节 `3`→`6` | 同上 |
| 16 | bat 合并 + 沙箱验证 | 改写版脚本跑 3 用例 | 缺依赖中止 / 注册失败不阻断 / 注册成功；产物 `CR=LF=45` | `一键启动.bat` |
| 17 | 成品目录补齐 | 目录级复制 | exe 调用 `SetDllPathA("\qdsz\dm.dll",0)`（`.text 0x427F5E`），原版目录**无** `qdsz\` → 必须补 | `qdsz\dm.dll` |
| 18 | 客户包脱敏 + 门禁 | 构建脚本断言 | 包内命中 `替换说明`/`SHA256SUMS`/`工程文档` 即 `exit 9`；包内 bat 数 = 1、exe 数 = 1 | `04_开发改造\工程文档\`（不进客户包） |
| 19 | ZIP 可复现 | 条目时间戳固定 | 连跑两次 ZIP 哈希一致 `9D113CD0…113496`（39.1 MB） | 桌面 + 项目内副本各一份 |

### 阶段 D：收尾勘误（步 20–21）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 20 | 驱动加载失败根因 | `Get-AuthenticodeSignature` + `signtool verify /pa /v` + 自写 Authenticode 哈希复算 | 状态 **`HashMismatch`**（两版相同）；真驱动 59392 B，可选头 `Security` 目录 `Size` 被改写成 525,786,640；复算哈希与 PKCS#7 messageDigest **完全一致** → 签名内容未动，是目录项被改写落在哈希范围内 | 报告 §7.7 / §7.8 |
| 21 | 服务端加固 | SSH + 源码补丁 + systemctl | `/admin` 第 516 行 `q.get('token', CFG.get('adminToken'))` 默认值即正确 token → 改空串；修复后无 token 返回「口令不对」；`/v3/activation` 本就校验（1002/1005/1013） | 报告 §7.9；原始副本 `03_分析记录\_server路亚_原始_20261015\` |

## 3. 关键判据

1. **语义改动只有 6 个点**：字符串差集 = 4（版本串 2 处 + 大漠注册码 + 附加码），NOP 补丁点枚举 = 1（`0x362EF`），第 6 点是目录级 `qdsz\dm.dll` 补齐；三路证据同向，缺一项都不能下这个结论。
2. **42.98 万字节差异是地址重绑不是逻辑改动**：唯一锚点位移测定显示 `0x2DBC9` 之后两版逐字节相同，前段为净零插入/删除的重编译区。
3. **补丁字节自证**：修后全文件差异 87 字节，4 处 `push imm32` 每处只动 3 字节（高位 `0x00` 未变），写后护栏校验「前导 `0x68` + 立即数 = 新 VA + 后随 8 字节与原版一致」，反汇编 `add [ecx],al` 计数 0。
4. **后台可接管**：`GET /v3/obtainSoftware` 返回 200 + `{"code":0,"success":true}`，`Server: Chaoke/3.0(py)`，`data` 以 `U2FsdGVkX1` 开头，与客户端内嵌 CryptoJS（`aesPass=C4714F62…`）配套。
5. **驱动必然加载失败**：`HashMismatch` + 真体 59392 B vs `Security` Size 525,786,640 + 本机 `VirtualizationBasedSecurityStatus=0`、`CodeIntegrityPolicyEnforcementStatus=0`、未设 `testsigning`/`nointegritychecks` → x64 普通 DSE 生效。此项归为强推断，直连观测缺 `CodeIntegrity/Operational 0xC0000428`。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 补丁器把 4 处 `push imm32` 目标偏移**硬编码**，且每组第 1 个大了 1 字节（写 `0x27FDF`/`0x28000`，实为 `0x27FDE`/`0x27FFF`） | 多写的 1 字节吃掉后一条 `push 1` 的 `0x68`，剩下 `00 01` 成 `add byte ptr [ecx],al` @`0x427FE2` → 用户侧报「引用了 `0x80000601` 内存、不能为 written」+「安装驱动失败」；`dm.Reg` 参数同时被踩坏。改为**按原串 VA 在 `.text` 自定位** + 写后越界护栏 |
| 判断「删 `手动安装驱动.bat` 有风险」，先保留 | 深挖四项证据推翻：调用点 `.text 0x427667`（串 VA `0x5D7A57`）确为「执行」；`0x4276F5` call 后直接 `add esp,0x40`，**返回值不判断** → 缺失静默跳过；exe 内 `regsvr32` **0 命中** → 程序不生成它；其全部功能 `regsvr32 dm.dll /s` 已被 `一键启动.bat` 每次覆盖。最终移除，包内 bat = 1 |
| bat 提权块写成 `if %errorlevel% neq 0 ( … echo Set UAC = CreateObject("Shell.Application") … )` | 未加引号的 `)` 提前闭合 `if` 块，`> "%temp%\fo_admin.vbs"` 重定向被整块继承 → 两条 echo 变成 VBS 正文，第 1 行成了提示语 → 运行时 **`缺少对象: 'UAC'`（800A01A8）**。改回 `goto UACPrompt` + `:gotAdmin` 标签结构，并加回归断言「VBS 恰为 2 行且第 1 行是 Set UAC 赋值」 |
| `set MISS=1 )` 的空格被计入变量值 | `%MISS%` 实为 `"1 "`，`if "1 "=="1"` 恒假 → **依赖检查完全失效**，缺文件照跑；改用 `set "MISS=1"` |
| 脚本以 LF 行尾写出、用 `timeout /t 3` 延时 | cmd 对 LF 行尾的括号块解析不可靠；`timeout` 在 stdin 重定向下报 `Input redirection is not supported`；改 CRLF + `ping -n 3 127.0.0.1 >nul` |
| robocopy 把**未打补丁的基线原版 exe** 带进成品目录 | 包内曾同时存在两个 exe，用户可能跑错，ZIP 虚涨到 47.9 MB；改为 robocopy 后立即删基线 exe + 构建输出「包内 exe 数」并核对为 1 |
| 操作者给的 `orangeFishing路亚2.83老版本.zip` 以为能对比版本差异 | 与 `2.83 (2)` **逐字节完全相同**：103 个同名文件哈希全一致，exe 同为 `CBFBFCA7…182`、驱动同为 `36591E76…`；`(2)` 只是浏览器重名下载副本 |
| 把「安装驱动失败」和「收线速度四挡无效」都算到补丁头上 | 补丁只动主 exe 87 字节，`qd\bhqd.sys` 等一字未动。驱动失败 = 签名 `HashMismatch`；四挡是经 `DeviceIoControl` 下发驱动，驱动没加载即空操作；四挡另有一层是崩溃版 exe 踩坏 `dm.Reg` 所在函数（→ 用修复版复测） |
| 「随便卡密都能进」当作服务端漏洞 | `/v3/activation` 本就校验（1002 不存在 / 1005 过期 / 1013 已用/已绑他机），实测 `authId=67442D72…` 回 `{"code":1002}`；那句话是崩溃版 exe 的表现。服务端真实漏洞是 `/admin` **免认证公开**（token 默认值 = 正确值） |
| 归档索引把本案例记为 **A00 客户端信任型** | 报告实测 `/v3/obtainSoftware`、`/v3/activation`、`/v3/replaceBind` + `softwareId`/`aesPass`/`machineCode` + `Server: Chaoke/3.0(py)` 是完整服务端卡密校验，按矩阵硬指纹应归 **A07**；本卡写 A07 并保留此冲突记录 |
| 客户包里留着 `替换说明.txt`（含补丁偏移/新旧注册码/后台地址/x64dbg 断点）与 `SHA256SUMS.txt`（表头自曝「改大漠码+对接自有后台版」） | 操作者确认发客户后全部移出到 `工程文档\`，`一键启动.bat` 标题中性化；构建期扫 ZIP 条目，命中关键词即 `exit 9` |

## 5. 可复用到别处

1. **双版本差分三件套**：字符串差集 → NOP/补丁点枚举 → 唯一锚点位移测定。能在「只改几处」的目标上把重编译噪声与语义改动彻底分开，避免在 183 KB 重编译区里瞎猜。
2. **改 `push imm32` 永不硬编码**：按原串 VA 在 `.text` 里搜 `0x68` 前缀自定位，写完逐点校验「前导字节 + 立即数 + 后随 8 字节」。少一位就是 `add [ecx],al` 级崩溃。
3. **大漠注册码改写模板**：`.rdata` 尾部全零 slack 存放新码（本例可用 3702 B @VA `0x63318A`），再把两处 `dm.Reg` 调用的 4 个 `push imm32` 重定向；`dm.Reg` 走 IDispatch vtable `+0x564`，`dm.dll` 有 `DllRegisterServer`、`DmReg.dll` 有 `SetDllPathA` 两条加载路径可任选。
4. **伴随文件签名取证**：先用系统自带驱动（`disk.sys`/`volsnap.sys`/`mountmgr.sys`/`storport.sys`）校准 Authenticode 哈希变体（排除 `CheckSum`、排除 `Security` 目录项、跳过证书表、不追加长度），再复算目标；「追加填充撑体积」的手法会把你自己的签名搞成 `HashMismatch`。
5. **交付包工程纪律**：构建期硬门禁（关键词命中 `exit 9`、包内 bat/exe 数量断言）+ ZIP 条目时间戳固定 → 同一输入必然复现同哈希，交付可复验。

## 6. 产物清单

```
03_分析记录\
  FishingOrange_pe_profile_20261015.log       # PE 画像 + 字节差分 + 字符串差集
  FishingOrange_deep_20261015.log             # 配置块 + 内嵌 PE + 常量
  FishingOrange_xref_20261015.log             # 位移映射 + 字符串 xref + 伴随文件
  FishingOrange_patch_20261015.log            # NOP 补丁点枚举（仅 1 处）
  FishingOrange_align_20261015.log            # 锚点位移 + 差异性质
  FishingOrange_final_20261015.log            # dm.Reg 反汇编 + slack
  scripts\  pe_profile.py / deep_scan.py / xref_shift.py / patch_enum.py / align_verify.py
  _server路亚_原始_20261015\                  # 服务端加固前原始副本
04_开发改造\
  patch_283_redirect.py                       # 补丁器（改前校验 4 站点原始字节 / --url --reg --ver --no-dm --no-nop --out）
  build_delivery.ps1                          # 一键重建（复制→打补丁→补 qdsz\dm.dll→门禁→ZIP→投放桌面）
  工程文档\…_替换说明_20261015.txt / …_交付包清单_20261015.txt   # 不进客户包
  FishingOrange_路亚2.86.zip                  # 39.1 MB，SHA256 9D113CD0…113496
05_报告\FishingOrange_逆向分析报告_20261015.md
```
