---
name: case-xuz6-com
description: "<uni-app H5 进销存站点的黑盒可用性/接口审计流程：响应头定缓存病灶 → 旧 HTML 注入复现白屏（#app=15）→ 出 nginx+发布双修 → 登录后全量走查 + PC/H5 双向互通实测 → 顺带挖出接口 404 与密码哈希下发；触发词：xuz6、迷你云进销存、H5 白屏、缓存 max-age、uni-app 黑盒审计、PC/H5 互通>"
metadata:
  version: 1
  case: "逆向/其他/xuz6.com"
---

# xuz6.com（迷你云进销存）— 逆向流程

## 0. 目标速览

| 项 | 值 |
|---|---|
| 目标 | `https://xuz6.com/h5/`（uni-app 打包的「迷你云进销存」H5）+ `https://xuz6.com/` PC 后台（PHP + layui + jQuery，iframe `#frame`） |
| 包名 | 无包名（Web 目标，唯一标识即主域名 `xuz6.com`） |
| SHA256 | 见 `01_原始文件\SHA256SUMS.txt`（入口 HTML `6F5A2667…`、11:24 版主 bundle `D7237B18…`） |
| 引擎 | E?（矩阵 E01–E12 无 H5/uni-app 专列；最近邻 E10「Web 前端」，实际是浏览器内 Vue SPA + 服务端 PHP） |
| 验证 | A11 无验证 Web / 纯协议目标（`auth-vendor-matrix.md` 第 138 行已登记本案例：`逆向\其他\xuz6.com`（H5 黑盒）） |
| 壳 | P00 无壳（明文静态资源，无混淆、无 sourcemap 泄露） |
| 结果 | 白屏拼出因果链并闭环验证（9 项中 8 项修好、1 项待业务确认）；PC/H5 同一后端完全互通；用户管理查出保存接口 404 + 密码 MD5 下发；测试误清空 id=1 username（已出恢复单） |

## 1. 流程总览

```
1 建目录脚手架 → 2 Edge headless 真机渲染(390×844/iPhone UA)+首屏采集 → 3 原始 HTTP 响应头采集
→ 4 历史 bundle 可达性扫描(3 次发布/2 个 404) → 5 按需分包探测(3 个 404) → 6 缓存策略定性(全站 max-age=604800)
→ 7 旧 HTML 注入复现白屏(#app 长度 15) → 8 真实 HTML 对照组(#app 21655 字符/0 报错)
→ 9 根因合成 + P0 定级 + 影响面推演 → 10 出 nginx 策略 conf → 11 出保留旧资源的发布脚本
→ 12 出线上体检脚本(.sh/.ps1) → 13 出审计报告 → 14 出修复任务书(交付另一会话)
→ 15 第二次复查(登录后走业务流程) → 16 修复验证(新版本 index-BoMsTXDo.js，8/9 项闭环)
→ 17 PC 端全量走查(43 页面记录 + 打印/导出/列设置/扫码逐项判定) → 18 PC↔H5 双向写入互通实测
→ 19 用户管理模块根因定位(SAVE_URL 拼错 + 密码哈希下发) → 20 事故闭环(空字段请求清空管理员) → 21 产出三版本修复提示词
```

## 2. 分步详解

### 阶段 A · 采集与定性（步 1–9）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 1 | 建项目目录 | `intake` 脚手架，`01_`–`05_` 五子目录 | 目录存在且 `02_反编译产物` 空（本次纯黑盒） | `README.md` 索引卡 |
| 2 | 真机渲染采集 | Edge headless / Playwright，390×844，iPhone UA | 页面正常渲染、`title=迷你云进销存` | `probe-page.cjs` + 正常态截图 213747 B |
| 3 | 原始 HTTP 探测 | `collect-evidence.ps1` 逐 URL 取头 | `probes[]` 各条 `status/contentLength/etag/lastModified` | `xuz6.com_http-headers_20261030.json` |
| 4 | 历史 bundle 可达性 | 同脚本顺带打历史文件名 | `DtfTOgbw=404`、`Mltg0ytx=404`、`DI1PwGH0=200` | 同上 `historicalBundles`；`historical-bundles.txt` |
| 5 | 按需分包探测 | 取 11:25 那次加载真实请求过的分包 | `pages-me-index.BnkbIxD5.js`/`request.BRoK3uZf.js`/`index.DNLdxNgX.js` 全 404 | 同上 `probes[4..6]` |
| 6 | 缓存策略定性 | 对比入口/产物/图标三类响应头 | 三类全部 `Cache-Control: max-age=604800`，入口 863 B 也缓存 7 天 | 报告第三节对照表 |
| 7 | 白屏复现 | `repro-stale-cache.cjs`：`page.route` 把 `/h5/` 换成 11:24 版 HTML，其余走真网络 | 主 JS 404、`#app` 内容长度 **15**（= `<!--app-html-->` 占位符长度）、`body.innerText=""` | 白屏截图 2740 B（纯白） |
| 8 | 对照组 | 同一时刻真实 HTML 加载 | `#app` 21655 字符、`pageerror` 0、4xx/5xx 0 | 正常态截图 |
| 9 | 根因合成 | 两条常规做法叠加推演 | 入口长缓存 + 发布删旧 hash 文件 = 旧 HTML 指向已删 JS；刷新无效（HTML 来自缓存） | 报告「五、根因」「六、影响面」 |

