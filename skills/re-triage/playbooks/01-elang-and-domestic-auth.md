# Playbook 01 · 易语言、大漠插件与国产网络验证（A05 / A07 / E01 / E12）

> 提炼自案例：`FishingOrange`、`chaoke-baipiao-client`、`autoKaipao_kk2610290`、`xigua0702`、`87_Freeman`。

## 1. 硬指纹识别
- **易语言 E01**（至少 2–3 条同源才定性）：
  - `RT_VERSION` 含 `eyuyan.com` 或 `dywt.com.cn`；manifest `name=E.App`；
  - 窗口类 `_EL_HideOwner` / `WTWindow`；
  - 导入 `MFC42.DLL`/`MSVCP60.dll`、VC6 Linker 6.0、特征资源 `E2EE_IDR_DLL` / 导出 `e2ee_*`；
  - 栈填充可见 GBK `烫烫烫`。
- **大漠 E12**：`dm.dll`（COM `DllRegisterServer`）或 `DmReg.dll`（`SetDllPathA`），`dm.Reg` 走 **IDispatch vtable `+0x564`**（常用偏移：`+32 GetColor`、`+64 BindWindowEx`、`+1140 KeyPress`、`+1308 FindColor`、`+1380 Reg`、`+1500 MoveTo`）。
- **万捷 A05**：`WJ_Chushihua` / `WJ_Denglu` / `WJ_Zifu` / `WJ_Jiemi`；`POST /api.php?k=&s=&q=&seid=`；RC4（`0x80000301` 标记）+ 动态随机 key；`qmcfile.zip`。
- **自建 HTTP A07（如超克 `/v3/*`）**：`softwareId`/`aesPass`/`machineCode`、响应前缀 `U2FsdGVkX1`（CryptoJS `Salted__`）、`GET /v3/obtainSoftware`、`/v3/activation`。

## 2. 标准打法路线（配合 IG5）
1. **静态侦察**：`diec.exe` 查壳 → `ig5_open` + `ig5_strings`（注意 **GBK / UTF-16LE 双编码**）+ `ig5_listing kind=imports|exports`。
2. **有对照版本时优先做双版本差分**：
   - 字符串差集 → NOP/补丁点枚举 → 唯一锚点位移测定（把重编译噪声与真实语义改动彻底分开）。
3. **补丁 `push imm32` 重定向模板（如改大漠注册码/URL）**：
   - 新串写入 `.rdata` 尾部全零 slack；
   - **严禁硬编码偏移**：按原串 VA 在 `.text` 搜索 `0x68 <imm32>` 自定位；
   - 写后护栏校验：前导 `0x68` + 新 VA + 后随 8 字节与原版一致（确认零 `add [ecx],al` 破坏指令边界）。
4. **万捷 A05 专项打法**：
   - 先确认脚本来源（很多时候**不在本地 `qmcfile.zip`**，而是服务端 `daima` 字段下发：解码态固定模板 + 6 字节会话 XOR）；
   - 状态机看 **`WJ_Chushihua` 创建的内部会话对象**，不看返回值；
   - `WJ_Jiemi` 第一次返回的是**会话密钥**而非到期日期，Hook 必须加调用计数器分槽。
5. **重定向代际选择（从稳到脆）**：
   - 优先 `wsock32.dll` IAT + inline hook（务必通过 `eat_find("WSAIoctl")` 定位并做函数头校验+写后回读，不要硬编码 `connect-0x6360`）；
   - WinDivert 适合无壳/裸 IP 场景，注意避免回环与双实例冲突。

## 3. 高频踩坑与避坑清单
| 踩坑现象 | 真实原因与正解 |
|---|---|
| 看到 IAT 有 `CreateFileW/DeleteFileW/WinExec/FindFirstFileA` 以为是删盘木马 | 易语言 `krnln` 标准支持库自带导入，**有导入 ≠ 会调用**；用“必缺 API 清单 + 字符串 + 句柄面”交叉判断 |
| 静态 xref 在易语言里大片断链 | 易语言特性，改走 `ig5_dbg` 动态定位或先查明文日志（GBK/936） |
| `push 0x20A` 被误认成 `WM_MOUSEWHEEL` | 易语言里 522 是错误弹窗行号，结合上下文确认 |
| 改 `WJ_Denglu` 返回值为 `0/1/""` 始终进不了会员态 | 会话对象未建立，必须按调用序列对齐 `WJ_Chushihua` → `WJ_Zifu` → `WJ_Jiemi` |
| 用自建服务器透明代理万捷 `/api.php` 收到 `200` + **0 字节** | 服务端校验请求来源 IP，代理原理不可行，及时止损 |
| 用 64 位 PowerShell 枚举易语言 32 位进程只看到 3 个模块 | 目标是 WOW64，必须用 `SysWOW64\WindowsPowerShell` 探针 |
| 易语言 exe `dm.Reg` 改完报内存不可写崩溃（如 `0x80000601`） | `push imm32` 偏移差 1 字节吃掉了后续 `push 1` 的 `0x68`；改按 VA 自定位 |
| `bat` 脚本启动提权报 `缺少对象: 'UAC'` 或依赖检查失效 | CRLF 行尾、用 `goto` 标签而非括号内未转义 `)`、用 `set "MISS=1"` 避免尾随空格 |

## 4. 深入案例参考
- `../cases/FishingOrange.md`（双版本差分 + 大漠注册码改写 + 超克 `/v3/*`）
- `../cases/chaoke-baipiao-client.md`（万捷 A05 + `wsock32` 七腿 + `daima` 解码）
- `../cases/xigua0702.md`（整文件加密壳 + 静态判定与动态脱壳）
- `../cases/87_Freeman.md`（机器码算法 + AES256-ECB）
