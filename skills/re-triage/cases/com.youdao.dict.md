---
name: case-com-youdao-dict
description: "伪装包名 com.youdao.dict 实为 Auto.js Pro 9.3.11 打包的忍3 挂机脚本：smali 注入 dump mKey 解 Rhino 快照 → 从热更包与内存拿到 892 KB webpack bundle → 还原跑脚云验证协议换自己密钥 → 自建 bootstrap 热更 + 玻璃皮肤出可用版。触发词：Auto.js Pro、encryptLevel=3、Rhino 快照、跑脚云 paojiaoyun、热更包、com.youdao.dict、动物V6.1。"
metadata:
  version: 1
  case: "逆向/Android/com.youdao.dict"
---

# com.youdao.dict（朱雀 6.1 / 动物 V6.1）— 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标 / 包名 | `com.youdao.dict`（伪装名，与有道词典无关）× 朱雀6.1 / versionCode 66，无 arm64，签名 v3 `d7f1f224`（非官方重签） |
| SHA256 | 原版 `12EBA323A4C8FC0D76EC49C990248EBB79544C39FEC2CADE5258187861AAAFA8`（21,537,927 B）；改造版见 `SHA256SUMS.txt` |
| 引擎 | **E07d Auto.js Pro 9.3.11-0**（`org.autojs.autojspro` + `com.stardust.*`，Rhino/V8 双引擎，`encryptLevel=3`） |
| 验证 | **A07 自建 HTTP REST 卡密**（跑脚云 paojiaoyun SaaS，卡密+device_id+心跳；矩阵未单列该厂商，按 A07 形态归，标 `A07?`） |
| 壳 | **P09 脚本容器**（`assets/project/main.js` = AES-256 密文 + Rhino 序列化快照；**无 libjiagu / libshella 等国产加固**，无 P08） |
| 结果 | ✅ 加密脚本全解（mKey/iv/AES 全拿到）、67 业务模块拿到、换自己跑脚云账号、可用版实测启动忍3；E07 bootstrap 全链路闭环 + E10 玻璃 UI 6.2.3 APK 已出；脱钩 5 处中 `定时检测网络_组合` 类残留未验证 |

## 1. 流程总览

```
① 入库(aapt 读包名/versionCode) → ② jadx+apktool+assets 解包(5570 类 / 2890 文件)
→ ③ 读 ScriptEncryption.java 还原算法 → ④ 读 main.js 头 8B 判 flag=0x13 快照
→ ⑤ smali 注入 Lcom/dbg/D; dump → 重签重装 → ⑥ 拿 mKey+iv+明文(InterpretedFunction 序列化)
→ ⑦ 反查 key_plain 25452 组未命中 → 止损
→ ⑧ 读 log.txt 判热更存在(开始运行[]=内存源) → ⑨ 字符串表+tcpdump 定位更新源(坚果云/123盘/校时)
→ ⑩ 取 /sdcard/Msltsa/dxmV6.1.295.zip 解结构 → ⑪ 运行时 dump 892KB bundle 拆 67 模块
→ ⑫ 读 mod_1261 还原跑脚云签名链 → ⑬ pjy_probe 实测(sign_ok / software/config 下发 JS)
→ ⑭ 换自己 app_key+app_secret → ⑮ 自建 bootstrap 热更(COS+latest_ver) 闭环
→ ⑯ decouple_author 清 5 处含 2 个反破解陷阱 → ⑰ enc_mainjs 加密成 flag=0x12 直替出可用版
→ ⑱ 补 addStyle 空函数 + 玻璃皮肤 + 重打 res.zip → ⑲ boot_hot 全热更 + 归档
```

## 2. 分步详解

### 阶段一 · 静态侦察（步 1–4）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 入库、判打包框架 | aapt 读 package/versionCode；jadx 看包结构；读 `assets/project/project.json` | package=`com.youdao.dict`、versionCode 66、minSdk 21 / targetSdk 28；`encryptLevel=3`；入口 `com.stardust.autojs.inrt.SplashActivity`（`:script` 进程） | `01_原始文件/`、`SHA256SUMS.txt`、README 索引卡 |
| 2 | 反编译三件套 | jadx + apktool（`--no-src`）+ assets 全量解包 | jadx 出 5,570 个类；apktool 出资源与 manifest；assets 2,890 个文件 | `02_反编译产物/{jadx_out,apktool_out,apk_unzip_assets}` |
| 3 | 定位解密实现、还原算法 | 读 `com/stardust/autojs/engine/encryption/ScriptEncryption.java`；看 `smali/b2/c.smali`、`b2/d.smali` 调用点 | `SALT="seBmfdYSRu2ysWEl"`；`key_plain=MD5(packageName+versionName+mainScriptFile+versionCode)`；`iv=MD5(buildId+name)[0:16]`；`mKey=AES(key_plain,iv).encrypt(SALT)`；`plain=AES(mKey,iv).decrypt(data[8:])`；`b2/c` 传 offset 8、`b2/d` 传 0（旧格式无头） | E01 前半 |
| 4 | 判密文格式 | 读 `assets/project/main.js` 头 8 字节（167,256 B，SHA256 `A4E23E77…`） | `77 01 17 7F 12` + flag `0x13`(19=ENCRYPTED_SNAPSHOT，0x12=18 源码) + `00 01`；密文 167,248 B = 16×10,453 | E01 |

