# 引擎轴矩阵（Engine Stack Matrix）— E01…E12

> **用途**：拿到目标先判"这是什么东西写的"，不判验证。引擎决定**方法**（能不能静态读、要不要动态定位、有没有字节码可反编译）。
> **来源**：H 盘 56 个归档案例的一手结论，不是教科书推测。每条都带案例路径。
> **铁律**：引擎判定必须来自**硬指纹**（RT_VERSION / 段名 / 导入表 / 标记字符串 / 元数据），不许"看起来像"。

---

## 判别优先级

```
1. 段名 + RT_VERSION/资源    → 抓语言厂商（易语言 eyuyan.com、Delphi VCL、.NET 元数据）
2. 标记字符串                → 抓打包器（NUITKA / MEI / Go build ID / LuaN）
3. 同目录伴随文件            → 撕掉伪装（WebView2Loader.dll → Tauri；global-metadata.dat → Unity）
4. 导入表 + 体积/熵剖面      → 抓原生 vs 托管 vs 脚本宿主
5. 最后才看图标/名字/界面    ← 这一层最会骗人（com.tencent.mmi 是伪装包名）
```

---

## E01 易语言（e-language）

| 项 | 内容 |
|---|---|
| **硬指纹** | RT_VERSION `Comments = http://www.eyuyan.com`；字符串「系统核心支持库」「易语言」；GBK 编码串；栈填充 `CC CC`/「烫烫烫」；变参 thunk 密集 |
| **典型形态** | 主程序用易语言写壳/UI，真正干活的是外挂 DLL（大漠 dm.dll、TomatoOCR、TC 引擎 TLib/TApi） |
| **静态可读性** | 中。静态 xref 在易语言里**极容易断**，必须动态定位 |
| **坑** | ① 易语言程序 32 位居多，但**加载器可能是 64 位**；② 见到「烫烫烫」别当成字符串证据，那是栈填充；③ `push 0x20A` 里的 522 是**易语言错误弹窗行号**，不是 WM_MOUSEWHEEL（见 fishing-lure-auto 的早期误判更正） |
| **槽位** | 无重壳 → `wx-flow-01`；+VMP 且功能纯本地 → `wx-flow-03`；整文件加密/RWX 节 → `wx-flow-02` |
| **H 盘案例** | `逆向\Windows\87_Freeman`（易语言 + Delphi 机器码 DLL）· `逆向\Windows\autoKaipao_kk2610290`（+Themida 3.x）· `逆向\Windows\xigua0702`（48.7 MB，整文件加密）· `逆向\Windows\FishingOrange`（+大漠 COM vtable）· `逆向\Windows\XG_AutoActive`（易语言加载器 + Safengine 内层）· `逆向\其他\SP`（+SProtect） |

## E02 Delphi / VCL / C++Builder

| 项 | 内容 |
|---|---|
| **硬指纹** | `Borland` / `Embarcadero` 字符串；VCL 类名 `TForm`/`TButton`；事件驱动结构；diec 有 15 个签名 |
| **静态可读性** | 高。可用 IDR 复原件/事件/VMT |
| **坑** | Delphi ShortString 出现在**数据格式头**里（`07 "GEEPAK3"` = 长度字节 + 串），见到"长度前缀 + 大写串"先想 Delphi，不要当加密 |
| **槽位** | `wx-flow-01` |
| **H 盘案例** | `逆向\Windows\JiangHu_KaiPian_GEE`（GEE/V8M2 引擎，PAK 是 zlib **不是加密**）· `逆向\Windows\87_Freeman`（HardwareID.dll = UPX 壳 Delphi） |

## E03 .NET / IL（WPF / WinForms / Costura）

| 项 | 内容 |
|---|---|
| **硬指纹** | `mscoree.dll`；AssemblyRef/Assembly 元数据；程序集名可读；dnSpyEx/ILSpy 直接打开 |
| **硬指纹（伪 .NET）** | dnSpy 打不开 + 单文件原生 + `S_P_CoreLib` → **NativeAOT**，走原生 RE，不是托管 |
| **打包伴随** | Costura/Fody 把依赖塞进资源（`Huo.exe` 就是），dnSpy 里看到 `costura.*` 资源即确认 |
| **槽位** | 未加固 → `wx-flow-01`；DNGuard HVM → `wx-flow-05` |
| **H 盘案例** | `逆向\Windows\Huo`（.NET 4.6.2 WPF + Costura + SunnyNet Go + NLua 云端改包） |

