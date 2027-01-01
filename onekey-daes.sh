#!/bin/bash
# 误用 sh/dash 调用时给出明确提示（trap ERR 等为 bash 特性）
if [ -z "${BASH_VERSION:-}" ]; then
  echo "[ERROR] 该脚本需要 bash 运行，请改用: bash <(wget -qO- <脚本URL>)" >&2
  exit 1
fi
cd /tmp
# ============================================================
# onekey-daes — DaeStudio (daed-next) 一键安装/升级/卸载脚本
# 适用环境: Debian 12/13 (VM / LXC)
# 功能: 安装 DaeStudio —— daed 归档后的 dae Web 管理面板
# 项目: https://github.com/guochan2019/daed-next （DaeStudio 下游构建）
# 注意: 与 daed 默认端口相同(:2023)，安装前需停用 daed
# ============================================================
set -e

trap 'echo -e "\033[0;31m[ERROR] 脚本执行失败，请检查:\033[0m
  - 网络连接（能否访问 github.com / gh-proxy.com）
  - 是否以 root 运行
  - 磁盘空间是否充足" >&2' ERR

# ---------- 配置 ----------
SCRIPT_VER="1.0.26"
REPO="guochan2019/daed-next"
FALLBACK_VER="v2.3.0"          # GitHub API 不可用时的后备版本
BIN="/usr/local/bin/daed-next"
DATA_DIR="/etc/dae/daed-next"
CONF="/etc/dae/config.dae"
CORE="/usr/bin/dae"
SVC="daed-next"
PORT="2023"
BACKUP_DIR="/root"
STORAGE_DIR="/opt/daes"
GEO_DIR="/usr/share/dae"
LEGACY_GEO="/usr/share/v2ray"        # 旧 onekey-daed 安装的 GeoIP/GeoSite
LEGACY_ASSET="/usr/share/daed"       # 旧 daed 的软链目录

export DEBIAN_FRONTEND=noninteractive

# ---------- 彩色输出 ----------
GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
info()  { echo -e "${GREEN}[INFO]${NC} $1"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }
err()   { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# ---------- GitHub 下载带镜像 fallback ----------
# $1 = 完整 URL，$2 = 输出文件
dl_gh() {
  for p in "https://gh-proxy.com/" "https://ghfast.top/" ""; do
    if wget -q --timeout=30 -O "$2" "${p}$1"; then
      return 0
    fi
  done
  return 1
}

# ---------- 下载并校验 SHA256（镜像逐个尝试，校验不符自动换源） ----------
# $1=URL  $2=输出文件  $3=SHA256SUMS 文件  $4=文件名
dl_verified() {
  local url="$1" out="$2" sums="$3" name="$4" p expected actual
  for p in "https://gh-proxy.com/" "https://ghfast.top/" ""; do
    rm -f "$out"
    if wget -q --timeout=30 -O "$out" "${p}${url}"; then
      expected=$(awk -v n="$name" '$2 == n {print $1}' "$sums" 2>/dev/null)
      [ -n "$expected" ] || return 2
      actual=$(sha256sum "$out" | awk '{print $1}')
      [ "$expected" = "$actual" ] && return 0
      warn "  镜像内容校验不符，换下一个源: ${p:-官方}"
    fi
  done
  return 1
}

# ---------- 下载 SHA256SUMS 并确认包含目标文件 ----------
fetch_sums() {
  local url="$1" out="$2" name="$3" p
  for p in "https://gh-proxy.com/" "https://ghfast.top/" ""; do
    rm -f "$out"
    if wget -q --timeout=30 -O "$out" "${p}${url}" \
       && awk -v n="$name" '$2 == n {found=1} END {exit !found}' "$out"; then
      return 0
    fi
  done
  return 1
}

# ---------- 检测 root ----------
if [ "$(id -u)" -ne 0 ]; then
  err "请以 root 用户运行 (当前非 root)"
fi

# ---------- 检测架构 ----------
detect_arch() {
  case "$(uname -m)" in
    x86_64|amd64)   echo "amd64" ;;
    aarch64|arm64)  echo "arm64" ;;
    i386|i686)      echo "i386"  ;;
    *)              echo ""      ;;
  esac
}

# ---------- 获取当前面板版本 ----------
get_current_ver() {
  if [ ! -x "$BIN" ]; then
    echo ""
    return
  fi
  "$BIN" --version 2>/dev/null | awk '{print $3}' | head -1 || echo ""
}

# ---------- dae 内核探测（/usr/bin 或 PATH） ----------
core_present() {
  [ -x "$CORE" ] || command -v dae >/dev/null 2>&1
}