### 阶段二 · 脚本解密（步 5–7）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 5 | smali 注入 dump | apktool 完整反编译 → `ScriptEncryption.decrypt` 返回前插入新类 `Lcom/dbg/D;` 写盘 → `apktool b` + `zipalign -p 4` + `apksigner` → 卸载原版再装 | `/data/data/com.youdao.dict/files/yddec/` 出现 mKey 与明文；**包名必须不改**（参与 key 派生），签名不影响 | `02_反编译产物/decrypted/yddec/`、`scripts/inject_hwd.py` |
| 6 | 取 mKey 与判定明文性质 | 设备动态 dump 后读产物 | `mKey=e71f130c8d4606349eeb5ae5d1a3b93fbd3234574ba64168498aa07fdee94305`、`iv=5a98d56f11e1108c`（= `MD5("24834AD1-2"+"朱雀6.1")[0:16]`）；明文头 `AC ED 00 05 73 72 00 2A 6F 72 67 2E 6D 6F 7A 69 6C 6C 61` → `org.mozilla.javascript.InterpretedFunction` 序列化，**不是 JS 源码** | E01、`scripts/dec_any.py` |
| 7 | key_plain 溯源（失败即止损） | 用已知 mKey 反查 `MD5(src)`，遍历 25,452 组 `packageName×versionName×mainScriptFile×versionCode` 组合（含 0..299 versionCode、`Pro 9.3.11-0`、绝对路径变体） | 全部未命中；iv 对得上说明 buildId/name 正确，差异只可能在打包机的 `mainScriptFile` 绝对路径 | E01 结论：mKey 已固化，工程上不追 |

### 阶段三 · 热更与源码（步 8–11）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 8 | 判热更是否存在 | 读 `files/logs/log.txt`；对比 `files/project/` 与 `assets/project/` 逐文件哈希 | `TRACE 开始运行[.../files/project/main.js]` → `DEBUG 更新完成` → `TRACE 开始运行[]`（空路径 = 下载后 `execScript` 内存源）；两目录哈希一致 → 热更不覆盖包内 main.js | E02 |
| 9 | 定位更新源 | 解密后跑 `rhino_strings.py` 取字符串表；设备 `tcpdump`（pcap 18 KB） | 常量 `http://dav.jianguoyun.com/dav/zoom/wljcs/`、`https://vip.123pan.cn/1815466058`、`http://vv.video.qq.com/checktime?otype=json`、`jsjiami.com.v7`；pcap 见 SNI `vip.123pan.cn`、`1815466058.cdn.123clouddisk.com`、DigiCert 链（真实站点非自建） | `03_分析记录/com.youdao.dict_tcpdump_20261103.pcap`、E02 |
| 10 | 取热更包并拆结构 | 设备 `/sdcard/Msltsa/dxmV6.1.295.zip`（6,082,239 B）解包 | `layout.xml` 69 B（全屏 webview）+ `main.js` 5,632,096 B（hex 文本，解码后 2.8 MB 二进制密文）+ `web/main.vue` 331,014 B + `imgs/` 822 张 BMP | `02_反编译产物/hotupdate_pkg/`、E04 |
| 11 | 拿业务源码并拆模块 | 运行时 dump 892 KB webpack bundle → `split_modules.py` | bundle 892,164 字符、67 模块、函数中文命名；`mod_1261`（11,998 字符）= 跑脚云验证 SDK | `decrypted/scripts/animal_v6.1.295_main.js`、`modules/` 67 个、E03 模块索引 |

