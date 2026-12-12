# onekey-daes v1.0.17

## 变更

跟进 daed-next **v2.0.14**：

- `FALLBACK_VER`：`v2.0.13` → `v2.0.14`
- `SCRIPT_VER`：`1.0.16` → `1.0.17`

## 修复

「终端设备」表格固定按 IP 地址升序排列。

移除原先按以下字段排序的下拉框：

- 下载速率
- 活跃连接

这样实时速率/连接数刷新时，表格行不会再跟着数值跳动。

## 验证

- `go test -count=1 ./...` 通过
- `node --test tests/clients.test.mjs` 8/8
- `bash -n onekey-daes.sh` 通过

## 安装

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/latest/download/onekey-daes.sh?v=$(date +%s)")
```

## 回滚

```bash
git checkout v1.0.16
```