core_version() {
  if [ -x "$CORE" ]; then
    "$CORE" --version 2>/dev/null | head -1
  elif command -v dae >/dev/null 2>&1; then
    dae --version 2>/dev/null | head -1
  else
    echo ""
  fi
}

# ---------- 获取最新版本 tag ----------
fetch_latest_tag() {
  curl -s --connect-timeout 7 --max-time 20 \
    "https://api.github.com/repos/${REPO}/releases/latest" \
    | grep -o '"tag_name": *"[^"]*"' | head -1 | grep -o '"[^"]*"$' | tr -d '"' 2>/dev/null || echo ""
}

# ---------- 内核 / eBPF 预检 ----------
check_kernel() {
  local major minor
  major=$(uname -r | cut -d. -f1)
  minor=$(uname -r | cut -d. -f2)
  if [ "$major" -lt 5 ] || { [ "$major" -eq 5 ] && [ "$minor" -lt 17 ]; }; then
    err "内核版本过低 ($(uname -r))，dae 需要 Linux 5.17+"
  fi

  if [ ! -e /sys/kernel/btf/vmlinux ]; then
    warn "未找到 /sys/kernel/btf/vmlinux（内核可能缺少 CONFIG_DEBUG_INFO_BTF）"
    warn "  dae 启动可能失败；LXC 场景请确认宿主机内核已启用 BTF"
  else
    info "  ✓ 内核 BTF 正常"
  fi

  local in_container=0
  if systemd-detect-virt --container --quiet 2>/dev/null; then
    in_container=1
  fi

  if ! mountpoint -q /sys/fs/bpf 2>/dev/null; then
    warn "/sys/fs/bpf 未挂载，尝试挂载..."
    mkdir -p /sys/fs/bpf
    if mount -t bpf bpf /sys/fs/bpf 2>/dev/null; then
      info "  ✓ /sys/fs/bpf 已挂载"
    else
      warn "  挂载失败；LXC 需确认容器有挂载 bpffs 的权限"
    fi
  fi

  # 容器内 systemd 不会自动挂载 bpffs；fstab 条目会被 systemd 以 API 文件系统拒绝，
  # 改用 oneshot service 在 dae 启动前挂载。
  if [ "$in_container" -eq 1 ]; then
    sed -i '\|^bpffs /sys/fs/bpf |d' /etc/fstab 2>/dev/null || true
    cat > /etc/systemd/system/bpffs.service <<'BPFFS_EOF'
[Unit]
Description=Mount bpffs for dae
After=local-fs.target
Before=dae.service

[Service]
Type=oneshot
ExecStart=/bin/sh -c "mountpoint -q /sys/fs/bpf || mount -t bpf bpffs /sys/fs/bpf"
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
BPFFS_EOF
    systemctl daemon-reload
    if systemctl enable --now bpffs.service >/dev/null 2>&1; then
      info "  ✓ bpffs.service 已启用（容器重启后自动挂载）"
    else
      warn "  bpffs.service 启用失败，重启后需手动挂载 /sys/fs/bpf"
    fi
  fi

  if [ -f /proc/sys/net/ipv4/ip_forward ] && [ "$(cat /proc/sys/net/ipv4/ip_forward)" != "1" ]; then
    warn "net.ipv4.ip_forward 当前为 0；dae 的 auto_config_kernel_parameter 会自动开启"
  fi
}

# ---------- 端口 / daed 冲突检查 ----------
check_port_conflict() {
  if systemctl is-active --quiet daed 2>/dev/null || systemctl is-enabled --quiet daed 2>/dev/null; then
    warn "检测到 daed 已安装/启用，daed 与 DaeStudio 都默认占用 :${PORT}"
    warn "  即使当前未运行，daed 开机自启后仍会抢占端口"
    echo -n "停止并禁用 daed（保留其配置与数据，可随时恢复）? [y/N] "
    read -r ans </dev/tty
    case "$ans" in
      y|Y)
        systemctl disable --now daed 2>/dev/null || true
        systemctl reset-failed daed 2>/dev/null || true
        info "  ✓ daed 已停止并禁用（恢复命令: systemctl reset-failed daed; systemctl enable --now daed）"
        ;;
      *)
        err "已取消：请先手动停止/禁用 daed 再安装"
        ;;
    esac
  fi

  local listeners
  listeners=$(ss -lntp 2>/dev/null | grep ":${PORT} " || true)
  if [ -n "$listeners" ]; then
    if echo "$listeners" | grep -q "${SVC}"; then
      info "  端口 ${PORT} 由已安装的 ${SVC} 自身占用（升级场景，正常）"
    else
      echo "$listeners"
      err "端口 ${PORT} 已被其他进程占用，请先释放"
    fi
  fi
}

