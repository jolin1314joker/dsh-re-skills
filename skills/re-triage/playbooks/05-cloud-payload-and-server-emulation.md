# Playbook 05 · 云端下发（A09）、裸 TCP（A08）与服务端仿制

> 提炼自案例：`com.wlwzsnzy.tt_v1.0.3`、`Huo`、`autoKaipao_kk2610290`、`FishingOrange`、`chaoke-baipiao-client`、`com.tencent.mmi`。

## 1. 先回答“服务器地址从哪来”，再动重定向
客户端服务器地址只有 4 类来源，逐一证伪，别盲改配置文件：
1. **内置配置文件**（如 `assets/serverList.txt`）：先看里面的 IP 和线上实连 `zoneid` 是否一致（常是研发测试遗留，改了根本不读）。
2. **本地缓存**（如 `PlayerPrefs` / `ui.config`）：**硬辨别法 = 改一个字段重启看是否被回写覆盖**；被覆盖就是结果缓存，不是输入。
3. **DNS 域名**：用一句话拍板——
   ```bash
   tshark -r cap.pcap -Y "dns.flags.response==0" -T fields -e dns.qry.name
   ```
   **输出为空 = 裸 IP 直连 = `hosts` / 伪 DNS 全部无效**，直接切流量层。
4. **服务端动态下发**：只能走流量重定向（`iptables DNAT` / `WinDivert` / `wsock32` hook）或 Frida hook `Connect`。

## 2. 透明重定向与接管验证标准
- **Android 模拟器 / root Linux（裸 IP 无 DNS 首选）**：
  ```bash
  iptables -t nat -A OUTPUT -p tcp -d <原IP> -j DNAT --to-destination <我方IP>
  ```
  **关键**：不要带 `--dport`！客户端冷/热启动端口可能漂移（如 `9001`/`9003`），按目标 IP 整段重定向天然覆盖。
- **Windows 本地发卡 + WinDivert**：
  - **踩坑预警**：重定向目标写 `127.0.0.1` 会导致回环丢包！必须改为**本机网卡 IP** 并把目标放进 `passthru`；确保没有残留双实例。
- **三条硬判据齐了才叫“接管成功”**（防网络故障假象）：
  1. 连通性前置验证：对端主动向宿主机发一段已知测试字节并收到；
  2. 宿主机抓到真实首包字节（**跑两轮独立启动比对首包**：逐字节一致说明无随机数/时间戳，可直接硬编码应答）；
  3. 同一时刻客户端日志仍打印“连接官方 IP 成功”。

## 3. 协议还原与解密（优先配合 IG5）
1. 用 **`ig5_protocol`**（`inspect` / `infer` / `decode` / `state_infer`）做离线 PCAP 帧长度/字段推断，用留出集验证。
2. 用 **`ig5_crypto`**（`inspect` / `recover` / `transform` / `verify`）做 XOR / AES / zlib 变换与校验（认证失败绝不当成明文）。
3. 别假设所有“带加密库”的目标都加密了主协议：先尝试小端 `int` / `float` 解读下行包（如 `com.wlwzsnzy.tt` 的 `libthemis.so` 没作用于主链路，坐标就是明文 float）。
4. 本地仿制服务端的 **3 条对账验收**：
   - 伪造响应被客户端原样接受并走通 UI 分支；
   - 自发卡密可正常登录/换 token/拉取数据；
   - 下发数据条数与真服逐款一致。

## 4. 云端下发数据固定（A09）五步法
> [!IMPORTANT]
> **硬前置：必须有真卡。** 无真卡绝对不猜数据、不强行推进 `flow-08`。
1. **抓取**：真卡登录并触发全部功能，完整录包/落盘下发脚本与配置（`SetScriptCode` / `SetScriptPage` / `daima` / `game/list`）。
2. **落地**：按版本号/MD5 建本地索引，留出备份。
3. **拦截重放**：通过 mock HTTP / TCP 重定向或 `iptables DNAT` 原样回放。
4. **本地校验适配**：补齐响应签名（MD5/HMAC）、时间戳 `now`、远期 `exp`、`sign/sign2`，并注意双产品线/多 `gameId` 字段归属。
5. **验收**：**断网 / 无卡状态下功能真实可跑** = `[OK]`。

## 5. 深入案例参考
- `../cases/com.wlwzsnzy.tt_v1.0.3.md`（裸 IP 零 DNS + `iptables DNAT` 不带端口 + 首包一致性验证）
- `../cases/Huo.md`（WinDivert 避回环 + 本地发卡 + 2571 款游戏数据对账）
- `../cases/chaoke-quanneng-wudao.md`（MySQL 协议做卡密腿 + `daima` 下发）
- `../cases/autoKaipao_kk2610290.md`（WebZCM 65500 帧级中继/重放）