### 阶段 B · 交付修复方案（步 10–14）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 10 | nginx 策略 | 三段 location：`= /h5/` 与 `= /h5/index.html` 双写 `no-cache, must-revalidate`；`^~ /h5/assets/` 给 `max-age=31536000, immutable` | 必须两个 location 都写（用户访问的是目录路径）；每段带 `always` 防 add_header 失效 | `nginx-cache-policy.conf` |
| 11 | 发布脚本 | `rsync` **不带 `--delete`**，顺序死规定先 assets 后 index.html，`-mtime +14` 才清 | 14 天 > 入口缓存 7 天，否则等于没修 | `deploy-h5.sh` |
| 12 | 线上体检 | 只读脚本，查入口头/assets 头/主 bundle 可达/历史版本存活 | 修复前应打印 `BAD - entry HTML must not be long-cached` 与 `404 DELETED` | `check-h5.sh` / `check-h5.ps1` |
| 13 | 审计报告 | 十节结构：结论/发布频率/缓存/复现/根因/影响面/修复/验证/附带发现/证据清单 | 每条结论挂文件+字段 | `xuz6.com_h5-audit-report_20261030.md`（10 KB） |
| 14 | 修复任务书 | 自包含 handoff：含现状事实、探测命令、三分支（普通目录/软链/CI）、验收 4 条、回滚 | 明确「只改 nginx 不改发布流程 = 故障依旧」 | `xuz6.com_handoff-fix-task_20261030.md`（13 KB） |