## E04 Nuitka

| 项 | 内容 |
|---|---|
| **硬指纹** | `NUITKA`×60、`__nuitka`×5、`https://nuitka.net/info/segfault.html`；**无 .pyc / 无 PYZ**；导入表满是 `PyObject_Call`/`PyTuple_New`/`PyCode_New*` |
| **静态可读性** | **低**。没有字节码可反编译，"解包→反字节码"是死路。只能走常量池复原（模块/类/方法/形参/局部变量/中文字符串） |
| **误判区** | 长得像脚本，其实是原生。diec 可能报 Python，别高兴太早 |
| **槽位** | `wx-flow-01`（`playbooks/nuitka.md`） |
| **H 盘案例** | `逆向\Windows\FishingCat_自研`（复原 17 backend 模块 / 13 类 / 337 方法 / 281 应用函数）· `逆向\Windows\FishingCat_GeekCat`（Nuitka + UPX，脱壳后 4 处等长替换） |

## E05 PyInstaller

| 项 | 内容 |
|---|---|
| **硬指纹** | `MEI`/`MEIPASS`、`python3XX.dll`、`pyi-`、高熵 overlay、onefile 解包到 `%TEMP%\_MEIxxxxx` |
| **静态可读性** | 高。pyinstxtractor → pycdc/marshal+dis 出源码 |
| **坑** | Python 版本决定 pyc magic；见过 3.12 和 **3.13**（QY V296 就是 3.13 字节码），版本不对反编译全废 |
| **槽位** | `wx-flow-01` |
| **H 盘案例** | `逆向\Windows\QY`（onefile 3.12→3.13，6 层加密全破）· `开发\桌面\region-selector`·`逆向\其他\chaoke-baipiao-client` |

## E06 Go

| 项 | 内容 |
|---|---|
| **硬指纹** | `Go build ID:`；`.gopclntab`；`runtime.` / `main.` panic 串；导入极少但体积巨大 |
| **静态可读性** | 中。moduledata 复原（IDAGolangHelper / go_parser）后可读 |
| **坑** | 最容易误判成 C++。大量导出却"没有逻辑"就是 Go 的 sign |
| **H 盘案例** | `逆向\Windows\Huo` 的 `env.dll`（SunnyNet MITM 引擎，Go 原生 15.36 MB / 402 导出 / CreateCA・SetRequestData・SetIeProxy・SetScriptCode） |

## E07 Lua 系（宿主决定一切）

> **这一族最容易混。先认宿主，再谈脚本能不能读。**

| 子类 | 硬指纹 | 脚本容器 | 可读性 | 槽位 |
|---|---|---|---|---|
| **E07a 懒人精灵 LuaN/NX** | `script.lrj`（**明文 ZIP**）+ `libengine.so`（裸引擎，TString: len@0x10 / data@0x20） | `脚本/*.lua` 走专有容器加密 | 高（运行时抓 Proto → 标准 chunk → unluac） | `wx-flow-10` |
| **E07b 按键精灵「小精灵」elfin** | `com.cyjh.elfin`、`com.cyjh.elfin.ui.activity.SplashActivity`、`script.prop` | `script.lc`，魔数 `eflc`，熵 7.91/8 | **低**（`.lc` 未破，一字节明文都没拿到） | `wx-flow-10` |
| **E07c 按键小精灵 mymacro（PC）** | 版本号如 `2014.06.19549`、52 种混淆 token、`qmcfile` | 自研壳 6 个 RWX 节 | 高（内存切包 → 反混淆 VBS + 图像模板 CSV） | `wx-flow-01` |
| **E07d Auto.js Pro** | `encryptLevel=3`、Rhino 快照、`SALT`/`iv=MD5(buildId+name)[0:16]`/`mKey` | AES 加密 bundle（常见 ~892 KB tF.js） | 高（全解密出明文 bundle） | `wx-flow-10` |
| **E07e NLua / 云端下发** | `SetScriptCode`/`SetScriptPage`、`NLuaManager.GetHeadLuaBuffer/GetBodyLuaBuffer` | 云端下发，本地不留 | 数据层 → `wx-flow-08` | `wx-flow-08` |
| **E07f 游戏侧 tolua/xlua** | `libtolua.so`、`libxlua.so`、`xlua` 导出 | 嵌在游戏包内 | 中（跟游戏逆向一起做） | `wx-flow-01` |