# ---------- 现有 config.dae 兼容性提示（不阻断） ----------
check_config_compat() {
  [ -f "$CONF" ] || return 0

  if grep -q "must_rules" "$CONF" 2>/dev/null; then
    warn "config.dae 使用了 must_rules：DaeStudio 内置出口只支持 direct/must_direct/block"
    warn "  导入时会被拒绝，需改为 must_direct 或拆分规则"
  fi
  if grep -qE '^[[:space:]]*[a-z_0-9]+\($' "$CONF" 2>/dev/null; then
    warn "config.dae 存在跨行规则（如 dip( / domain( 分行书写）"
    warn "  DaeStudio 路由解析为逐行模式，导入前需压成单行，否则生成非法配置"
  fi
  if grep -qE '^[[:space:]]*include[[:space:]]*\{' "$CONF" 2>/dev/null \
    && ! grep -qE 'daestudio-usage-(relay|full)\.dae' "$CONF" 2>/dev/null; then
    warn "config.dae 使用了 include { }：DaeStudio 不支持，导入后会丢失"
  fi
  # daed-next v2.0.12+ 会在渲染配置时自动写入 api { }（terminal native API），
  # 这个块由 daed-next 管理，不是旧的未知配置；不要提示为兼容性问题。
  if grep -qE 'bandwidth_max_(tx|rx)|tls_fragment|pprof_port|bpf_conn_state_map_size|disable_thp|auto_sniff_punt|check_dns_tcp' "$CONF" 2>/dev/null; then
    warn "config.dae 使用了 DaeStudio 未建模的 global 字段"
    warn "  （bandwidth_max_tx/rx、tls_fragment*、pprof_port、bpf_conn_state_map_size、disable_thp、auto_sniff_punt、check_dns_tcp）"
    warn "  在面板里保存一次后这些字段会被丢弃，建议先备份并在保存后核对"
  fi
  if ! grep -q "pname(daestudio-probe)" "$CONF" 2>/dev/null; then
    warn "config.dae 缺少 v2.0.4+ 的入口探测规则"
    warn "  自定义配置需在 routing 第一条加: pname(daestudio-probe) -> must_direct"
    warn "  （用面板「保存并应用」会自动补；不补则入口测速可能报缺少直连规则）"
  fi
}

# ---------- 存储目录：/opt/daes（保留 /etc/dae 默认路径） ----------
ensure_storage() {
  local legacy="/etc/dae" storage="$STORAGE_DIR" target=""

  if [ -L "$legacy" ]; then
    target=$(readlink -f "$legacy" 2>/dev/null || true)
    if [ "$target" = "$storage" ]; then
      chmod 700 "$storage" 2>/dev/null || true
      info "  ✓ 配置目录: ${storage}（${legacy} -> ${storage}）"
      return 0
    fi
    warn "${legacy} 已指向 ${target:-未知路径}，跳过自动迁移"
    return 0
  fi

  if [ -d "$legacy" ]; then
    if [ -d "$storage" ] && [ -n "$(ls -A "$storage" 2>/dev/null)" ]; then
      err "${legacy} 与 ${storage} 同时存在且均非空，请先手动合并（保留一套 config.dae/state.json）后重试"
    fi
    info "=== 迁移配置目录到 ${storage} ==="
    systemctl stop "$SVC" dae 2>/dev/null || true
    mkdir -p /opt
    [ -d "$storage" ] && rmdir "$storage" 2>/dev/null || true
    mv "$legacy" "$storage"
    ln -s "$storage" "$legacy"
  else
    mkdir -p "$storage"
    ln -s "$storage" "$legacy"
  fi

  chmod 700 "$storage"
  info "  ✓ 配置目录: ${storage}（${legacy} -> ${storage}）"
}

