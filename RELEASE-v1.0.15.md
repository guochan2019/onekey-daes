# onekey-daes v1.0.15

## 变更

跟进 daed-next **v2.0.13**：

- `FALLBACK_VER`：`v2.0.12` → `v2.0.13`
- `SCRIPT_VER`：`1.0.14` → `1.0.15`

## 修复内容

v2.0.12 直接读取 dae `/api/v1/connections` 的：

```text
upload_bytes_per_second
download_bytes_per_second
```

但 dae v2.1.3 的该接口当前不填这两个字段，导致：

```text
activeConns / totalUpload / totalDownload 有值
uploadBps / downloadBps 恒为 0
```

v2.0.13 改为用相邻两次采样的字节差 / 时间差计算每设备速率：

```text
rate = (current_bytes - previous_bytes) / elapsed_seconds
```

首次观察到某条 flow 时速率保持 0，避免把连接生命周期总量误报为瞬时速率。

## 验证

- `go test -count=1 ./...` 通过
- 50.3 上 `activeConns`、`totalUpload`、`totalDownload` 已验证有值
- 活跃下载时 `uploadBps/downloadBps` 应有非 0 值
- `bash -n onekey-daes.sh` 通过

## 安装

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/latest/download/onekey-daes.sh?v=$(date +%s)")
```

## 回滚

```bash
git checkout v1.0.14
```

或：

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/download/v1.0.14/onekey-daes.sh?v=$(date +%s)")
```
