# onekey-daes v1.0.11

## 变更

配置目录统一迁移到 `/opt/daes`，方便单目录备份。

- 把真实的 `/etc/dae` 迁移到 `/opt/daes`，再建立 `/etc/dae -> /opt/daes` 符号链接
- 保留 daed-next 内部硬编码的 `/etc/dae` 路径（`.skip-core-bootstrap`、`configPath` 判断），不改上游代码和 systemd 单元
- 安装/升级/菜单 3 开始时自动执行迁移：
  - 已是正确符号链接 → 跳过
  - `/etc/dae` 真实目录且 `/opt/daes` 不存在 → 停服务、迁移、建链接
  - 两边都非空 → 报错，要求手动合并，避免覆盖配置
- 备份改为 `tar -C /opt daes`，备份文件仍放 `/root/daes-backup-*.tar.gz`
- 状态、汇总、卸载提示同步显示 `/opt/daes`

## 目录

```text
/opt/daes/
├── config.dae
├── config.dae.orig_bak
└── daed-next/
    └── state.json + snapshots
```

## 版本

- `SCRIPT_VER`: 1.0.11
- `FALLBACK_VER`: v2.0.10（不变）

## 安装

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/latest/download/onekey-daes.sh?v=$(date +%s)")
```

## 备份

```bash
tar -czf /root/daes-backup-$(date +%Y%m%d_%H%M%S).tar.gz -C /opt daes
```

## 回滚

停服务后：

```bash
systemctl stop daed-next dae
rm /etc/dae
mv /opt/daes /etc/dae
systemctl start daed-next
```

或使用上一版脚本：

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/download/v1.0.10/onekey-daes.sh?v=$(date +%s)")
```