# ---------- 备份现有数据 ----------
backup_existing() {
  local stamp backup
  stamp=$(date +%Y%m%d_%H%M%S)
  backup="${BACKUP_DIR}/daes-backup-${stamp}.tar.gz"
  if [ -d "$STORAGE_DIR" ]; then
    info "=== 备份现有配置与面板数据 ==="
    tar -czf "$backup" -C /opt daes 2>/dev/null || true
    if [ -s "$backup" ]; then
      chmod 600 "$backup"
      info "  ✓ ${backup}"
    else
      rm -f "$backup"
      warn "  ⚠ 备份失败（可能尚无数据），继续"
    fi
    return 0
  fi

  local items=()
  [ -d "$DATA_DIR" ] && items+=("dae/daed-next")
  [ -f "$CONF" ] && items+=("dae/config.dae")
  local usage_file
  for usage_file in /etc/dae/daestudio-usage-*.dae; do
    [ -f "$usage_file" ] && items+=("dae/${usage_file##*/}")
  done
  if [ ${#items[@]} -gt 0 ]; then
    info "=== 备份现有配置与面板数据 ==="
    tar -czf "$backup" -C /etc "${items[@]}" 2>/dev/null || true
    if [ -s "$backup" ]; then
      chmod 600 "$backup"
      info "  ✓ ${backup}"
    else
      rm -f "$backup"
      warn "  ⚠ 备份失败（可能尚无数据），继续"
    fi
  fi
}

# ---------- 等待面板就绪 ----------
wait_panel() {
  local code
  for _ in $(seq 1 20); do
    code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 2 "http://127.0.0.1:${PORT}/" 2>/dev/null || true)
    if [ "$code" = "200" ]; then
      return 0
    fi
    sleep 1
  done
  return 1
}

# ---------- 等待面板后台补齐内核与地理数据 ----------
# 面板启动后会在后台联网补齐 dae 内核与 GeoIP/GeoSite，这里等待其完成再下结论
wait_bootstrap() {
  local n=0
  info "=== 等待面板后台补齐 dae 内核与地理数据（最多 180 秒）==="
  while [ "$n" -lt 36 ]; do
    n=$((n + 1))
    if [ -x "$CORE" ] && [ -s "$GEO_DIR/geoip.dat" ] && [ -s "$GEO_DIR/geosite.dat" ]; then
      info "  ✓ 内核与地理数据已就绪（等待约 $(( (n - 1) * 5 )) 秒）"
      return 0
    fi
    sleep 5
  done
  warn "  180 秒内未完全就绪（可能网络受限），可稍后重跑本脚本选 3 手动补齐"
  return 1
}

# ---------- 旁路网关终端遥测：dae 文件日志 ----------
# 作者面板的客户端路由依赖 dae 的 --logfile；systemd 安装分支默认没有该参数。
ensure_dae_logfile() {
  local dropin_dir="/etc/systemd/system/dae.service.d"
  local dropin="${dropin_dir}/daed-logfile.conf"
  local unit exec_start

  unit=$(systemctl cat dae 2>/dev/null || true)
  [ -n "$unit" ] || return 0
  # Use the effective command line, not systemctl cat: the main unit may still
  # contain --disable-timestamp even when the drop-in already overrides it.
  # Checking cat would rewrite the drop-in and restart dae on every run.
  exec_start=$(systemctl show dae -p ExecStart --value 2>/dev/null || true)
  [ -n "$exec_start" ] || exec_start="$unit"

  if printf '%s\n' "$exec_start" | grep -q -- '--logfile'; then
    # Older versions wrote --disable-timestamp here, which makes every
    # connection log line time-less and leaves the panel's 最近连接时间 blank.
    if printf '%s\n' "$exec_start" | grep -q -- '--disable-timestamp'; then
      mkdir -p "$dropin_dir" /var/log/dae
      cat > "$dropin" <<EOF
[Service]
ExecStart=
ExecStart=${CORE} run --logfile /var/log/dae/dae.log --logfile-maxsize 30 --logfile-maxbackups 3 -c ${CONF}
EOF
      systemctl daemon-reload
      if systemctl is-active --quiet dae; then
        if systemctl restart dae; then
          info "  ✓ 已启用 dae 日志时间戳（已重启 dae）"
        else
          warn "  ⚠ 时间戳配置已写入，但重启失败，请检查 systemctl status dae"
        fi
      else
        info "  ✓ 已启用 dae 日志时间戳"
      fi
    else
      info "  ✓ dae 已配置文件日志"
    fi
    return 0
  fi

  mkdir -p "$dropin_dir" /var/log/dae
  cat > "$dropin" <<EOF
[Service]
ExecStart=
ExecStart=${CORE} run --logfile /var/log/dae/dae.log --logfile-maxsize 30 --logfile-maxbackups 3 -c ${CONF}
EOF

  systemctl daemon-reload
  if systemctl is-active --quiet dae; then
    if systemctl restart dae; then
      info "  ✓ dae 文件日志已启用（已重启 dae）"
    else
      warn "  ⚠ dae 文件日志已写入，但重启失败，请检查 systemctl status dae"
    fi
  else
    info "  ✓ dae 文件日志已启用"
  fi
}

# ---------- 旁路网关终端遥测：日志级别 ----------
# PVE/LXC 内核没有 /proc/net/nf_conntrack，面板只能从 dae debug 日志获取逐连接分流。
ensure_client_telemetry() {
  [ -r /proc/net/nf_conntrack ] && return 0

  if ! command -v python3 >/dev/null 2>&1; then
    warn "  ⚠ 无 conntrack 且缺少 python3，无法自动启用 debug 日志；请在面板将日志级别设为 debug"
    return 0
  fi

  info "=== 旁路网关：启用 dae debug 连接日志 ==="
  if python3 - "$PORT" <<'PY'
import json
import sys
import urllib.error
import urllib.request

port = sys.argv[1]
base = f"http://127.0.0.1:{port}"
try:
    with urllib.request.urlopen(base + "/api/v1/bootstrap", timeout=5) as resp:
        payload = json.load(resp)
    state = payload.get("state") or {}
    global_cfg = state.get("global") or {}
    # Always persist the state: daed-next v2.0.12+ renders the loopback
    # native API block from it. The old early return skipped this migration
    # whenever logLevel was already debug.
    level = (global_cfg.get("logLevel") or "").lower()
    if level not in ("debug", "trace"):
        global_cfg["logLevel"] = "debug"
    state["global"] = global_cfg
    body = json.dumps({"state": state, "apply": False}).encode()
    req = urllib.request.Request(
        base + "/api/v1/state",
        data=body,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=30) as resp:
        result = json.load(resp)
    if not result.get("ok"):
        raise RuntimeError(result.get("error") or "保存日志级别失败")
    print("updated")
except (urllib.error.URLError, TimeoutError, ValueError, RuntimeError) as exc:
    print(f"telemetry_error: {exc}", file=sys.stderr)
    sys.exit(1)
PY
  then
    if systemctl restart dae >/dev/null 2>&1; then
      info "  ✓ 终端遥测已启用（日志级别 debug）"
    else
      warn "  ⚠ 日志级别已保存，但 dae 重启失败，请检查 systemctl status dae"
    fi
  else
    warn "  ⚠ 自动启用失败，请在面板「系统与日志」将日志级别设为 debug"
  fi
}

# ---------- 确保 dae 内核开机自启并运行 ----------
enable_dae_core() {
  ensure_dae_logfile
  systemctl enable dae >/dev/null 2>&1 || true
  if systemctl is-active --quiet dae; then
    info "  ✓ dae 内核运行中，已设为开机自启"
  elif systemctl start dae >/dev/null 2>&1; then
    info "  ✓ dae 内核已启动，并设为开机自启"
  else
    warn "  ⚠ dae 内核启动失败，请查看 journalctl -u dae"
  fi
}

# ---------- 安装/升级 .deb ----------
install_deb() {
  local deb="$1" apt_args=()
  [ -f "$deb" ] || err "安装包不存在: $deb"
  info "=== 安装 deb: $(basename "$deb") ==="
  # 同版本重装需要 --reinstall，否则 apt 会直接跳过
  dpkg -s daed-next >/dev/null 2>&1 && apt_args+=(--reinstall)
  if ! apt-get install -y "${apt_args[@]}" "$deb" >/dev/null 2>&1; then
    warn "apt 安装失败，尝试 dpkg + 修复依赖..."
    dpkg -i "$deb" || true
    apt-get -f install -y >/dev/null 2>&1 || err "依赖修复失败"
  fi
  systemctl daemon-reload
  systemctl enable "$SVC" >/dev/null 2>&1 || true
  systemctl restart "$SVC" || true
  sleep 2
  wait_panel || warn "面板未在 20 秒内响应 http://127.0.0.1:${PORT}/"
  enable_dae_core
}

# ---------- 安装/升级（在线） ----------
do_install_online() {
  local tag ver deb_url sums_url tmp

  check_kernel
  check_port_conflict
  check_config_compat

  info "=== 1/5 安装系统依赖 ==="
  apt-get update -qq
  apt-get install -y -qq wget curl ca-certificates >/dev/null

  info "=== 2/5 获取最新版本 ==="
  tag=$(fetch_latest_tag)
  if [ -z "$tag" ]; then
    tag="$FALLBACK_VER"
    warn "GitHub API 不可用，使用后备版本 ${FALLBACK_VER}"
  fi
  ver="${tag#v}"
  info "  目标版本: ${tag} (${ARCH})"

  deb_url="https://github.com/${REPO}/releases/download/${tag}/${SVC}_${ver}_${ARCH}.deb"
  sums_url="https://github.com/${REPO}/releases/download/${tag}/SHA256SUMS"

  tmp=$(mktemp -d)
  info "=== 3/5 下载并校验安装包 ==="
  fetch_sums "$sums_url" "$tmp/SHA256SUMS" "${SVC}_${ver}_${ARCH}.deb" \
    || err "SHA256SUMS 下载失败，或清单中不含 ${SVC}_${ver}_${ARCH}.deb"

  local rc=0
  dl_verified "$deb_url" "$tmp/${SVC}_${ver}_${ARCH}.deb" "$tmp/SHA256SUMS" "${SVC}_${ver}_${ARCH}.deb" || rc=$?
  case "$rc" in
    0) info "  ✓ SHA256 校验通过" ;;
    2) rm -rf "$tmp"; err "SHA256SUMS 中缺少目标文件，拒绝安装" ;;
    *) rm -rf "$tmp"; err "安装包下载失败或校验不通过（官方与镜像均不可用）" ;;
  esac

  info "=== 4/5 备份并安装 ==="
  ensure_storage
  backup_existing
  install_deb "$tmp/${SVC}_${ver}_${ARCH}.deb"
  rm -rf "$tmp"

  wait_bootstrap || true
  ensure_client_telemetry

  info "=== 5/5 检查结果 ==="
  print_summary
}

