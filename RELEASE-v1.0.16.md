# onekey-daes v1.0.16

## 变更

- `SCRIPT_VER`：`1.0.15` → `1.0.16`
- `FALLBACK_VER`：保持 `v2.0.13`

## 修正

去掉升级前对 `config.dae` 中 `api { }` 的错误兼容性警告：

```text
[WARN] config.dae 使用了 api { }：DaeStudio 不识别该块，导入后会丢失
```

该 block 由 daed-next v2.0.12+ 渲染器自动生成，用于终端设备 native API 统计，属于正常配置，不需要提示。

## 验证

- `bash -n` 通过
- 50.3 升级 v2.0.13 后不再出现该 WARN
- `activeConns`、累计上传/下载正常；活跃流出现非零 bps

## 安装

```bash
bash <(wget -qO- "https://gh-proxy.com/https://github.com/guochan2019/onekey-daes/releases/latest/download/onekey-daes.sh?v=$(date +%s)")
```

## 回滚

```bash
git checkout v1.0.15
```