### 阶段 C · 复查与验证（步 15–18）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 15 | 第二次复查 | 登录后走真实业务流程 | 4 项已修 / 1 项部分修 / 1 项未复现 / 3 项仍在；P0 缓存仍未修 | `recheck2_20261030\`（pages/detail/discount/search2/report-entries + 5 张截图） |
| 16 | 修复验证 | 新版本 `index-BoMsTXDo.js`（11:53:38 UTC 发布），9 项逐条复测 | **8 项已验证修复**；用旧版 HTML 强载完整渲染、`#app` 21655 字符、0 报错、0 个 4xx；上一版 `index-DI1PwGH0.js` 仍 200 | `verify_20261030\`（all2/oldhtml/numeric2/search2 + 截图） |
| 17 | PC 端全量走查 | 遍历 `#frame` 菜单 43 条页面记录（日志记 44 页含首页），逐页抓 text/buttons/rows/bad | 全部 status 200、`bad/errs` 空；占位集中在打印 9 处、导出 43 处、列设置 15 处（`layer.msg('打印'/'导出')`）；`/inv/add` 出现「扫码」5 次但 `getUserMedia=0`（只有扫码枪）；`/inv/print` 的 `printtype=note`(175 字符) 与 `label`(91 字符) 真实可用 | `pc_20261030\`（main/pages/feature-scan/print-res/print-note.png/print-label.png） |
| 18 | PC↔H5 双向互通 | 两端各建一单再互查 | PC 建 `SYNCPC69763425`(id=225) → H5 立即可见；H5 建 `SYNCH569763425`(id=226) → PC 可见；库存 `SP001 qty=156.00 cost=343.20` 两端同值；`home/stats` 两端 `monthPur=2340/monthSale=1189` 一致；会话各自独立（PHPSESSID 不同）；测试单删除后 `total=0` | `sync_20261030\`（api.txt/sync-result/stock-result/h5-inv-list.png/pc-inv-list.png） |

### 阶段 D · 模块级根因与事故（步 19–21）

| 步 | 动作 | 方法/工具 | 判据 | 产物 |
|---|---|---|---|---|
| 19 | 用户管理根因 | 读 `/user/edit` 内联脚本 | `var SAVE_URL='/users/save'`，实测 `POST /users/save` → `404 {"status":404,"msg":"Not Found","data":[]}`；正确接口 `/user/save` 返回 `{"status":200,"msg":"保存成功！"}`；layui `$.post().fail()` 把 404 显示成「网络异常」 | `xuz6.com_用户管理修复单_20261030.md` |
| 20 | 密码哈希下发 | 请求 `GET /user/users?page=1&limit=20` 带 cookie | `rows[]` 明文含 `"userpwd":"0afcb60cd9ecf20b25890ec7b71471ea"`（裸 MD5）+ `mobile` | 同上第二节 |
| 21 | 事故闭环 | 探测 `/user/save` 时只发 `id=1` | 服务端把缺省字段按空写入，`username` 被清空，`POST /login/login user=miniyun` 返回 `{"status":-1,"msg":"账号输入有误！"}`；恢复需 `UPDATE user SET username='miniyun' WHERE id=1` | 修复单第三节 + 三版本提示词（有权限/只出说明/出 git patch） |

## 3. 关键判据

1. **白屏是硬证据，不是推测**：用 Playwright 把 `/h5/` 响应换成 11:24 版 HTML、其余请求走真网络，得 `主 JS=404`、`#app 内容长度=15`、`body.innerText=""`；15 正好等于 `<!--app-html-->` 占位符自身字符数，说明 Vue 一个组件都没挂载。截图 2740 B 纯白。
2. **删除行为可枚举**：同一页面 3 分 36 秒内发布三次，`Last-Modified` 依次 `11:24:18 / 11:26:45 / 11:27:54 GMT`，ETag `"6ae47e62-35f" / "6ae47ef5-35f" / "6ae47f3a-35f"`，前两个主 bundle 事后实测均 404。被删的还有三个按需分包——它们是 11:25 那次加载**真实拿到过 200** 的文件。
3. **缓存方向反了可量化**：入口 `GET /h5/` 返回 `Cache-Control: max-age=604800`（863 B），带哈希产物 `HEAD /h5/assets/index-DI1PwGH0.js` 同样 `max-age=604800`（1299297 B），无哈希图标 `home.png` 也是 604800（455 B）——三类不区分。
4. **修复有两头才算修完**：不能只看头。验收必须同时满足「入口头不再是长缓存」+「发布一次新版本后上一版 `index-*.js` 仍 200」。验证时旧版 HTML 强载 `#app` 21655 字符、0 报错、0 个 4xx，才算闭环。
5. **互通与接口问题都用原始 JSON 对账**：互通靠 id=225/226 双向可见 + `qty=156.00`/`monthPur=2340` 同值；接口 404 靠 `POST /users/save` 与 `/user/save` 两个返回体直接对比；哈希泄露靠返回体里出现 `"userpwd":"0afcb60c…"` 字段名。

## 4. 卡点与弯路

| 弯路 | 真相 |
|---|---|
| 一开始把它当「前端代码 bug」查 | 当前版本 0 个 JS 报错、0 个 4xx/5xx。问题全在服务端配置与发布方式，改代码方向错误（handoff 里明写「不要重新打包前端」） |
| 只在 `/h5/index.html` 加 `no-cache` 就想收工 | 用户访问的是 `/h5/` 目录路径，不经过那条 location，等于没改。必须 `= /h5/` 与 `= /h5/index.html` 两条都写 |
| 用 `no-store` 替代 `no-cache` | `no-cache` 是「用前问一次」，没变走 304；`no-store` 每次完整下载。交付时明确要求 `no-cache`。**但实测修复后的头是 `Cache-Control: no-cache,no-cache, no-store, must-revalidate`——重复项 + 混入 no-store，与要求不符，已列为优化建议** |
| 以为 `add_header` 加了就生效 | nginx 父级 `add_header` 在子级有 `add_header` 时整体失效；每段都带 `always` 才稳；原配置若还有全局 `expires`/`Cache-Control` 会叠加出多个头，必须清掉 |
| 先改发布流程再改 nginx | 顺序反了第一次发布会有一段时间「新 HTML + 旧资源」，还是白屏，只是窗口短。必须先 nginx 后发布 |
| 复查只点菜单不看业务 | 第一次复查（19:52）只登录走流程，得「1 项部分修、1 项未复现、3 项仍在」；第二次逐项实测才抓到：库存搜索点按钮无效但回车有效、单据明细首次进 CSS 加载失败、财务页「暂无资金流水」与报表 700/920 不一致 |
| 把「有扫码」当成摄像头扫码 | `/inv/add` 页面出现「扫码」5 次，但四个页面 `getUserMedia/camera/video` 计数全为 0——只有扫码枪输入，没有摄像头扫码 |
| 按菜单链接数直接当页面数 | 日志记「44 页」，`pages.json` 实际 43 条页面记录（首页另计）。差异来自统计口径，不是漏测 |
| 探测 `/user/save` 时只发 `id=1` 图省事 | 服务端「缺字段=清字段」，直接把 id=1 的 `username` 写成空，管理员 `miniyun` 登录返回 `{"status":-1,"msg":"账号输入有误！"}`。这是操作事故，但暴露了真实隐患：任何半截请求都能毁账号 |
| 把「网络异常」当网络问题 | 是 404：`SAVE_URL='/users/save'` 少写对，正确是 `/user/save`；layui `$.post().fail()` 统一弹「网络异常」，把接口错误伪装成网络错误 |