# ---------- 安装/升级（本地文件） ----------
do_install_local() {
  local path
  echo -n "请输入本地 .deb 或 daed-next 二进制路径: "
  read -r path </dev/tty
  [ -f "$path" ] || err "文件不存在: ${path}"

  check_kernel
  ensure_storage
  check_port_conflict
  check_config_compat
  command -v curl >/dev/null 2>&1 || apt-get install -y -qq curl wget >/dev/null
  backup_existing

  case "$path" in
    *.deb)
      install_deb "$path"
      ;;
    *)
      info "=== 安装本地二进制 ==="
      install -m 0755 "$path" "$BIN"
      mkdir -p "$DATA_DIR" "$GEO_DIR" /var/log/dae
      if [ ! -f /etc/systemd/system/${SVC}.service ] && [ ! -f /lib/systemd/system/${SVC}.service ]; then
        cat > /etc/systemd/system/${SVC}.service << SERVICEEOF
[Unit]
Description=DaeStudio (daed-next) Control Plane for dae
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=root
ExecStart=${BIN} -listen :${PORT} -data ${DATA_DIR} -config ${CONF} -dae-bin ${CORE}
Restart=on-failure
RestartSec=3s
LimitMEMLOCK=infinity
LimitNOFILE=1048576

[Install]
WantedBy=multi-user.target
SERVICEEOF
      fi
      systemctl daemon-reload
      systemctl enable "$SVC" >/dev/null 2>&1 || true
      systemctl restart "$SVC"
      sleep 2
      wait_panel || warn "面板未在 20 秒内响应"
      enable_dae_core
      ;;
  esac

  wait_bootstrap || true
  ensure_client_telemetry

  print_summary
}

