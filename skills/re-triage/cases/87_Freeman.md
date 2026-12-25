---
name: case-87-freeman
description: "「87总控/霸器」传奇私服辅助全流程：UPX 脱 Delphi 机器码 DLL → Frida hook CryptImportKey 掏出 AES-256-ECB 硬编码 key → 自签 CA + hosts 接管 a.bq87.cc 授权服务器 → 再逐层啃 cqbz87 的 uMd5(XOR 0x10) 与 err 0x36/0x47；触发词：87_Freeman、霸器、87总控、bq87、cqbz87、uMd5、HardwareID"
metadata:
  version: 1
  case: "逆向/Windows/87_Freeman"
---

# 87总控（霸器 · 传奇霸主辅助）— 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标/包名 | `87.exe`（87总控，厂商 Freeman，x86）+ `up87.exe`（霸器更新器）+ `HardwareID.dll` + 8 个 `*87.exe` 模组；目标游戏 = 传奇私服「传奇霸主 cqbz」 |
| SHA256 | `782C888DE80F38ADCDEB3A3ABB5C5FACD39735EE1907C80C30A6E79EE1D105D3`（87.exe）；全量见 `01_原始文件\SHA256SUMS.txt` |
| 引擎 E__ | E01 易语言（87/up87/7 个易语言模组）+ E02 Delphi（HardwareID.dll）+ E03 .NET Reactor（cqbz87.exe）+ E10 CEF（界面内嵌 Chromium） |
| 验证 A__ | A07 自建 HTTP REST 授权：`https://a.bq87.cc/87server/rest_post`，AES-256-ECB + `uMd5` 签名 |
| 壳 P__ | P07 UPX 3.03（仅 HardwareID.dll，`upx -d` 一次干净脱）；其余无壳；cqbz87 的 .NET Reactor 方法体抽离矩阵无对应编号，记 P? |
| 结果 | 机器码算法 + 授权协议端到端还原；自建服务器接管登录/注册/会员/模组列表，err 0x36 已解；err 0x47 未过 |

## 1. 流程总览

```
01 入库清点 80 文件/227.16 MB → 02 DIE+RT_VERSION 判引擎(易语言/Delphi/CEF) → 03 upx -d 脱 HardwareID.dll + 导出表
→ 04 GBK 字符串提取(55453/25047 条) → 05 反汇编 sub_0x16a94 抓硬件采集面 → 06 扫 MD5 IV 常量定哈希
→ 07 IsInsideVMWare/VirtualPC 与 AzSDK 未授权串 → 08 dump 协议常量区 0x1ac080~0x1ad300(端点/算法/api87/字段)
→ 09 混淆串去逗号+base64 还原 8396-D1F4-C2EE-5E14 与 16 字节密钥 → 10 扫不到 AES S-box，判定 key 必须动态取
→ 11 Frida hook CryptAcquireContextA/ImportKey 抓 key=21d9ab8ba2b03c4407ad4787112af8c2
→ 12 双向解密出外层 8 字段与响应结构 → 13 还原注册/登录/机器码绑定/心跳/会员/卡密并出七段式报告
→ 14 新版 5.3.261010.1 复核(协议未变、key 转入编译期字符串加密)
→ 15 探针遍历 proc/job/action 得接口全表与启动握手顺序 → 16 118.89.28.203 自建 ck87_server + 自签 CA + hosts
→ 17 hook CreateProcessA 解出 up87 的 c=<目标exe> s=<服务器> → 18 解模组上报体(cliMD5/conMD5/macId/unknownExes)
→ 19 版本对齐(本地真实版本+MD5 回填) → 20 游戏列表只在启动拉一次 → decorate() 给所有响应附加 games
→ 21 cqbz87 防篡改取证(改 1 字节 → 0xE0434352) → 22 err 0x36 第一根因=长度 54=0x36
→ 23 err 0x36 第二根因=games 声明为 string → 24 定位模组授权唯一入口 jb=2 act=-9999999 proc=1007 必须回 uMd5
→ 25 uMd5 依赖字段矩阵(cliVer/conVer 参与，cliMD5/macId 硬校验) → 26 盐被 .NET Reactor 抽离 → 改中继作者服务器
→ 27 WMI 抓命令行 + XOR 穷举破解 u= 参数(单字节 XOR 0x10) → 28 err 0x47 排除 11 条假设、落点 MessageBoxTimeoutW
→ 29 不经主控直接拉起子程序实测(零网络请求即退出) → 30 主控启动链与 UIPI 墙、提权脚本点位
```

