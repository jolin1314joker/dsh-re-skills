# wx-flow-10 · 案例夹（Android Lua 容器还原 · LRJ / eflc / mymacro / Auto.js）

> **档位**：A 收工 3 个 / **B 半成品 1 个**。见 `wip-ledger.md` **B14 com.hhsw.lswl**——UI 全还原、`.lc` 一字节未破；唯一剩路是重打包改 smali（成本已评估不划算，先裁决再动）。


> 触发条件：**E07a–E07d** —— 脚本不在明文，而是被外层容器包一层、进 VM 前再变换一次。
> 目录名沿用旧 `rev-lrj-lua-restore`，但覆盖四类宿主。

## 四类宿主必须分清（最容易混的地方）

| 宿主 | 容器 | 可解性 | 案例 |
|---|---|---|---|
| **懒人精灵 LuaN/NX** | `assets/script.lrj` = **明文 ZIP** + 内部 15 个 `.lua` 走专有容器 | ✅ 可解 | `com.heifeng.wulinwaizhuanlvse`、`com.xingchennzhushou` |
| **按键精灵「小精灵」elfin** | `assets/script.lc`，魔数 `eflc`，熵 7.91/8 | ❌ 未破 | `com.hhsw.lswl` |
| **按键小精灵 mymacro（PC）** | 自研壳 6 个 RWX 节 + `qmcfile` | ✅ 可解 | `rensan_anjian-xiaojingling`（在 `wx-flow-01`） |
| **Auto.js Pro** | AES 加密 bundle（`encryptLevel=3`，Rhino 快照） | ✅ 可解 | `com.youdao.dict` |

> **`.lc`（eflc）与 `.lua` 是两回事，不要互相套技术。**

## 成功案例一：`com.xingchennzhushou`（哆啦-星辰助手）

| 项 | 值 |
|---|---|
| 原始哈希 | `AC30AD2579FB28938C5E695D95C6E6DED1A3C856E15BE68082738FA6F51DBEBC` |
| 成果 | 8/8 chunk → **27,414 行 / 1.55 MB** 可读 Lua；四款成品包装机验证 |
| 卡密侧 | 断网可登录 + 心跳；到期 2099；管理后台发卡可用 |
| 静态格式 | chunk header = **69 字节**（标准 Lua 5.3 只有 31）：`12 + 4(LoadBlock 吞掉) + 5(checksize) + 32(checksize) + INT + NUM`；引擎删掉了 `integer format mismatch` 校验，所以能吃非标准 header |
| 字符串混淆 | 循环 XOR，key 在 `.rodata 0x6789c0`（30 B），9 条全解（`ov-decrypt-strings.py`） |
| 死路 | `LoadFunction = 0x4acfe3`（11,866 B / 614 块 / 263 调度比较）**控制流平坦化**，Hex-Rays 放弃 → 静态只到 header，要源码走运行时抓 Proto |

## 成功案例二：`com.heifeng.wulinwaizhuanlvse`（黑风武林外传绿色版）

| 项 | 值 |
|---|---|
| 原始哈希 | `04CB992AA695E3BC25F8387EF649D28FFCA17A4BEABDC401D3C51C53F84C0C43`（165,053,661 B） |
| 关键复用 | `libengine.so` 与 `com.xingchennzhushou` **字节完全相同**（md5 `149b006a…`）→ 偏移和钩子直接套 |
| 成果 | 74 条目（15 脚本 + 界面 HTML/JS/UI + 2 插件 + 6.9 MB 资源）；脚本正文全量取出并反编译 |

## 失败案例：`com.hhsw.lswl`（虎虎_绿色武林 · 按键精灵 elfin）

| 项 | 值 |
|---|---|
| 原始哈希 | `8F26DEBD0A1D300FD7F7B2013E4F93F696125B894C12B25E13859CCA7E3EFA0F` |
| 容器 | `assets/script.lc` 4,481,724 B，魔数 `eflc`，熵 7.91/8 |
| 已得 | `script.ui`（283,415 B，GBK 明文 JSON）+ `script.uip`（262,590 B）+ `script.prop`（AppID/名称/版本）**全部还原** |
| 未破 | 逻辑层 `.lc` —— **一字节明文都没拿到** |
| 自杀链 | 点运行 → `moveTaskToBack` → `onPause` → `ng.stop()`，引擎四秒内自杀；三条绕行全堵：不干预被杀 / hook 末端 SIGSEGV / 跳过 onPause 进程终止 |
| 内存 | 搜不到脚本明文；无标准 Lua 字节码 |
| 结论 | 唯一剩路 = 重打包改 smali 删掉那行 `stop`，代价是过签名校验；作者每更新一版就得重做 → **成本不划算，收工** |

## 已实锤的三个可用偏移（懒人精灵 `libengine.so`）

```
luaS_newlstr  = libengine.so + 0x49c23e    ← 抓字符串（一次运行抓到 1102 条，132 条含中文）
luaZ_read     = libengine.so + 0x4ace0f    ← 抓解密后的字节码流
LoadFunction  = libengine.so + 0x4acfe3    ← 序列化 Proto 出标准 chunk
TString 布局  = len @ 0x10, data @ 0x20    ← readUtf8String 必须按真实 len 读，读超长返回 null
```

## 六个必须记住的坑

1. **先算 `libengine.so` 的 md5 再动手**。字节相同就复用偏移，别重打一遍（149b006a… 已在两案复用成功）。
2. **`:sc` 是常驻进程，必须先挂钩再点启动脚本**。同一 chunk 只 read 一次，二次运行不会再有流；`pkill :sc` 后主进程会自重建，20 ms 轮询能抢到。
3. **判"有没有字符串"别用文本搜索**。吃过两次假阴性：PowerShell `java ... 1> file` 把输出写成 UTF-16（按 UTF-8 读全乱码）；unluac 把非 ASCII 输出成 `\230\150\185` 这种十进制转义（那就是「新」）。先看十六进制再下结论。
4. **先证伪"加密"假设**。曾经以为 225 条 base64 是脚本字符串被二次加密，其实那些是模块自带的二进制数据表，跟 UI 文案无关；6848 组已知明文配对找不到统一 key 就是这个原因。挂 `luaS_newlstr` 一次就抓到明文主入口路径。
5. **chunk header 不是标准 31 字节**。69 字节 + 删掉 integer format 校验是懒人精灵的特征，按标准 Lua 5.3 解析必然失败。
6. **Auto.js Pro 的 iv 是算出来的**：`iv = MD5(buildId + name)[0:16]`（实测 `5a98d56f11e1108c`），mKey 和 SALT 都在包里硬编码。

## 标准流程

```
APK
→ 确认外层容器（script.lrj 明文 ZIP / script.lc eflc / qmcfile / Auto.js bundle）
→ 抽外层 ZIP，认 entry.json 与目标脚本
→ 定位 Java → JNI 解包桥
→ 确认 libnative.so 负责外层解压
→ 定位 libengine.so 的 Lua 加载回调（三偏移）
→ 运行时 dump Lua chunk
→ dump Proto 树
→ 重建标准 Lua 5.3 chunk（69 字节 header → 标准 31）
→ unluac 反编译回源码
```
