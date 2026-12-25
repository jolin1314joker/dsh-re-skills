---
name: case-fishingcat-geekcat
description: "Nuitka+UPX 客户端脱壳后，用等长字节替换解除「进程名黑名单自杀」并把三处硬编码接口指向自建 ShuanQ 仿制后端；触发词：FishingCat、钓鱼猫、GeekCat、进程名自杀、UPX 脱壳、等长替换、ShuanQ、Peanut、护卫盾桥、仿真后端"
metadata:
  version: 1
  case: "逆向/Windows/FishingCat_GeekCat"
---

# FishingCat V1.8.7（GeekCat）— 逆向流程

## 0. 目标速览

| 项 | 内容 |
|---|---|
| 目标/包名 | FishingCat V1.8.7（Windows 客户端；购买页 `shop.geekcat.cc:19001`，原始接口 `103.146.158.241`） |
| 原件 | `01_原始文件\FishingCat_V187_UPXshell_2258432.exe` 2,258,432 B |
| SHA256 | 项目内无 SHA256SUMS.txt；MD5：加壳 `E52600161565682D48A43DE72056872F` / 脱壳 `56E930B247AC57EF60659572DF7FDE2F` |
| 引擎 | E04 Nuitka（unicode 串带长度字段，无 .pyc / PYZ） |
| 验证 | A07 自建 HTTP REST 授权（ShuanQ 协议 + 护卫盾桥 / Peanut 适配层） |
| 壳 | P07 UPX（脱壳后 6 段：.text .rdata .data .pdata .rsrc .reloc） |
| 结果 | 完成：脱壳 → 解除自杀 → 三处接口指向 119.91.252.22，登录 `code=1 获取成功`，心跳 96 次 0 失败 |

## 1. 流程总览