## 2. 分步详解

### 阶段 A · 静态测绘

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 入库与资产清点 | 原件落 `01_原始文件\`，算全量哈希 | 80 文件 / 227.16 MB；SHA256SUMS.txt 生成 | `01_原始文件\SHA256SUMS.txt` |
| 2 | 判引擎 | DIE + RT_VERSION + 节区 | 87/up87 报 Microsoft Linker 5.12.8034(VC6) 且 FileDescription 明写「易语言程序」→ E01；HardwareID.dll 报 Turbo Linker 2.25 + Borland Delphi → E02；CEFLib 为 VS2019 Chromium → E10 | 报告 一.平台判定 |
| 3 | 脱壳 + 导出表 | `upx.exe -d` + pefile | 51200 → 112640 B（45.45%）；节区恢复 CODE/DATA/BSS/.idata/.edata/.reloc/.rsrc；导出 GetHardwareId@0x16d3c、SetLicenseKey@0x16984、GetDllVer@0x169ac、IsInsideVMWare@0x16e70、IsInsideVirtualPC@0x16e90 | `02_反编译产物\HardwareID.dll` |
| 4 | 字符串提取 | 自研 `extract_strings.py`（易语言串为 GBK） | 87.exe 55453 条、up87.exe 25047 条 | `strings_87.exe.txt`、`strings_up87.exe.txt` |

### 阶段 B · 机器码算法

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 5 | 抓硬件采集面 | 反汇编 `sub_0x16a94`／`sub_0x12e34`／`sub_0x162c4`／`sub_0x145bc` + IAT | CPUID leaf1（al=1 分支 `0fa2 cpuid`）/品牌串(leaf 0x80000002-4)/VendorID(leaf0)；`GetVolumeInformationA` IAT@0x41a244；`Netbios` IAT@0x41a300；主板 BIOS 走 resourcestring | `disasm_hwid.py`／`_core.py`／`_hw.py` |
| 6 | 认定最终哈希 = MD5 | 全文件扫 MD5 初始化向量 | IV `67 45 23 01 EF CD AB 89 98 BA DC FE 10 32 54 76` 仅命中 RVA 0x1505b；`GetHardwareId` 主流程 0x16dcb 调 `sub_0x1500c` | 机器码公式 |
| 7 | 反虚拟机与未授权串 | xref 常量 0x416f0c | `IsInsideVMWare`→`sub_0x175b4`/`sub_0x17620`；`IsInsideVirtualPC`→`sub_0x17680`；提示串 `* Thank you for trying AzSDK HardwareID Ver 5.00...` + `azsdk.com/purchase.html` | 报告 4.2 |

### 阶段 C · 授权协议静态还原

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 8 | dump 协议常量区 | `dump_protocol_const2.py` 读 0x1ac080~0x1ad300 | 端点 `a.bq87.cc/87server`(0x1ac120)+`/rest_post`(0x1ac192)、算法 `AES256-ECB`(0x1ac10f)、密钥标识 `api87`(0x1ac11a)、外层 8 字段、`uMd5`(0x1ad085)、心跳 ` m=`/` t=`/` u=`/` z=`/` c=`/` i=` | `protocol_const_87exe.txt` |
| 9 | 破解密钥混淆串 | 去逗号 → base64（`decode_key.py`／`xref_keys.py`） | `ODM5Ni,1EMUY,0LUM,yRUUtN,UUxNA` → `8396-D1F4-C2EE-5E14`；`UnF37Q1e36Q7R996CaupOOOO` → 16 字节二进制密钥；`87z2c-`/`87c2z-`/`xpZ@95128yO0` 为卡密相关常量 | 报告 4.3 表 |
| 10 | 判定 key 只能动态取 | 扫 AES S-box / T-table | 87.exe 内 S-box 扫描为空；`AES256-ECB` 是易语言通用算法库（RC2/RC4/AES/AES192/AES256/DES/3DES × CBC/ECB/OFB/CFB/CTS）的配置串 | 结论：转动态 |

### 阶段 D · 动态闭环

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 11 | Frida 抓 AES key | hook `CryptAcquireContextA`/`CryptImportKey`/`CryptHashData` + WinHttp | `provType=24`(PROV_RSA_AES)、`flags=0xF0000000`(CRYPT_VERIFYCONTEXT)；`IMPORTKEY len=44 keySize=32 asc=21d9ab8ba2b03c4407ad4787112af8c2` | `hook_v4_output.txt`、`hook_87_v4.js` |
| 12 | 双向解密报文 | AES-256-ECB(PKCS7) + base64（`decrypt_all.py`／`decrypt_resp.py`） | 请求外层 `{device:3,processorId,jobDispatchId,actionId,newData,doInput,user_uid,token}`；响应 `{"code":0,"msg":"ok","data":{...},"count":N,"needSec":N}` | `E07_明文协议全量_20261011.txt` |
| 13 | 还原账号/绑定/会员/卡密 | `pair_req_resp.py` 配对请求响应 | 注册 `job=1 act=1→act=2`（`user_phone`+`user_sms_pin`+`user_pin_token`）；登录 `job=2 act=1` 回 `uid`+`token`；机器码绑定 `processorId=-2` 回 `mac_id`；心跳 `-3`；`vip_exp` 为毫秒且 ≈ `firstLoginTime`+86400000（注册赠 24h）；卡密由服务端生成，客户端只提交 | `E08_接口响应配对_20261011.txt`、`05_报告\87_Freeman_逆向分析报告.md` |

### 阶段 E · 新版复核与服务器接管

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 14 | 新版 5.3.261010.1 复核 | 全目录 136 文件常量扫描 + Frida 17 hook | 协议/端点/字段/`api87` 全未变；key 的 5 种形态（ASCII/hex/二进制/倒序/UTF-16LE）静态全缺失 → 新版开启易语言编译期字符串加密，key 只在运行时解密 | `notes\E06` |
| 15 | 遍历接口与握手顺序 | 探针脚本扫 proc/job/action | `proc=1007` 版本校验、`1013` 登录、`1008` 会员、`-2` 绑定、`-3` 心跳；实测顺序 `1007→1013→1008→-2→-3` | `notes\E09` 接口全表 |
| 16 | 自建授权服务器接管 | `ck87_server.py`(8082) + nginx 443 SNI 分流 + 自签 CA | 客户端走 WinHttp COM(schannel + 系统证书库) → 只需装 CA 到 `Cert:\LocalMachine\Root` + hosts 三域名指向，**不必改二进制**；界面显示我们下发的 `会员: 2026-10-12 10:21`(=`vip_exp` 1791771661281) | `04_开发改造\server\`、`deploy_ck87.py` |
| 17 | 解更新器命令行协议 | hook `CreateProcessA` | `up87.exe c=<目标exe> s=<服务器>`；更新请求 `proc=1009` 为**明文 JSON**；内部硬编码备用 `http://121.41.83.65:7080/87server`（hosts 拦不住 IP） | `notes\E10` 二/七 |
| 18 | 解模组上报体 | 解 `bscq87.exe` 的 `job=2 act=-9999999 proc=1007` | 字段 `cliName/cliVer/cliMD5/conName/conVer/conMD5/userType/userVip/userExp/macId/unknownExes`；回 `{"code":0,"msg":"ok","data":{}}` 即放行 | `notes\E10` 三 |
| 19 | 版本对齐 | 回填 `ck87_games.json` | 「需重启总控以下载相关组件」根因 = 照抄作者 `must_assist_ver` 而本机模组是旧版（cqbz87 本地 1.0.0.5 vs 要求 5.3.260927.1）→ 改成本地真实版本 + 真实 MD5 | `fix_games_cfg.py` |
| 20 | 修「加载游戏列表失败」 | `decorate()` 给所有响应附加 `games`/`assist_ver` | 主控**只在启动时拉一次** `games`，只在心跳里返回等于没返回 | `notes\E10` 五 |
| 21 | cqbz87 防篡改取证 | 用真实参数单独运行，取退出码 | 原样 `0xFFFFFFFF`；只改 1 字符 / 等长替换 → `0xE0434352`（.NET CLR 未处理异常）⇒ 该文件一个字节都不能改；且其服务器地址是 UTF-16LE(`#US` 堆)，ASCII 扫描会漏 | `cmp_cqbz_variants.py`、`notes\E11` 二 |