**关键区分（实战结论）**：
- `libengine.so` **字节可复用**——`com.heifeng.wulinwaizhuanlvse` 与 `com.xingchennzhushou` 的 libengine.so md5 完全相同（`149b006a…`），偏移和钩子直接套用。先算 md5，别重打一遍。
- 懒人精灵三个可用偏移：`luaS_newlstr = libengine.so+0x49c23e`、`luaZ_read = +0x4ace0f`、`LoadFunction = +0x4acfe3`。
- `:sc` 进程**常驻**：必须**先挂钩再点启动脚本**，同一 chunk 只 read 一次，二次运行不会再有流；`pkill :sc` 后主进程会自重建，20 ms 轮询能抢到。
- **`.lc` 与 `.lua` 是两回事**：elfin 的 `.lc`（eflc）目前无解，懒人精灵的 `.lua` 可解。不要互相套。

## E08 Unity IL2CPP

| 项 | 内容 |
|---|---|
| **硬指纹** | `GameAssembly.dll` + `global-metadata.dat`；`il2cpp_*` 导出；Android 侧 `libil2cpp.so` |
| **伴随保护** | tolua/xlua、Themis、反模拟器 so（如 `libkanxd`） |
| **可读性** | 中。Il2CppDumper 出 C# 类型与地址 |
| **H 盘案例** | `逆向\Android\com.wlwzsnzy.tt_v1.0.3`（Unity 2019.4.40f1 + metadata v24 + tolua + Themis + libkanxd） |

## E09 原生 C/C++

| 项 | 内容 |
|---|---|
| **硬指纹** | 标准 Win32 导入；Rich 头；MSVC/MinGW 运行时；无托管/字节码特征 |
| **可读性** | 中。IDA + Frida/x64dbg |
| **H 盘案例** | `逆向\Windows\XG_AutoActive` 的外层加载器（VC 链接器 + Rich 头） |

## E10 Electron / CEF / Tauri / WebView2

| 项 | 内容 |
|---|---|
| **硬指纹** | `.asar`、`v8_context_snapshot.bin`、`node.dll` = Electron；`libcef.dll`+`cef.pak`+`icudtl.dat` = CEF；`WebView2Loader.dll`/`EmbeddedBrowserWebView.dll` 或 `%LOCALAPPDATA%\<appid>\EBWebView` = Tauri/WebView2 |
| **打法** | **UI 和大半授权逻辑是内嵌 Chromium 里的 JS**，走 CDP（document-start hook fetch/IPC/store），别一头扎进原生的坑——那是 4 倍慢路 |
| **H 盘案例** | `逆向\Windows\87_Freeman`（主程序带 CEF） |

## E11 Android 原生 / Java

| 项 | 内容 |
|---|---|
| **硬指纹** | `.dex`、JNI、`libnative.so`；加固特征：`libjiagu`（360）、`libshella`（梆梆）、`libDexHelper`（顶象）、`libnesec`（网易）、`com.excelliance`/`libkxqpplatform`（**灵犀加固**） |
| **双重加固** | 实见过 360 加固 + 灵犀加固叠加，关键方法 native VMP |
| **H 盘案例** | `逆向\Android\com.tencent.mmi`（360 libjiagu + 灵犀 libkxqpplatform） |

## E12 脚本引擎附着体（外挂周边）

| 组件 | 作用 | 指纹 |
|---|---|---|
| 大漠插件 | 找图找色键鼠 | `dm.dll`，走 **COM vtable**（对象+偏移，不走包装函数） |
| TomatoOCR | OCR/找图 | `tomator209.dll` = `TomatoOCR.dll`，44 导出，`52tomato.com` 设备绑定 |
| TC / TLib / TApi | 运行期引擎 | `%TEMP%\<11位>\` 释放 TLib/TApi |
| 百宝云 | 云端配置 | `t_baibaoyun_win32.dll` |
| DX 截屏 | 自绘截屏 | `capturedx6/7/8.dll`，段名混淆 + 运行期还原 |

> **大漠坑**：包装函数存在但 0 次调用是常态（`WheelUp`/`WheelDown` 各只出现 1 次 = 自身定义）。真正生效的是 COM vtable 偏移：`+32` GetColor、`+64` BindWindowEx、`+1140` KeyPress、`+1308` FindColor、`+1380` Reg、`+1500` MoveTo。
