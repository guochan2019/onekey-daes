# onekey-daes v1.0.9

## 修复

- **容器内 bpffs 持久化**：LXC 重启后 `/sys/fs/bpf` 不再是 bpffs，`dae` 启动报
  `bpf pin root /sys/fs/bpf is not a bpffs mount` 并失败。
- 脚本在容器环境（`systemd-detect-virt --container`）会：
  1. 当前未挂载时执行 `mount -t bpf bpf /sys/fs/bpf`
  2. 若 `/etc/fstab` 无条目，追加 `bpffs /sys/fs/bpf bpf defaults,nofail 0 0`
- KVM / 物理机不写 fstab，仍由 systemd 启动时自动挂载。

## 版本

- `SCRIPT_VER`: 1.0.9
- `FALLBACK_VER`: v2.0.10（不变）

## 安装

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/latest/download/onekey-daes.sh?v=$(date +%s)")
```

## 回滚

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/download/v1.0.8/onekey-daes.sh?v=$(date +%s)")
```

或删除 `/etc/fstab` 中 `bpffs /sys/fs/bpf bpf defaults,nofail 0 0` 一行。