### 阶段 F · err 0x36 两个根因

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 22 | 根因一：长度 | 洞穴法把 `i.bq87.net`(17 字符)引用改到 26 字符地址 | 客户端收到的串 26 字符 → UTF-16 52 字节 +2 = **54 = 0x36**，错误码就是收到的长度；改回原域名 + hosts 后无弹窗 | `notes\E11` 三 |
| 23 | 根因二：字段类型 | 反编译 `.NET` DTO `BqCore\Dto\CfgFromServer.cs` | `public string games;`（声明为 string 而非数组）→ 服务端回 JSON 数组 → Newtonsoft 反序列化异常 → 客户端重试 6 次（服务端日志 6 条 0.5s 连发）→ err 0x36 → 进程自杀；修法：`decorate()` 按 `cliName` 分流，.NET 模组回字符串、易语言模组回数组 | `02_反编译产物\cqbz87_dnspy\` |

### 阶段 G · uMd5 层

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 24 | 定位模组授权唯一入口 | 遍历 jb/act 组合 | 只有 `job=2 act=-9999999 proc=1007` 返回 `data.uMd5`；`act=1` 是平台列表，`act=2/0/9999` 空响应，`proc=1006` 报「无效的PROCESSOR_ID」 | `notes\E14` 四 |
| 25 | uMd5 依赖字段矩阵 | 逐字段改后重发 | 基准 `87678ec0c4656d4c06112131e1faeb14`；`conVer`→.2 得 `16ebf743…`、`cliVer`→11.4 得 `74bdfeee…`（参与计算）；`cliMD5`/`macId` 改 → `401 no permission`（硬校验）；`userExp`/`unknownExes` 不参与 | `notes\E12`／`E14` |
| 26 | 盐不可静态取 → 改中继 | dnSpy 反编译 `BqHelper.ConstructCommMd5`；`ck87_umd5.py` 登录作者服务器现取现用 | 方法体被 .NET Reactor 抽离，文件里是 stub（`00 00 14 2a`），真 body 运行时装入；且 `a.bq87.cc` 登录后**不带 uMd5**，只有 `http://121.41.83.65:7080/87server` 返回 → 中继成功日志 `umd5 中继成功 -> 87678ec0…` | `ck87_umd5.py`、`deploy_umd5_relay_118.py` |
| 27 | 破解 `u=` 启动参数 | WMI 抓命令行 + XOR 穷举（`crack_u_local.py`） | `u=` 307 字符奇数 hex → `u[:-1]` unhexlify → 单字节 XOR 0x10 → 明文 JSON `{user_uid,user_token,user_type,vip_exp,vip_lv}`（149 字节 JSON + 3 字节尾填充） | `notes\E13` |

