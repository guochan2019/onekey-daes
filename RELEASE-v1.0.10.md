# onekey-daes v1.0.10

## 修复

修正 v1.0.9 的 bpffs 持久化方案。

- v1.0.9 写入 `/etc/fstab` 无效：systemd 拒绝为 API 文件系统创建挂载单元
  `Cannot create mount unit for API file system '/sys/fs/bpf'. Refusing.`
  启动时还会报 `systemd-remount-fs: /sys/fs/bpf: mount point not mounted or bad option`
- v1.0.10 改为创建并启用 `/etc/systemd/system/bpffs.service`（oneshot，`Before=dae.service`），启动时执行
  `mountpoint -q /sys/fs/bpf || mount -t bpf bpffs /sys/fs/bpf`
- 同时删除 v1.0.9 写入的 fstab 条目，避免每次启动报错
- 非容器环境不创建该服务，仍由 systemd 自动挂载

## 版本

- `SCRIPT_VER`: 1.0.10
- `FALLBACK_VER`: v2.0.10（不变）

## 安装

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/latest/download/onekey-daes.sh?v=$(date +%s)")
```

## 回滚

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/download/v1.0.9/onekey-daes.sh?v=$(date +%s)")
```

或删除 `/etc/systemd/system/bpffs.service` 并 `systemctl disable --now bpffs.service`。
