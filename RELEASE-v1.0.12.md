# onekey-daes v1.0.12

## 修复

安装/升级后只启用 `daed-next`、没有启用 `dae`，导致：

- 面板重启或系统重启后，`daed-next` 正常，但 `dae` 仍为 `inactive (dead)`
- 面板 200、`stats.running=false`
- Google 等代理流量失败，百度/GitHub 直连仍正常

## 变更

新增 `enable_dae_core`，安装/升级完成后执行：

```bash
systemctl enable dae
# 若 dae 未运行
systemctl start dae
```

启动失败只打印 `journalctl -u dae` 提示，不中断安装。

覆盖在线 `.deb` 安装和本地 `.deb / 二进制` 安装。

## 验证

- `bash -n` 通过
- `shellcheck -S warning` 无告警
- 模拟 dae 未运行：执行 enable + start
- 模拟 dae 已运行：只执行 enable，不重复启动
- 56 实机：手动 `start dae` + `enable dae` 后，`stats.running=true`，Google/GitHub 均通过

## 安装

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/latest/download/onekey-daes.sh?v=$(date +%s)")
```

## 回滚

```bash
git checkout v1.0.11
```

或使用上一版脚本：

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/download/v1.0.11/onekey-daes.sh?v=$(date +%s)")
```
