---
name: case-chaoke-baipiao-client
description: "超克白票（Ck白票/超克全能/舞蹈）客户端+服务端逆向全流程：PyInstaller 启动器重建成配置驱动源码 → 47→118 服务端全量迁移 → 三代网络重定向收敛到 wsock32.dll IAT+inline hook 七腿 → 万捷 A05（RC4+随机密钥、脚本由卡密腿 daima 下发、Up 编码）→ EXE overlay XOR 0xCC 等长重打包与 wjpatch9 登进会员。触发词：超克、白票、Ck白票、超克全能、万捷、WJWL、daima、qmcfile、Kc_hook、wsock32、wjpatch、卡密腿"
metadata:
  version: 1
  case: "逆向/其他/chaoke-baipiao-client"
---

# 超克白票（Ck白票 / 超克全能 / 超克舞蹈）— 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标/包名 | `逆向\其他\chaoke-baipiao-client`；Windows，无包名。产品 6 个：白票/全能/舞蹈 × 大窗/小窗，靠 exe 名驱动识别 |
| SHA256 | 见 `01_原始文件\SHA256SUMS.txt`（4 件原件）。引擎：`Ck白票20261008(大窗).exe` 9,585,667 B（`AACFDE0109BB37A1…`，源包 31 文件清单见 `SHA256SUMS_Ck白票261008_20261008.txt`）；小窗 261008 17,532,389 B MD5 `8436697288B0E7F93062CF3DA8D2E795`；261105 9,550,736 B md5 `221d27ba0e09950f92ca329e48172b02` |
| 引擎 E | **E01 易语言**（+E12 大漠/QM COM 附着体；脚本层走按键精灵 QM 线） |
| 验证 A | **A05 万捷 WJ**（`WJ_Chushihua/WJ_Denglu/WJ_Zifu/WJ_Jiemi`）+ **A08** MySQL 卡密腿 `43.137.113.202:7664` |
| 壳 P | **P09 脚本容器**（`qmcfile.zip`，method 8 / flags 0x0009）；引擎本体 **P01 VMProtect 3.x**（139 个 VMEntry，dispatch `0x703880`/`0x70342D`，无 ASLR，未脱） |
| 结果 | ✅ 白票大窗实测到 `超克白嫖 - 会员`（2026-10-21，v49/v51）；✅ 261105 用 `wjpatch9` 登进会员态、到期显示自定 `2026-12-31`（E274）；❌ 万捷应答密钥与 Up 内层编码未破，`开始白嫖` 卡在服务端算出的 `WJ_Qyhxx(4)`；2026-11-03 万捷登录线按运营决定放弃（E273） |

## 1. 流程总览

```
阶段A 入库与静态画像     1→2→3→4→5→6
阶段B 服务端接管(47→118) 7→8→9→10→11→12→13→14→15→16
阶段C 重定向与DLL代际    17→18→19→20→21→22→23→24→25→26
阶段D 网络验证与登录     27→28→29→30→31→32→33→34→35→36→37→38
主线: 启动器 pyc 反汇编 → 源码重建 → 服务端 8 腿接管 → WinDivert 两代废弃 → wsock32 七腿 → 万捷四层攻坚 → 会员态
```

## 2. 分步详解

