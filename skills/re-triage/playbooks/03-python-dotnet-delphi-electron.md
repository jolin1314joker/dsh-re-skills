# Playbook 03 · Nuitka、PyInstaller、.NET/ConfuserEx、Delphi 与 Electron

> 提炼自案例：`FishingCat_自研`、`FishingCat_GeekCat`、`QY`、`Huo`、`JiangHu_KaiPian_GEE`、`lieyanjuexing.ziyuanjia.cc`、`xuz6.com`。

## 1. 硬指纹与最快突破路径

| 引擎 | 硬指纹 | 不要走的死路 | 最快突破路径（配合 IG5） |
|---|---|---|---|
| **Nuitka (E04)** | `NUITKA`×60、`__nuitka`、导入 `pythonXX.dll`、无 `PYZ`/`MEI` | ❌ 找 `.pyc`、还原完整 Python 函数体（定死不可复原） | 解析常量池记录 **`C<3B flags>a<函数名>\0`** + `a`/`u`/`T<n>`/`D<n>` → 一次拿回模块/类/方法/形参/中文串/JSON 返回结构；再用 `ig5_open` + `ig5_decompile` 看关键原生锚点（如 `jsonify`） |
| **PyInstaller (E05)** | `MEI\x0c\x0b\x0a\x0b\x0e` CArchive、`PYZ-00.pyz`、`pyvers=312/313` | ❌ 不核对 Python 版本直接反编译 | 手写/提取 TOC → 留意裸 marshal code object（无 pyc 头，首字节 `0xe3`）→ 多层容器（如 `QYOB1` = magic+zlib+XOR、Lua XXTEA）逐层剥离 → mock 服务端 + 内存全量替换 SRV（每次地址变） |
| **.NET / ConfuserEx (E03)** | `mscoree.dll`、`AssemblyRef`；`<Module>{guid}.m_…`、方法体剩 `return null;` | ❌ 直接用 Python 猜复杂 AES-GCM/AAD 组合 | 若类名/方法名仍明文，**写独立探针反射加载目标 exe，直接调它自己的加解密函数（如 `CipherUtils` / `AesGcmDecryptFromBase64`）**，秒出 AAD 和明文 |
| **DNGuard HVM (A04)** | `DNGuardRTHVM.dll` / `hvmruntm.dll` / `NativeRuntime` | ❌ L4/L5 做全量去虚化 | ≤L3 走 JIT-hook dump；L4/L5 只冲授权门（参见 `../flows/flow-05/`） |
| **NativeAOT (.NET)** | 打不开 dnSpy 且见 `S_P_CoreLib` | ❌ 当托管 IL 分析 | 按原生 E09 走 `ig5_open` + `ig5_decompile` |
| **Delphi (E02)** | `Borland`/`Embarcadero`、`VCL TForm`、ShortString（长度字节+大写串） | ❌ 按 C 风格 `\0` 串解析数据头 | 按 ShortString 长度字节切分，关注自定义 `.pak` 索引表 |
| **Electron / CEF / Web (E10 / A11)** | `.asar`、`libcef`+`cef.pak`、`WebView2Loader.dll` | ❌ 一头扎进原生主进程（4 倍慢路） | 先用 IG5 **`ig5_package action="js_app"`** / ASAR 解包 + CDP 调试；Web 端直接梳 ES Module 端点清单与鉴权模型 |

## 2. 高频实战技巧（来自真实案例）
1. **Nuitka “静态零引用”必设对照组**：
   - 在 `FishingCat` 中，应用常量池被 Ghidra `ReferenceManager` 判 `total_refs=0`，但相邻的运行时区有 **10,575 次** RIP 引用——说明工具没瞎，而是常量池通过 `.data` 中的 `{ptr, id, size}` 索引表间接访问；运行期 RPM 在堆里搜到了 14 处副本，成功推翻“死数据”误判。
2. **PyInstaller 改补丁小心“掉授权死锁”**：
   - 如 `QY` 中，`card_recheck` 每 20–60 秒比对 `card.txt` 与内存 `cur`，不一致就调 `card_invalidate()` 清空 `card.txt` 形成不可自愈死锁；心跳 `hb` 与 `activate` 须返回一致的完整字段和远期 `EXP`。
   - 跨版本升级比对先做 **CArchive TOC + `co_code` 逐字节 diff**：往往 99% 函数体未变，只换了域名或到期硬闸，旧补丁直接平移。
3. **ConfuserEx + 双密钥协议**：
   - 遇到上行 `encrypt-key` 做 raw RSA 解出不是 `00 02`/`00 01` 时，排除单公钥体系——检查启动阶段 `auth/env` 接口是否下发了会话级密钥对（包含私钥）。
   - 用客户端自身函数做解密 oracle（注意匹配 32 位/64 位进程架构，不注入运行中进程）。
4. **注意工具输出编码**：
   - 某些外部反编译/REA 报告输出是 **UTF-16LE + BOM**，按 UTF-8 正则统计会出现假阴性（0 命中）。

## 3. 深入案例参考
- `../cases/FishingCat_自研.md`（Nuitka 常量池复原 + 对照组零引用复核 + Flask 5000 活体 API 收割）
- `../cases/QY.md`（PyInstaller 6 层剥壳 + QYOB1/XXTEA + 掉授权死锁 + 版本 diff）
- `../cases/Huo.md`（ConfuserEx 反射调用 `CipherUtils` + RSA-OAEP/AES-256-GCM 双密钥）
- `../cases/FishingCat_GeekCat.md`（Nuitka + UPX + 等长替换）
- `../cases/JiangHu_KaiPian_GEE.md`（Delphi PAK 解包）
- `../cases/lieyanjuexing.ziyuanjia.cc.md` & `../cases/xuz6.com.md`（Web 前端端点与白屏闭环）
