# Playbooks · 实战速查卡总索引（Tier 1）

> 从 29 份真实逆向案例提炼的高密度实战卡。**实战先读对应 1 份 Playbook，再决定是否查 Tier 2 原始案例（`../cases/INDEX.md`）或槽位手册（`../flows/`）。**

| 速查卡 | 适用目标 / 硬指纹 | 核心战术 | IG5 协同 |
|---|---|---|---|
| [01 · 易语言与国产验证](01-elang-and-domestic-auth.md) | `RT_VERSION eyuyan.com`、`E.App`、`_EL_HideOwner`、`WJ_Chushihua`、`dm.dll`、超克 `/v3/*` | 双版本字节差分 + `push imm32` 自定位；万捷盯**会话对象**而非返回值；大漠走 COM vtable | `ig5_open` / `ig5_strings` / `ig5_decompile` / `ig5_patch_bytes` |
| [02 · 强壳与私有验证](02-strong-protectors-sp-mapo-vmp.md) | `.svmp1-5`、`.mapo/.mapo2`、`.themida`、`a5a6/b1b2` 65500、`mnq.dll` | **SP 禁附加 x64dbg**；先 dump 再谈脱壳；明文结果码目录 = 分支清单；WebZCM 走协议重放 | `ig5_scan` / `ig5_protocol`（慎用 `ig5_dbg`） |
| [03 · Python / .NET / Delphi / Electron](03-python-dotnet-delphi-electron.md) | `NUITKA×60`、`MEI`/PYZ、`ConfuserEx`、`DNGuardRTHVM`、`.asar`/`WebView2` | Nuitka 读常量池不找 `.pyc`；PyInstaller 剥壳后防 `card_recheck` 死锁；ConfuserEx 反射调自身解密函数 | `ig5_package` / `ig5_decompile` / `ig5_crypto` |
| [04 · Android Lua 容器与加固](04-android-lua-and-hardening.md) | `script.lrj`、`libengine.so`、`script.lc` (`eflc`)、`Auto.js`、`global-metadata.dat`、`libjiagu` | LRJ 算 `libengine.so` md5 复用偏移 + Frida dump；`eflc` 高熵及时止损；APK 先做加固脱壳 | `ig5_app_observe` / `ig5_open` + 随包 `scripts/android-lua/` |
| [05 · 云下发与服务端仿制](05-cloud-payload-and-server-emulation.md) | `SetScriptCode`、裸 IP 零 DNS、PlayerPrefs 被回写、`U2FsdGVkX1`、AES-GCM 双密钥 | 先回答“地址从哪来”；tshark 空 DNS 直上流量层；iptables DNAT 不带端口；WinDivert 避 `127.0.0.1` | `ig5_protocol` / `ig5_crypto` |

## 选卡速判 3 步
1. 用随包 `diec.exe <目标>` + IG5 `ig5_scan` 采硬指纹（段名 / 导入表 / `RT_VERSION` / 熵）。
2. 在上表命中对应 Playbook（可能同时命中 2 张，如“易语言 + WebZCM”→ 先看 02 确认无本地判定点，再看 05 做重定向/重放）。
3. 碰到卡点再查 [../cases/INDEX.md](../cases/INDEX.md) 里的同类案例 **第 4 节（卡点与弯路）**。
