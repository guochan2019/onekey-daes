# onekey-daes

一个用于 Debian / PVE LXC 的 **DaeStudio（daed-next）一键安装、升级、状态检查与卸载脚本**。

- 面板项目：[guochan2019/daed-next](https://github.com/guochan2019/daed-next)
- 脚本版本：`1.0.19`
- 目标：在旁路网关 / LXC 环境中安装 `dae` 内核与 DaeStudio 面板，并处理常见兼容性问题。

## 快速开始

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/latest/download/onekey-daes.sh?v=$(date +%s)")
```

网络可直接访问 GitHub 时也可以：

```bash
bash <(wget -qO- https://github.com/guochan2019/onekey-daes/releases/latest/download/onekey-daes.sh)
```

需要 root 权限；内核需支持 eBPF / BTF。

## 功能

| 选项 | 功能 |
|---|---|
| 1 | 在线安装 / 升级 DaeStudio（下载 `.deb` 并校验 SHA256） |
| 2 | 本地 `.deb` 或裸二进制安装 |
| 3 | 补齐 dae 内核与 GeoIP / GeoSite 数据 |
| 4 | 查看状态 / 兼容性检查 |
| 5 | 卸载 |
| 6 | 清理旧 daed 遗留的 GeoSite / GeoIP |

安装脚本会处理：

- `dae` 与 `daed-next` 的服务启用与启动
- LXC 容器内 `/sys/fs/bpf` 的持久化
- dae 文件日志、debug 连接日志与终端统计
- 配置目录 `/opt/daes` 与 `/etc/dae` 符号链接
- systemd drop-in 的迁移与回滚提示

## 目录

```text
/opt/daes/                 # 配置与面板数据
/etc/dae -> /opt/daes      # 兼容路径
/usr/local/bin/daed-next   # 面板二进制
/usr/bin/dae               # 内核
```

## 相关项目

- 面板 / 下游构建：[guochan2019/daed-next](https://github.com/guochan2019/daed-next)
- 上游面板：[skylink9119/DaeStudio](https://github.com/skylink9119/DaeStudio)
- 内核：[daeuniverse/dae](https://github.com/daeuniverse/dae)

## 说明

项目变更记录、实测基线与内部排查记录保存在维护者的项目记忆文件中，不放在公开仓库。
