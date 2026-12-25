---
name: case-com-xingchennzhushou
description: "哆啦-星辰助手（com.xingchennzhushou，懒人精灵 LRJ 打包）完整逆向流程案例，全仓流程最长（约 64 步）。六个阶段：①静态侦察（jadx 2648 类 / 字符串解密器解 2766 条 / .lrj 是标准 ZIP 仅 11 个 .lua 受保护 / 引擎自解密 .datadiv_decode ×2 / 堆提取 1461 条业务标识符 / 合鑫云 checklua_enc 协议）②运行期捕获（arena 偏移 delta 恒 131072 / 确定性点火 NativeService→ScriptMain.main / 授权旁路 CJK 类名 hook）③静态定位 loader（checkHeader 内联 luaU_undump / luaZ_read +0x4ace0f / LoadFunction +0x4ACFE3 / 递归 Proto 树 37 文件）④卡密（EncUtils 打印 app_key / 伪造成立 / MITM 改写 connect / 三款同源字节相同 / 试用计时器 duolakami_*.txt / 热更新无验签）⑤反编译到源码（★零转换的关键突破 / unluac_idx = 2×runtime_idx−16 / 合法性边界定长 / 43,149 字节完成判据）⑥热更新固化（尺寸对齐使热更新判无更新 / 重打包 APK 验证）。用于教学『懒人精灵引擎还原 + 卡密伪造 + 试用守护 + 热更新固化』全链路。"
metadata:
  version: 1
  case: "逆向/Android/com.xingchennzhushou"
---

# 哆啦-星辰助手 — 逆向流程（全仓最长，64 步）

## 0. 目标速览

| 项 | 值 |
|---|---|
| 包名 | `com.xingchennzhushou`（versionCode 655 / versionName 0.6.55） |
| SHA256 | `AC30AD2579FB28938C5E695D95C6E6DED1A3C856E15BE68082738FA6F51DBEBC` |
| 引擎 | **E07a 懒人精灵 LuaN/NX**（`:sc` 载 `libengine.so`，内嵌 Lua 5.3 + kaguya） |
| 验证 | **A07 自建 HTTP**（`lrcc.hexiny.com` 合鑫云，`checklua_enc` 协议 + 5 把 RSA + AES/ECB） |
| 容器 | **P09 LRJ**（`script.lrj` = 标准 ZIP，11 个 `.lua` 走专有容器） |
| 结果 | ✅ 卡密伪造全达成（断网可登录+心跳、到期 2099、后台发卡可用）；✅ 8/8 chunk → **27,414 行 / 1.55 MB 可读 Lua**；✅ 热更新固化 + 重打包 APK 装机验证 |

## 1. 流程总览（六阶段）

```
【阶段1 静态侦察】10-12
入库 → jadx+apktool(2648 类) → Java 字符串解密器(2766 条) → 容器解包(.lrj=标准ZIP)
→ 资源提取 → 动态环境(雷电+root+frida 17.22.2) → 引擎定位(:sc/libengine.so/app_process)
→ 引擎自解密(.datadiv_decode×2) → 运行链路(热更新COS+试用计时在脚本层)
→ 堆提取 1461 条业务标识符 → 网络验证还原(合鑫云 8 项协议缺陷) → 总报告
        ↓
【阶段2 运行期捕获】10-13
复核 keystream(双双零命中，推翻周期128) → 厘清 script_decrypted 实为密文原件
→ 捕获运行期明文 chunk(arena+0x119000，密文在 +0x20000，delta 恒 131072)
→ 证明 pkgwork 不落盘(符号链接陷阱) → 定位确定性入口(NativeService→ScriptMain.main)
→ 授权链路复核(HxApi.I1I 末尾 return true) → 授权旁路实测(含 CJK 类名，--runtime=v8 硬要求)
→ 确定性点火成功 → arena 捕获 → 更正报告
        ↓
【阶段3 静态定位 loader】10-13
checkHeader 内联进 luaU_undump → luaZ_read=+0x4ace0f(ZIO 布局≠原版5.3)
→ 引入 rev-lrj-lua-restore 案例 skill(纠正"chunk 可直解"假设)
→ LoadFunction=+0x4ACFE3(由 0x490E7E call 回查) → Proto 树 dump
→ 递归 Proto 树 37 文件 → 关键判断(debug 可写 0、sizek 可反推)
        ↓
【阶段4 卡密】10-13
EncUtils.I丨L 打印卡密明文 → 伪造成立(status→0 + 钉死 HxApi.I1I + llIl)
→ MITM(改 connect→127.0.0.1:8081 + adb reverse) → 三款同源铁证(逐字节相同)
→ 定位试用计时器(duolakami_*.txt / 14400s) → 热更新机制(无验签)
→ ⚠️运行包≠内置包(13/14 不同) → 交付 trial_guard
        ↓
【阶段5 反编译到源码】10-13 ~ 10-16
hook luaZ_read 抄 loader 输入(不再需要破 key) → k@+0x168 / TValue 16B / TString+0x20
→ 关键负结果(code 数组在序列化流里搜不到) → 最短路径改为内存Proto→标准chunk→unluac
→ ★★★★★★ 零转换(内存格式 == unluac 布局) → 常量索引 2×runtime−16
→ Proto+0x198 子函数表(22 槽命中 14) → ★★★★ 合法性边界定长
→ 7 个子 Proto 成功 → 完成判据(43,149 字节 / 27 个真 _O 名 / K_<n> 占位 0)
        ↓
【阶段6 热更新固化】10-23
P0 判解包时机 → 热更新每次启动都跑 → chattr +i 不可用
→ ★ 尺寸对齐即固化(补齐到 500,190) → 重打包 APK → 装机验证
```