## 5. 可复用到别处

1. **先看响应头再点页面**：H5/SPA 白屏类投诉，第一步抓入口 HTML 与构建产物的 `Cache-Control`/`ETag`/`Last-Modified`。入口长缓存 + 发布删旧 hash 是通用死法，与框架无关。
2. **复现靠拦截响应，不靠清缓存**：用 `page.route` 把入口 HTML 换成本地旧样本、其余走真网络，能稳定复现「旧 HTML + 新服务器」这一真实用户态，并留下可复算的数字（`#app` 字符数、4xx 计数）。
3. **修复方案必须成对交付**：缓存策略 + 发布顺序 + 清理窗口（保留天数 > 入口缓存期），少一个都等于没修；验收标准写成可执行 curl。
4. **黑盒审计的判据都能落到字段/数字**：`getUserMedia=0` 判「没有摄像头扫码」、`layer.msg('打印')` 判占位、两份 JSON 同值判互通、返回体含 `userpwd` 判哈希泄露。
5. **测试动作要最小化**：对写接口做探测，先用无效 id 或带齐字段的非生产数据；「只发主键」这种便宜请求会真的改库。

## 6. 产物清单

```
01_原始文件\
  xuz6.com_h5_index_20261030.html                       入口 HTML（863 B）
  xuz6.com_h5_main-bundle_index-DtfTOgbw_20261030.js     11:24 版主 bundle（1,299,297 B）
  xuz6.com_h5_screenshot-normal_20261030.png             正常态 390×844
  xuz6.com_h5_screenshot-stale-blank_20261030.png        白屏态 390×844（2740 B）
  SHA256SUMS.txt
03_分析记录\
  probe-page.cjs / repro-stale-cache.cjs / collect-evidence.ps1
  xuz6.com_http-headers_20261030.json                    响应头 + historicalBundles
  historical-bundles.txt
  pc_20261030\        main.json / pages.json(43 条页面) / feature-scan.json / print-res.json / print-*.png
  recheck2_20261030\  第二次复查证据（pages/detail/discount/search2/report-entries + 5 截图）
  verify_20261030\    修复验证证据（all2/oldhtml/numeric2/search2 + 3 截图）
  sync_20261030\      api.txt / sync-result.json / stock-result.json / 两端单据列表截图
04_开发改造\
  nginx-cache-policy.conf        入口 no-cache + assets immutable 三段
  deploy-h5.sh                   无 --delete 增量发布，先 assets 后 HTML，保留 14 天
  check-h5.sh / check-h5.ps1     只读线上体检（入口头/assets 头/主 bundle/历史版本存活）
  render-report-table.cjs        HTML 报告表转 PNG（Edge + playwright-core）
  report-table*.html             各轮问题清单可渲染版
05_报告\
  xuz6.com_h5-audit-report_20261030.md          P0 白屏审计报告（十节）
  xuz6.com_handoff-fix-task_20261030.md         修复任务书（自包含，可交付他会话）
  xuz6.com_用户管理修复单_20261030.md            SAVE_URL 404 / userpwd 下发 / id=1 恢复 SQL
  xuz6.com_修复任务提示词_20261030.md           三版本提示词（有权限 / 只出说明 / 出 git patch）
  xuz6.com_issues-table*.png                    各轮问题清单快照
```
