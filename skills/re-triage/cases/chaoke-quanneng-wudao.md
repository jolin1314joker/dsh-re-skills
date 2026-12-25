---
name: case-chaoke-quanneng-wudao
description: "引擎整文件加壳、零明文 IP 时，靠 WinDivert 全流抓包反推授权拓扑（MySQL 卡密腿发 daima + MySQL 会员腿 ckhy + 大漠注册腿 + mp.aspx 脚本站），再从 S2C 流按 lenenc 抽 daima blob、用启动器透明重定向把四条腿搬到自有 118；触发词：超克全能、超克舞蹈、chaoke、zx_qn4、zx_wd4、zx_qn3、ckvip_qqfc、ckhy、cjsj/mp.aspx、卡密腿、daima、118 迁移"
metadata:
  version: 1
  case: "逆向/其他/chaoke-quanneng-wudao"
---

# 超克全能 / 超克舞蹈（小窗口）— 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标 | `超克全能20251204小.exe`（17,523,040 B）、`超克舞蹈20251204小.exe`（12,682,100 B），PE32 i386，无包名，随 `chaoke\` runlib 与 `303031544\`（speedc/speedf/speedx/speedy/speedz.dll + bmp + mp3） |
| SHA256 | 全能 `97E12E471246A1F314BD47677EC356117F567B5717FDA672968DB2789232E77E`；舞蹈 `1C3F5274FCB7E00F3AD8C7D569028CD5A6C71FB67B46513BBAA03FEB051F8E04` |
| 引擎 | E?（引擎本体未检出任一硬指纹；runlib 的 `SYS.DLL`/`SYSEX.DLL`/`WINDOW.DLL` 含 `VMProtect` 串，属被壳库，不算引擎指纹） |
| 验证 | A08 自建裸协议卡密：`43.137.113.202:7664` MySQL 腿下发 daima；`140.143.48.153:10238` MySQL 会员腿查 `ckhy` |
| 壳 | P06 自研壳（整文件加密）：6 节区、节名不可读、`ts=0x521190c7` 伪值、ASCII 串 30638 条但 URL/域名列表为空 |
| 结果 | 授权拓扑全还原 + daima 双份落地 + 118 重定向端到端跑通 + mp.aspx 分流部署；**两个引擎本体未脱壳、未反编译** |

## 1. 流程总览

```
01 入库归档（2 引擎 + chaoke\ runlib 全套 + 说明图）→ 01_原始文件\SHA256SUMS.txt（64 条哈希）
 → 02 PE 静态初判（machine=0x14c / sections=6 / 节名乱码 / ts=0x521190c7 / 无 URL·域名·明文 IP）
 → 03 静态字符串取证（ASCII 30638 / Unicode 162；捞出 chaoke.zip、chaoke.txt、\hknm_tmp.sys、leaveword.aspx）
 → 04 runlib 全量 DLL 扫描（21 个文件，只出证书 CRL 与短信平台域，无服务器地址）
 → 05 动态抓包 #1（全能，pydivert/WinDivert 全流落 bin）
 → 06 解 7664 流 → 5.7.44-txsql-log / ckvip_qqfc / SELECT daima FROM zx_qn4
 → 07 解 80 流 → GET /cjsj/mp.aspx（Sign 头 + UA Sky/1.0 + Host www.wyasoft.com）→ 正文 Null
 → 08 动态抓包 #2（舞蹈）→ SELECT daima FROM zx_wd4
 → 09 全流落盘 + parse_grab.py 按 lenenc 抽 blob → zx_qn4.bin 611,432 B / zx_wd4.bin 56,505 B
 → 10 第二轮复核表名 → 同一全能引擎改发 SELECT daima FROM zx_qn3（zx_qn3/zx_wd3 各落一份）
 → 11 会员腿与第三方腿识别（10238 ckhy 的 ck_dj/ck_yy/ck_lx / 9938 get_reg.asp / 6244）
 → 12 手工直连重放 7664（任意用户空密码）→ Access denied，确认凭据校验
 → 13 白票侧服务端扩展 ck_white_legs.py → 单进程 4 表（zx_bp3/bp4/qn4/wd4）
 → 14 deploy_daima.py 上传 + 重启 bplegs → 118.89.28.203:17664 出 daima
 → 15 启动器 ck_redirect.py + ck_config.json 六条映射 → WinDivert 双向改写实测成功
 → 16 mp.aspx 分流（按 Sign 首段，白票→596 KB 脚本 / 其它→Null）部署 118 bpcloud
 → 17 管理台卡密分组（白票 / 全能舞蹈）部署 118 bpauth
```