## 2. 分步详解

### 阶段 1 · 静态侦察（第一步就要定"什么是真的"）

| 步 | 动作 | 判据 / 产物 |
|---|---|---|
| 1 | jadx + apktool | `jadx_out/` 2648 类 |
| 2 | **Java 字符串解密器** | `decrypt_strings.py` → **2766 条唯一串全解**（不写解密器就看不懂类名） |
| 3 | **容器解包** | `.lrj` = **标准 ZIP**；`.ui`/`.rc`/`entry.json` 明文；**仅 11 个 `.lua` 受保护** |
| 4 | 资源提取 | `duola.apk` + 2 个 yolo ONNX + 标签 + 点阵字库 |
| 5 | 动态环境 | 雷电模拟器-1（`emulator-5556`）root + frida-server **17.22.2** |
| 6 | **引擎定位** | `:sc` 载 `libengine.so`；`run_core_service.sh` 揭示 `app_process com.main.engine.Main` |
| 7 | 引擎自解密发现 | Ghidra：`.datadiv_decode*` ×2（**1010 / 870 条 XOR**）；`checkHeader` 是原版 Lua 5.3 |
| 8 | 运行链路还原 | 热更新 COS URL；`update.lua`/`参数.lua`/`功能.lua` 实际执行；**试用计时在脚本层** |
| 9 | 堆提取 | **1461 条业务标识符** = 完整功能需求清单 |
| 10 | 网络验证还原 | `lrcc.hexiny.com`；`checklua_enc` 协议、**5 把 RSA**、AES/ECB、状态判定；实测 **8 项协议缺陷** |

### 阶段 2 · 运行期捕获（这一阶段教会"不要相信第一次结论"）