# ---------- 补齐 dae 内核与地理数据 ----------
do_bootstrap() {
  [ -x "$BIN" ] || err "DaeStudio 未安装，请先执行安装"
  ensure_storage
  info "=== 检查并补齐 dae 内核 / GeoIP / GeoSite ==="
  info "  联网补齐最多等待 4 分钟..."
  if "$BIN" -bootstrap-env; then
    info "  ✓ 运行环境已就绪"
  else
    warn "补齐未完全成功，请检查网络后重试，或打开面板概览页手动安装"
  fi
  echo ""
  local cv
  cv=$(core_version)
  info "内核: ${cv:-未安装}"
  info "数据: $([ -s "$GEO_DIR/geoip.dat" ] && echo 'geoip.dat ✓' || echo 'geoip.dat ✗')  $([ -s "$GEO_DIR/geosite.dat" ] && echo 'geosite.dat ✓' || echo 'geosite.dat ✗')"
  ensure_client_telemetry
}

# ---------- 状态 ----------
do_status() {
  local svc_state boot_state
  if systemctl is-active --quiet "$SVC" 2>/dev/null; then svc_state="运行中"; else svc_state="未运行"; fi
  if systemctl is-enabled --quiet "$SVC" 2>/dev/null; then boot_state="已启用"; else boot_state="未启用"; fi
  echo ""
  info "========== DaeStudio 状态 =========="
  info "面板版本:   $(get_current_ver || echo '未安装')"
  info "服务状态:   ${svc_state}"
  info "开机自启:   ${boot_state}"
  info "监听端口:   $(ss -lntp 2>/dev/null | grep ":${PORT} " >/dev/null && echo ":${PORT} 监听中" || echo ":${PORT} 未监听")"
  info "配置文件:   ${CONF} $([ -f "$CONF" ] && echo '✓' || echo '✗')"
  info "配置目录:   ${STORAGE_DIR} $([ -d "$STORAGE_DIR" ] && echo '✓' || echo '✗')"
  info "面板数据:   ${DATA_DIR} $([ -d "$DATA_DIR" ] && echo "✓ ($(du -sh "$DATA_DIR" 2>/dev/null | awk '{print $1}'))" || echo '✗')"
  local cv
  cv=$(core_version)
  info "dae 内核:   ${cv:-未安装（可在面板或菜单 3 补齐）}"
  info "GEO 数据:   $([ -s "$GEO_DIR/geoip.dat" ] && echo -n 'geoip ✓ ' || echo -n 'geoip ✗ ')$([ -s "$GEO_DIR/geosite.dat" ] && echo 'geosite ✓' || echo 'geosite ✗')"
  if systemctl is-active --quiet daed 2>/dev/null; then
    warn "daed 也在运行，与 DaeStudio 抢占 :${PORT}，必须停用其一"
  fi
  echo ""
  check_config_compat
}