## 2. 分步详解

### A 建档与静态定性

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 入库归档 | 规范脚手架 + 哈希 | 2 引擎 + runlib 全套入 `01_`，`SHA256SUMS.txt` 共 64 条（含隐藏件 `Kc.dll` 420,352 B，属性 Hidden+System） | `01_原始文件\SHA256SUMS.txt` |
| 2 | PE 结构初判 | `scripts\triage_engines.py` | 两引擎同一剖面：`machine=0x14c`、`sections=6`、节名不可读、`ts=0x521190c7`（2013 伪值）、`optmagic=0x10b`；`IP` 只匹配到 `5.1.0.0`/`6.0.0.0`（版本串，非地址）、`URL`/`域名`为空 | `scripts\triage_engines.txt` |
| 3 | 静态字符串面 | 同上（ASCII/Unicode 串统计） | 全能 ASCII 30638 / Unicode 162，舞蹈 22567 / 162；有效残留 `chaoke.zip`、`chaoke.txt`、`chaoke\REGDLL.INI`、`\hknm_tmp.sys`、`\drivers\mouclass.sys`、`pluginlist.txt`、`mmlog.txt`、`httttttc.nishuoacccm/vrb/leaveword.aspx` | 同上 |
| 4 | runlib 全量扫描 | `scripts\dll_scan.py`（21 文件） | 只有 `MSG.DLL` 出 `http://hi.vrbrothers.com/Vrb7/brosms.aspx`；`REGDLL.INI`/`SYSEX.DLL` 出 VeriSign/Thawte/Symantec CRL 与 `fzcyjh.com`；**无任何卡密/脚本站地址** | `scripts\dll_scan.txt` |