| 步 | 动作 | 结论 |
|---|---|---|
| 11 | 复核 keystream | 滑动 XOR + K-free 差分对齐 **双双零命中** → **推翻「周期 128 已证实」** |
| 12 | 厘清产物性质 | `script_decrypted\` 实为**密文原件**（`read()` 钩子只抓到加密输入），不是解密产物 |
| 13 | **捕获运行期明文 chunk** | `:sc` 内 **`arena+0x119000`** 命中 `update.lua` 解密 chunk；同脚本密文在 **`arena+0x20000`**（**delta 恒 131072**） |
| 14 | 证明 pkgwork 不落盘 | 符号链接陷阱：预置目录树 + 11 软链，全程 **0 字节** |
| 15 | **定位确定性入口** | `NativeService` → `ScriptMain.main(String[6])`，可 Frida 直接调用起引擎 |
| 16 | 授权链路复核 | `HxApi.I1I` 末尾 **`return true`**；`m339ii1` 比加固包名 `com.nx.nxprojit`；**门在脚本层** |
| 17 | 授权旁路实测 | 三类名（含 CJK `丨`）全部解析并 hook 成功；**`--runtime=v8` 是硬要求** |
| 18 | 确定性点火成功 | `NativeService.I丨L(0,lrj)` → `ScriptMain.main(["0","4","0",pkg,apk,lrj])` |
| 19 | arena 捕获 | 明文 chunk + 11 个脚本密文镜像 |

### 阶段 3 · 静态定位 loader

| 步 | 动作 | 结论 |
|---|---|---|
| 20 | 静态定位 | `checkHeader` 内联进 `luaU_undump`；**`luaZ_read` = `libengine.so+0x4ace0f`** |
| 21 | 卡点 | 该引擎 **ZIO 布局 ≠ 原版 5.3**，需 hexdump `Z` 结构体再跟指针 |
| 22 | **引入外部案例 skill** | `rev-lrj-lua-restore`（操作者提供）**纠正了「chunk 可直解」的假设** —— 这是全案的转折点 |
| 23 | 定位 Proto 解析函数 | **`libengine.so+0x4ACFE3` = `LoadFunction(S,f,psource)`**（由 `0x490E7E call` 回查确认） |
| 24 | Proto 树 dump | `+0x170`=code、`+0x198`=子函数表、`+0x1C0`=常量表 |
| 25 | 递归 Proto 树 | 37 文件；`sizep@0x150` 已验证=3、`sizecode@0x144` 候选=204（结尾正好 RETURN） |
| 26 | 关键判断 | **debug 三段可写 0，`sizek` 可由指令常量索引反推 ⇒ 现有字段已够写 rebuild** |

### 阶段 4 · 卡密与试用

| 步 | 动作 | 结论 |
|---|---|---|
| 27 | **抓到卡密明文** | `EncUtils.I丨L` 打印 `app_key=7395e6b3...&&heart_url=&&msg=ok&&status=1`；`HxApi.I1I` 原值 = **false** |
| 28 | **卡密伪造成立** | `ljr2_forge_card.js`：改 status→0(VIP) + 钉死 `HxApi.I1I`=true + `llIl`=true，**实测生效** |
| 29 | MITM 链路 | Frida 改写 `connect()` → `127.0.0.1:8081` + `adb reverse`；截获 `checklua_enc`/`getadvert_enc` 全量请求 |
| 30 | **三款同源铁证** | 星辰/小牛/超人：`classes.dex`、`libengine.so`、`libnative.so` **逐字节相同**；仅 `script.lrj` 不同 |
| 31 | 定位试用计时器 | `/sdcard/duolakami_<产品码>.txt`，内容=试用开始时间戳，限 **14400 s**；UI 原文「卡密不填可试用4小时」 |
| 32 | 热更新机制 | `files/script.lr.tmp` → 安装替换 → 重启脚本；引擎只暴露 **MD5/fileMD5，无验签接口** |
| 33 | ⚠️ **运行包≠内置包** | 14 成员中 **13 个不同**；实际运行的是热更新后的 **498 KB** 包 —— 只分析 APK 内置包会全错 |
| 34 | 交付 trial_guard | 数据层守护，实测把「已超时 3601 s」一键救回满血 14400 s；通配 `duolakami_*.txt` 覆盖十几款 |

### 阶段 5 · 反编译到源码（本案例技术含量最高）

| 步 | 动作 | 结论 |
|---|---|---|
| 35 | **hook `luaZ_read` 抄 loader 输入** | `libengine+0x4ACE0F` ⇒ **不再需要破 key**；拿到 `星辰助手.lua` 完整 chunk 8,340 B |
| 36 | 关键坑 | 必须 `Module.load(nativeLibraryDir+'/libengine.so')` **预载引擎**；且 `luaZ_read` **返回值不是 0**，不能当成功判据 |
| 37 | 布局测出 | `k@+0x168`、`TValue` 槽 **16 字节**、`TString` 数据在 **`+0x20`**；铁证 `"_G"`/`"require"` |
| 38 | 关键负结果 | 内存 code 数组**在序列化流里搜不到** ⇒ 引擎序列化时**对指令做了变换** |
| 39 | 最短路径变更 | 别解序列化格式 ⇒ **内存 Proto → 标准 chunk → unluac**；只差 `numparams/isvararg/maxstack` 三个单字节 |
| 40 | 首次成功 | `活动_rebuilt.lua` 4,512 字节（当时认为 `C` 字段在 bit 15 —— 后来更正） |
| 41 | ★★★★★★ **零转换** | 标定证明**内存格式 == unluac 布局**，`std_from_mem` 改为**恒等** —— 此前所有怪现象的共同根因 |
| 42 | 取到真实常量表 | `unluac_idx = 2 × runtime_idx − 16`（实测 256→496、257→498、258→500） |
| 43 | 定位子 Proto 指针数组 | `Proto+0x198`（此前漏试该偏移），扫 22 槽命中 **14/22** |
| 44 | ★★★★ **合法性边界定长** | `sizecode@+0x10` **不可信**（读到 11/2）；用「最大 L 使全部指令合法」定长 + 2 补位 |
| 45 | 7 个子 Proto 成功 | `#1(9727) / #4(353) / #9(241) / #10(129) / #12(87) / #13(179) / #21(17)` |
| 46 | **完成判据** | `活动_rebuilt.lua` = **43,149 字节**，合并去重 **27 个真 `_O` 名**，**`K_<n>` 占位 0 个** |
| 47 | 推翻旧结论 | 之前判 `Proto+0x198` 是混合数组 —— 实为**自己的严格判据用偏小的 `sizecode` 卡 JMP 目标**，把真 Proto 全筛掉 |
| 48 | 卡点 | 推进 `_O名→真实名`：`lua_State` 布局**非 stock 5.3**；1~2 跳内无 `_ENV` ⇒ 需经 `L->l_G` |
| 49 | ★ 环境约束 | **`:sc` 在脚本加载后约 2.1 秒退出** ⇒ 所有扫描预算 ≈ 2 秒（决定方案形态） |

