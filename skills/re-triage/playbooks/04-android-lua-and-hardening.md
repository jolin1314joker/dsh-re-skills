# Playbook 04 · Android Lua 容器、IL2CPP 与双加固（E07 / E08 / E11）

> 提炼自案例：`com.xingchennzhushou`、`com.heifeng.wulinwaizhuanlvse`、`com.hhsw.lswl`、`com.youdao.dict`、`com.tencent.mmi`、`com.wlwzsnzy.tt_v1.0.3`、`rensan_anjian-xiaojingling`。

## 1. 先认宿主，再谈还原（Lua 六宿主互不相通）
| 宿主 | 硬指纹 | 可行性与最快路线 |
|---|---|---|
| **懒人精灵 LRJ (E07a / P09)** | `script.lrj`（标准 ZIP，`.ui/.rc/entry.json` 明文，仅 `.lua` 受保护）、`:sc` 进程载 `libengine.so`（Lua 5.3 + kaguya） | ✅ **可全量还原**。先算 `libengine.so` MD5：若命中已知版本（如 `149b006a…`），直接复用偏移（`luaS_newlstr=+0x49c23e`、`luaZ_read=+0x4ace0f`、`LoadFunction=+0x4acfe3`） |
| **按键精灵 elfin (E07b)** | `com.cyjh.elfin`、`script.lc` 魔数 `eflc`、熵 `~7.91` | ❌ **高风险/止损**：`.lc` 与 `.lua` 完全不同，目前静态无解，别盲套 LRJ 偏移 |
| **按键小精灵 mymacro (E07c)** | 版本号 + 52 token 混淆 + `qmcfile` + 6 个 RWX 节 | ✅ 可还原脚本与找图模板（参考 `rensan_anjian-xiaojingling.md`） |
| **Auto.js Pro (E07d)** | `encryptLevel=3`、`iv=MD5(buildId+name)[0:16]`、`mKey` 硬编码 | ✅ 按参数直接解密（参考 `com.youdao.dict.md`） |
| **NLua 云端下发 (E07e)** | `NLuaManager.GetHeadLuaBuffer/GetBodyLuaBuffer` | 转 [Playbook 05](05-cloud-payload-and-server-emulation.md) |
| **Unity tolua / xlua (E07f / E08)** | `global-metadata.dat` (`0xFAB11BAF`) + `libil2cpp.so` + `libtolua.so` | 先看 `logcat` 白送的调用链类名，再决定要不要 IL2CPP dump；注意 `libthemis.so` 未必加密了主协议 |

## 2. 懒人精灵 LRJ 还原标准动作（随包附带 Frida 脚本）
本插件随包自带 `scripts/android-lua/`（`frida_dump_libengine_chunks.js`、`frida_dump_wslogin_tree.js`、`rebuild_*_chunk.py` 等）。核心步骤：
1. `jadx` / `apktool` 拆包，优先写 Java 字符串解密器（否则类名全是混淆/CJK 字符，注意 Frida 挂含 CJK `丨` 类名时 **`--runtime=v8` 是硬要求**）。
2. 检查 `.lrj` 里受保护的 `.lua`；确认引擎走 `:sc` → `NativeService` → `ScriptMain.main(String[6])`（可 Frida 确定性点火）。
3. **最短还原路径**：别死磕外层密钥流（`pkgwork` 常是符号链接陷阱 0 字节），直接 **Hook `luaZ_read` / 捕获运行期内存 Proto 树**（`TString len@0x10 data@0x20`）→ 重建标准 Lua 5.3 chunk → `unluac` 反编译。
   - 关键经验：内存布局接近 unluac 布局，常量索引常见公式 `unluac_idx = 2 * runtime_idx - 16`，`debug` 可写 0。
4. **热更新固化技巧**：若热更新无验签且每次启动比对文件大小，把改好的本地脚本**补齐尺寸到与服务端一致**，即可让热更新判定“无需更新”。

## 3. Android 加固指纹速查（可叠加）
- **360 加固**：`libjiagu.so`
- **灵犀**：`com.excelliance` + `libkxqpplatform.so`（常见 **360 + 灵犀双加固**，见 `com.tencent.mmi`）
- **梆梆**：`libshella.so`
- **顶象**：`libDexHelper.so`
- **网易**：`libnesec.so`

> [!TIP]
> 配合 IG5：先调 `ig5_app_observe action="android_probe"` 确认 7 阶段环境就绪度与 APK 内 `lib/<abi>/*.so` 哈希；若目标存在 `JNIEnv*` 虚表解引用，**禁止用零 `rdi/x0` 纯 CPU 仿真伪造结果**。

## 4. 高频踩坑与避坑清单
| 踩坑现象 | 真实原因与正解 |
|---|---|
| 把 `unluac` 输出的 `\230\150\185` 当成乱码/加密 | 那是 UTF-8 中文的十进制转义，转码即明文 |
| 抓包/Hook `read()` 得到的 `script_decrypted` 仍像密文 | 钩早了，抓到的是解密前输入；改到 `:sc` 进程 arena 或 `luaZ_read` 后段 |
| 内置 `.lrj` 与线上行为对不上 | 检查热更新 COS 下载目录（实测曾 13/14 文件与内置包不同） |
| 360+灵犀双加固想静态改 dex | 先脱壳还原真实 dex，或走网络协议层仿制服务器（常比双加固硬改省 10 倍力气） |

## 5. 深入案例参考
- `../cases/com.xingchennzhushou.md`（全仓最长 64 步 LRJ 完整闭环 + 合鑫云卡密 + 热更新固化）
- `../cases/com.heifeng.wulinwaizhuanlvse.md`（LRJ 15 chunk 批量还原）
- `../cases/com.hhsw.lswl.md`（elfin `.lc` 止损反例）
- `../cases/com.tencent.mmi.md`（360+灵犀双加固 + 仿制服务器）
- `../cases/rensan_anjian-xiaojingling.md`（mymacro 脚本 + 403 模板还原）
