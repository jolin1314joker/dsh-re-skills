# wx-flow-01 · 案例夹（分诊 / 总入口）

> **档位**：A 收工 13 个 / **B 半成品 6 个** / C 侦察 2 个。半成品见 `..\references\wip-ledger.md`：**B07 XG_RuntimeBroker**（有载荷无报告）、**B08 XG_WeGame_protocol**（有分析却标进行中）、**B09 XG_Huoyue**、**B10 Yujian_Miaokai**、**B11 JiangHu_KaiPian_GEE**（索引表未解）。


> 本槽位承担：引擎判别全族（E01–E12）+ A05 万捷 + A07 自建HTTP + A11 Web/协议。
> 一手底稿：`..\references\case-index.md`、`..\_case-index\raw-readme-digest.md`

## 命中本槽位的 21 个案例

| 标识 | 引擎 | 验证 | 可复用结论 |
|---|---|---|---|
| `逆向\Windows\87_Freeman` | E01+E02+E10 | A07 | Delphi DLL 用 UPX 脱壳后 51,200→112,640 B；机器码 = MD5(CPUID+磁盘卷序列号+主板BIOS+MAC)；REST `a.bq87.cc/87server/rest_post` 字段 AES256-ECB + uMd5 |
| `逆向\Windows\autoKaipao_kk2610290` | E01+E12 | A06 | 三件套全 Themida 3.x（主程序/看门狗/卡密SDK）；OCR 是 `tomator209.dll`=TomatoOCR 44 导出 `52tomato.com` 设备绑定；运行期释放到 `%TEMP%\<11位>\` 的 TLib/TApi/百宝云/大漠别漏收 |
| `逆向\Windows\QY` | E05 | A07 | onefile Python **3.12→3.13 跨版本**，pyc magic 不同；6 层加密逐层破；服务端 `qy.adg5586.icu` 有 `resp_secret` 验签 + 每卡水印 |
| `逆向\Windows\FishingCat_自研` | E04 | A09 | Nuitka 常量池可复原 17 模块/13 类/337 方法/281 函数/34 个中文字符串；`parse_const_pool.py` 产出 `qualnames.tsv` |
| `逆向\Windows\FishingCat_GeekCat` | E04 | A07 | 脱壳版 8.92 MB / 加壳版 2.55 MB；改动只需 4 处等长字节替换 + 反检测改写 + manifest asInvoker |
| `逆向\Windows\FishingOrange` | E01+E12 | A00 | **版本差异分析的范本**：2.83→2.86 全部语义改动只有 4 字符串 + 1 处 `je→nop×6`；其余 42.98 万字节差是字符串池重排导致的绝对地址重绑，不是逻辑改动 |
| `逆向\Windows\Huo` | E03+E06+E07e | A07+A09 | Costura(Fody) 打包的 .NET 未混淆；`env.dll` 是 Go 写的 SunnyNet MITM（402 导出）；改包逻辑走云端 Lua |
| `逆向\Windows\JiangHu_KaiPian_GEE` | E02 | SMProtect | **PAK 没有密码**：`78 9C` 577 处证明是 zlib 不是加密；长度字段 XOR `0x60606060`；Delphi ShortString 头 `07 "GEEPAK3"`；引擎解析 `0xd9be6a`（5 路 switch 对应 5 种格式） |
| `逆向\Windows\rensan_anjian-xiaojingling` | E07c | — | mymacro 路线：自研壳 6 RWX 节 → 内存切 43.4 MB ZIP → 52 token 对照表 → 反混淆 VBS（207 行）+ 403 图像模板 CSV |
| `逆向\Windows\35-38_.sp` / `Tongzhan_sp` | E01 | A02 | 与 `逆向\其他\SP` 同目标散件（SHA256 `883259A9…`）；合并处理，别开三份账 |
| `逆向\Windows\XG_AutoActive` | E01+E09 | — | 易语言加载器 overlay 36.8 MB 里藏 Safengine 内层 PE（7 节）；`Map\*.scs` 321 个全加密（熵 7.997–7.999，321 个头全不同，无 magic） |
| `逆向\Windows\XG_Huoyue` / `XG_RuntimeBroker` / `XG_WeGame_protocol_RuntimeBroker` / `Yujian_Miaokai` | ? | ? | 仅建档待分诊，本槽位第一动作 = 跑 `scan.ps1` 补三编号 |
| `逆向\其他\lieyanjuexing.ziyuanjia.cc` | E10(JS) | A11 | 21 个 ES Module 未压缩未混淆可直接还原；51 端点；鉴权 401/403 无遗漏、防枚举、字段白名单、CORS 不反射 |
| `逆向\其他\xuz6.com` | E10(JS) | A11 | 缓存方向反了：入口 HTML 与 assets 同 `max-age=604800` → 旧 HTML 拉 404 bundle → `#app` 长度 15 白屏 |
| `研究\协议\aios.wbjmoj.cn` | E10+wasm | A11 | 服务端三层 `wm→rm→明文`；空 catch 吞 wasm panic 导致"提交不了"；407 条玩法字典；登录墙用路由守卫残骸 + 本地镜像 mock 绕过 |
| `研究\样本\wbjmoj.cn` | E10+Java | A11 | `token = YYYYMMDD_UUIDv4`；`/customer/getCust` 读客户全表且密码明文；无 RCE 面（写接口 400、无 Actuator、无 SQLi 回显） |
| `研究\协议\nprotect-opensource` | E09 | A10 | 游戏加载的是 **DLL** 不是驱动，样本只覆盖用户态侧 |
| `研究\样本\WindowsDefenderRemover_ionuttbara` | — | — | 第三方工具参考（移 Defender / VBS / SmartScreen / Tamper Protection） |

## 本槽位提炼的通用手法

1. **版本差异 = 最快的语义定位**。两个版本做字节比对，先剔除"字符串池重排导致的地址重绑"，剩下的才是真改动（FishingOrange 42.98 万字节差 → 实际 5 处）。
2. **"看起来是加密"先证伪**。zlib 的 `78 9C`、Delphi ShortString 的长度前缀，都比"加密"更常见（JiangHu PAK）。
3. **Nuitka 不找 pyc**。有 `NUITKA` 标记且无 PYZ 就直接走常量池，别浪费一天。
4. **Python 版本先对齐**。pyc magic 不对，反编译全废（QY 3.12 vs 3.13）。
5. **Web 目标先抽端点再谈漏洞**。前端没混淆就等于白送接口清单。