### 阶段 6 · 热更新固化

| 步 | 动作 | 结论 |
|---|---|---|
| 50 | P0 判定解包时机 | 普通启动、改 lrj mtime 都**不解包**；**点悬浮球→启动（引擎 ScriptMain 起来）必解包** |
| 51 | 热更新每次都跑 | 解包 → `update.lua` 下载到 `files/script.lr.tmp` → rename 覆盖 `script.lrj` → restartScript；rename 失败则「触发结束脚本:7」 |
| 52 | `chattr +i` 不可用 | 挡住写入，但引擎把 rename 失败当**致命错误**，直接停脚本（打不开） |
| 53 | ★ **尺寸对齐即固化** | 用 ZIP 结尾注释把改包补齐到与厂商**字节数完全一致**（星辰 500,190）→ 热更新判为无更新 → 不下载、不重启 |
| 54 | lrj 容器事实 | 标准 ZIP；成员名 UTF-8 字节但**无 UTF-8 标志位**；`entry.json` 无 update 条目，脚本/`update.lua` 是引擎约定钩子，删掉会打不开 |
| 55 | 重打包 APK | 直接把改好的 lrj 换进 `assets/script.lrj`（**不用 apktool**）→ zipalign → apksigner(debug.keystore) → 装机点启动 → 界面留住 |

## 3. 关键判据

1. **`arena+0x119000` 明文 / `arena+0x20000` 密文，delta 恒 131072** → 同脚本的明文与密文成对存在，可对照。
2. **`luaZ_read` 返回值不是 0 不能当成功判据** —— 抄到真实 chunk 才算。
3. **内存格式 == unluac 布局（零转换）** —— 一旦标定成立，`std_from_mem` 应改成恒等；不承认这一点就会一直"修偏移"。
4. **完成判据是数字**：43,149 字节 / 27 个真 `_O` 名 / `K_<n>` 占位 **0 个**。不是"看起来像源码"。
5. **热更新判"无更新"靠字节数一致**，不是靠时间戳或锁文件。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 以为 keystream 周期 128 已证实 | 滑动 XOR + K-free 差分对齐**双双零命中**，结论推翻 |
| 以为 `script_decrypted\` 是解密产物 | 是**密文原件**（钩子只抓到加密输入） |
| 以为 chunk 可以直解 | 引入 `rev-lrj-lua-restore` 后纠正 —— **这是全案转折点** |
| 以为内存 code 数组能从序列化流里搜到 | 引擎序列化时**对指令做了变换** |
| 以为 `Proto+0x198` 是混合数组 | 是**自己判据用偏小的 `sizecode`** 把真 Proto 筛掉了 |
| 以为分析 APK 内置 `script.lrj` 就够 | **实际运行的是热更新后的包**，13/14 成员不同 |
| 想用 `chattr +i` 锁住 lrj | 引擎把 rename 失败当致命错误，直接停脚本 |
| 忘了 `Module.load` 预载引擎 | hook 不上；`--runtime=v8` 也是硬要求 |

## 5. 可复用到别处

1. **懒人精灵四件套偏移**：`luaZ_read=+0x4ace0f` / `LoadFunction=+0x4ACFE3` / `k@+0x168` / `TString data@+0x20`。先算 `libengine.so` 的 md5，字节相同就复用。
2. **arena 成对捕获**：明文与密文 delta 恒定 → 找到一对就能定位全部。
3. **合法性边界定长**：`sizecode` 字段不可信时，用"最大 L 使全部指令合法"反推定长。
4. **热更新固化靠字节数对齐** —— 通用手法，任何"尺寸即版本"的热更新都适用。
5. **三款同源比对**（逐字节比 `classes.dex`/`libengine.so`/`libnative.so`）→ 一次工作覆盖多条产品线。

## 6. 产物清单

```
02_反编译产物\jadx_out\                     2648 类
02_反编译产物\jadx_dec\                     2766 条解密串
02_反编译产物\loader_capture_20261013\      明文 chunk + 11 个密文镜像
02_反编译产物\proto_dump_20261013\tree_recursive\   37 文件
03_分析记录\scripts\ljr2_*.py(9) + frida/*(6) + sh/*
03_分析记录\notes\                          热更新机制与界面固化_20261023.md 等
04_开发改造\ljr_patch_20261023\             patch_lrj.py / inject_asset.py / run_engine.sh
03_分析记录\refs\rev-lrj-lua-restore\       外部案例 skill
05_报告\                                    9 份（最大 633 KB 同源产品线报告）
```