```
01 入库原件 2,258,432 B  UPX 壳
→ 02 壳识别：UPX 签名 + 6 段结构
→ 03 upx -d 脱壳：8,924,160 B，OEP 0x4F2298（0x8AF2E8 处 E9 jmp）
→ 04 「缺 .CRT 段」假设自证伪
→ 05 手工重建 PE / 合并动态 dump 两条路撞死
→ 06 字符串定位 backend.anti_debug 自杀逻辑
→ 07 510 个进程名黑名单（含自身名 + 终端）
→ 08 等长改名 FishingCat.exe → FishingCaX.exe，crash_diag 从「EXIT」变「超时」
→ 09 Nuitka unicode 串定位三处硬编码接口地址
→ 10 前导零 IP / 补 \0 两类补长方案全部否掉
→ 11 hosts 版：fishingcat11900（A5FF43E8…，中间产物）
→ 12 真 IP 版：`//` 补够 2 字符（227A9A46…，不依赖 hosts）
→ 13 完整版：反检测串改写 + manifest asInvoker（1BA29CBB…）
→ 14 可选 UPX 回压：2,552,832 B（D2E50DC6…）
→ 15 确认 guard.py 只校验内存函数对象，无文件自校验
→ 16 118 旧后端搬回后弃用
→ 17 119.91.252.22 自建 ShuanQ 仿制服务器（19044 / 9782 同进程）
→ 18 协议还原：AES-128-ECB + 请求/响应签名 + 哈希参数名映射
→ 19 双门实测：令牌门 → 护卫盾桥门 → Peanut 不可用即本地放行
→ 20 登录 + 心跳 + 19001 购买链接 302 验证
→ 21 交付（客户端 4 个变体 + 服务端 systemd）
```

## 2. 分步详解
### 阶段 A 入库与壳识别

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 01 | 原件入库 | 复制到 `01_原始文件\` | 2,258,432 B，MD5 `E5260016…` | `FishingCat_V187_UPXshell_2258432.exe` |
| 02 | 壳与结构画像 | PE 头 + 段表 | 段表 6 段；UPX 标识 | 壳型判定 UPX（P07） |
| 03 | 脱壳 | `upx -d` 4.2.4 / UPX-Tools 1.3.0 x64 Portable | 输出 8,924,160 B，MD5 `56E930B2…`；OEP `0x4F2298`，跳转点 `0x8AF2E8` 为 `E9` jmp | 未压缩 EXE |

### 阶段 B 脱壳结构与两条死路

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 04 | 「脱壳版缺 `.CRT` 导致跑不起来」假设 | 字符串计数对比：动态 dump vs `upx -d` | `.CRT` 动态 dump ×0 / `upx -d` ×12；`_initterm` ×0 / ×2；`__security_*` ×0 / ×0 → 假设不成立 | 推翻早期结论 |
| 05 | 手工重建 PE、合并动态 dump 的 `.rdata` | 自拼段表 / 写回 IAT | 前者反复 `0xC0000135`；后者覆盖 IAT 破坏导入 | 两条路放弃，回退 `upx -d` 产物 |

### 阶段 C 自杀逻辑与反检测

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 06 | 定位自杀逻辑 | 字符串反推 `backend.anti_debug` | 命中 `_blocked_names` / `_show_blocked` / `SHOW_BLOCK_MESSAGE` / `MessageBoxW` / `Process32FirstW` / `szExeFile` / `QueryFullProcessImageNameW` / `_PROC_CACHE` | 逻辑链：枚举进程 → 命中 → `OpenProcess` + `TerminateProcess` |
| 07 | 确认黑名单内容 | 同上串集 | 内置 **510 个**进程名黑名单，`FishingCat.exe` 自己在内；另含 `pwsh.exe` `powershell.exe` `cmd.exe` `bash.exe` `sh.exe` `conhost.exe` `windowsterminal.exe` `chrome.exe` `msedge.exe` | 自杀 + 杀终端双现象解释 |
| 08 | 等长改名 | `build_minimal.ps1` | `FishingCat.exe` → `FishingCaX.exe`（14 → 14）；改名后 `crash_diag` 显示「超时」（进程 25 秒不退出）而非立即 `EXIT` | 可运行客户端 |

### 阶段 D 地址替换与等长约束

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 09 | 定位三处硬编码接口 | Nuitka unicode 串（`u` 前缀、`\0` 结尾、带长度字段） | README 记 `0x7ED760`（`:19044`）、`0x7F78DC`（`:9782/version.txt`）、`0x7E7758`（`shop.geekcat.cc:19001`）；交付报告记 `0x7ED767`/`0x7F78E3`/`0x7E775F`（两处文档不一致，脚本改为字节搜索自定位） | 三处替换锚点 |
| 10 | 补长方案穷举 | 逐个试写并实测 | `119.91.252.22`(13) 不够；`119.091.252.22`(14)、`119.091.252.022`(15)、`119.91.252.022`(14) 全部 `getaddrinfo failed`；`inet_aton` 按八进制解析 `091`=73、`022`=18 → 实际连 `119.73.252.18` | 否定前导零与缩短补 `\0` 两类方案 |
| 11 | hosts 版（第一版） | `build_minimal.ps1` | 3 处 15 字符串改成 `fishingcat11900`，配 hosts `119.91.252.22 fishingcat11900` | `FishingCat_119_clean.exe` 8,924,160 B / `A5FF43E8…` |
| 12 | 真 IP 版（最终） | `build_direct_ip.py`（Python bytearray，等长断言） | 文件大小一字节不变；三处串改为 `http://…:19044//`、`…:9782///version.txt`、`…:19001///categories/fishingcat-FP`；自检 `FishingCat.exe`=0 / `FishingCaX.exe`=1 / `fishingcat11900`=0 / `119.91.252.22`=3 | `FishingCat_119_unpacked.exe` 8,924,160 B / `227A9A46…` |
| 13 | 完整版（调试/分发） | `build_full_step1_antidetect.ps1` + `build_full_step2_endpoint.ps1` | 反检测串等长改写 `python.exe`→`pythox.exe`、`x64dbg.exe`→`x64dbX.exe`、`frida`→`fridx`、`detours`→`detourz`、`minhook`→`minhoox`；manifest `requireAdministrator`→`asInvoker`；`LoadConfig` 清空 | `FishingCat_119_full.exe` 8,924,160 B / `1BA29CBB…` |
| 14 | 可选回压 | UPX-Tools 压缩 | 2,552,832 B / `D2E50DC6…`，压缩后需把新 MD5 填护卫盾后台 | `FishingCat_119_packed.exe` |