### 阶段 A · 入库与静态画像

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 建项目 + 原件入库 | 规范目录 + SHA256 | `01_` 下 4 件原件与哈希 | `01_原始文件\SHA256SUMS.txt` |
| 2 | 启动器反汇编 | PyInstaller 解包 → `ck_launcher3.pyc` / `ck_redirect.pyc` | 常量表里 IP:port 可见 | `02_反编译产物\启动器反汇编\` |
| 3 | 重建可编译启动器源码 | `ck_launcher.py` 726 行 + `ck_config.json` 配置驱动 | 真机一次性登录成功（2026-10-05） | `04_开发改造\launcher-src\` |
| 4 | 引擎静态画像 | PE 段表 / DIE / 字符串 + overlay XOR 0xCC | 明文 IP **0 个**（全文件只有 `5.1.0.0`/`6.0.0.0` 内核版本号） | X1、E205、E270 |
| 5 | 脚本容器判定 | `qmcfile.zip` 结构分析（条目/方法/加密位/data descriptor） | `qmcfile` method 8 / flags 0x0009；加密的是**压缩后**流 ⇒ bkcrack 不可用 | E177、E269、E270 |
| 6 | 壳型与 VMP 版本判定 | `vmp_version_probe.py` / `vmp_stub_walk.py` / `vmp_dispatch_detail.py` / `vmp_venetry_dump.py` | VMProtect **3.x**（非 2.x），139 VMEntry，dispatch `0x703880`/`0x70342D` | E178、`02_反编译产物\vmp_261008\` |

### 阶段 B · 服务端接管（47 → 118）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 7 | 服务端 8 腿盘点 | `systemctl cat` + 端口实测 | bpauth 20238/20239、bplegs 17664/19938/16244、bpcloud 18080、bpnetauth 10240 | 端口映射表（README 第五节） |
| 8 | 端口归属实测 | `ck_config.json` + 服务日志 | `10238/10239` = **钓鱼猫**（ckself）、`20238/20239` = **白票**（bpauth）；同源 `ck_server.py` 仅端口/库不同 | README 5.1 |
| 9 | 会员腿映射纠错 | `ck_redirect.py` `_DEFAULT_CFG` | 改为 `10238→20238`（同号端口那版是错的） | launcher-src |
| 10 | 47→118 全量迁移 | 源机只读导出 → 目标部署 | 会员 157 人 / ckhy 163 行 / 卡密 262 张，md5 与 47 完全一致 | `白票服务端迁移完成报告_20261005.md` |
| 11 | admin_token 轮换 + hook_key 分离 | 服务端配置 | 原版复用 `qq123456789`，已拆分 | `后台凭据_20261005.md` |
| 12 | Peanut-WLYZ 移植 Linux | Python 服务 + TCP 9001 | 部署完成 | `04_开发改造\peanut-linux\` |
| 13 | 启动器通用化 | `_PRODUCTS` + `_detect_product()` | 一套源码按 exe 名打 6 个产品 | 6 个启动器 exe |
| 14 | 自动更新重建 + 更新源切换 | 补全 `self_update()`（拉清单→比版本→md5 双校验→下载→替换→重启） | 更新源 `118:10239`→`20239`，旧地址完全消失；`act=agentget` 8/8 安全测试 | `白票服务端更新机制与47迁移118报告_20261010.md` |
| 15 | haproxy TCP 热备 | `mode tcp` + tcp-check + backup + stats socket | 协议指纹与生产一致（greeting 91 B / proto 10 / `70830-log`）；停 118 → dbstandby sessions **4→7** | E116、`haproxy_hotstandby\deploy_hotstandby.py` |
| 16 | 卡密分组（`g`=白票/全能舞蹈） | `ck_server.py` 16 处等值补丁 + 语法校验 + 回滚 | `cardfileall g=白票 → 59 行`、`全能舞蹈 → 0 行`；老卡迁移 131 张 | E91 |

### 阶段 C · 客户端重定向与 DLL 代际

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 17 | 第一代 WinDivert（pydivert） | 用户态 NAT 改写 | 大流量丢包 | 废弃 |
| 18 | 第二代 `ckredir.dll`（C 版 WinDivert） | 同上 | 能跑，但与启动器双冲突 | 废弃 |
| 19 | 第三代 `wsock32.dll` IAT+inline hook（v9） | 7 条腿 sockaddr 改写 | 窗口到 `超克白嫖 - 会员` | v9 `wsock32.dll` 19,968 B |
| 20 | v48 修第一道 inline hook | `eat_find("WSAIoctl")` + 函数头校验 + 写后回读 | 本机 `connect-0x6360=0x11460` 落在 `WSARecv` 体内 ⇒ v47_118 第一道**从未装上** | `22E073EC…` 20,992 B |
| 21 | v49 QQ 等长替换 | 15 轮计划门（2.1s×5 + 8.1s×10）+ ASCII/UTF-16LE 双形态 + XOR 0xFF | 旧 `1005200061`=0 次 / 新 `562923952 `=3 次 | `AB23E711…` |
| 22 | v50 匹配语义可切 | `--match port|ip|v9raw` + `--cegate` | `port` 下端口不对**一个字节都不写** | `837730D6…`（生产版） |
| 23 | v51 先量后改 | `--probe` 7 个计数器（`G_CK_*`/`G_CE_CALLS`）+ `--cegate fail` | 静态无证据支持 IE 走 ConnectEx（`0xC8000006`=0、ConnectEx GUID=0） | `12DC37C2…`（诊断版） |
| 24 | v55/v56 基线 + url_hook + VEH | V9 基线只加 url_hook / QQ_BLOCK / 计数器；修 callee-saved `ebx` 与 IAT `VirtualProtect` | 32 位宿主自测：7 腿全对、url_hook 端到端落盘、`exit=0` | `D6A878F9…` 21,504 B；v56 四变体 |
| 25 | `Kc_hook.dll` IP 表 patch | `0x2E1EA` 起三条 `cmp edx,<srcIP>` + `mov [ecx+4],<dstIP>` | 只改目标 IP 三处（`0x2E214/0x2E232/0x2E250`）→ `119.91.252.22`，端口原样 | `Kc_hook_119.dll` `D9C2F6E1…` |
| 26 | wsock32 就地补丁（封死） | 按文件大小校验做等长补丁（jmp→PEB→自解析导出表→LoadLibraryA） | 21,504 通过 / 25,600 卡死；加载任何额外 DLL 都验证失败 | E175 交接 |

### 阶段 D · 网络验证与登录

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 27 | 万捷算法定案 | 密文结构 + S-box + rand 对照 | 先判「易语言 DES(ECB+位反转)」→ 后改判 **RC4**（`0x80000301` 标记）；再用 IDA+Hex-Rays 还原文件引擎：标准 PRGA、32 B 密钥、4096 B 分块、块索引参与密钥流快进 | E01–E25→E87/E88→E263 |
| 28 | 命令表与接口 | 运行时 hook + 静态反汇编 | `[WJWL+0x1845C8]=0x07BF95B8`，版本 1 / **31 命令**；`.rdata 0x12CF38–0x12D632` 全签名 | X8、X9、E255 |
| 29 | 请求明文与 key | 抓包 + 明文定位 | `POST /api.php?k=&s=&q=&seid=`；密钥 37 字节 XOR 常量（跨会话同值） | X5、X22 |
| 30 | daima 结构解剖 | 内存 dump + OLE2/VBS 定位 | 解码态 1,417,216 B：`+0x50` OLE2（129 控件）、`+0xF5379` **VBS 7,123 B**（31 个 `WJ_*`） | X6、X17 |
| 31 | daima 编码攻坚 | 11 种假说穷举 + 内存 diff + 三方 XOR | 91.318% 固定（1,294,167/1,417,216）；6 字节段 XOR 常数 28/28×3 = 100% | X15、X16、X19 |
| 32 | VBS 路线验证 | 改 1 字节 `QMLibrary`→`XMLibrary` + 对照组 | 改前 → `Ck白票 - 会员`；改后 → 弹「超克辅助代理统一出售的是虚拟卡密」不登录 | X18、X21 |
| 33 | Up 编码攻坚 | 结构统计 + hook + VBScript 定位 | 297 字符 = 99 组三位十进制 = 99 B（非 16/4 倍数，99/43=2.302）；`E268` 外层 3 位分组（值 33–95）XOR 0x60 → 50 B 纯 hex，内层未破 | E267、E268、`analyze_up.py` |
| 34 | ENCRYPT 接口与密钥 | hook `ENCRYPT.dll+0x35C0`（AES 块）、`+0x1330`（StringEncode thunk） | 捕获 `356a54683231446b0000396b00000000` = `rev4("hTj5kD12k9"+6×NUL)`；oracle `("us20003","hTj5kD12k9")→7d9d765e3de89a195235eaf736eebdf6` | E199、E253、E174 |
| 35 | COM 层身份确认 | 文件识别 + 创建对象测试 | `chaoke.ini` / `chaoke.txt` = 44,584 B **PE32 QMDispatch**（伪装扩展名）；12 个 `QM*` COM；`QMDispatch.dll` 缺失 ⇒ 外部调 `PluginCall` 回 `DISP_E_UNKNOWNNAME` | E258、X23、X10 |
| 36 | EXE 改造路线 | overlay XOR 0xCC + zopfli 等长重打包 | 改过的 `WJWL.DLL` 被客户端正常释放；MD5 校验三件套（`Kc.dll`/`MYFC.DLL`/`WJWL.DLL`）+ 服务端 `wjwl_CheckMD5` | E206、E207、E212 |
| 37 | wjpatch 谱系收敛 | inline hook 返回值表（`wjpatch9/11/12`） | `wjpatch9` 按 n 查表 → 会员态、到期 `2026-12-31`；`wjpatch3/4/5/6/7/10/13/14` 全失败 | `<local-archive>`、E274 |
| 38 | 万捷自建服务端收口 | `118.89.147.68:80` 透明代理 + whhook3 内联 hook | 同一请求我方 IP 发出 → `200` + **0 字节**；客户端 IP 发出 → 成功 ⇒ 代理原理不可行 | E271、E272、E273 |

## 3. 关键判据

1. **第一道 inline hook 到底装没装上**：本机 `SysWOW64\ws2_32.dll` 的 `WSAIoctl` RVA=`0x10CE0`、`connect` RVA=`0x177C0`，`connect-0x6360=0x11460` 落在 `WSARecv` 函数体内（字节 `89 43 54 89 43 58`），头校验 `cmp dword[eax],0x8B55FF8B` 必然失败 → v47_118 的「成功版」只靠 `patch_all` 换 IAT connect 生效。v48 改 `eat_find("WSAIoctl")` + 头校验 + 写后回读才真装上。
2. **脚本不是本地 ZIP，是服务端 `daima` 下发**：卡密腿日志 `SELECT daima FROM zx_bp33 → 1 行 641832 字节 版本=pin:f9bc92dd8edbd469d1599d939167d224`（今日再查 `CURDATE()→20261023`）；本地 ZipCrypto 两处副本 + zlib `inflate`（RVA `0x85740`）全程 0 命中，Frida 6 断点 40–55 s 0 命中 ⇒ 启动期根本不解压 `qmcfile`。
3. **daima 解码 = 固定模板 + 6 字节会话 XOR**：三份 1,417,216 B 解码态互差，`S1^S2=04 FB 09 F8 1A 64`、`S1^S3=FB 05 04 44 BE 06`、`S2^S3=FF FE 0D BC A4 62`；6 字节段各 28 个，三组对比 **28/28 × 3 全匹配**，每段 XOR 后「真实值」三方相同（如 `+0x062448` 三份都得 `4500004581c4`）。
4. **AES 密钥在传参前被做过 4 字节反转**：`ENCRYPT.dll+0x35C0` 捕获前 16 字节 `35 6a 54 68 32 31 44 6b 00 00 39 6b 00 00 00 00`，逐字节等于 `rev4("hTj5kD12k9"+6×NUL)`；`STRINGENCODE` = AES-256-ECB（密钥 `\x00` 补齐 32 B、`0xFF` 填充末字节存计数、输出小写 hex），oracle 实测 `("us20003","hTj5kD12k9") → 7d9d765e3de89a195235eaf736eebdf6`。
5. **Up 不走 STRINGENCODE，代理也不成立**：`297 字符 = 99 组三位十进制 = 99 B`，高 nibble 只有 `0x1`/`0x6`、99 非 16/4 倍数，与 43 B 明文比值 2.302；E267 两次登录实测 `STRINGENCODE` 只命中机器码那一次，Up 由 VBScript 自定义符号表产生；`E272` 同一请求从我方 IP 发出返回 `200`+0 字节 ⇒ 作者服务器校验来源 IP。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 「原版静态改 IP，不动启动器」 | 引擎明文 IP **0 个**；IP 只在运行时内存（UTF-16 `140.143.48.153,10238`×65、`43.137.113.202`×3、`119.91.52.77:9938`×7）；本地那份在 ZipCrypto 加密的 `qmcfile.zip` 里，加密的是压缩后流 ⇒ bkcrack 用不上；口令爆破 4,389,876×2 + 长度 0–3 全空间 16,843,009×2 全 0 |
| X13「从 HTTP 字符串反查业务代码」，十二轮 | `.rdata 0x137C99–0x137F60` 那批串（`api.php`/`http://`/`WinHttp.WinHttpRequest.5.1`/`User-Agent:`）直接指针引用**全 0 处**；仅有的两个「引用」落在位图内存池代码（`0x80000000 shr cl` + `and [bitmap]`），是常量巧合 |
| X15「daima 是某种 Base 编码」 | 11 种假说全排除（6bit 拼流 / Base64 变体 / 5bit / 7bit / zlib·gzip·bz2·lzma / token 索引 / 2→1 / 3→2），产物头部无一命中 `WNLE`/`CNWT`/`MZ`/`PK`/gzip magic；641,832→1,417,216 = 2.21 倍，还需额外解压 |
| X16 只给出「91% 固定」 | 差异几乎全是 6 字节段且各段 XOR 同一个常数 ⇒ 不是噪声而是会话密钥；X19 三方 28/28×3 才钉成模型，密钥每会话随机（`d85e13b1f2e4` / `dca51a49e880` / `235b17f54ce2`） |
| X18「改 1 字节 VBS 后进程退出 ⇒ 证明 VBS 在执行」 | 当时没做对照，账号密码错也可能退出；X21 补对照（不改字节 → 登录成功 `Ck白票 - 会员`；改后 → 弹代理提示不登录）才定性为**报错打断**，不是「执行了」 |
| 「万捷是易语言 DES（ECB+位反转）」 | 拿到完整密文结构 `[16 前缀][11 密钥][RC4 数据]` 后改判 **RC4**（`0x80000301` 标记、`0102030405060504030201` 固定密钥）；后续 E79 起再改为**随机字符串密钥**，E263 才还原出 32 B 密钥 + 4096 分块的文件引擎 |
| 「修 `WJ_Denglu` 返回值就能进会员」 | 改 0/1/`""` 三次全败——状态机不看返回值，靠 `WJ_Chushihua` 建的内部会话对象；`wjpatch4` 短路 Chushihua → 「插件密码错误」，`wjpatch5/6/7` 固定日期 → 卡未登录（`Zifu(2)` 该给 `Zifu(1)`），`wjpatch13` 跳板 → 卡死，`wjpatch14` 只 hook Qyhxx → 脚本不推进 |
| E219「Up = `ENCRYPT.STRINGENCODE`(AES-256-ECB)」 | E267 两次登录实测推翻：STRINGENCODE 只命中机器码那次；E268 外层 3 位分组（33–95）+ XOR 0x60 得 50 B 纯 hex，内层 AES-128/192/256、RC4 全密钥全偏移无命中 |
| 「`/api.php` 自建服务端 / 透明代理」（10-23 计划 + E271 实现） | 作者服务器校验请求来源 IP：同一条真实请求从 `118.89.147.68` 发出 → `200`+0 字节，从客户端 IP 发出 → 成功 ⇒ E273 放弃万捷登录线 |
| 「v48/v49 也能跑全能/舞蹈」 | v9b 的「IP 兜底」把端口一并改掉（命中 IP 就不看原端口）→ 卡 `超克按键小精灵`；v50 才有 `--match port`；v56 实测 **IE 内核与 url_hook 无关**（登录窗内嵌 IE 自己导航 `www.wyasoft.com`→hosts→47:80→596 KB gb2312 当 HTML 解析→脚本错误→跳 Bing） |
| 「正版卡十次登录都过不了是万捷/卡密问题」 | E187：真凶是我们自己的 v55 `wsock32.dll` 劫持；`WJWL.DLL` 无哈希校验 |
| 「118 大漠腿挂了」/「`ck_zt` 是状态字段」/「`sgg_jj(0)` 会到期」 | 118→`119.91.52.77` 网络不通（本机直连 19 ms），去掉两条大漠重定向改本机直连即恢复；`ck_zt` 是窗口句柄/会话锁（97519514 等）；`sgg_jj(0)`=42 个 0 是免费码不失效，后台 `dmreg_slots` 只是占位符 |