# ---------- 汇总 ----------
print_summary() {
  local ip ver
  ip=$(ip -4 addr show 2>/dev/null | grep -oP 'inet \K[\d.]+' | grep -v '^127\.' | head -1)
  ver=$(get_current_ver)

  echo ""
  info "========== 安装完成 =========="
  info " 面板版本:   ${ver:-未知}"
  info " 安装路径:   ${BIN}"
  info " 数据目录:   ${DATA_DIR}"
  info " 配置目录:   ${STORAGE_DIR}（/etc/dae -> ${STORAGE_DIR}）"
  info " 配置文件:   ${CONF}"
  info " 服务名称:   ${SVC}"
  info ""
  info "========== 访问面板 =========="
  info " 地址: http://${ip:-<本机IP>}:${PORT}"
  warn " 默认未启用密码，仅允许内网访问；如需公网暴露，请先在面板设置密码并加 HTTPS 反代"
  info ""
  if ! core_present || [ ! -s "$GEO_DIR/geoip.dat" ] || [ ! -s "$GEO_DIR/geosite.dat" ]; then
    warn "dae 内核或地理数据尚未就绪：首次使用需联网"
    warn "  可在面板概览页安装，或重新运行本脚本选 3 自动补齐"
    info ""
  fi
  info "========== 服务管理 =========="
  info " systemctl status ${SVC}     # 状态"
  info " systemctl restart ${SVC}    # 重启"
  info " journalctl -u ${SVC} -f     # 实时日志"
  info ""
}

# ---------- 卸载 ----------
do_uninstall() {
  echo ""
  warn "========== 卸载 DaeStudio =========="
  if dpkg -s daed-next >/dev/null 2>&1; then
    info "通过包管理器卸载 daed-next ..."
    apt-get remove -y daed-next >/dev/null 2>&1 || dpkg -r daed-next >/dev/null 2>&1 || true
  fi
  systemctl disable --now "$SVC" 2>/dev/null || true
  rm -f "/etc/systemd/system/${SVC}.service" "/lib/systemd/system/${SVC}.service"
  rm -f /usr/lib/systemd/system/${SVC}.service
  rm -f /etc/systemd/system/dae.service.d/daed-logfile.conf
  rmdir /etc/systemd/system/dae.service.d 2>/dev/null || true
  systemctl daemon-reload 2>/dev/null || true
  rm -f "$BIN"

  echo -n "是否删除面板数据 ${STORAGE_DIR}/daed-next（含状态与快照）? [y/N] "
  read -r ans </dev/tty
  case "$ans" in
    y|Y) rm -rf "$DATA_DIR"; info "  ✓ 面板数据已删除" ;;
    *)   info "  面板数据已保留: ${STORAGE_DIR}/daed-next" ;;
  esac

  info "✓ DaeStudio 已卸载"
  info "  配置文件 ${STORAGE_DIR}/config.dae 已保留（未删除）"
  info "  dae 内核 ${CORE} 与 GEO 数据 ${GEO_DIR} 已保留"
  if [ -f /usr/share/daestudio/uninstall.sh ]; then
    info "  官方分范围卸载脚本: sh /usr/share/daestudio/uninstall.sh {panel|core|purge --yes}"
  fi
  if systemctl list-unit-files 2>/dev/null | grep -q '^daed\.service'; then
    info "  如需恢复 daed: systemctl enable --now daed"
  fi
  echo ""
  exit 0
}