### 阶段 E 自校验判定、服务端与协议

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 15 | 判定有无文件自校验 | 读 `backend/guard.py` 的 `ensure_integrity` | 校验对象是内存里的函数对象：`gmod` / `orig` / `_ORIG` / `_NVM` / `_ORIG_API` / `_SQC`，以及 `guard.%s` / `ShuanQApiClient.%s` 名字；防运行时 hook，不防文件哈希 → 改字节与加壳均不触发 | 结论：可自由改字节 |
| 16 | 旧后端取舍 | 归档 `03_分析记录\_118_srv\` | 118 服务端整套搬回后标记「已弃用」 | 历史备份 |
| 17 | 搭仿制后端 | `/opt/fishingcat-srv/ShuanQ仿制服务器.py` | 19044 承担登录/心跳/下发 `fishing_core`，9782 版本检查（同一进程）；9782 恒返回 `version: v1.8.6`，客户端 1.8.7 不触发更新 | 119.91.252.22 在线服务 |
| 18 | 协议还原 | 抓包 + 服务端校验比对 | AES-128-ECB + PKCS7 + hex，key `afd3b63e202adaa6`，AppKey `bd2b8ca2af4e523cddfdddc535fed819`；请求签名 `md5('&'.join('%s=%s'%k,v for k in sorted(params)) + AppKey)`；响应签名 `md5(data_hex + str(timestamp) + AppKey)`；成功码 `1`；6 个哈希参数名映射到 `card` / `machine_code` / `timestamp` / `signature` / `user_token` / `request_safe_code` | 协议规格 |

### 阶段 F 验证与交付

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 19 | 双门机制实测 | 服务端日志 + `_tokens.json` | 门1 `verify_token` 查令牌；门2 `_hwd_bridge_login` 护卫盾桥；`_tokens.json` 为空时走门2，`[Peanut] 适配层不可用` → 回退本地放行；失败才出「授权已失效，请从启动器登录」 | 授权链闭环（任意卡通过） |
| 20 | 端到端验证 | 客户端双击运行 + 服务端日志 | `POST /api/card_app/check` 请求签名「一致 ✓」→ `code=1 获取成功` `data=15456 hex` 到期 2100-01-01；`/api/app/get_variable_info` 每 10 秒心跳；该 IP 累计 `check` 16、`get_variable_info` 96、`get_card_info` 10、`self_service_unbinding` 6，失败/拒绝 0；19001 返回 `HTTP/1.1 302` → `https://qm.qq.com/q/TAAaY7MOUQ` | 验证记录 |
| 21 | 购买链接不动 exe | `/opt/fishingcat-srv/buy302.py` + `fishingcat-buy.service`（`Restart=always`，已 enable） | exe 内串 53 字符、目标 29 字符长度不符 → 改由服务端 302；改链接只需 `sed` 后 `systemctl restart` | 302 服务 |

## 3. 关键判据

1. **自杀是进程名不是反调试触发**：`backend.anti_debug` 串集里同时出现 `_blocked_names` / `Process32FirstW` / `szExeFile` / `TerminateProcess` 链路，且黑名单条数 510、`FishingCat.exe` 在列。改名后 `crash_diag` 的观测从「立即 EXIT」变成「25 秒超时」——同一二进制、只改 1 个字符，行为反转，排除其他解释。
2. **「缺 `.CRT` 段」是假因**：同一批二进制做字符串计数，`.CRT` 在 `upx -d` 产物里出现 12 次、`_initterm` 2 次，动态 dump 里两者都是 0。假因当场作废，真因才落到第 1 条。
3. **等长替换可验证**：四次重建的产物大小恒为 8,924,160 B（`clean` / `unpacked` / `full` 三个 MD5 不同、长度相同），`build_direct_ip.py` 自带断言 `FishingCat.exe`=0、`FishingCaX.exe`=1、`fishingcat11900`=0、`119.91.252.22`=3，`total < 4` 即告警。
4. **`//` 补位有效是服务端行为验证过的**：服务端 `re.sub(r'/+', '/', path)` 归一化，实测 `/api/card_app/check`、`//api/card_app/check`、`///api/card_app/check` 三种写法响应同值。反过来前导零 IP 三种写法全部 `getaddrinfo failed`，`inet_aton` 八进制换算得到 `119.73.252.18`，属可算出的错误地址，不是猜测。
5. **无文件自校验**：`guard.py` 的 `ensure_integrity` 校验的是 `gmod`/`orig`/`_ORIG`/`_NVM`/`_ORIG_API`/`_SQC` 等内存函数对象与 `guard.%s`/`ShuanQApiClient.%s` 名称，不含文件哈希；因此改 4 处字节、再 UPX 回压，登录仍 `code=1`。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 以为脱壳版缺 `.CRT` 段导致 `__security_init_cookie` 不执行 | `upx -d` 产物里 `.CRT` 有 12 处、`_initterm` 有 2 处，假设是错的 |
| 手工重建 PE 段表 | 反复 `0xC0000135`；`upx -d` 的结构本身自洽，不该自己拼 |
| 把动态 dump 的 `.rdata` 合并回文件 | 运行时 IAT 是绝对地址，写回直接毁导入 |
| 用前导零 IP 凑长度（`119.091.252.22` 等） | `getaddrinfo` 拒绝；旧 API 按八进制解析，`091`=73 会连到错 IP |
| 缩短 URL 再补 `\0` | Nuitka 字符串带长度字段，读 NUL 后 URL 失效，表现为「程序起不来」 |
| 从 `pwsh` / `bat` 里测程序 | 黑名单含 `pwsh` / `cmd` / `conhost`，整条进程链被杀，命令「被中断」；必须直接双击 exe |
| 用 PowerShell 改 `byte[]` | 静默失败，改 Python 直接操作 `bytearray` 才可靠 |
| 第一版方案用 hosts `fishingcat11900` | 最终版改成直接写 IP、不依赖 hosts；hosts 版降级为中间产物 `FishingCat_119_clean.exe`（`A5FF43E8…`） |
| 交付报告 §3/§6 与 README 的细节不一致 | 偏移记成 `0x7ED767` vs `0x7ED760`；购买串长度记成 55 vs 53（按 `http://`+15+`:19001`+`/categories/fishingcat-FP` 计为 53）。以脚本的字节搜索定位为准，不依赖硬编码偏移 |