### 阶段四 · 验证体系（步 12–14）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 12 | 还原跑脚云协议 | 读 `mod_1261.js` 全文 | 硬编码 `app_key=cnf21bbdqust03jtgq80`、`app_secret=jecDzuU2AJix9N2B0hPKqhhmv4db7AaY`；域名池 `api3/api6/api/api2/api4.paojiaoyun.com`+`api.pjy.pub`；`sign=MD5(METHOD+host+path+joinParams(params)+app_secret)`，参数键 ASCII 升序；回包 nonce 必须递增；失败码 `-98` nonce、`-99` 签名、`-1` 连接、`-2` 未登录、`-4` 缺参 | E06 接口全表 |
| 13 | 协议实测复核 | `pjy_probe.py` 复刻签名链 | 4 个域名 `GET /v1/ping` 全返回 `Pong`、`_sign_ok: true`；`/v1/software/config` 返回**可执行 JS**（改 `global.ui_setting.*.switch` 与坐标）；`/v1/software/latest_ver` 传 6.1.295/6.1.0/6.0.0/1.0.0 全回 `code 10304 已经是最新版本`；`/v1/af/remote_data` 回 `10521 远程数据不存在` | E06 §四 |
| 14 | 换自己的验证账号 | `scripts/replace_key.py` 改两处常量 + 群号 1016260964→147139381 + 资源路径双兼容 + 屏蔽作者更新弹窗 | 自己的 `app_key=dbkv64bdqusvraa3kb9g`，6 个接口实测全通；跑脚云后台版本 6.1.299 | `04_开发改造/pjy/*.js` |

### 阶段五 · 改造与热更闭环（步 15–17）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 15 | 自建 bootstrap 热更 | `assets/project/main.js` 换成 bootstrap（加密后 5.2 KB）：读 `/sdcard/动物/bundle/ver.txt` → `GET latest_ver` → 从 COS 下载 → 校验内容含 `__webpack_modules__` 或 `"ui";` → 写 `bundle/main.js`+`ver.txt` → `eval`；网络请求放子线程 | 本地模拟：`本地版本=6.1.0 有包=false` → `已写入 ... (892210 字符)` → `更新完成 6.1.296`；真实公网：`latest_ver -> code=0 msg=ok`，落盘 `main.js=995,934 B`，1 MB 下载约 0.34 s；二次启动 `无需更新 → 直接执行` | `04_开发改造/pjy/bootstrap.js`、`bootstrap.enc.js`、E07 |
| 16 | 与作者脱钩 | `decouple_author.py` 清 5 处：`network_data_check`→`return !0`、`fuzhu_info_get`→本地构造对象、`lockIp`→空、`定时检测网络_组合`→空、`fuzhu_version`→读 `bundle/ver.txt` | 本地 `fuzhu_info` 8 字段必须齐（`unistall_packages=[]`、`fuzhu_notice=[]`，缺则 `e.length` 抛异常）；删 `/sdcard/动物/bundle` 强制重下后 `ver.txt=6.1.297`、标题 `动物V6.1.297`、群号 `147139381`、无异常弹窗 | E08 |
| 17 | 出可用版 | `enc_mainjs.py` 把业务包加密成 flag `0x12`(ENCRYPTED_SOURCE) 塞进 `assets/project/main.js`（走 `b2/c.doExecution` 的 `StringScriptSource` 原生分支）→ `apktool b`（须纯 ASCII 路径）→ `zipalign` → `apksigner` | `dumpsys window \| grep mCurrentFocus` = `com.pandadastudio.ninjamustdie3/MainActivity.alias2` | `04_开发改造/_最终产物/com.youdao.dict_working_20261104.apk`（21.55 MB） |

### 阶段六 · UI 改造与归档（步 18–19）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 18 | 玻璃皮肤（不改结构只换皮肤） | 补 `web/index.html` 的 `addStyle(textContent)`（原本空函数）→ `make_glass_skin.py` 只改 `background/color/border/box-shadow/border-radius` → `pack_res.py` 重打 res.zip | `new_file.startswith(原版前 280,369 字符) == True`；APK `_最终产物/com.youdao.dict_玻璃UI_6.2.3_20261105.apk` 24.29 MB、SHA256 `5656C41C83B4771DF886BB3CCC7973C475132F4AB8CEB3BFB29E8BCCB0AD1B3F` | `pjy/d5.js`、`pjy/res.zip`、`ui-v3/web-glass/main.vue` |
| 19 | 全热更架构 + 归档 | `boot_hot.js`：首次从 APK assets 解 `res.zip`+`bundle.js` 铺底 → 读本地 `/sdcard/动物/ver.json` → 对比 `COS/ver.json` → bundle/res 版本不同各自下载 → `engines.execScriptFile` 执行 | 断网可跑（APK 内置同版本资源）；COS 目录 `ver.json`+`animal/main.js`+`res/res.zip` | E10、`gen_sums.py`、E01–E10、`05_报告` 2 份 |

## 3. 关键判据

