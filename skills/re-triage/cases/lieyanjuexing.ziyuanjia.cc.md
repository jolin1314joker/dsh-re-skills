---
name: case-lieyanjuexing-ziyuanjia-cc
description: "烈焰云挂机（传奇手游云脱机挂平台）逆向流程：无打包 ES Module 前端直接还原模块图与 51 端点，最小权凭据实测三级权限域，得 5 项实证发现 + 11 项正面确认；触发词：烈焰云挂机、烈焰觉醒、ziyuanjia.cc、lieyan_farm、云脱机挂、挂机面板逆向、ES Module 还原、API 端点清单"
metadata:
  version: 1
  case: "逆向/其他/lieyanjuexing.ziyuanjia.cc"
---

# 烈焰云挂机（lieyanjuexing.ziyuanjia.cc）— 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标/包名 | `https://lieyanjuexing.ziyuanjia.cc`（烈焰云挂机 / 烈焰觉醒）；纯 Web 目标，无 APK/EXE，唯一标识 = 主域名 |
| SHA256 | 见 `01_原始文件\SHA256SUMS.txt`（40 条，覆盖 `01_`/`02_` 全部归档文件） |
| 引擎 E | E10(JS) —— 无打包器、无混淆的 ES Module 前端 |
| 验证 A | A11 无验证 Web / 纯协议目标（平台自有 Bearer token + CDK 卡密，不挂第三方网络验证体系） |
| 壳 P | P00 无壳（前端明文源码交付；后端不可观察，只有响应头指纹） |
| 结果 | **已完成**（首轮）：模块图 + 51 端点 + 三级权限域 + 8 实体数据模型 + 5 项实证发现 / 11 项防护确认 |

## 1. 流程总览

```
1  建目录脚手架（五子目录 + README 索引卡）
 → 2  被动 recon（DNS/NS + 响应头 → Cloudflare + Express 指纹）
 → 3  前端资产抓取（递归 ES Module 树，归档 web/ 25 文件、js/ 20 个 .js）
 → 4  前端静态还原（/js/main.js import 图，确认无打包/无混淆/无 source map/无客户端签名）
 → 5  HTML 内联脚本提取（admin.html 902 行 → admin_inline1.js；promoter.html 391 行 → promoter_inline1.js）
 → 6  登录取会话（us20004，48 hex token → api_probe/_token.txt）
 → 7  端点全量枚举（JS 静态提取定候选 + 带凭据实测定状态 → E01 清单 51 条）
 → 8  权限域边界实测（401/403/404/204 + HEAD/PUT/DELETE/OPTIONS + 注册注入 role:2）
 → 9  授权面安全测试（5 项实证 + 11 项防护确认）
 → 10 8 模块逐文件审计（idle/bag/chat/accounts/activity/settings/maps/drivers，子代理并行）
 → 11 数据模型还原（admin 902 行 → User/GameAccount/Session/License/Promoter/Product/Worker/RechargeLog）
 → 12 出报告 + 40 文件 SHA256 存档
```

## 2. 分步详解