## 5. 可复用到别处

1. **先分清「秒退」的两种成因**：反调试触发 vs 进程名黑名单自杀。用「进程是否存活到超时」这种二值观测量区分，比读代码快；判成后者时，等长改名是最小改动解，还能顺手把终端白名单问题绕开。
2. **Nuitka 串替换只有等长一条路**：字符串对象头带长度，绝不能缩短补 `\0`。长度不够时的正解是找一个「服务端/解析层会归一化」的填充物（这里是连续斜杠），而不是改串长。
3. **长度根本对不上就把逻辑搬到服务端**：购买链接 53 → 29 字符无解，直接在目标端口做 302，客户端一个字节不动，后续换链接只改服务端配置。
4. **改字节之前先判定自校验粒度**：查它校验文件哈希还是内存函数对象（`_ORIG` / `_NVM` 这类指针）。只校验内存对象的目标，脱壳 + 改串 + 回压壳都不会被拦。
5. **仿制后端按「协议 → 兜底门 → 常驻」三层搭**：先还原加密与签名（AES-ECB + hex + md5 盐），再把客户端的第二道门做成「桥接不可用即本地放行」，最后 systemd `Restart=always` 保活，换服务器只改一处 IP 变量重跑构建脚本。

## 6. 产物清单

```
04_开发改造\FishingCat_119_unpacked.exe   8,924,160 B  MD5 227A9A46C61B77124EDA61DCEF9F035D  真 IP，不用 hosts（交付主用）
04_开发改造\FishingCat_119_full.exe       8,924,160 B  MD5 1BA29CBB08264740A48CF684BFDE01E2  反检测改写 + asInvoker
04_开发改造\FishingCat_119_clean.exe      8,924,160 B  MD5 A5FF43E8EFBD7C65406A0A96695E86E4  hosts 版中间产物
04_开发改造\FishingCat_119_packed.exe     2,552,832 B  MD5 D2E50DC6ADD88D0AAADCC98FC0C93D71  UPX 回压
04_开发改造\build_direct_ip.py            等长替换脚本（改 IP 变量重跑即换服务器）
04_开发改造\build_minimal.ps1             自名 + hosts 地址替换
04_开发改造\build_full_step1_antidetect.ps1   反检测串等长改写
04_开发改造\build_full_step2_endpoint.ps1     manifest / LoadConfig 处理
03_分析记录\_119_srv\ShuanQ仿制服务器_20261106.py   119 现役仿制后端（19044 / 9782）
03_分析记录\_118_srv\ShuanQ仿制服务器.py            118 旧后端（已弃用）
03_分析记录\_118_srv\Peanut适配.py                   Peanut 适配层（不可用即本地放行）
03_分析记录\_118_srv\payloads\                      3 个请求样本（check / get_card_info / get_variable_info）
04_开发改造\payloads\                                同一组样本的交付副本
05_报告\交付报告.md                                  交付报告（含协议表与踩坑记录）
README.md                                            索引卡与踩坑总表
```