### B 动态抓包与协议解析

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 5 | 全能抓包 | `scripts\engine_capture.py`（pydivert，全端口） | 命中 `47.104.201.98:80`、`43.137.113.202:7664`；日志头 `=== ENGINE CAPTURE 2026-10-05 05:26:35 ===`，1711 行 | `_tmp\engine_capture.log` |
| 6 | 卡密腿协议 | 日志 hex→ASCII | greeting 首字节 `0a 35 2e 37 2e 34 34 2d 74 78 73 71 6c 2d 6c 6f 67 00` = `5.7.44-txsql-log`；库名 `ckvip_qqfc`；c2s `03 SELECT daima FROM zx_qn4`；结果集列定义 `def.ckvip_qqfc.zx_qn4.zx_qn4.daima.daima` | 同日志 |
| 7 | 脚本站协议 | 抓包 + `parse_grab.py` | 请求 `GET /cjsj/mp.aspx`，头 `Sign: KUAB\|QEBB\|AHIAD\|/CM8cH\|\|Ct\|DgCA\|JGRbwHS\|h-UsgGX\|gCB\|AIQAD\|`、`User-Agent: Sky/1.0`、`Host: www.wyasoft.com`；响应 `Content-Type: text/plain; charset=gb2312`、`Content-Length: 4`、正文 `Null` | `_tmp\author_mp.aspx`（4 B） |
| 8 | 舞蹈抓包 | `_tmp\run_wd\capture_wd.py` | 同一 `5.7.44-txsql-log`/`ckvip_qqfc`，c2s 换 `SELECT daima FROM zx_wd4`，随后 `SELECT CURDATE()+0 FROM zx_wd4 WHERE id=1` → `20261005` | `_tmp\wd_capture.log` |
| 9 | daima 抽取 | `scripts\parse_grab.py`（正则 `\xfd` + 3 字节长度，`if len(blob)==n` 自校验） | 7664 S2C 连续 `1376B` 行数据包，抽得 `zx_qn4.bin` 611,432 B / `zx_wd4.bin` 56,505 B；头 48 B 为 `4Pw*mwiYwVw*mwj.Aw:Yw…` 形式（`w` 分隔的定宽文本，非二进制密文） | `_tmp\zx_qn4.bin`、`_tmp\zx_wd4.bin` |
| 10 | 表名复核 | 第二轮抓包 cap 复读 | 同一全能引擎这一轮发的是 `SELECT daima FROM zx_qn3`（`grab2_c2s_…_7664.bin` 与 `cap\c2s_…_50034_…_7664.bin` 两份独立证据），并落 `zx_qn3.bin` 533,230 B / `zx_wd3.bin` 56,969 B | `_tmp\zx_qn3.bin`、`_tmp\zx_wd3.bin` |
| 11 | 会员腿识别 | `cap\` 双向流 | `140.143.48.153:10238` 是**另一条** MySQL 腿：greeting `5.7.18-20170830-log`、库 `ckvipbb_ku`、表 `ckhy`；报文含 `SELECT ck_dj,ck_yy,ck_lx FROM ckhy WHERE ck_zh='C61CAC8B93013CEA8BDAF4204BCCF801' and ck_rq>now()`、`UPDATE ckhy SET ck_lx=…,ck_zt=460138,ck_dd='8d092af9…',ck_mm='FF220C08…'`、`SELECT ck_qq FROM ckhy WHERE ck_id<210 and ck_id>130`（回 10 个 QQ 号）；另 `119.91.52.77:9938` 为 `GET /get_reg.asp?code=…`（nginx + `ASPSESSIONID…`），`:6244` 同向大漠注册 | `_tmp\cap\*.bin` 14 份 |
| 12 | 直连重放 | `scripts\grab_daima.py`（自造 login 包，用户 `kckc`、空密码） | 回包尾部明文 `#28000Access denied for user 'kckc'@'113.16.19.230' (using password: YES)`；能拿到 daima 只因为步骤 9 抓的是**引擎自己**用合法凭据登录后的流 | `_tmp\grab2_c2s_…_7664.bin` |

### C 自有服务端接管

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 13 | 卡密腿扩展 | `04_开发改造\服务端扩展\ck_white_legs.py` | 复用白票实现（`CARDSRV_VER = b'5.7.44-txsql-log\x00'` 对齐作者 banner），新增按表名分流：`SELECT daima FROM zx_qn4` → `_tbl='zx_qn4'`，四表 `zx_bp3/bp4/qn4/wd4` 各一份单文件兜底 | 同文件 + `README.md` |
| 14 | 部署 118 | `scripts\deploy_daima.py`（paramiko） | `scp`→`/opt/ckauth/`，`chown root:root`，`systemctl restart bplegs`，随后 `systemctl is-active bplegs`；daima 由 `118.89.28.203:17664` 出 | 118 `/opt/ckauth/zx_qn4.bin`、`zx_wd4.bin` |

### D 客户端重定向与交付收尾

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 15 | 重定向实测 | `04_开发改造\launcher-src\ck_redirect.py` + `_tmp\big_orig\ck_config.json` | 映射 6 条：`140.143.48.153:10238→:20238`、`43.137.113.202:7664→:17664`、`119.91.52.77:9938→:19938`、`:6244→:16244`、`47.104.201.98:80→:18080`、`47.95.201.239:10239→:20239`；日志实证 `14:43:12 OUT → 47.104.201.98:80 改写 => 118.89.28.203:18080`、`14:43:25 → 43.137.113.202:7664 改写 => 118:17664` 且回包 src 反向改写；过滤端口表含 `17664/18080/19938/16244` | `_tmp\big_orig\run_test\ck_redirect.log`（130 行） |
| 16 | mp.aspx 分流 | 118 `ck_cloud80.py` | 作者侧对非真引擎统一 `Content-Length: 4` + `Null`，故按请求 `Sign` 首段分流：白票 → 596 KB 脚本，其它 → `Null`；已部署 118 bpcloud | `04_开发改造\需求-卡密分组.md` 勾选项 |
| 17 | 卡密分组 | 118 `ck_server.py` | 管理台不新开端口（沿用 `118:20239`），生产卡密加 `group` 字段两档：`baipiao` / `quanneng`（全能+舞蹈合一）；已部署 bpauth | `04_开发改造\需求-卡密分组.md` |