1. **iv 与 mKey 是算出来的、不是猜的**：`MD5("24834AD1-2"+"朱雀6.1")[0:16]` 实测 = `5a98d56f11e1108c`，与设备 dump 完全一致；用该 mKey 解 `data[8:]` 得 167,243 B 明文，头 `AC ED 00 05 73 72 00 2A …` 是 Java 序列化魔数 + `InterpretedFunction` 类名。
2. **热更走内存不走文件**：日志三行连读 `开始运行[/data/user/0/.../files/project/main.js]` → `更新完成` → `开始运行[]`，空路径只有 `execScript(字符串)` 一种解释；同时 `files/project/` 与 `assets/project/` 逐文件哈希一致，排除覆盖式更新。
3. **更新源不是看代码猜的**：`tcpdump` pcap 里出现 TLS SNI `vip.123pan.cn` 与 CDN `1815466058.cdn.123clouddisk.com`，证书链 DigiCert Global Root G2/CA（真实站点）；配合字符串表里的 `dav.jianguoyun.com/dav/zoom/wljcs/` 才闭环。
4. **跑脚云签名链已复刻成功**：`pjy_probe.py` 对 4 个域名 `GET /v1/ping` 全通且回包 `_sign_ok: true`；`/v1/software/latest_ver` 对 6.1.295/6.1.0/6.0.0/1.0.0 一律 `code=10304`（该接口未启用版本数据）；`/v1/af/remote_data` 回 `10521`（键不存在）——三条返回值分别证明签名有效、版本通道另走、键空间可写。
5. **改造成功的硬标准是前台包名**：`dumpsys window | grep mCurrentFocus` 回 `com.pandadastudio.ninjamustdie3/MainActivity.alias2` 才算起游戏；`App 自己在前台`、`UI 有渲染`、`日志无堆栈` 都不算。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 直接把 892 KB 业务 bundle 当入口塞进 APK | 它是**第二层**，依赖 loader 写好的 `getStorage("zip_version")`、`fuzhu_info` 等全局状态；缺了 `r("zip_version")=undefined`，路径变 `dxmVundefined`，抛 `FileNotFoundException: /storage/emulated/0/Msltsa/dxmVundefined/layout.xml` |
| 用 `eval(code)` 或 `engines.execScriptFile` 执行 bundle 当替代方案 | 两者 UI 都能渲染，但 `eval` 同引擎系统调用哑、`execScriptFile` 走新引擎业务启动流程不通；只有 `b2/c.doExecution` → `StringScriptSource` → `super.execute()` 原生路径正常 |
| 只改 `unzip_path` 到 `/sdcard/动物/res` | 只有 bootstrap 会下载资源，业务包直替时没人下载 → 目录空 → 读 layout.xml 崩；改成 `files.exists("/sdcard/动物/res/layout.xml") ? A : "/sdcard/Msltsa/dxmV6.1.295"` 双兼容才成立 |
| 花力气反推 `key_plain` 四要素 | 25,452 组组合全不命中；iv 已对上说明 buildId/name 正确，差异只在打包机 `mainScriptFile` 绝对路径。mKey 已动态 dump，反推是纯浪费 |
| 卡密改接护卫盾（E05，已完成对接） | 已弃用：跑脚云只改两个字符串就能换自己的账号，没必要换验证体系 |
| 拿 A/B/C/D/E 五个版本对比判"代码问题" | 每次重装 APK，无障碍、悬浮窗（`appops set ... SYSTEM_ALERT_WINDOW`）、root 授权全部重置；同一份代码权限齐就起游戏、缺就卡住，前几轮结论不可信 |
| 在 `main.vue` 里写 `<style>` 想换皮肤 | 原版 `web/index.html` 的 `addStyle(){ /* unused here */ }` 是空函数，`vue2-sfc-loader` 靠它注入 style，不实现它写什么样式都不生效 |
| 改了 `res.zip` 没升版本号 | `checkUpdate` 用 `if (remote.res !== local.res)` 字符串不等判断，同版本号改内容不会重下，等于没改 |
| 用 `am start` 重跑脚本验证改动 | Activity 已在前台时只把它拉到前台，bootstrap 不执行；要 `am force-stop` + `am start`，且 `force-stop` 会杀无障碍，需重写 `enabled_accessibility_services`（顺序：先 start 退出 stopped 态，再写设置） |
| 第一版玻璃皮肤顺手改了字号 | 「加载配置」按钮挤成两行；皮肤只能动 `background/color/border/box-shadow/border-radius`，尺寸一概不碰 |
| 打包 `res.zip` 只拷了 `vue/`+`index.html`+`main.vue` | 漏 `web/imgs/`，标题栏图标变破图；`pack_res.py` 文件列表要含 `"imgs"` |

