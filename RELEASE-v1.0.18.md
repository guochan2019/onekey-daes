# onekey-daes v1.0.18

## 变更

跟进 daed-next **v2.0.15**：

- `FALLBACK_VER`：`v2.0.14` → `v2.0.15`
- `SCRIPT_VER`：`1.0.17` → `1.0.18`

## 修复

「终端设备 → IP → 查看路由 → 最近连接」时间列一直为空。

根因：

- dae 服务的 ExecStart/drop-in 带 `--disable-timestamp`
- `dae.log` 行没有时间
- daed-next 的 `parseClientLine` 无法提取 `time`
- 前端只能显示 `—`

处理：

- 新安装的 dae unit 不再带 `--disable-timestamp`
- `ensure_dae_logfile()` 会检测已有 onekey drop-in 中的 `--disable-timestamp`，重写为标准 ExecStart：
  - 保留 `--logfile`
  - 保留 `--logfile-maxsize 30`
  - 保留 `--logfile-maxbackups 3`
  - 去掉 `--disable-timestamp`
- 重写后重启 dae。

日志行会变成：

```text
[2026-12-12 03:13:04] DEBUG 192.168.50.100:... <-> ... outbound=tokyo
```

daed-next 现有解析器即可填入最近连接时间。

## 验证

- CT 105 实测去掉 drop-in 参数后，新日志行带 `[YYYY-MM-DD HH:MM:SS]`
- 现有 `TestClientRouteLog` 已覆盖带时间戳日志行
- 50.3 稳定性：连续 60 次 `/api/v1/clients` 请求，0 错误，延迟 4.17–8.27ms
- `bash -n`、`go test ./...`、`node --test tests/clients.test.mjs` 均通过

## 安装

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/latest/download/onekey-daes.sh?v=$(date +%s)")
```

## 回滚

```bash
git checkout v1.0.17
```

主机侧恢复旧 drop-in 的 `--disable-timestamp` 并重启 dae；时间列会重新为空。
