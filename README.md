# onekey-daes — DaeStudio 一键安装脚本（项目记忆）

> 版本：**v1.0.19**（2026-12-12）
> 仓库：https://github.com/guochan2019/onekey-daes
> 脚本：`onekey-daes.sh`
> 目标项目：[guochan2019/daed-next](https://github.com/guochan2019/daed-next)（DaeStudio 下游构建，MIT，Go 单二进制，二进制名 `daed-next`）
> 发布说明归档：**本项目记忆文件**（公开仓库不再放 `RELEASE-*.md`；`.gitignore` 已忽略该模式）
> 定位：`daed` 已归档（2026-09-24，末版 v2.1.1）后的接替面板，直接管理 dae 内核。

## 一、为什么需要它

| 项目 | 状态 |
|---|---|
| `daeuniverse/dae`（内核） | 活跃，AGPL-3.0，最新 v2.1.3（2026-11-21） |
| `daeuniverse/daed`（旧面板） | **已归档**，不再适配新内核 |
| `skylink9119/DaeStudio` | 上游，2026-11-25 创建，MIT，活跃开发 |
| `guochan2019/daed-next` | **本脚本安装源**，上游 v2.0.9 + 入口测速补丁 |

DaeStudio 与 daed 默认端口同为 `:2023`，且共用 `/etc/dae/config.dae`，因此**不能并行运行**；本脚本负责停 daed、装面板、备份与回滚提示。

## 二、实测基线（2026-12-06）

- 最新 release：`v2.0.7`（2026-12-05）
- 资产命名：`daed-next_<版本>_<amd64|arm64|i386>.deb`
- amd64 包 SHA256：`73c0f3773302c3a0684017ba47c37e4f9d910f8aa33287991ff5d5c5459dca46`（v2.0.7，已实测下载校验）
- `.deb` 内容（`dpkg-deb -c` 实测）：
  - `/usr/local/bin/daed-next`
  - `/lib/systemd/system/daed-next.service`
  - `/usr/share/daestudio/uninstall.sh`（v2.0.5 起自带，支持 panel/core/purge）
  - `/usr/share/doc/daed-next/LICENSE`

### 安装路径

| 项 | 路径 |
|---|---|
| 面板二进制 | `/usr/local/bin/daed-next` |
| systemd 单元 | `/lib/systemd/system/daed-next.service` |
| 面板数据（state/快照） | `/opt/daes/daed-next/`（`/etc/dae` -> `/opt/daes`） |
| 配置 | `/opt/daes/config.dae`（`/etc/dae` -> `/opt/daes`） |
| dae 内核 | `/usr/bin/dae`（`-dae-bin` 指定） |
| GeoIP / GeoSite | `/usr/share/dae/{geoip.dat,geosite.dat}` |
| 端口 | `:2023` |

### deb postinst 行为（打包脚本实测）

1. 创建 `/etc/dae/daed-next`、`/usr/share/dae`、`/var/log/dae`
2. 若 `config.dae` 存在且无 `.orig_bak`，备份为 `/etc/dae/config.dae.orig_bak`（0600）
3. 若系统无 `dae.service`，写入：
   `ExecStart=/usr/bin/dae run --disable-timestamp -c /etc/dae/config.dae`
4. `systemctl enable --now daed-next`

## 三、快速开始

> 需要 root；内核需 Linux 5.17+ 且启用 eBPF。

```bash
# 一键直达（推荐，永远取最新版，无需改版本号）
bash <(wget -qO- https://github.com/guochan2019/onekey-daes/releases/latest/download/onekey-daes.sh)

# 网络受限时走代理（加时间戳防缓存）
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/latest/download/onekey-daes.sh?v=$(date +%s)")

# 排障：固定某个版本（内容不变）
bash <(wget -qO- https://github.com/guochan2019/onekey-daes/releases/download/v1.0.6/onekey-daes.sh)

# 或本地运行
bash onekey-daes.sh
```

| 选项 | 功能 |
|---|---|
| 1 | 在线安装/升级：GitHub API 取最新 tag → 下载 `.deb` → SHA256 校验 → apt 安装 |
| 2 | 本地安装：`.deb` 或裸二进制（二进制模式自动补 systemd 单元） |
| 3 | 补齐 dae 内核 + GeoIP/GeoSite（`daed-next -bootstrap-env`，最长 4 分钟） |
| 4 | 状态 / 配置兼容性检查 |
| 5 | 卸载（默认保留 `config.dae`，可选删面板数据） |
| 6 | 清理旧 daed 遗留的 GeoSite/GeoIP（`/usr/share/v2ray` + `/usr/share/daed`，带安全护栏） |
| 0 | 退出 |

### 安装流程

```
root / 架构检查（dpkg --print-architecture）
→ 内核 5.17+ / BTF / bpffs / ip_forward
→ daed 冲突检查（active 或 enabled 都会提示停用）
→ config.dae 兼容性预警
→ 备份 /etc/dae/daed-next + config.dae → /root/daes-backup-<ts>.tar.gz（0600）
→ 下载 SHA256SUMS（含目标文件才继续）
→ 下载 .deb 并逐镜像校验 SHA256（不符自动换源）
→ apt-get install（同版本自动 --reinstall）
→ enable + restart，等待 http://127.0.0.1:2023/ 返回 200
→ 输出访问地址、服务命令、内核/数据状态
```

### 下载源

`gh-proxy.com → ghfast.top → 官方 GitHub`，逐个尝试；校验不过换下一个源。

## 四、配置兼容性（脚本会预警，不阻断）

这些结论来自对 DaeStudio v2.0.1 源码与自带解析器的实测，不是推测：

| 配置写法 | 结果 |
|---|---|
| `-> must_rules` | ❌ 内置出口只有 direct/must_direct/block，导入被拒 |
| 跨行 `dip(` / `domain(` 规则 | ❌ 逐行解析，会生成 `) -> direct` 垃圾规则，`dae validate` 失败 |
| `include { }` | ❌ 不支持，导入后丢失 |
| `api { }` | ❌ 不支持，导入后丢失 |
| `bandwidth_max_tx/rx`、`tls_fragment*`、`pprof_port`、`bpf_conn_state_map_size`、`disable_thp`、`auto_sniff_punt`、`check_dns_tcp` | ⚠️ 未建模，面板内保存一次即被丢弃 |
| 注释掉的规则 | ⚠️ 不保留为禁用规则（注释会变成下一条的名字） |
| `direct` / `must_direct` / `block` / 策略组名 / `fallback` | ✅ |

global 字段覆盖：dae v2.1.3 有 28 个，DaeStudio 仅 19 个。

## 五、已知限制

- **默认无密码**：认证关闭时只允许私网来源；公网暴露前必须在面板设密码并加 HTTPS 反代。
- **v2.0.0 起安装包不内置内核与地理数据**：首次使用需联网，由面板或菜单 3 补齐。
- **发布纪律**：v2.0.0 曾同版本号重发（包与源码标签都换），在线版本比较识别不到，只能手动重下。
- **项目年轻**：单人维护、2026-11-25 创建；本脚本按「可评估、先小范围用」定位。
- **本地二进制模式**：若已用 deb 安装，再覆盖二进制会让 dpkg 版本记录与实际文件不一致，升级前建议走菜单 1。

## 六、验证记录（2026-11-29）

已实测：

- `bash -n` 通过；`shellcheck -S warning` 无警告
- `fetch_sums` / `dl_verified`：真实下载 v2.0.1 amd64 `.deb`（3.6 MB）与 `SHA256SUMS`，哈希一致
- GitHub API 版本探测返回 `v2.0.1`
- `dpkg-deb -f/-c` 核对包名、版本、架构与文件清单

未实测：

- 目标机上的真实安装 / 升级 / 卸载（会停 daed、改系统，需在快照后执行）

## 七、回滚路径

| 场景 | 操作 |
|---|---|
| 退回 daed | `systemctl disable --now daed-next; systemctl enable --now daed` |
| 恢复配置 | `cp -a /etc/dae/config.dae.orig_bak /etc/dae/config.dae`，或解包 `/root/daes-backup-*.tar.gz` |
| 卸载面板 | 脚本选 5；配置默认保留 |
| 撤销脚本 | 删除 `onekey-daes.sh`（未提交 git，无其它落点） |

## 八、变更记录

**2026-11-29 初版 + 审查修复**

审查发现并修复：

1. 卸载直接删文件绕过 dpkg → 改为 `apt-get remove daed-next`（保留手动清理兜底）
2. SHA256SUMS 缺目标文件时原逻辑「跳过校验」→ 改为拒绝安装
3. 镜像返回错误页时只校验一次就失败 → 改为逐镜像下载并校验，不符换源
4. 只检测 daed 是否运行 → 增加 `is-enabled`，避免重启后被 daed 抢端口
5. 架构只按 `uname -m` → 优先 `dpkg --print-architecture`
6. 同版本重装被 apt 跳过 → 自动加 `--reinstall`
7. 内核路径只认 `/usr/bin/dae` → 兼容 PATH 中的 dae
8. 本地安装缺少 curl → 自动补依赖

回滚：删除 `onekey-daes.sh` 即回到无此脚本状态；上述逻辑均在该文件内，无外部落点。

**2026-11-29 v1.0.0 发布**
- 仓库：https://github.com/guochan2019/onekey-daes（public，默认分支 main）
- 初始提交：`a99f8cd`；tag / release：`v1.0.0`
- release 附带资产 `onekey-daes.sh`（可按版本固定下载）
- 快速安装：
  `bash <(wget -qO- https://raw.githubusercontent.com/guochan2019/onekey-daes/main/onekey-daes.sh)`
- 回滚（仓库为新建，无前值）：`gh release delete v1.0.0 --yes`，再 `git push --delete origin v1.0.0`；如需彻底撤销，删除仓库 `guochan2019/onekey-daes`

**2026-12-04 v1.0.1（跟进上游 v2.0.5）**

上游 v2.0.4（12-01）/ v2.0.5（12-03）变化：
- v2.0.4：OpenClash 导入修复；测速改用 dae 原生 HTTP 探测，失败时由 `daestudio-probe` 进程测入口（自定义配置需首条 `pname(daestudio-probe) -> must_direct`）；升级保留 `/etc/config/dae`；在线安装按官方 SHA-256 校验；液态玻璃主题；订阅下载与解析分离
- v2.0.5：新增 8 个分流预设（TikTok/Telegram/GitHub/海外社交/Apple/微软游戏/国内网盘/BT-PT）；去重、组缺失回退、Geo 标签兼容
- `.deb` 新增 `/usr/share/daestudio/uninstall.sh`（panel/core/purge）
- 配置模型未变：GlobalConfig 仍 19/28，`must_rules`/`include`/`api` 仍不支持

脚本改动：
1. `FALLBACK_VER` `v2.0.1` → `v2.0.5`
2. 兼容性检查新增：缺少 `pname(daestudio-probe) -> must_direct` 时提示
3. 卸载完成提示官方分范围卸载脚本路径
4. 版本号 → `1.0.1`

回滚：
- 整体回到 v1.0.0：`git checkout v1.0.0`（远端 tag 仍在）
- 单项回滚：`FALLBACK_VER` 改回 `v2.0.1`；删除 probe 检查 if 块；删除卸载提示行

**2026-12-06 v1.0.2（跟进上游 v2.0.6）**

上游 v2.0.6（12-04）变化：
- 终端流量统计覆盖公网 IPv6，同 MAC 的 v4/v6 合并统计
- 终端页提示 OpenWrt 软/硬件流量分载
- 「禁止联网」保存后通过 conntrack 清理既有连接
- 终端路由详情：策略组、近期出口、命中占比，最近 30 条连接（需内核日志 info/debug）
- 设备改名/隐藏/批量恢复；按设备指定代理组
- 健康检查显示每轮探测节点次；新增 300s/600s/1800s 快捷周期，低于 120s 提示连接数风险
- 配置模型未变：GlobalConfig 仍 19/28，`must_rules`/`include`/`api` 仍不支持

脚本改动：
1. `FALLBACK_VER` `v2.0.5` → `v2.0.6`
2. 版本号 → `1.0.2`
3. README 基线 SHA 更新为 `52c60ee9…cc29`

回滚：
- 整体回到 v1.0.1：`git checkout v1.0.1`
- 单项回滚：`FALLBACK_VER` 改回 `v2.0.5`

**2026-12-06 v1.0.3（50.2 实机验证后修正）**

实机验证（192.168.50.2，Debian 13，kernel 6.12.118，2 vCPU / 1.9G / 2G 盘）：
- 菜单选 1 安装成功：停用 daed → 下载 v2.0.6 → SHA256 校验通过 → apt 安装 → 面板 HTTP 200
- 面板后台自动补齐运行时：`/usr/bin/dae`（37 MB）、`/usr/share/dae/geoip.dat`、`geosite.dat`；`dae validate` 通过，内核正常起进程
- daed 数据 `/opt/daed/wing.db` 完好，daed 已 disabled；磁盘占用 +72 MB

发现并修正：
1. 停用 daed 后 systemd 状态残留为 `failed` → 增 `systemctl reset-failed daed`，回滚命令同步更新
2. 安装结束立即检查内核/数据会误报「未就绪」（面板仍在后台补齐）→ 新增 `wait_bootstrap`，最多等 180 秒再判定
3. **升级路径被端口检查误挡**：DaeStudio 已安装时 2023 由自身占用，旧逻辑直接报「端口被占用」退出 → 端口占用方若是 `${SVC}` 自身则放行

回滚：
- 整体回到 v1.0.2：`git checkout v1.0.2`
- 单项回滚：删除 `wait_bootstrap` 调用与 `reset-failed` 行

## 目录约定（2026-12-06）

- 项目文件只保存在 `~/onekey-linux/`：`onekey-daes.sh`、`onekey-daes-README.md`
- **不再保留独立克隆目录**（原 `~/onekey-daes` 已删）
- 发布流程：
  - 改文件 → 直接改 `~/onekey-linux/` 下两份
  - 更新仓库文件 → `gh api -X PUT repos/guochan2019/onekey-daes/contents/<path>`（或临时克隆到 scratch，用完即删）
  - 发版 → `gh release create <tag> ~/onekey-linux/onekey-daes.sh`

**2026-12-06 v1.0.4（跟进上游 v2.0.7）**

上游 v2.0.7（12-05）变化：
- 「分流规则 → 远程规则集」：Clash/Mihomo、Surge、Quantumult X 常见规则行与纯域名、IP/CIDR 列表，编译为本地 .dat
- 分流引用 `domain(ext:"daestudio-site.dat:<tag>")`，DNS 引用 `qname(ext:"daestudio-site.dat:<tag>")`
- 规则集支持手动更新与 6h/12h/1d/1w 自动更新；更新时校验本地库、运行中 dae 平滑重载，失败保留上一版
- 被引用的规则集禁止停用/删除；更新失败重试间隔 ≥30 分钟
- 新增 iStoreOS/OpenWrt 离线包（arm64/x86_64 `.run`）与 APK 架构包

脚本改动：
1. `FALLBACK_VER` `v2.0.6` → `v2.0.7`
2. 版本号 → `1.0.4`
3. README 基线 SHA 更新为 `73c0f377…ca46`（v2.0.7 amd64 deb，实测下载校验）
4. 实测确认 .deb 结构未变（`/usr/local/bin/daed-next`、systemd unit、`/usr/share/daestudio/uninstall.sh`、LICENSE）

回滚：
- 整体回到 v1.0.3：`git checkout v1.0.3`
- 单项回滚：`FALLBACK_VER` 改回 `v2.0.6`

**2026-12-06 v1.0.6（新增旧 daed GEO 清理）**

背景：旧 `onekey-daed.sh` 把 GeoIP/GeoSite 装在 `/usr/share/v2ray`，并用软链挂到 `/usr/share/daed`；迁到 DaeStudio 后这两个目录不再被使用（新版 dae 读 `/usr/share/dae`），50.2 上遗留约 27MB。

新增菜单 6「清理旧 daed 遗留的 GeoSite / GeoIP」：

- 目标：`/usr/share/v2ray`（geoip.dat + geosite.dat）、`/usr/share/daed`（软链目录）
- 安全护栏：
  1. `daed` / `mosdns` / `v2ray` / `xray` / `sing-box` 任一在运行 → 中止（可能在共享这份数据）
  2. 当前 `/usr/share/dae` 的 geoip/geosite 不完整 → 中止（避免删完无数据可用）
  3. `/etc/dae`、`/etc/systemd/system`、`/usr/local/bin` 仍有 `/usr/share/v2ray` 引用 → 中止
- 无遗留时直接提示，不报错
- 删除前展示占用大小并要求确认（默认 N）

回滚：删除操作不可回滚；如需保留旧 daed 的 geo 数据，不要执行菜单 6（旧数据可由旧 daed 脚本重新下载）。

**2026-12-08 v1.0.7（切换到下游自维护仓库）**

背景：上游作者不处理外部 PR（3 个 PR 零合并、14 个 issue 零回复），入口测速对手动节点的一刀切限制无法通过上游合并解决。改为自维护下游构建。

变更：

- `REPO`：`skylink9119/DaeStudio` → `guochan2019/daed-next`
- `FALLBACK_VER`：`v2.0.7` → `v2.0.9`
- 安装包命名与 `SHA256SUMS` 校验逻辑不变（`daed-next_<ver>_<arch>.deb`）
- 面板自更新地址由构建时注入：`DefaultUpdateRepo=guochan2019/daed-next`

下游补丁（相对上游 v2.0.9）：

- 手动添加的私网 / CGNAT（Tailscale 100.64/10）节点可参与入口测速；订阅节点仍拒绝，回环 / 链路本地 / 组播始终拒绝
- 私网 / CGNAT 目标不再触发 <2ms 的“疑似透明代理拦截”判定

回滚：
- 整体回到 v1.0.6：`git checkout v1.0.6`
- 单项回滚：`REPO` 改回 `skylink9119/DaeStudio`、`FALLBACK_VER` 改回 `v2.0.7`
- 面板回滚上游：`dpkg -i daed-next_2.0.9_amd64.deb`（上游 release）

**2026-12-08 v1.0.8（后备版本跟上 v2.0.10）**

- `FALLBACK_VER`：`v2.0.9` → `v2.0.10`
- 背景：daed-next 发布 v2.0.10（概览页实时吞吐行上移），GitHub API 不可用时的后备版本需要同步
- 无逻辑改动

回滚：`FALLBACK_VER` 改回 `v2.0.9`，或 `git checkout v1.0.7`。

**2026-12-10 v1.0.9（容器内 bpffs 持久化）**

- 问题：LXC 重启后 `/sys/fs/bpf` 不再是 bpffs（systemd 在容器内跳过该挂载），`dae` 启动报 `bpf pin root /sys/fs/bpf is not a bpffs mount`
- 修复：`check_kernel` 检测到容器环境时，挂载 `/sys/fs/bpf` 后写入 `/etc/fstab`（已有条目则跳过），保证下次重启自动挂载
- 非容器（KVM/物理机）不写 fstab，仍由 systemd 启动时自动挂载
- 实测 50.5 LXC：手工 `mount -a` 可挂载，但重启后仍失败（原因见 v1.0.10）；50.2 KVM：`bpf on /sys/fs/bpf type bpf ... mode=700`，不受影响

回滚：`git checkout v1.0.8`，或删除脚本写入的 `/etc/fstab` 中 `bpffs /sys/fs/bpf bpf defaults,nofail 0 0` 一行（容器重启后需手动挂载）。

**2026-12-10 v1.0.10（改用 bpffs.service，修正 v1.0.9 的 fstab 方案）**

- 问题：v1.0.9 写入 `/etc/fstab` 无效。systemd 拒绝为 API 文件系统创建挂载单元，启动日志：
  `Cannot create mount unit for API file system '/sys/fs/bpf'. Refusing.`
  同时 `systemd-remount-fs` 报 `/sys/fs/bpf: mount point not mounted or bad option`
- 修复：容器内改为创建并启用 `/etc/systemd/system/bpffs.service`（oneshot，`Before=dae.service`），启动时执行 `mountpoint -q /sys/fs/bpf || mount -t bpf bpffs /sys/fs/bpf`
- 同时删除 v1.0.9 写入的 `/etc/fstab` 条目，避免每次启动报错
- 实测 50.5 LXC：停服务 + `umount /sys/fs/bpf` 后 `systemctl start bpffs.service` 能重新挂载为 `bpf_fs`，`dae` 启动、DNS 正常

回滚：`git checkout v1.0.9`；或删除 `/etc/systemd/system/bpffs.service` 并 `systemctl disable bpffs.service`（重启后需手动挂载）。

**2026-12-10 v1.0.11（配置目录迁到 /opt/daes，提交 144eb54）**

- 目标：配置、state、快照统一落在 `/opt/daes`，备份单个目录即可
- 做法：把真实的 `/etc/dae` 移到 `/opt/daes`，再建符号链接 `/etc/dae -> /opt/daes`；daed-next 内部硬编码的 `/etc/dae`（`.skip-core-bootstrap`、`configPath` 判断）继续有效，不修改上游代码和 systemd 单元
- 安装/升级/菜单 3 开始时调用 `ensure_storage`：
  - `/etc/dae` 已是正确符号链接 → 跳过
  - `/etc/dae` 是真实目录且 `/opt/daes` 不存在 → 停服务、迁移、建链接
  - 两边都非空 → 报错并要求手动合并，避免覆盖配置
- 备份改为 `tar -C /opt daes`，备份文件仍放 `/root/daes-backup-*.tar.gz`
- 卸载提示改为 `/opt/daes/daed-next`、`/opt/daes/config.dae`
- 实测 50.2：迁移后面板仍写 `/opt/daes/config.dae`，`dae` 正常启动，百度/Google 200

回滚：停 `daed-next dae`，`rm /etc/dae`，`mv /opt/daes /etc/dae`，再启动；或 `git checkout v1.0.10`。

**2026-12-10 v1.0.12（dae 开机自启，提交 57bbdd2）**

- 问题：脚本只 `systemctl enable daed-next`，没有 enable `dae`。面板重启或系统重启后，daed-next 起来但 dae 仍是 `inactive (dead)`；面板 200、`stats.running=false`，Google 等代理流量失败，直连仍正常。
- 修复：安装/升级完成后调用 `enable_dae_core`：
  - `systemctl enable dae`
  - 若 dae 未运行则 `systemctl start dae`
  - 启动失败打印 `journalctl -u dae` 提示，不中断安装
- 覆盖路径：在线 .deb 安装、本地 .deb / 二进制安装
- 验证：`bash -n` / `shellcheck -S warning` 通过；56 实机已验证：v1.0.12 安装后 `dae`/`daed-next` 均 `enabled+active`，`stats.running=true`，Google 204、GitHub 200，升级只补 enable 未重启已有 dae
- 回滚：`git checkout v1.0.11`

**2026-12-12 v1.0.13（终端设备日志链路，跟进 daed-next v2.0.11）**

- 背景：LXC/PVE 内核没有 `/proc/net/nf_conntrack`；daed-next 的客户端路由只读 dae 的 `--logfile`，而 systemd 安装分支的 dae 单元没有该参数，`info` 级别也不输出逐连接 `<->` 行，导致「终端设备」默认「仅看经由本机」为空。
- `FALLBACK_VER`：`v2.0.10` → `v2.0.11`；`SCRIPT_VER`：`1.0.12` → `1.0.13`。
- `ensure_dae_logfile()`：在 `/etc/systemd/system/dae.service.d/daed-logfile.conf` 写 drop-in，给 dae 增加：
  `/var/log/dae/dae.log`、`--logfile-maxsize 30`、`--logfile-maxbackups 3`。
  已有 `--logfile` 时跳过；参数名必须是 `--logfile-maxbackups`，写成 `--logfile-maxbacks` 会让 dae 以 unknown flag 反复启动失败。
- `ensure_client_telemetry()`：在 `wait_bootstrap` 完成后调用；无 conntrack 时用面板 API `POST /api/v1/state` 的 `apply:false` 保存 `logLevel=debug`，再单独 `systemctl restart dae`。不用 `apply:true`（会等待 dae 重载，实测超时并回滚），也不在 `enable_dae_core` 里提前调用（此时内核/配置未就绪，返回 422）。
- 卸载时清理 `/etc/systemd/system/dae.service.d/daed-logfile.conf`。
- 验证：`bash -n` 通过；CT 105 全新建/升级安装、drop-in 缺失/参数错误、重启失败回滚均通过；50.3/56.3/58.3 三台均已用 v1.0.13 在线升级到 daed-next v2.0.11：50.3 `telemetry=active, routed=7`、56.3 `telemetry=active, routed=1`；58.3 升级成功但 `routed=0`（当前无 LAN 客户端流量，`waiting` 属正常）
- 回滚：整体 `git checkout v1.0.12`；单项回滚：`FALLBACK_VER` 改回 `v2.0.10`，删除 `ensure_dae_logfile`/`ensure_client_telemetry` 及其调用，卸载项删除 drop-in 清理；主机侧删除 `/etc/systemd/system/dae.service.d/daed-logfile.conf` 并 `systemctl daemon-reload`，需要时把面板日志级别改回 `info`。

**2026-12-12 v1.0.14（daed-next v2.0.12：每设备统计）**

- `FALLBACK_VER`：`v2.0.11` → `v2.0.12`；`SCRIPT_VER`：`1.0.13` → `1.0.14`。
- `ensure_client_telemetry()` 不再在 `logLevel` 已是 `debug` 时提前退出，而是始终用 `apply:false` POST 当前 state。这样 daed-next v2.0.12 会重新渲染 `config.dae`，写入：
  ```dae
  api {
      enabled: true
      listen: '127.0.0.1:9527'
      allow_anonymous_loopback: true
  }
  ```
- 仍随后单独 `systemctl restart dae`，不等待 panel 的 `apply:true` 重载。
- 这解决旧配置已经存在、`logLevel` 已经是 `debug` 时升级到 v2.0.12 不会生成 native API block 的问题。
- 验证：`bash -n`；CT 105 安装 v2.0.12 后 state POST 生成 API block，`127.0.0.1:9527` 监听成功；daed-next 单测覆盖 native API 解析与聚合。
- 回滚：整体 `git checkout v1.0.13`；单项回滚：`FALLBACK_VER` 改回 `v2.0.11`，恢复 `ensure_client_telemetry()` 的 debug 早退分支；主机侧不需要单独删除 API block，daed-next 的旧渲染器不会生成它，但保留也无副作用。

**2026-12-12 v1.0.15（daed-next v2.0.13：速率修复）**

- `FALLBACK_VER`：`v2.0.12` → `v2.0.13`；`SCRIPT_VER`：`1.0.14` → `1.0.15`。
- 仅跟进 daed-next 的速率计算修复：v2.0.12 读取 native API 的 `*_bytes_per_second`，但 dae 当前 `/api/v1/connections` 并不填这两个字段，导致 `uploadBps/downloadBps` 恒为 0；v2.0.13 改为用相邻两次采样的字节差 / 时间差计算。
- 首次观察到某条 flow 时速率保持 0（避免把连接生命周期总量误报成瞬时速率），第二次采样开始出速率。
- 验证：`bash -n`；daed-next 单测覆盖增量与速率；50.3 升级后 `activeConns`、`totalUpload`、`totalDownload` 有值，活跃下载时 `uploadBps/downloadBps` 非 0。
- 回滚：整体 `git checkout v1.0.14`；单项回滚：`FALLBACK_VER` 改回 `v2.0.12`，主机重装 v2.0.12 即可恢复旧统计行为（速率可能恒 0）。

**2026-12-12 v1.0.16（提示修正）**

- `SCRIPT_VER`：`1.0.15` → `1.0.16`；`FALLBACK_VER` 保持 `v2.0.13`。
- `check_config_compat()` 不再对 `api { }` 发出“DaeStudio 不识别、导入后会丢失”的警告：该块由 daed-next v2.0.12+ 渲染器自动生成并管理，属于正常配置。
- 验证：`bash -n`；50.3 升级 v2.0.13 后不再出现该 WARN，`activeConns`/累计流量正常，活跃流出现非零 bps。
- 回滚：`git checkout v1.0.15`。

**2026-12-12 v1.0.17（daed-next v2.0.14：固定 IP 排序）**

- `FALLBACK_VER`：`v2.0.13` → `v2.0.14`；`SCRIPT_VER`：`1.0.16` → `1.0.17`。
- 跟进「终端设备」固定按 IP 地址升序排列；移除按下载速率/活跃连接排序的下拉框，避免实时数据刷新时表格行随数值跳动。
- 验证：`node --test tests/clients.test.mjs` 8/8；`go test ./...` 全绿。
- 回滚：`git checkout v1.0.16`。

**2026-12-12 v1.0.18（daed-next v2.0.15：最近连接时间）**

- `FALLBACK_VER`：`v2.0.14` → `v2.0.15`；`SCRIPT_VER`：`1.0.17` → `1.0.18`。
- 根因：dae 服务参数带 `--disable-timestamp`，文件日志行没有时间；daed-next 的 `parseClientLine` 因此拿不到 `time`，面板「最近连接」显示 `—`。
- `ensure_dae_logfile()` 现在会检测已有 drop-in 中的 `--disable-timestamp`，重写为标准 ExecStart（保留 `--logfile` / 轮转参数，去掉 `--disable-timestamp`），再重启 dae。
- daed-next 新建 unit 的 `--disable-timestamp` 同步移除；新日志行格式为 `[YYYY-MM-DD HH:MM:SS] DEBUG ...`，现有解析器可直接取时间。
- 验证：CT 105 实测去掉 drop-in 参数后日志出现 `[2026-12-12 03:13:04]`；`[2026-12-04 15:00:07] DEBUG` 的解析测试通过。
- 回滚：`git checkout v1.0.17`；主机恢复旧 drop-in 的 `--disable-timestamp` 并重启 dae，时间列会再次为空。

**2026-12-12 v1.0.19（修复时间戳迁移的重复重启）**

- `SCRIPT_VER`：`1.0.18` → `1.0.19`；`FALLBACK_VER` 保持 `v2.0.15`。
- `ensure_dae_logfile()` 改用 `systemctl show dae -p ExecStart --value` 判断**生效的** ExecStart，而不是 `systemctl cat`。
- 原因：主 unit 可能仍保留 `--disable-timestamp`，旧 drop-in 已覆盖它；`systemctl cat` 会同时显示主 unit，导致每次运行都误判并重写 drop-in/重启 dae。
- 验证：CT 105 `systemctl cat` 仍显示主 unit 的 `--disable-timestamp`，但 `systemctl show` 的生效命令无该参数；新逻辑不会重复触发重启。
- 回滚：`git checkout v1.0.18`。