## 5. 可复用到别处

1. **Auto.js Pro 目标：先读 `flag` 字节再谈解密**。`77 01 17 7F 12` 后第 6 字节 18=`ENCRYPTED_SOURCE`（明文 JS 源码）、19=`ENCRYPTED_SNAPSHOT`（Rhino `InterpreterData` 序列化）。快照不是源码，改字符串表长度会破坏序列化——要改行为只能换 flag 重加密或运行时 hook。
2. **Auto.js 的 mKey 只能动态拿**：`key_plain` 含 `packageName`，所以**重打包不能改包名**（签名随便换）。注入点选 `ScriptEncryption.decrypt` 返回前，一次 dump 出 mKey + iv + 明文，之后 `dec_any.py` 可解同 key 的所有密文脚本。
3. **加密包的源码从"热更 + 内存"两条路拿，不要硬解**：`/sdcard/<厂商目录>/dxmV<ver>/` 落点、`zip_version` 决定路径、`web/main.vue` 是标准 Vue2 SFC 可直读；业务 bundle 用运行时 dump 拿明文（本案 892 KB / 67 模块）。这条对任何 Auto.js/懒人系/按键系热更壳都成立。
4. **第三方验证 SaaS 优先换 key 而不是破协议**：`app_secret` 常硬编码在 bundle 末尾的 SDK 初始化处；签名式 `MD5(METHOD+host+path+joinParams(params)+app_secret)`、参数 ASCII 升序、nonce 递增回防重放——拿到 secret 就能直连全部接口（含 remote_var/remote_data/call_remote_func 三件套，等于白送一个可编程后端）。
5. **脱钩前先找反破解陷阱**：本案 `lockIp()`（读 `/Pictures/cache/ac0adf…0` 计数 >3 就 `alert("异常i1")+exit()`）与 `定时检测网络_组合()`（每 30 分钟查作者服务器，累计 4 次失败 `exit()`）会在断网/服务端挂掉后 2 小时内自毁。不清这两个，脱钩等于自杀。
6. **重打包测试的固定流程**：装 APK → `appops set <pkg> SYSTEM_ALERT_WINDOW allow` → 写 `enabled_accessibility_services` + `accessibility_enabled 1` → 启动、root 弹窗选「永久记住」→ 点启动、投屏弹窗点「立即开始」→ 等 15 s → 查 `mCurrentFocus`。权限状态不一致会制造假阴性。

## 6. 产物清单

```
04_开发改造/_最终产物/com.youdao.dict_working_20261104.apk          21.55 MB   业务包直替版，能起忍3
04_开发改造/_最终产物/com.youdao.dict_玻璃UI_6.2.3_20261105.apk      24.29 MB   SHA256 5656C41C…B0AD1B3F
04_开发改造/pjy/bootstrap.js | bootstrap.enc.js                      启动器源码 / 加密 5.2 KB
04_开发改造/pjy/d5.js                                                业务包 995,682 B（脱钩+换key+DPI兜底）
04_开发改造/pjy/res.zip                                              3,685,616 B / 838 文件（UI+822 模板图）
04_开发改造/pjy/res_6.1.296.zip                                      UI + 822 张模板图
04_开发改造/ui-v3/web-glass/main.vue                                 343,513 B 玻璃皮肤 SFC
04_开发改造/hwd/pjysdk_hwd.js                                        护卫盾兼容层（E05，已弃用留档）
02_反编译产物/decrypted/yddec/                                       mKey + 明文快照 dump
02_反编译产物/decrypted/scripts/animal_v6.1.295_main.js              892 KB bundle 明文
02_反编译产物/decrypted/scripts/modules/ (67 个)                     逐模块拆分，mod_1261 = 跑脚云 SDK
02_反编译产物/hotupdate_pkg/dxmV6.1.295.zip                          作者热更包 6,082,239 B
03_分析记录/notes/E01–E10                                            10 份证据文档（E09 踩坑、E10 全热更）
03_分析记录/scripts/{dec_any,rhino_strings,inject_hwd,replace_key,patch_resolution,decouple_author,enc_mainjs,cos_put,pjy_probe,make_glass_skin,pack_res,gen_sums}.py
03_分析记录/com.youdao.dict_tcpdump_20261103.pcap                    18 KB，123盘 SNI/证书链实证
03_分析记录/_tmp/{urls.txt,funcs.txt}                                字符串表提取的 URL 与函数名
05_报告/com.youdao.dict_逆向分析报告_20261103.md                      6 KB 七段式
05_报告/归档报告_20261104.md                                         产物分类与未完成项
```