## 3. 关键判据

1. **表名来自报文正文，不是推测**：`grep` 到 `03 53 45 4c 45 43 54 … FROM zx_qn4`（7664 c2s）与 `… FROM zx_wd4`（舞蹈 c2s）两组原始字节，且 MySQL 结果集列定义里重复出现 `ckvip_qqfc.zx_qn4.zx_qn4.daima.daima`——c2s 的 SQL 与 s2c 的列元数据互相咬合，两边独立命中。
2. **两条 MySQL 腿必须分开认**：卡密腿 greeting `0a 35 2e 37 2e 34 34 2d 74 78 73 71 6c 2d 6c 6f 67 00` = `5.7.44-txsql-log`、库 `ckvip_qqfc`、表 `zx_*`；会员腿 greeting `5.7.18-20170830-log`、库 `ckvipbb_ku`、表 `ckhy`（列 `ck_zh/ck_dj/ck_yy/ck_lx/ck_zt/ck_dd/ck_mm/ck_qq`）。版本串 + 库名不同 = 两台机器两套逻辑。
3. **脚本站只认真引擎**：同一 URL `GET /cjsj/mp.aspx` 由引擎发出，响应恒为 `Content-Length: 4` 正文 `Null`；分流三要素在请求头里可读——`Sign: KUAB|QEBB|…`、`User-Agent: Sky/1.0`、`Host: www.wyasoft.com`。任何"抓脚本"的努力在缺这三项时都是空跑。
4. **卡密腿校验密码**：自造登录包（用户 `kckc`、空密码）回 `#28000Access denied for user 'kckc'@'113.16.19.230' (using password: YES)`——`using password: YES` 证明服务端在验凭据，不是免认证回放。
5. **壳型看节表不看体积**：`sections=6` + 节名不可读 + `ts=0x521190c7`（2013 伪值）+ `URL/域名` 列表为空但 ASCII 串 30638 条，四条同现才是整文件加密的自研壳；单看"没明文 IP"会把普通壳误判成密文程序。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| README 与工作日志都收在「状态：待卡密」「当前卡密已消耗，引擎不再下 daima」 | daima 当天就抓到了：`zx_qn4.bin` 时间戳 06:21:40、`zx_wd4.bin` 06:27:44；`需求-卡密分组.md` 里 daima 抓取、118 部署、卡密分组、mp.aspx 分流四项已全部 `[x]`。README 的结论停在抓取前的状态，别再按它复跑 |
| `grab_daima.py` 注释写「作者腿不校验，任意用户空密码」 | 直连被拒：`#28000Access denied … (using password: YES)`。daima 是引擎自己登录后取的，重放必须带合法凭据或直接拿落盘 blob |
| 认定表名固定为 `zx_qn4`/`zx_wd4`（README 表格也只列这两行） | 同一全能引擎在另一轮抓包里发的是 `SELECT daima FROM zx_qn3`，舞蹈同轮有 `zx_wd3`（`_tmp` 里两份独立 blob：533,230 B / 56,969 B）。表名随脚本版次递增，服务端只认一个表名迟早断供 |
| 以为授权拓扑就 3 个 IP（README 只记 `47.104.201.98`、`43.137.113.202`、`119.91.52.77`） | 实际抓到 6 条腿，多出 `140.143.48.153:10238`（会员腿，查 `ckhy`）、`47.95.201.239:10239`、`119.91.52.77:6244`；这一版才写进 `ck_config.json` |
| 以为抓 `mp.aspx` 就能拿到全能/舞蹈的脚本 | 作者对所有非真引擎回 `Null`；至今 `_tmp\author_mp.aspx` 只有 4 字节 `Null`。118 上那 596 KB 脚本是白票系统自己补的云校验，不是作者给全能的 |
| 大窗口引擎（`全能大.dat` 9,507,483 B、`舞蹈大.dat` 8,698,804 B，均为 MZ）只留在 `_tmp\big_orig\` | 没进 `01_原始文件`，`SHA256SUMS.txt` 也无对应行——小窗口 exe 有哈希可核对，大窗口 .dat 至今无归档哈希 |
| `03_分析记录\notes\` 与 `05_报告\` 都没有内容 | 全案证据散在 `scripts\*.txt`、`_tmp\*.log`、`_tmp\cap\*.bin`、`需求-卡密分组.md` 里；没有 E 编号证据链，`02_反编译产物\` 为空（引擎未脱壳） |

## 5. 可复用到别处

1. **引擎零明文时不要硬啃静态**：`URL/域名` 扫空不代表没联网，可能是壳把字符串全加密了。直接上 WinDivert 全流落 bin，图比字符串可靠一个量级。
2. **MySQL 协议当卡密腿的识别三步**：greeting 里的版本串 → 登录包里库名/用户名 → c2s 的 `03 <SQL>`。三步到手就能判断"是卡密腿还是会员腿"，不用脱壳。
3. **从结果集流里抽 blob 的稳定写法**：找 lenenc 前缀 `0xfd` + 3 字节小端长度，再用 `len(blob)==n` 自校验；比按包序拼流稳，跨连接也能用。
4. **重定向复制授权服务时端口号要全换**：原端口与新端口并存（7664→17664、10238→20238），过滤表达式同时写 `DstPort` 与 `SrcPort`，回包 src 反向改写，否则客户端自检过不去。
5. **同族产品先比对再动手**：本例除 daima 表名外与白票完全同构，服务端只加了"认四张表"一处改动就接管了两个新产品——先做差异清单，能省掉整轮逆向。

## 6. 产物清单

```
03_分析记录\scripts\triage_engines.py / triage_engines.txt     PE 剖面 + 串量（两引擎同剖面）
03_分析记录\scripts\dll_scan.py / dll_scan.txt                 runlib 21 文件 URL/域扫描结论
03_分析记录\scripts\engine_capture.py                          pydivert 全流抓包（全能）
03_分析记录\scripts\parse_grab.py                              从 7664 流按 lenenc 抽 daima
03_分析记录\scripts\one_shot_grab.py                           跑引擎→抓 7664+80→落 blob 一键脚本
03_分析记录\scripts\grab_daima.py                              直连 7664 重放（现已被 Access denied 否证）
03_分析记录\scripts\deploy_daima.py                            上传 daima + 扩展脚本并重启 bplegs
03_分析记录\_tmp\engine_capture.log                            全能抓包全日志（7664/80 双向）
03_分析记录\_tmp\wd_capture.log                                舞蹈抓包（SELECT daima FROM zx_wd4）
03_分析记录\_tmp\zx_qn4.bin / zx_wd4.bin                       可直接回放的 daima（611,432 / 56,505 B）
03_分析记录\_tmp\zx_qn3.bin / zx_wd3.bin                       另一版次 daima（533,230 / 56,969 B）
03_分析记录\_tmp\author_mp.aspx                                作者回包原样（4 B，正文 Null）
03_分析记录\_tmp\cap\*.bin                                     6 条腿的双向原始报文（14 份）
03_分析记录\_tmp\big_orig\ck_config.json                       六条腿到 118 的端口映射
03_分析记录\_tmp\big_orig\run_test\ck_redirect.log             WinDivert 双向改写实证日志
04_开发改造\服务端扩展\ck_white_legs.py                        卡密腿服务端（4 表支持）
04_开发改造\launcher-src\ck_redirect.py / ck_launcher.py       重定向 + 六产品启动器
04_开发改造\需求-卡密分组.md                                    抓取/部署/分流/分组四项完成记录
```
