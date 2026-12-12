# onekey-daes v1.0.13

## 修复

LXC/PVE 内核没有 `/proc/net/nf_conntrack`；daed-next 的「终端设备」默认「仅看经由本机」需要 dae 的逐连接 `<->` 日志。systemd 安装分支的 dae 单元没有 `--logfile`，且 `info` 级别不会输出逐连接行，导致页面默认空白。

## 变更

- `FALLBACK_VER`：`v2.0.10` → `v2.0.11`
- `SCRIPT_VER`：`1.0.12` → `1.0.13`
- 新增 `ensure_dae_logfile()`：幂等写 `/etc/systemd/system/dae.service.d/daed-logfile.conf`，给 dae 增加：
  ```text
  --logfile /var/log/dae/dae.log
  --logfile-maxsize 30
  --logfile-maxbackups 3
  ```
- 新增 `ensure_client_telemetry()`：在 `wait_bootstrap` 完成后，无 conntrack 时用面板 API `POST /api/v1/state` 的 `apply:false` 保存 `logLevel=debug`，再单独 `systemctl restart dae`
- 安装/升级和菜单 3 均覆盖
- 卸载时清理 drop-in

## 验证

- `bash -n` 通过
- CT 105 全新建/升级安装通过
- drop-in 缺失、参数错误、dae 重启失败回滚均通过
- 50.3 原地热修：`routeTelemetry=active`，默认「仅看经由本机」显示 5 台有真实流量的设备；`dae`/`daed-next` active，`NRestarts=0`

## 安装

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/latest/download/onekey-daes.sh?v=$(date +%s)")
```

## 回滚

整体：

```bash
git checkout v1.0.12
```

或：

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/download/v1.0.12/onekey-daes.sh?v=$(date +%s)")
```

单项：

- `FALLBACK_VER` 改回 `v2.0.10`
- 删除 `ensure_dae_logfile` / `ensure_client_telemetry` 及其调用
- 删除卸载项中的 drop-in 清理
- 主机侧删除 `/etc/systemd/system/dae.service.d/daed-logfile.conf`，`systemctl daemon-reload`
- 需要时把面板日志级别改回 `info`