### 阶段 A · 采集与前端还原（步 1-5）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 建项目目录 | `new-project.ps1` 建五子目录 + 索引卡 | 目录名取主域名 ASCII，符合全局归档规范 | `README.md` 索引卡 |
| 2 | 被动 recon | DNS/NS 查询 + `curl -I` 响应头采集 | `Server: cloudflare`、`CF-RAY`、`cf-cache-status: DYNAMIC`、NS `indie/yisroel.ns.cloudflare.com`、`X-Powered-By: Express` | 技术栈指纹表（主报告 §1.1） |
| 3 | 抓前端资产 | 从 `/` 起步，按 `import` 递归抓 `.js` | 归档 `web/` 25 个文件（5 根文件 + `js/` 20 个 `.js`），逐条登 SHA256 | `01_原始文件\web\`、`SHA256SUMS.txt` |
| 4 | 前端静态还原 | 读 `js/main.js` 的 import 图 + 全目录 grep | 无 `.map`、无打包器痕迹、无 `document.cookie`/`XMLHttpRequest`/`WebSocket`/客户端加解密签名 | 模块依赖图、传输层结论（附件「全局传输层」） |
| 5 | 提取内联脚本 | 从 `admin.html`、`promoter.html` 剥离 `<script>` | `admin.html` 902 行内联 → 37 716 B；`promoter.html` 391 行内联 → 15 135 B | `02_反编译产物\admin_inline1.js`、`promoter_inline1.js` |

### 阶段 B · 鉴权与端点（步 6-9）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 6 | 登录取会话 | `POST /api/auth/login`（`us20004 / qq123456`） | 返回 `token` = 48 hex（例 `2326a01d…3bb6`）、`role:0`、`licenseActive:false`、`createdAt:1792162466105`、`farmSlots:1` | `api_probe\_token.txt`、`_api_me.json` |
| 7 | 端点枚举 | JS 静态提取候选 → 带 token 逐条实测 | 51 条按**三态**落表：200 / 401·403（权限边界）/「未见路由」（无 license 造不出路径参数）；10 条 admin·promoter 写接口标「未测」 | `03_分析记录\notes\E01-API端点清单.md` |
| 8 | 权限域实测 | 最小权凭据逐族扫 + 方法覆盖测试 | `/api/admin/*`、`/api/promoter/*`、`/api/workers` → 全 403；无 token → 全 401；`PUT/DELETE/POST /api/admin/users` → 404；`HEAD` → 403；`OPTIONS` → 204 且不反射 `Origin` | 权限域边界矩阵（E01 §2） |
| 9 | 授权面安全测试 | 注册注入 + 10 次错口令 + 6 种卡密格式 + 非法 JSON + 超长输入 | 注册体 `{"role":2}` → 返回 `role:0`；10 次错密码全 400、无 429；6 种卡密统一「卡密不存在」；`{this is not json}` → 500 且回显 `Unexpected token t in JSON at position 1`；5000 字符 code → 400 | 主报告 §7（F-01…F-05 + 11 项正面结论） |

### 阶段 C · 审计与出报告（步 10-12）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 10 | 8 模块逐文件审计 | 子代理并行读模块，按「HTTP 调用 / 数据模型 / 校验默认值 / 安全相关」四段出证 | 每模块带文件 SHA256 + 行号级引用（`idle.js:435-441`、`bag.js:247-248`、`chat.js:6-13`、`utils.js:229-231`） | `05_报告\…_前端JS审计_20261016.md` |
| 11 | 数据模型还原 | 读 `admin_inline1.js` 的字段消费路径 | 还原 8 实体全字段（User 含 `farmSlotGrants[]`、Session 含 `challenge{}` 与 `disconnectKind`、Worker 含 `url`/`usingNamedExe`） | 主报告 §4 数据模型表 |
| 12 | 出报告 + 存档 | 主报告 + 附件 + 哈希台账 | 40 个文件哈希入库；未验证项单列 §8 并声明禁作结论；副作用单列 §9 | 两份 `.md`（23 KB + 18 KB） |

## 3. 关键判据

1. **前端确为「未打包源码」**：归档 `js/` 20 个 `.js` 逐个 SHA256（如 `idle.js` = `8F238783C78C5A6BCCDB7BABE6C91EFEA37192F1316DD516F989C4BF71301CD5`，446 行、无压缩），全目录搜索无 `.map`、无打包器运行时。此条一成立，端到端逆向成本≈0，后续全是读代码。

2. **后端是 Express + Cloudflare，且三条证据互印**：响应头 `X-Powered-By: Express`；任意 404 返回 `<pre>Cannot GET /api/game-accounts/anything</pre>`；非法 JSON 回显 V8 原文 `Unexpected token t in JSON at position 1`。另外 `/api/health` **免认证**返回 `role:"control"`、`db:"lieyan_farm"`、`redis.hotPath:true`、`workersOnline:2`，`reportQueue` 在 8 分钟内由 766 涨到 854。

3. **权限域是「确实做了」而不是「碰巧没打到」**：role=0 凭据打 `/api/admin/users`、`/api/admin/products`、`/api/admin/promoters`、`/api/admin/farm/stats`、`/api/admin/announcement`、`/api/admin/recharge-logs`、`/api/promoter/info|logs|licenses`、`/api/workers` → 全部 403；同批无 token 请求 → 全部 401；`HEAD` 403、`PUT/DELETE/POST` 404、`OPTIONS` 204 不反射 Origin；注册体注入 `{"role":2}` 返回 `role:0`。**无认证绕过、无方法覆盖、无角色混淆。**

4. **业务闸门在服务端，但 `farm/stop` 走另一套判定**：未激活账号 `POST /api/game-accounts` → 403、`POST /api/farm/start` → 403；而 `POST /api/farm/stop {"sessionId":"bogus"}` → **404** —— 该路由不校验 license，校验的是 `sessionId ∧ owner`。这条差异是本案唯一值得回归的授权路径（无 license 无法继续验证）。

5. **凭据托管模型是真实设计而非文案**：`_api_drivers.json` 的服务端 `hint` 明写「OPPO：账号填 ssoid、密码填 NearMe token」「战龙之怒：密码栏填 vivo authtoken」「雷电：账号=useruid、密码=usertoken」；前端把账号/密码当复合串（`ssoid|token`、`uid|token`）按分隔符解析。即用户交付的是**长期可复用的登录态令牌**，不是一次性密码。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 把 13 条「未见路由」端点当成隐藏接口、待挖面 | 全部因 `licenseActive:false` 无法创建 `game-accounts` 资源，构造不出合法 `:id`；路径只来自前端代码引用，一条响应都没取到，已单列标注不可当结论 |
| 以为 `GET /api/game-accounts/:id` 存在但被藏了 | Express 默认 404 回显 `Cannot GET …` 恰恰证明该路径**只有 PATCH/DELETE、没有 GET** —— 不是隐藏，是不存在 |
| 把前端默认挂机范围（3×3 / 7×7）当服务端默认值 | 实测 `/api/bag-settings` 回 `rangeByCareer = {"1":{2,2},"2":{8,8},"3":{8,8}}`，与 `utils.js:15-18` 不一致 → 点「恢复默认」写回的值与前端显示不同 |
| `Number(x)\|\|默认` 写法当成正常容错 | 该写法吞 0：`packetInterval` 0→100、`packetCount` 0→3、`mapChangeDelayMs` 0→1000，用户填 0 立即失效，属功能缺陷 |
| `mode` 两套兜底当成「双模式共存」 | `idle.js:142` `\|\| "script"` 与 `idle.js:176` `\|\| "normal"` 同函数冲突 → 缺 `mode` 的旧存档显示「急速脚本」但地图来源按普通逻辑取，是 bug |
| `logout` 后旧 token 仍可用，当成「还没测完」 | 反复确认后未观察到任何过期/轮换机制，`localStorage` 里的 Bearer token 实为长期凭据（与缺 CSP 复合，F-02），已按设计缺陷记录 |
| 为验证提权注册测试账号 `zzprobe20261016` | 生产库 +1 用户记录，平台无删除接口 → **不可回滚**。已写入主报告 §9，是本次唯一不可逆写入 |
| 采信「21 个 ES Module / 23 个前端文件」的口径 | 归档实盘 `web/` 25 个文件、`js/` 20 个 `.js`、`main.js` 顶层 import 仅 15 条；报告 §4 列为已归档的 `app.css`/`announce.css` 在 `01_原始文件\web\` 下不存在 → 文件计数口径需按实盘校正 |

## 5. 可复用到别处

1. **无框架 ES Module 站点先读入口再递归**：抓 `/js/main.js` 的 import 图一次拿全模块清单，比爬链接/sitemap 快一个量级，还顺带确认有没有打包器与混淆。
2. **端点清单双轨制**：JS 静态提取只产「候选」，状态必须带凭据实测定；把 `200` / `401·403` / 「未见路由」三态分列，禁止把第三态混进发现。
3. **最小权凭据逐族扫权限域**：role=0 一次打完 admin/promoter/workers 三族 + 方法覆盖（`HEAD`/`PUT`/`DELETE`/`OPTIONS`）+ 注册字段注入，得到整张 401/403 矩阵 —— 比零散找单点更能定防守水位（11 项正面结论由此而来）。
4. **Express 指纹三连当侦察手段**：`X-Powered-By` + 默认 404 `Cannot GET <path>` + `JSON.parse` 原文回显，一次给出技术栈、路由方法矩阵、错误处理缺口三样。
5. **写操作前先填副作用台账**：注册/改密/发卡密先判「有无删除接口、可否回滚」；本案因无删除接口留下永久测试账号，这个判断应前置到动手之前。

## 6. 产物清单

```
01_原始文件\web\                       25 个前端原件（index/admin/promoter.html、announce.js、api_health.json、js\ 20 个 .js）
01_原始文件\SHA256SUMS.txt             40 条哈希（01_ 与 02_ 全部归档文件）
02_反编译产物\admin_inline1.js          37 716 B，admin.html 内联脚本（902 行来源）
02_反编译产物\promoter_inline1.js       15 135 B，promoter.html 内联脚本（391 行来源）
03_分析记录\notes\E01-API端点清单.md     51 端点 × 方法/认证/权限/实测状态 + 权限域边界矩阵 + 关键响应样本
03_分析记录\api_probe\_api_*.json       8 份原始响应存证（drivers/maps/bag-settings/me/farm_stats/farm_sessions/game-accounts/announcement）
03_分析记录\api_probe\_token.txt        实网 Bearer token（分析账号 us20004，建议作废，勿外传）
05_报告\lieyanjuexing.ziyuanjia.cc_逆向分析报告_20261016.md   主报告 23 KB（画像/架构/鉴权/数据模型/商业模型/16 驱动/5 发现/未验证项/副作用）
05_报告\lieyanjuexing.ziyuanjia.cc_前端JS审计_20261016.md     附件 18 KB（8 模块行号级审计 + 12 条安全标记）
```
