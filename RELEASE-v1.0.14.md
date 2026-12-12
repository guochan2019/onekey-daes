# onekey-daes v1.0.14

## 变更

跟进 daed-next **v2.0.12**：

- `FALLBACK_VER`：`v2.0.11` → `v2.0.12`
- `SCRIPT_VER`：`1.0.13` → `1.0.14`
- `ensure_client_telemetry()` 不再在 `logLevel` 已是 `debug` 时提前退出，而是始终用 `apply:false` POST 当前 state。

这样 daed-next v2.0.12 会重新渲染 `config.dae`，写入本机 native API：

```dae
api {
    enabled: true
    listen: '127.0.0.1:9527'
    allow_anonymous_loopback: true
}
```

随后仍单独 `systemctl restart dae`，不等待面板的 `apply:true` 重载。

## 为什么必须改

如果沿用 v1.0.13 的早退逻辑：

```text
50.3 当前 logLevel 已经是 debug
→ ensure_client_telemetry() 直接 return
→ 不会 POST state
→ 旧 config.dae 没有 api block
→ daed-next v2.0.12 的 native API 统计不可用
```

## 验证

- `bash -n` 通过
- CT 105 安装 daed-next v2.0.12 后，`apply:false` POST state 生成 `api` block
- `127.0.0.1:9527` 监听成功
- daed-next 单测覆盖 `/api/v1/connections` 解析、按客户端聚合、字节/速率

## 安装

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/latest/download/onekey-daes.sh?v=$(date +%s)")
```

## 回滚

```bash
git checkout v1.0.13
```

或使用上一版脚本：

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/download/v1.0.13/onekey-daes.sh?v=$(date +%s)")
```

单项回滚：

- `FALLBACK_VER` 改回 `v2.0.11`
- 恢复 `ensure_client_telemetry()` 的 debug 早退分支