### 阶段 H · err 0x47 与启动链

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 28 | err 0x47 排查 | 两轮混合代理 + 字段矩阵 + 弹窗 hook | 11 条假设全部排除（uMd5 值/多余字段/版本字段/证书/时间/macId/反外挂扫描…）；决定性对比：全量反代作者 → 正常存活，走自建服务器 → 0x47；弹窗方式为 `MessageBoxTimeoutW`（非 `MessageBoxW`），调用栈全在 JIT 代码，无静态映射 | `notes\E16`、`catch_msgboxtimeout.py` |
| 29 | 不经主控直接拉起子程序 | `Win32_Process.Create` + 伪造 `i=0 c=1 z= u=` | 进程起得来、读卷序列号 `\\?\Volume{6edb2a56-…}`、写 `roles.ini`/`rboss.ini`、建互斥体 `Local\Ini_Edit_Lock`；但 **零网络请求**、无 FindWindowW、约 20 s 内 `ExitProcess(-1)`；frida `spawn+resume` 会让 CLR 直接挂在 `clr.dll+0x15fcc0`，只能 attach | `notes\E17`、`04_开发改造\hook-src\` |
| 30 | 主控启动链与 UIPI 墙 | 三种启动方式对比 + 提权点击脚本 | `Win32_Process.Create` → `ReturnValue=8`（manifest requireAdministrator）；`Start-Process -Verb RunAs` → 工作目录变 System32、9 个 CefSharp 子进程在跑但无窗口；项目自带启动器（装 CA + hosts 三域名 + 防火墙封作者 IP）→ 界面出现（进程名 `HD_87`，窗口类 `WTWindow`，943x341）；普通权限 `WindowFromPoint` 只见 `Program Manager`，必须提权脚本 | `click87.py`、`build_launcher87.py` |

## 3. 关键判据

1. **AES key 是抓出来的，不是猜的**：`CryptAcquireContextA provType=24 flags=0xF0000000` 后紧跟 `IMPORTKEY len=44 keySize=32 asc=21d9ab8ba2b03c4407ad4787112af8c2`——`len=44` 正好是 12 字节 PLAINTEXTKEYBLOB 头 + 32 字节 key，新版 5.3.261010.1 抓到同一串。
2. **机器码是 MD5 而非厂商私有哈希**：全文件只有 RVA 0x1505b 一处出现 MD5 初始向量 `67452301 EFCDAB89 98BADCFE 10325476`，且 `GetHardwareId` 主流程 0x16dcb 调 `sub_0x1500c`。
3. **err 0x36 = 客户端收到的 UTF-16 长度**：把 17 字符域名换成 26 字符地址后 `26×2+2 = 54 = 0x36`；改回原域名（走 hosts）后弹窗消失、`cqbz87` 正常上报。
4. **uMd5 是确定性函数、但盐在服务端**：同输入同输出（基准 `87678ec0…`；只改 `conVer` → `16ebf743…`；只改 `cliVer` → `74bdfeee…`），而改 `cliMD5`/`macId` 直接 `401 no permission`。
5. **`u=` 是 XOR 不是 AES**：307 字符奇数长度本身不合 hex 规则，`u[:-1]` 解码后字节 98% 可打印——先证伪「密文块」再动手，XOR 0x10 得完整 JSON。
6. **cqbz87 改一个字节就废**：原样退出码 `0xFFFFFFFF`，改 1 字符或等长替换均为 `0xE0434352`（CLR 未处理异常）——这是判定「该文件不许 patch」的硬阈值。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 以为 `u=` 是 AES/ECB（`Constants.MY_SEC = "UnF37Q1e36Q7R996Caup"` 派生密钥） | E12 的猜测作废：实际是**单字节 XOR 0x10**；`u=` 字节 98% 可打印早该提示不是密文块；另注意 307 是奇数，必须 `u[:-1]` |
| 用「洞穴法」把 `i.bq87.net` 引用搬到一个 26 字符长地址 | 触发长度校验 → err 0x36，且 `0x36` 就是收到的长度值；该串本来就是域名，**hosts 能拦，二进制不用动** |
| 以为 cqbz87 改服务器地址和别的模组一样 | .NET Reactor 防篡改，等长替换也报 `0xE0434352`；它只能原版运行 + hosts/CA 兜底。附带教训：它的地址是 UTF-16LE 存在 `#US` 堆，ASCII 扫描必漏 |
| 把 `games` 当 JSON 数组返回给所有模组 | .NET 版 DTO 声明 `public string games;` → 反序列化异常 → 6 次重试 → err 0x36；必须按 `cliName` 分流类型 |
| 以为 err 0x36 修完就剩 uMd5 值不对 | err 0x47 是另一层：11 条假设逐条排除后，决定性对比是全量反代作者正常 / 走自建服务器报错 → 客户端拿自己登录得到的 uid/token 本地复算再与 uMd5 交叉校验 |
| 想自己算出 uMd5 的盐 | `ConstructCommMd5` 方法体运行时才装入，静态是 stub；穷举 MD5/HMAC 组合不可行 → 改走「登录作者服务器现取现用 + 按字段组合缓存」中继 |
| 以为 `a.bq87.cc` 与 `121.41.83.65:7080` 是同一套后端 | 两台数据库独立：同号登录 `a.bq87.cc` 得 uid 29002 且**不回 uMd5**，`121.41.83.65:7080` 得 uid 29089 才回 uMd5 |
| 直接用 E07/E08 抓的旧 token 发模组授权 | `401`；token 有生命周期，必须现登录现用。用错账号同样 401（`19977541034` 被限，须 `19148067144`） |
| 以为 `frida.spawn()` 起来就能 hook .NET 子程序 | CLR 直接起不来，退出栈全在 `clr.dll`／`mscoreei.dll`；这个目标只能「正常 CreateProcess + 轮询 attach」 |
| 以为能顺手用 `Win32_Process.Create` 起主控 | 87.exe manifest 是 requireAdministrator，`ReturnValue=8`；而 `RunAs` 会把工作目录换成 System32，读不到 `87.ini`/`libs\`，CEF 卡初始化、无可见窗口 |

## 5. 可复用到别处

1. **静态搜不到 key ≠ 没有 key**：先判加密库是否「编译期字符串加密」（同一产品新旧版对比最能说明：旧版能搜到、新版 5 种形态全缺失），然后只 hook `CryptImportKey`/`CryptAcquireContextA(provType=24)` 拿 BLOB，别死磕字符串。
2. **易语言目标先 dump 协议常量区**：一长段 `\x00` 分隔表能一次看全端点、算法名、密钥标识、字段名、心跳参数——比追 xref 快一个数量级（易语言 xref 极易断）。
3. **错误码先当数据看**：`err 0x36` 不是错误枚举而是「收到的 UTF-16 长度」，`0x47` 才是语义错误。先把码和入参长度/字段值对一遍，能省掉整轮瞎猜。
4. **组件抗改性用退出码一次性判定**：改 1 字节单跑，`0xE0434352` = .NET CLR 未处理异常 → 该组件改服务端适配，不改二进制；`0xFFFFFFFF` = 可安全等长替换。
5. **接管 REST 授权优先「自签 CA + hosts」而不是 patch**：客户端走 WinHttp COM/schannel 就读系统证书库，装根证书即可骗过 HTTPS，二进制保持原样，省掉全部完整性校验。
6. **同产品多域名/多服务器必须分别实测**：同名不同 IP 可能是两套独立数据库，能不能拿到关键字段（本例的 uMd5）由走哪台决定，别用一台的结论推另一台。

## 6. 产物清单

```
01_原始文件\            87.exe / up87.exe / HardwareID.dll / 8 个模组 / CEFLib\ / ToDesk_Lite.exe / SHA256SUMS.txt
02_反编译产物\          HardwareID.dll（脱壳态 112640 B）、cqbz87_dnspy\（.NET 反编译工程）
03_分析记录\            strings_87.exe.txt、strings_up87.exe.txt、protocol_const_87exe.txt
                        E07_明文协议全量_20261011.txt、E08_接口响应配对_20261011.txt
                        notes\E03…E17（动态验证 / 接管 / err0x36 / uMd5 / err0x47 / 启动链）
                        scripts\  (extract_strings / disasm_hwid* / decode_key / decrypt_* /
                                  crack_u_local / relay_umd5_* / catch_msgboxtimeout / click87 / deploy_*)
04_开发改造\server\     ck87_server.py、ck87_umd5.py、ck87_games.json、ck87_ca.crt、mixed_proxy.py
04_开发改造\patched\    等长替换后的 87/up87/7 个模组 + md5_map.json（cqbz87 保持原版）
04_开发改造\hook-src\   hook_87_v4.js、hook_master_launch.js、hook_cqbz87_env.js、run_env_attach.py
04_开发改造\launcher-src\ ck87_launcher.py、启动87霸器.exe（装 CA + hosts + 封作者 IP + 拉起主控）
05_报告\                87_Freeman_逆向分析报告.md（13 KB 七段式）
```
