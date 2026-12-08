## v1.0.7 — 安装源切换到下游自维护仓库

上游 DaeStudio 不处理外部贡献（3 个 PR 零合并、14 个 issue 零回复），入口测速对手动节点的一刀切限制无法通过上游合并解决。本版起改为从下游构建仓库安装。

### 变更

- `REPO`：`skylink9119/DaeStudio` → `guochan2019/daed-next`
- `FALLBACK_VER`：`v2.0.7` → `v2.0.9`
- 安装包命名与 `SHA256SUMS` 校验逻辑不变：`daed-next_<ver>_<arch>.deb`
- 面板自更新地址由构建时注入：`DefaultUpdateRepo=guochan2019/daed-next`

下游补丁（相对上游 v2.0.9）：

- 手动添加的私网 / CGNAT（Tailscale `100.64/10`）节点可参与入口测速；订阅节点仍拒绝，回环 / 链路本地 / 组播始终拒绝
- 私网 / CGNAT 目标不再触发 `<2ms` 的“疑似透明代理拦截”判定

### 实测（50.2，Debian 13）

- v2.0.7 → v2.0.9 升级成功，`dae` 与 `daed-next` 均 active，配置与探测直连规则保留
- Tailscale 手动节点 `100.98.74.89:23217` 测速：`status=ok, latencyMs=110, alive=true`
- 同一节点此前返回 `禁止探测内网或保留地址`

### 安装

```bash
bash <(wget -qO- https://github.com/guochan2019/onekey-daes/releases/latest/download/onekey-daes.sh)
```

### 回滚

- 脚本回滚：`git checkout v1.0.6`
- 单项回滚：`REPO` 改回 `skylink9119/DaeStudio`、`FALLBACK_VER` 改回 `v2.0.7`
- 面板回滚上游 v2.0.9：重新安装上游 release 的 deb