# ---------- 清理旧 daed 遗留的 GeoIP/GeoSite ----------
do_cleanup_legacy_geo() {
  local size=0 legacy_found=false

  info "=== 清理旧 daed 遗留的 GeoSite / GeoIP ==="

  if [ -d "$LEGACY_GEO" ] && [ -s "$LEGACY_GEO/geoip.dat" ]; then
    legacy_found=true
    size=$((size + $(du -sm "$LEGACY_GEO" 2>/dev/null | awk '{print $1}')))
  fi
  [ -d "$LEGACY_ASSET" ] && legacy_found=true

  if [ "$legacy_found" = false ]; then
    info "  未发现旧 daed 遗留数据（${LEGACY_GEO} / ${LEGACY_ASSET} 不存在）"
    return 0
  fi

  # 安全护栏 1：旧 daed / mosdns / v2ray 等可能在共享这份数据
  if systemctl is-active --quiet daed mosdns v2ray xray sing-box 2>/dev/null; then
    warn "检测到 daed/mosdns/v2ray/xray/sing-box 服务在运行，可能正在使用 ${LEGACY_GEO}"
    warn "为避免误删，已中止。请先停止相关服务，或手动确认后再删除。"
    return 1
  fi

  # 安全护栏 2：当前 daes 的 geo 必须已就位，否则删完就没有可用数据
  if [ ! -s "$GEO_DIR/geoip.dat" ] || [ ! -s "$GEO_DIR/geosite.dat" ]; then
    warn "当前 DaeStudio 的 geo 数据不完整（${GEO_DIR}），请先在菜单 3 补齐后再清理"
    return 1
  fi

  # 安全护栏 3：配置里仍有引用则不删
  if grep -rIqs "$LEGACY_GEO" /etc/dae "$STORAGE_DIR" /etc/systemd/system /usr/local/bin 2>/dev/null; then
    warn "仍有配置引用 ${LEGACY_GEO}，已中止（先移除引用再清理）"
    return 1
  fi

  info "  将删除:"
  [ -d "$LEGACY_GEO" ] && info "    ${LEGACY_GEO}（约 ${size}MB，旧 daed 的 GeoIP/GeoSite）"
  [ -d "$LEGACY_ASSET" ] && info "    ${LEGACY_ASSET}（旧 daed 的软链目录）"

  echo -n "确认清理? [y/N] "
  read -r ans </dev/tty
  case "$ans" in
    y|Y) ;;
    *) info "  已取消"; return 0 ;;
  esac

  rm -f "$LEGACY_ASSET/geoip.dat" "$LEGACY_ASSET/geosite.dat" 2>/dev/null || true
  rmdir "$LEGACY_ASSET" 2>/dev/null || rm -rf "$LEGACY_ASSET"
  rm -rf "$LEGACY_GEO"

  info "  ✓ 已清理，释放约 ${size}MB"
  df -h / | tail -1
}

# =================== 主菜单 ===================
# 优先用 dpkg 架构（i386 用户态可能跑在 x86_64 内核上）
ARCH=$(dpkg --print-architecture 2>/dev/null || true)
case "$ARCH" in
  amd64|arm64|i386) ;;
  *) ARCH=$(detect_arch) ;;
esac
[ -z "$ARCH" ] && err "不支持的架构: $(uname -m)（仅支持 amd64 / arm64 / i386）"

echo ""
echo "========================================"
echo "  DaeStudio 一键安装/升级/卸载脚本 v${SCRIPT_VER}"
echo "  https://github.com/guochan2019/daed-next"
echo "========================================"
echo ""

CURRENT_VER=$(get_current_ver)
if [ -x "$BIN" ]; then
  info "检测到 DaeStudio ${CURRENT_VER:-版本未知} 已安装"
else
  info "DaeStudio 未安装"
fi

echo ""
echo "请选择操作："
echo "  1. 安装 / 升级 DaeStudio（在线 .deb）"
echo "  2. 安装 / 升级 DaeStudio（本地 .deb / 二进制）"
echo "  3. 补齐 dae 内核与地理数据（联网）"
echo "  4. 查看状态 / 兼容性检查"
echo "  5. 卸载 DaeStudio"
echo "  6. 清理旧 daed 遗留的 GeoSite / GeoIP"
echo "  0. 退出"
echo ""
read -r -p "请输入选项 (0-6): " ACTION </dev/tty
echo ""

case "$ACTION" in
  1) do_install_online ;;
  2) do_install_local ;;
  3) do_bootstrap ;;
  4) do_status ;;
  5) do_uninstall ;;
  6) do_cleanup_legacy_geo ;;
  0) info "已退出"; exit 0 ;;
  *) err "无效选项: ${ACTION}" ;;
esac