## 5. 可复用到别处

1. **壳型轴和验证轴分开判**：同一「易语言+VMP」配不同验证打法完全相反——本目标脚本由服务端 `daima` 下发，改窗口/改引擎一律无效，只有接管卡密腿和万捷两条腿才有意义。
2. **端口归属先用日志钉死再迁移**：同一份 `ck_server.py` 同时跑在 10238/20238 两处，只有 `systemctl cat` + `ck_config.json` + 真实 `SELECT daima FROM zx_bp33` 日志能分清谁是产品、谁是钓鱼猫。
3. **内联 hook 偏移一律查 EAT，不硬编码**：`sub eax,0x6360` 的坟——同系统版本号下偏移可能落在相邻函数体内，头校验 + 写后回读必须一起上；`WSAIoctl` 类通用 code 必须加 16 字节 GUID 门槛（`25A207B9-DDF3-4660-8E76-69E9E58EEA1A`），否则任意内存被写。
4. **改一个字节看现象必须配对照组**：X18 的「进程退出」被 X21 的对照实验改判成「报错打断」，一个未验证的因果会污染后面十几轮。
5. **至少三份样本才下 diff 结论**：单份 diff 只给「91% 固定」，三份互差才把 6 字节 XOR 模型钉成 100%；等长改写同理（EXE overlay 用 zopfli 重打包，DLL 按文件大小校验 21,504 通过 / 25,600 卡死）。

## 6. 产物清单

```
04_开发改造\launcher-src\ck_launcher.py            启动器源码(726 行，exe 名驱动 6 产品)+ ck_config.json
04_开发改造\connect_hook\build_wsock32_v49/50/55.py  七腿重定向构建器(内置等价性锚点自检)
05_报告\交付_v51_20261021\wsock32.dll              12DC37C2… 诊断版(probe=on，读 7 个计数器)
05_报告\交付_v55_正式_20261021\wsock32.dll         D6A878F9… 21,504 B 生产版
04_开发改造\wjwl_symbol_break\Kc_hook_119.dll      D9C2F6E1… IP 表三处改到 119
04_开发改造\wjwl_symbol_break\hook_wjwl_arg.py     WJWL 入口 inline hook 框架(--len 可调)
03_分析记录\scripts\memdiff_sampler.py             80ms 扫内存抓 daima 解码态
03_分析记录\scripts\crack_zipcrypto.py             三级校验 ZipCrypto 爆破器(与 zipfile._ZipDecrypter 逐字节对齐)
03_分析记录\scripts\eprg_crypto.py                 易语言 .e/.ec 加解密(对称自测通过)
03_分析记录\scripts\read_v51_slots.py              只读探针: 计数器 + 旧/新 QQ 命中数
04_开发改造\服务端\ckauth\                         119 可部署服务端(ck_server.py / ck_white_legs.py / ck_cloud80.py / blob_pin.json)
04_开发改造\haproxy_hotstandby\deploy_hotstandby.py 热备部署器(--phase1/--phase2/--rollback)
02_反编译产物\作者脚本\超克_作者脚本_mp_real_20261011.txt  633,211 B 按键精灵源码明文(找图坐标/颜色/相似度)
<local-archive>                       261105 登录破解补丁谱系(9/11/12 可用，9=按 n 查表 → 会员态)
05_报告\chaoke-baipiao-client_技术结论与现状_20261023.md  四层攻坚结论 + 唯一有效路径
03_分析记录\notes\E01–E274(312 个文件)             证据编号全链
```
