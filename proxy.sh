#!/bin/sh
SCRIPT_VERSION=${SCRIPT_VERSION:-v1.2.9-20261029}
XRAY_VERSION=${XRAY_VERSION:-v26.3.27}
SINGBOX_VERSION=${SINGBOX_VERSION:-v1.14.4}
PROXY_SCRIPT_URL=${PROXY_SCRIPT_URL:-https://raw.githubusercontent.com/zhonglianidc/proxy/main/proxy.sh}
if [ -z "${PROXY_VISION_ARG_SET+x}" ]; then
PROXY_VISION_ARG_SET=0
[ -z "${vision+x}" ] || PROXY_VISION_ARG_SET=1
fi
if [ -z "${PROXY_SELECTED_KEYS+x}" ]; then
PROXY_SELECTED_KEYS=""
[ -z "${sopt+x}" ] || PROXY_SELECTED_KEYS="$PROXY_SELECTED_KEYS sopt"
[ -z "${vmpt+x}" ] || PROXY_SELECTED_KEYS="$PROXY_SELECTED_KEYS vmpt"
[ -z "${vlpt+x}" ] || PROXY_SELECTED_KEYS="$PROXY_SELECTED_KEYS vlpt"
[ -z "${xhpt+x}" ] || PROXY_SELECTED_KEYS="$PROXY_SELECTED_KEYS xhpt"
[ -z "${vxpt+x}" ] || PROXY_SELECTED_KEYS="$PROXY_SELECTED_KEYS vxpt"
[ -z "${vwpt+x}" ] || PROXY_SELECTED_KEYS="$PROXY_SELECTED_KEYS vwpt"
[ -z "${arpt+x}" ] || PROXY_SELECTED_KEYS="$PROXY_SELECTED_KEYS arpt"
[ -z "${anpt+x}" ] || PROXY_SELECTED_KEYS="$PROXY_SELECTED_KEYS anpt"
[ -z "${hypt+x}" ] || PROXY_SELECTED_KEYS="$PROXY_SELECTED_KEYS hypt"
[ -z "${tupt+x}" ] || PROXY_SELECTED_KEYS="$PROXY_SELECTED_KEYS tupt"
[ -z "${sspt+x}" ] || PROXY_SELECTED_KEYS="$PROXY_SELECTED_KEYS sspt"
[ -z "${warp+x}" ] || PROXY_SELECTED_KEYS="$PROXY_SELECTED_KEYS warp"
export PROXY_SELECTED_KEYS
fi
if [ "$(id -u 2>/dev/null)" != "0" ]; then
if command -v sudo >/dev/null 2>&1; then
echo "当前环境非root用户权限，正在尝试使用 sudo 自动提权..."
exec sudo -E -H env SCRIPT_VERSION="$SCRIPT_VERSION" XRAY_VERSION="$XRAY_VERSION" SINGBOX_VERSION="$SINGBOX_VERSION" PROXY_SCRIPT_URL="$PROXY_SCRIPT_URL" PROXY_SELECTED_KEYS="$PROXY_SELECTED_KEYS" PROXY_VISION_ARG_SET="$PROXY_VISION_ARG_SET" vision="${vision:-}" sh -c 'if command -v curl >/dev/null 2>&1; then curl -Ls "$PROXY_SCRIPT_URL"; else wget -qO- "$PROXY_SCRIPT_URL"; fi | sh -s -- "$@"' sh "$@"
fi
echo "当前环境非root用户权限，请先输入 sudo -i 命令"
exit 1
fi
PROXY_EXISTING_REBUILD=0
proxy_existing_config=0
proxy_existing_valid=1
if [ -s "$HOME/agsbx/xr.json" ]; then
proxy_existing_config=1
if [ ! -x "$HOME/agsbx/xray" ] || ! "$HOME/agsbx/xray" run -test -c "$HOME/agsbx/xr.json" >/dev/null 2>&1; then
proxy_existing_valid=0
fi
fi
if [ -s "$HOME/agsbx/sb.json" ]; then
proxy_existing_config=1
if [ ! -x "$HOME/agsbx/sing-box" ] || ! "$HOME/agsbx/sing-box" check -c "$HOME/agsbx/sb.json" >/dev/null 2>&1; then
proxy_existing_valid=0
fi
fi
[ -x "$HOME/bin/proxy" ] || proxy_existing_valid=0
if [ -z "$1" ] && [ -n "${PROXY_SELECTED_KEYS# }" ] && [ "$proxy_existing_config" = 1 ] && [ "$proxy_existing_valid" != 1 ]; then
echo "检测到上次安装未完成或配置文件已损坏，将自动修复并重新搭建。"
PROXY_EXISTING_REBUILD=1
export PROXY_EXISTING_REBUILD
elif [ -z "$1" ] && [ -n "${PROXY_SELECTED_KEYS# }" ] && [ "$proxy_existing_config" = 1 ]; then
echo "============================================================"
echo "本服务器已安装一键搭建脚本，为避免覆盖原节点，请选择操作："
echo "  1. 重新搭建（会替换原节点配置）"
echo "  2. 输出原来搭建的节点信息"
echo "============================================================"
printf '请输入选项 [1/2]，默认 2：'
existing_choice=""
if [ -r /dev/tty ]; then read existing_choice </dev/tty || existing_choice=""; else read existing_choice || existing_choice=""; fi
case "$existing_choice" in
1) PROXY_EXISTING_REBUILD=1; export PROXY_EXISTING_REBUILD ;;
2|"") set -- list ;;
*) echo "输入无效，已取消操作，原节点不会被修改。"; exit 1 ;;
esac
fi
if locale -a 2>/dev/null | grep -qi '^C\.UTF-8$'; then
export LANG=C.UTF-8
export LC_ALL=C.UTF-8
else
export LANG=C
unset LC_ALL
fi
if [ "${PROXY_VISION_ARG_SET:-0}" = "1" ]; then
case "${vision:-y}" in
n|N|no|NO|No|false|FALSE|False|0) vision=n ;;
*) vision=y ;;
esac
elif [ -f "$HOME/agsbx/vision_mode" ]; then
vision=$(cat "$HOME/agsbx/vision_mode" 2>/dev/null)
[ "$vision" = "n" ] || vision=y
else
vision=y
fi
export vision
PROXY_PROGRESS_ENABLED=0
case "$1" in
""|rep) PROXY_PROGRESS_ENABLED=1 ;;
esac
show_progress(){
[ "$PROXY_PROGRESS_ENABLED" = 1 ] || return 0
progress_percent="$1"
shift
printf '\033[1;36m[%3s%%]\033[0m %s\n' "$progress_percent" "$*"
}
proxy_lock_dir="/tmp/proxy-script.lock"
if ! mkdir "$proxy_lock_dir" 2>/dev/null; then
old_lock_pid=$(cat "$proxy_lock_dir/pid" 2>/dev/null)
if [ -n "$old_lock_pid" ] && ! kill -0 "$old_lock_pid" 2>/dev/null; then
rm -rf "$proxy_lock_dir" 2>/dev/null
mkdir "$proxy_lock_dir" 2>/dev/null || { echo "无法创建脚本运行锁。"; exit 1; }
else
echo "检测到另一个脚本任务正在运行，请稍后再试。"
exit 1
fi
fi
printf '%s\n' "$$" > "$proxy_lock_dir/pid"
proxy_tmp_files=""
proxy_cleanup(){
if [ "${rep_restore_pending:-0}" = 1 ] && [ -d "${rep_backup_dir:-}/agsbx" ]; then
echo "重建未完成，正在恢复原节点配置。"
rm -rf "$HOME/agsbx"
cp -a "$rep_backup_dir/agsbx" "$HOME/agsbx" 2>/dev/null || true
if [ -d "$rep_backup_dir/systemd" ]; then cp -a "$rep_backup_dir/systemd/." /etc/systemd/system/ 2>/dev/null || true; systemctl daemon-reload >/dev/null 2>&1 || true; systemctl restart xr sb >/dev/null 2>&1 || true; fi
fi
for proxy_tmp_file in $proxy_tmp_files; do rm -f "$proxy_tmp_file" 2>/dev/null; done
[ -n "${rep_backup_dir:-}" ] && rm -rf "$rep_backup_dir" 2>/dev/null || true
rmdir "$proxy_lock_dir" 2>/dev/null || true
}
trap proxy_cleanup EXIT HUP INT TERM
new_temp_file(){
proxy_tmp_file=$(mktemp "${TMPDIR:-/tmp}/proxy.XXXXXX") || return 1
proxy_tmp_files="$proxy_tmp_files $proxy_tmp_file"
printf '%s\n' "$proxy_tmp_file"
}
port_valid(){
case "$1" in ""|*[!0-9]*) return 1 ;; esac
[ "$1" -ge 1 ] 2>/dev/null && [ "$1" -le 65535 ] 2>/dev/null
}
port_reserved(){
candidate_port="$1"
for port_file in "$HOME"/agsbx/port_* "$HOME/agsbx/subport.log"; do
[ -f "$port_file" ] || continue
[ "$(cat "$port_file" 2>/dev/null)" = "$candidate_port" ] && return 0
done
ss -lntup 2>/dev/null | grep -Eq "[:.]${candidate_port}[[:space:]]"
}
allocate_port(){
port_tries=0
while [ "$port_tries" -lt 100 ]; do
candidate_port=$(shuf -i 10000-65535 -n 1)
if ! port_reserved "$candidate_port"; then printf '%s\n' "$candidate_port"; return 0; fi
port_tries=$((port_tries + 1))
done
echo "无法找到可用端口。" >&2
return 1
}
repair_dns_if_needed(){
[ "$1" = "del" ] && return
if getent hosts api.github.com >/dev/null 2>&1 && getent hosts raw.githubusercontent.com >/dev/null 2>&1; then
return 0
fi
if ping -c 1 -W 2 1.1.1.1 >/dev/null 2>&1 || ping -c 1 -W 2 8.8.8.8 >/dev/null 2>&1; then
show_progress 39 "修复 DNS 解析配置"
dns_iface=$(ip route 2>/dev/null | awk '/^default /{print $5; exit}')
if [ -n "$dns_iface" ] && command -v resolvectl >/dev/null 2>&1; then
resolvectl dns "$dns_iface" 1.1.1.1 8.8.8.8 >/dev/null 2>&1 || true
resolvectl default-route "$dns_iface" true >/dev/null 2>&1 || true
else
echo "DNS 解析异常，且系统没有 resolvectl；为避免破坏系统 DNS，请先检查 /etc/resolv.conf。"
return 1
fi
fi
}
prepare_apt_noninteractive(){
return 0
}
apt_run(){
apt_action="$1"
shift
if command -v timeout >/dev/null 2>&1; then
if timeout --help 2>/dev/null | grep -q -- '--foreground'; then
timeout --foreground "$apt_action" apt-get -o DPkg::Lock::Timeout=60 -o APT::Update::Post-Invoke-Success::= -o DPkg::Post-Invoke::= "$@" </dev/null
else
timeout "$apt_action" apt-get -o DPkg::Lock::Timeout=60 -o APT::Update::Post-Invoke-Success::= -o DPkg::Post-Invoke::= "$@" </dev/null
fi
else
apt-get -o DPkg::Lock::Timeout=60 -o APT::Update::Post-Invoke-Success::= -o DPkg::Post-Invoke::= "$@" </dev/null
fi
}
detect_apt_region(){
apt_country_code=""
if command -v curl >/dev/null 2>&1; then
apt_country_code=$(curl -fsS -k --max-time 4 https://ipinfo.io/country 2>/dev/null | tr -d '\r\n' | tr '[:lower:]' '[:upper:]')
elif command -v wget >/dev/null 2>&1; then
if command -v timeout >/dev/null 2>&1; then
apt_country_code=$(timeout 6 wget --no-check-certificate -qO- https://ipinfo.io/country 2>/dev/null | tr -d '\r\n' | tr '[:lower:]' '[:upper:]')
else
apt_country_code=$(wget --no-check-certificate -qO- https://ipinfo.io/country 2>/dev/null | tr -d '\r\n' | tr '[:lower:]' '[:upper:]')
fi
fi
case "$apt_country_code" in ??) ;; *) apt_country_code="" ;; esac
case " $apt_country_code " in
" CN ") apt_region="中国大陆" ;;
*" JP "*|*" KR "*|*" SG "*|*" HK "*|*" TW "*|*" MY "*|*" TH "*|*" ID "*|*" PH "*|*" VN "*|*" IN "*) apt_region="亚洲" ;;
*" DE "*|*" FR "*|*" GB "*|*" NL "*|*" IT "*|*" ES "*|*" PT "*|*" BE "*|*" CH "*|*" AT "*|*" PL "*|*" CZ "*|*" SE "*|*" NO "*|*" FI "*|*" DK "*|*" IE "*|*" GR "*|*" RO "*|*" BG "*|*" HU "*|*" UA "*|*" RU "*) apt_region="欧洲" ;;
*" US "*|*" CA "*|*" MX "*) apt_region="北美洲" ;;
*" AU "*|*" NZ "*) apt_region="大洋洲" ;;
*) apt_region="全球" ;;
esac
}
prepare_apt_fallback_sources(){
apt_fallback_file="${TMPDIR:-/tmp}/proxy-apt-sources.$$"
os_id=""
os_codename=""
if [ -r /etc/os-release ]; then
os_id=$(sed -n 's/^ID=["'"']\{0,1\}\([^"'"']*\)["'"']\{0,1\}$/\1/p' /etc/os-release | head -n 1)
os_codename=$(sed -n 's/^VERSION_CODENAME=["'"']\{0,1\}\([^"'"']*\)["'"']\{0,1\}$/\1/p' /etc/os-release | head -n 1)
[ -n "$os_codename" ] || os_codename=$(sed -n 's/^UBUNTU_CODENAME=["'"']\{0,1\}\([^"'"']*\)["'"']\{0,1\}$/\1/p' /etc/os-release | head -n 1)
fi
detect_apt_region
debian_mirror="http://deb.debian.org/debian"
debian_security_mirror="http://security.debian.org/debian-security"
ubuntu_mirror="http://archive.ubuntu.com/ubuntu"
case "$apt_region" in
中国大陆)
debian_mirror="http://mirrors.aliyun.com/debian"
debian_security_mirror="http://mirrors.aliyun.com/debian-security"
ubuntu_mirror="http://mirrors.aliyun.com/ubuntu"
;;
亚洲) debian_mirror="http://ftp.jp.debian.org/debian"; ubuntu_mirror="http://jp.archive.ubuntu.com/ubuntu" ;;
欧洲) debian_mirror="http://ftp.de.debian.org/debian"; ubuntu_mirror="http://de.archive.ubuntu.com/ubuntu" ;;
北美洲) debian_mirror="http://ftp.us.debian.org/debian"; ubuntu_mirror="http://us.archive.ubuntu.com/ubuntu" ;;
大洋洲) debian_mirror="http://ftp.au.debian.org/debian"; ubuntu_mirror="http://au.archive.ubuntu.com/ubuntu" ;;
esac
case "$os_id:$os_codename" in
debian:*)
[ -n "$os_codename" ] || return 1
cat > "$apt_fallback_file" <<EOF
deb $debian_mirror $os_codename main contrib non-free non-free-firmware
deb $debian_mirror $os_codename-updates main contrib non-free non-free-firmware
deb $debian_security_mirror $os_codename-security main contrib non-free non-free-firmware
EOF
;;
ubuntu:*)
[ -n "$os_codename" ] || return 1
ubuntu_arch=$(dpkg --print-architecture 2>/dev/null || uname -m 2>/dev/null)
case "$ubuntu_arch" in amd64|i386|x86_64|i686) ;; *) ubuntu_mirror="http://ports.ubuntu.com/ubuntu-ports" ;; esac
cat > "$apt_fallback_file" <<EOF
deb $ubuntu_mirror $os_codename main restricted universe multiverse
deb $ubuntu_mirror $os_codename-updates main restricted universe multiverse
deb $ubuntu_mirror $os_codename-security main restricted universe multiverse
EOF
;;
*) return 1 ;;
esac
echo "检测到服务器区域：$apt_region${apt_country_code:+（$apt_country_code）}，备用软件源：$(sed -n '1s/^deb \([^ ]*\).*/\1/p' "$apt_fallback_file")"
proxy_tmp_files="$proxy_tmp_files $apt_fallback_file"
apt_use_fallback=1
return 0
}
apt_with_sources(){
apt_with_sources_timeout="$1"
shift
if [ "${apt_use_fallback:-0}" = 1 ]; then
apt_run "$apt_with_sources_timeout" -o Dir::Etc::sourcelist="$apt_fallback_file" -o Dir::Etc::sourceparts=- -o APT::Get::List-Cleanup=0 "$@"
else
apt_run "$apt_with_sources_timeout" "$@"
fi
}
refresh_apt_sources(){
apt_use_fallback=0
apt_update_log=$(new_temp_file) || return 1
if apt_run 180 update -y >"$apt_update_log" 2>&1; then
return 0
fi
echo "当前软件源刷新失败，正在清理缓存后重试..."
apt-get clean >/dev/null 2>&1 || true
rm -rf /var/lib/apt/lists/partial 2>/dev/null || true
mkdir -p /var/lib/apt/lists/partial 2>/dev/null || true
if apt_run 180 update -y >"$apt_update_log" 2>&1; then
return 0
fi
if prepare_apt_fallback_sources; then
echo "原软件源仍不可用，临时使用系统对应的官方备用源安装依赖。"
if apt_with_sources 180 update -y >"$apt_update_log" 2>&1; then
return 0
fi
fi
echo "软件源刷新失败，最后一条错误信息："
tail -n 3 "$apt_update_log" 2>/dev/null || true
return 1
}
apt_lists_fresh(){
apt_update_skip_seconds=${APT_UPDATE_SKIP_SECONDS:-43200}
now_ts=$(date +%s 2>/dev/null || echo 0)
[ "$now_ts" -gt 0 ] || return 1
latest_ts=0
for apt_list_file in /var/lib/apt/periodic/update-success-stamp /var/lib/apt/lists/*_InRelease /var/lib/apt/lists/*_Packages; do
[ -e "$apt_list_file" ] || continue
file_ts=$(date -r "$apt_list_file" +%s 2>/dev/null || stat -c %Y "$apt_list_file" 2>/dev/null || echo 0)
[ "$file_ts" -gt "$latest_ts" ] 2>/dev/null && latest_ts="$file_ts"
done
[ "$latest_ts" -gt 0 ] || return 1
age_ts=$((now_ts - latest_ts))
[ "$age_ts" -ge 0 ] 2>/dev/null || return 1
[ "$age_ts" -lt "$apt_update_skip_seconds" ] 2>/dev/null
}
install_dependencies(){
[ "$1" = "del" ] && return
required_deps="curl wget unzip tar gzip openssl awk sed grep find iptables crontab timeout base64 sha256sum tr head xargs readlink pgrep busybox"
missing=""
for cmd in $required_deps; do
command -v "$cmd" >/dev/null 2>&1 || missing="$missing $cmd"
done
[ -f "$HOME/agsbx/.deps_ok" ] && [ -z "$missing" ] && return
show_progress 5 "检查并安装运行依赖"
echo "正在检查并安装脚本运行依赖，请稍等..."
mkdir -p "$HOME/agsbx"
if command -v apt-get >/dev/null 2>&1; then
export DEBIAN_FRONTEND=noninteractive
prepare_apt_noninteractive
show_progress 8 "刷新系统软件源"
apt_use_fallback=0
if apt_lists_fresh; then
echo "系统软件源 12 小时内已刷新，跳过 apt-get update。"
else
refresh_apt_sources || echo "软件源暂时不可用，继续使用现有软件包索引尝试安装..."
fi
printf 'iptables-persistent iptables-persistent/autosave_v4 boolean true\niptables-persistent iptables-persistent/autosave_v6 boolean true\n' | debconf-set-selections 2>/dev/null
show_progress 15 "安装基础依赖包"
apt_base_packages="curl wget ca-certificates bash coreutils util-linux procps iproute2 iptables cron openssl unzip tar gzip findutils grep sed gawk xz-utils dbus"
if ! apt_with_sources 300 install -y --no-install-recommends --no-upgrade $apt_base_packages >/dev/null 2>&1; then
if [ "${apt_use_fallback:-0}" != 1 ] && prepare_apt_fallback_sources && apt_with_sources 180 update -y >/dev/null 2>&1; then
echo "原软件源无法安装依赖，已切换临时官方备用源重试。"
apt_with_sources 300 install -y --no-install-recommends --no-upgrade $apt_base_packages >/dev/null 2>&1 || true
fi
fi
show_progress 22 "检查节点汇总页和订阅服务组件"
command -v busybox >/dev/null 2>&1 || apt_with_sources 180 install -y --no-install-recommends --no-upgrade busybox-static >/dev/null 2>&1 || true
command -v qrencode >/dev/null 2>&1 || apt_with_sources 180 install -y --no-install-recommends --no-upgrade qrencode >/dev/null 2>&1 || true
elif command -v apk >/dev/null 2>&1; then
apk update >/dev/null 2>&1
apk add --no-cache curl wget ca-certificates bash busybox-extras gcompat libc6-compat coreutils util-linux procps iproute2 iptables ip6tables openrc dcron openssl unzip tar gzip findutils grep sed gawk xz >/dev/null 2>&1
apk add --no-cache qrencode chrony >/dev/null 2>&1 || true
elif command -v dnf >/dev/null 2>&1; then
dnf install -y curl wget ca-certificates bash coreutils util-linux procps-ng iproute iptables iptables-services cronie openssl unzip tar gzip findutils grep sed gawk xz >/dev/null 2>&1
dnf install -y qrencode chrony >/dev/null 2>&1 || true
elif command -v yum >/dev/null 2>&1; then
yum install -y curl wget ca-certificates bash coreutils util-linux procps-ng iproute iptables iptables-services cronie openssl unzip tar gzip findutils grep sed gawk xz >/dev/null 2>&1
yum install -y qrencode chrony >/dev/null 2>&1 || true
else
echo "未识别系统包管理器，请先手动安装 curl/wget/unzip/tar/openssl/iptables/qrencode 等依赖。"
exit 1
fi
missing=""
for cmd in $required_deps; do
command -v "$cmd" >/dev/null 2>&1 || missing="$missing $cmd"
done
if [ -n "$missing" ]; then
echo "依赖安装不完整，缺少命令:$missing"
echo "请检查系统软件源是否可用，然后重新运行脚本。"
exit 1
fi
touch "$HOME/agsbx/.deps_ok"
show_progress 28 "依赖检查完成"
echo "依赖检查完成。"
}
sync_system_time(){
[ "$1" = "del" ] && return
if command -v timedatectl >/dev/null 2>&1; then
timedatectl set-ntp true >/dev/null 2>&1
fi
if command -v systemctl >/dev/null 2>&1; then
systemctl enable --now chrony >/dev/null 2>&1 || systemctl enable --now chronyd >/dev/null 2>&1 || systemctl enable --now systemd-timesyncd >/dev/null 2>&1
elif command -v rc-service >/dev/null 2>&1; then
rc-update add chronyd default >/dev/null 2>&1
rc-service chronyd start >/dev/null 2>&1
fi
if command -v chronyc >/dev/null 2>&1; then
chronyc -a makestep >/dev/null 2>&1
fi
}
show_progress 3 "准备运行环境"
install_dependencies "$1"
show_progress 30 "校正系统时间"
sync_system_time "$1"
setup_time_sync_job(){
[ "$1" = "del" ] && return
mkdir -p "$HOME/agsbx"
cat > "$HOME/agsbx/sync_time.sh" <<'EOF'
#!/bin/sh
if command -v timedatectl >/dev/null 2>&1; then
  timedatectl set-ntp true >/dev/null 2>&1
fi
if command -v chronyc >/dev/null 2>&1; then
  chronyc -a makestep >/dev/null 2>&1
fi
EOF
chmod +x "$HOME/agsbx/sync_time.sh"
new_temp_file || return 1
cron_tmp="$proxy_tmp_file"
crontab -l 2>/dev/null | sed '/agsbx\/sync_time\.sh/d' > "$cron_tmp"
echo "*/30 * * * * /bin/sh $HOME/agsbx/sync_time.sh >/dev/null 2>&1" >> "$cron_tmp"
crontab "$cron_tmp" >/dev/null 2>&1
}
disable_system_firewall(){
[ "$1" = "del" ] && return
if command -v ufw >/dev/null 2>&1; then
ufw disable >/dev/null 2>&1
fi
if command -v systemctl >/dev/null 2>&1; then
systemctl stop firewalld >/dev/null 2>&1
systemctl disable firewalld >/dev/null 2>&1
systemctl stop ufw >/dev/null 2>&1
systemctl disable ufw >/dev/null 2>&1
elif command -v rc-service >/dev/null 2>&1; then
rc-service firewalld stop >/dev/null 2>&1
rc-update del firewalld default >/dev/null 2>&1
rc-service ufw stop >/dev/null 2>&1
rc-update del ufw default >/dev/null 2>&1
fi
iptables -P INPUT ACCEPT >/dev/null 2>&1
iptables -P FORWARD ACCEPT >/dev/null 2>&1
iptables -P OUTPUT ACCEPT >/dev/null 2>&1
if command -v ip6tables >/dev/null 2>&1; then
ip6tables -P INPUT ACCEPT >/dev/null 2>&1
ip6tables -P FORWARD ACCEPT >/dev/null 2>&1
ip6tables -P OUTPUT ACCEPT >/dev/null 2>&1
fi
}
enable_network_tuning(){
[ "$1" = "del" ] && return
modprobe tcp_bbr >/dev/null 2>&1
cat > /etc/sysctl.d/99-proxy-tuning.conf <<EOF
fs.file-max = 2000000
fs.inotify.max_user_instances = 8192
fs.inotify.max_user_watches = 524288
net.ipv4.ip_forward = 1
net.ipv4.conf.all.forwarding = 1
net.ipv4.conf.default.forwarding = 1
net.ipv4.conf.all.route_localnet = 1
net.ipv6.conf.all.forwarding = 1
net.ipv6.conf.default.forwarding = 1
net.ipv6.conf.lo.forwarding = 1
net.ipv6.conf.all.disable_ipv6 = 0
net.ipv6.conf.default.disable_ipv6 = 0
net.ipv6.conf.lo.disable_ipv6 = 0
net.ipv4.ip_local_port_range = 1024 65535
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
net.ipv4.tcp_timestamps = 1
net.ipv4.tcp_syncookies = 1
net.ipv4.tcp_retries1 = 3
net.ipv4.tcp_retries2 = 5
net.ipv4.tcp_orphan_retries = 3
net.ipv4.tcp_syn_retries = 3
net.ipv4.tcp_synack_retries = 3
net.ipv4.tcp_tw_reuse = 1
net.ipv4.tcp_fin_timeout = 10
net.ipv4.tcp_max_tw_buckets = 200000
net.ipv4.tcp_max_syn_backlog = 262144
net.core.netdev_max_backlog = 262144
net.core.somaxconn = 65535
net.ipv4.tcp_keepalive_time = 180
net.ipv4.tcp_keepalive_probes = 3
net.ipv4.tcp_keepalive_intvl = 20
net.ipv4.tcp_fastopen = 3
net.ipv4.tcp_autocorking = 0
net.ipv4.tcp_slow_start_after_idle = 0
net.ipv4.tcp_no_metrics_save = 1
net.ipv4.tcp_ecn = 0
net.ipv4.tcp_frto = 0
net.ipv4.tcp_mtu_probing = 1
net.ipv4.tcp_sack = 1
net.ipv4.tcp_window_scaling = 1
net.ipv4.tcp_adv_win_scale = -2
net.ipv4.tcp_moderate_rcvbuf = 1
net.core.rmem_default = 1048576
net.core.wmem_default = 1048576
net.core.rmem_max = 67108864
net.core.wmem_max = 67108864
net.ipv4.tcp_rmem = 8192 262144 67108864
net.ipv4.tcp_wmem = 4096 65536 67108864
net.ipv4.tcp_mem = 65536 131072 262144
net.ipv4.tcp_notsent_lowat = 131072
net.ipv4.udp_rmem_min = 8192
net.ipv4.udp_wmem_min = 8192
net.ipv4.udp_mem = 65536 131072 262144
net.ipv4.ping_group_range = 0 2147483647
EOF
cat > /etc/security/limits.d/99-proxy-limits.conf <<EOF
* soft nofile 1000000
* hard nofile 1000000
root soft nofile 1000000
root hard nofile 1000000
EOF
sysctl --system >/dev/null 2>&1 || sysctl -p /etc/sysctl.d/99-proxy-tuning.conf >/dev/null 2>&1
if sysctl net.ipv4.tcp_available_congestion_control 2>/dev/null | grep -qw bbr; then
sysctl -w net.ipv4.tcp_congestion_control=bbr >/dev/null 2>&1
sysctl -w net.core.default_qdisc=fq >/dev/null 2>&1
fi
}
show_progress 33 "配置自动校时任务"
setup_time_sync_job "$1"
show_progress 35 "检查并关闭系统防火墙"
disable_system_firewall "$1"
show_progress 38 "应用网络参数和BBR优化"
enable_network_tuning "$1"
repair_dns_if_needed "$1"
case " $PROXY_SELECTED_KEYS " in *" vlpt "*) vlp=yes ;; esac
case " $PROXY_SELECTED_KEYS " in *" vmpt "*) vmp=yes; vmag=yes ;; esac
case " $PROXY_SELECTED_KEYS " in *" vwpt "*) vwp=yes; vmag=yes ;; esac
case " $PROXY_SELECTED_KEYS " in *" hypt "*) hyp=yes ;; esac
case " $PROXY_SELECTED_KEYS " in *" tupt "*) tup=yes ;; esac
case " $PROXY_SELECTED_KEYS " in *" xhpt "*) xhp=yes ;; esac
case " $PROXY_SELECTED_KEYS " in *" vxpt "*) vxp=yes ;; esac
case " $PROXY_SELECTED_KEYS " in *" anpt "*) anp=yes ;; esac
case " $PROXY_SELECTED_KEYS " in *" sspt "*) ssp=yes ;; esac
case " $PROXY_SELECTED_KEYS " in *" arpt "*) arp=yes ;; esac
case " $PROXY_SELECTED_KEYS " in *" sopt "*) sop=yes ;; esac
case " $PROXY_SELECTED_KEYS " in *" warp "*) wap=yes ;; esac
protocol_requested=no
if [ "$vwp" = yes ] || [ "$sop" = yes ] || [ "$vxp" = yes ] || [ "$ssp" = yes ] || [ "$vlp" = yes ] || [ "$vmp" = yes ] || [ "$hyp" = yes ] || [ "$tup" = yes ] || [ "$xhp" = yes ] || [ "$anp" = yes ] || [ "$arp" = yes ]; then
protocol_requested=yes
fi
if find /proc/*/exe -type l 2>/dev/null | grep -E '/proc/[0-9]+/exe' | xargs -r readlink 2>/dev/null | grep -Eq 'agsbx/(s|x)' || pgrep -f 'agsbx/(s|x)' >/dev/null 2>&1; then
if [ "$1" = "rep" ]; then
[ "$vwp" = yes ] || [ "$sop" = yes ] || [ "$vxp" = yes ] || [ "$ssp" = yes ] || [ "$vlp" = yes ] || [ "$vmp" = yes ] || [ "$hyp" = yes ] || [ "$tup" = yes ] || [ "$xhp" = yes ] || [ "$anp" = yes ] || [ "$arp" = yes ] || { echo "提示：rep重置协议时，请在脚本前至少设置一个协议变量哦，再见！💣"; exit; }
fi
else
[ "$1" = "del" ] || [ "$1" = "list" ] || [ "$1" = "port" ] || [ "$1" = "upx" ] || [ "$1" = "ups" ] || [ "$1" = "res" ] || [ "$vwp" = yes ] || [ "$sop" = yes ] || [ "$vxp" = yes ] || [ "$ssp" = yes ] || [ "$vlp" = yes ] || [ "$vmp" = yes ] || [ "$hyp" = yes ] || [ "$tup" = yes ] || [ "$xhp" = yes ] || [ "$anp" = yes ] || [ "$arp" = yes ] || { echo "提示：未安装一键节点脚本，请在脚本前至少设置一个协议变量。"; exit; }
fi
export uuid=${uuid:-''}
export port_vl_re=${vlpt:-''}
export port_vm_ws=${vmpt:-''}
export port_vw=${vwpt:-''}
export port_hy2=${hypt:-''}
export port_tu=${tupt:-''}
export port_xh=${xhpt:-''}
export port_vx=${vxpt:-''}
export port_an=${anpt:-''}
export port_ar=${arpt:-''}
export port_ss=${sspt:-''}
export port_so=${sopt:-''}
export ym_vl_re=${reym:-''}
export cdnym=${cdnym:-''}
export argo=${argo:-''}
export ARGO_DOMAIN=${agn:-''}
export ARGO_AUTH=${agk:-''}
export ippz=${ippz:-''}
export warp=${warp:-''}
export name=${name:-''}
requested_ports=""
for requested_port in "$port_vl_re" "$port_vm_ws" "$port_vw" "$port_hy2" "$port_tu" "$port_xh" "$port_vx" "$port_an" "$port_ar" "$port_ss" "$port_so"; do
[ -n "$requested_port" ] || continue
if ! port_valid "$requested_port"; then echo "协议端口 $requested_port 无效，请输入 1-65535 之间的数字。"; exit 1; fi
case " $requested_ports " in *" $requested_port "*) echo "多个协议使用了相同端口 $requested_port，请更换后重试。"; exit 1 ;; esac
requested_ports="$requested_ports $requested_port"
done
if [ -n "$ym_vl_re" ] && ! printf '%s' "$ym_vl_re" | grep -Eq '^[A-Za-z0-9.-]+$'; then echo "Reality 域名格式无效。"; exit 1; fi
if [ -n "$cdnym" ] && ! printf '%s' "$cdnym" | grep -Eq '^[A-Za-z0-9.-]+$'; then echo "CDN 域名格式无效。"; exit 1; fi
if [ -n "${hyjpt:-}" ]; then
for jump_port in $hyjpt; do
case "$jump_port" in
*:*|*-*) jump_start=$(printf '%s' "$jump_port" | sed 's/[-:].*//'); jump_end=$(printf '%s' "$jump_port" | sed 's/.*[-:]//'); port_valid "$jump_start" && port_valid "$jump_end" && [ "$jump_start" -le "$jump_end" ] 2>/dev/null || { echo "HY2 跳跃端口范围 $jump_port 无效。"; exit 1; } ;;
*) port_valid "$jump_port" || { echo "HY2 跳跃端口 $jump_port 无效。"; exit 1; } ;;
esac
done
fi
SCRIPT_GITHUB_USER=${SCRIPT_GITHUB_USER:-zhonglianidc}
SCRIPT_GITHUB_REPO=${SCRIPT_GITHUB_REPO:-proxy}
SCRIPT_GITHUB_BRANCH=${SCRIPT_GITHUB_BRANCH:-main}
SCRIPT_RAW_BASE=${SCRIPT_RAW_BASE:-https://raw.githubusercontent.com/${SCRIPT_GITHUB_USER}/${SCRIPT_GITHUB_REPO}/${SCRIPT_GITHUB_BRANCH}}
v46url="https://icanhazip.com"
proxyurl="${SCRIPT_RAW_BASE}/proxy.sh"
showmode(){
echo "一键节点脚本生成"
echo "主脚本：bash <(curl -Ls ${proxyurl})"
echo "备用命令：bash <(wget -qO- ${proxyurl})"
echo ""
echo "快捷命令："
echo "  proxy list        显示节点信息"
echo "  proxy port        交互修改节点端口"
echo "  proxy rep         重置并重新生成协议"
echo "  proxy upx         更新 Xray 内核到固定版本"
echo "  proxy ups         更新 Sing-box 内核"
echo "  proxy res         重启节点服务"
echo "  proxy del         卸载脚本"
echo "  ippz=4 proxy list 只显示 IPv4 节点"
echo "  ippz=6 proxy list 只显示 IPv6 节点"
echo ""
echo "首次安装后如 proxy 快捷命令未生效，请重新连接 SSH。"
echo "---------------------------------------------------------"
echo
}
echo "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
echo "一键节点脚本生成"
echo "当前版本：$SCRIPT_VERSION"
echo "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
hostname=$(uname -a | awk '{print $2}')
op=$(cat /etc/redhat-release 2>/dev/null || cat /etc/os-release 2>/dev/null | grep -i pretty_name | cut -d '"' -f2)
[ -z "$(systemd-detect-virt 2>/dev/null)" ] && vi=$(virt-what 2>/dev/null) || vi=$(systemd-detect-virt 2>/dev/null)
case $(uname -m) in
arm64|aarch64) cpu=arm64;;
amd64|x86_64) cpu=amd64;;
*) echo "目前脚本不支持$(uname -m)架构" && exit
esac
if [ "$1" != "del" ]; then
mkdir -p "$HOME/agsbx"
[ -f sbx_update ] || touch sbx_update
fi
is_valid_ipv4(){
printf '%s\n' "$1" | awk -F. '
BEGIN { valid = 1 }
NF != 4 { valid = 0 }
{
  for (i = 1; i <= 4; i++) {
    if ($i !~ /^[0-9]+$/ || $i < 0 || $i > 255) valid = 0
  }
}
END { exit valid ? 0 : 1 }
' >/dev/null 2>&1
}
is_valid_ipv6(){
printf '%s\n' "$1" | awk '
/[^0-9A-Fa-f:]/ || index($0, ":::") || $0 !~ /:/ { exit 1 }
{
  value=$0; compressed=gsub(/::/, "::", value)
  if (compressed > 1) exit 1
  n=split($0, part, ":")
  nonempty=0
  for (i=1; i<=n; i++) {
    if (length(part[i]) > 4) exit 1
    if (part[i] != "") nonempty++
  }
  if (compressed == 0 && nonempty != 8) exit 1
  if (compressed == 1 && nonempty >= 8) exit 1
  if (nonempty < 1) exit 1
}
' >/dev/null 2>&1
}
is_valid_server_ip(){
check_ip=${1#\[}
check_ip=${check_ip%\]}
is_valid_ipv4 "$check_ip" || is_valid_ipv6 "$check_ip"
}
clean_ip_response(){
printf '%s' "$1" | tr -d '[:space:]' | head -c 64
}
fetch_ip_url(){
ip_family="$1"
ip_url="$2"
ip_result=""
if command -v curl >/dev/null 2>&1; then
ip_result=$(curl -fsS -"$ip_family" --max-time 4 -k "$ip_url" 2>/dev/null || true)
elif command -v wget >/dev/null 2>&1; then
ip_result=$(timeout 5 wget -"$ip_family" --tries=1 -qO- "$ip_url" 2>/dev/null || true)
fi
clean_ip_response "$ip_result"
}
detect_public_ipv4(){
for ip_url in https://ipinfo.io/ip https://api.ipify.org https://icanhazip.com https://ifconfig.me/ip; do
ip_candidate=$(fetch_ip_url 4 "$ip_url")
if is_valid_ipv4 "$ip_candidate"; then
printf '%s' "$ip_candidate"
return 0
fi
done
return 1
}
detect_public_ipv6(){
for ip_url in https://api64.ipify.org https://icanhazip.com https://ifconfig.me/ip; do
ip_candidate=$(fetch_ip_url 6 "$ip_url")
if is_valid_ipv6 "$ip_candidate"; then
printf '%s' "$ip_candidate"
return 0
fi
done
return 1
}
v4v6(){
v4=$(detect_public_ipv4 2>/dev/null || true)
v6=$(detect_public_ipv6 2>/dev/null || true)
v4dq=$( (command -v curl >/dev/null 2>&1 && curl -s4m5 -k https://myip.ipip.net/ | awk -F'来自于：' '{print $2}' 2>/dev/null) || (command -v wget >/dev/null 2>&1 && timeout 3 wget -4 --tries=2 -qO- https://myip.ipip.net/ | awk -F'来自于：' '{print $2}' 2>/dev/null) )
v6dq=$( (command -v curl >/dev/null 2>&1 && curl -s6m5 -k https://ip.fm | sed -n 's/.*Location: //p' 2>/dev/null) || (command -v wget >/dev/null 2>&1 && timeout 3 wget -6 --tries=2 -qO- https://ip.fm | grep '<span class="has-text-grey-light">Location:' | tail -n1 | sed -E 's/.*>Location: <\/span>([^<]+)<.*/\1/' 2>/dev/null) )
}
country_code_cn(){
case "$(printf '%s' "$1" | tr '[:lower:]' '[:upper:]')" in
CN) echo "中国" ;; HK) echo "香港" ;; MO) echo "澳门" ;; TW) echo "台湾" ;;
US) echo "美国" ;; DE) echo "德国" ;; JP) echo "日本" ;; SG) echo "新加坡" ;;
KR) echo "韩国" ;; GB|UK) echo "英国" ;; FR) echo "法国" ;; NL) echo "荷兰" ;;
CA) echo "加拿大" ;; AU) echo "澳大利亚" ;; BR) echo "巴西" ;; RU) echo "俄罗斯" ;;
IN) echo "印度" ;; TH) echo "泰国" ;; VN) echo "越南" ;; MY) echo "马来西亚" ;;
ID) echo "印度尼西亚" ;; PH) echo "菲律宾" ;; TR) echo "土耳其" ;; AE) echo "阿联酋" ;;
*) echo "" ;;
esac
}
geo_country(){
geo_ip="$1"
geo_country_name=""
geo_country_code=""
if command -v curl >/dev/null 2>&1; then
geo_info=$(curl -s --max-time 6 "https://ipinfo.io/${geo_ip}/json" 2>/dev/null)
geo_country_code=$(printf '%s' "$geo_info" | sed -n 's/.*"country"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
[ -n "$geo_country_code" ] && geo_country_name=$(country_code_cn "$geo_country_code")
[ -z "$geo_country_name" ] && geo_country_name=$(curl -s --max-time 6 "https://ipwho.is/${geo_ip}?lang=zh-CN" 2>/dev/null | sed -n 's/.*"country"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
[ -z "$geo_country_name" ] && geo_country_name=$(curl -s --max-time 6 "http://ip-api.com/json/${geo_ip}?fields=country&lang=zh-CN" 2>/dev/null | sed -n 's/.*"country"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
elif command -v wget >/dev/null 2>&1; then
if timeout --help 2>/dev/null | grep -q -- '--foreground'; then
geo_info=$(timeout --foreground 6 wget -qO- "https://ipinfo.io/${geo_ip}/json" 2>/dev/null)
geo_country_code=$(printf '%s' "$geo_info" | sed -n 's/.*"country"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
[ -n "$geo_country_code" ] && geo_country_name=$(country_code_cn "$geo_country_code")
[ -z "$geo_country_name" ] && geo_country_name=$(timeout --foreground 6 wget -qO- "https://ipwho.is/${geo_ip}?lang=zh-CN" 2>/dev/null | sed -n 's/.*"country"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
[ -z "$geo_country_name" ] && geo_country_name=$(timeout --foreground 6 wget -qO- "http://ip-api.com/json/${geo_ip}?fields=country&lang=zh-CN" 2>/dev/null | sed -n 's/.*"country"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
else
geo_info=$(timeout 6 wget -qO- "https://ipinfo.io/${geo_ip}/json" 2>/dev/null)
geo_country_code=$(printf '%s' "$geo_info" | sed -n 's/.*"country"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
[ -n "$geo_country_code" ] && geo_country_name=$(country_code_cn "$geo_country_code")
[ -z "$geo_country_name" ] && geo_country_name=$(timeout 6 wget -qO- "https://ipwho.is/${geo_ip}?lang=zh-CN" 2>/dev/null | sed -n 's/.*"country"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
[ -z "$geo_country_name" ] && geo_country_name=$(timeout 6 wget -qO- "http://ip-api.com/json/${geo_ip}?fields=country&lang=zh-CN" 2>/dev/null | sed -n 's/.*"country"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
fi
fi
printf '%s' "$geo_country_name"
}
warpsx(){
warpurl=$( (command -v curl >/dev/null 2>&1 && curl -sm5 -k https://warp.xijp.eu.org 2>/dev/null) || (command -v wget >/dev/null 2>&1 && timeout 3 wget --tries=2 -qO- https://warp.xijp.eu.org 2>/dev/null) )
if [ -z "$warpurl" ] || printf '%s' "$warpurl" | grep -q html; then
wpv6='2606:4700:110:8d8d:1845:c39f:2dd5:a03a'
pvk='52cuYFgCJXp0LAq7+nWJIbCXXgU9eGggOc+Hlfz5u6A='
res='[215, 69, 233]'
else
pvk=$(echo "$warpurl" | awk -F'：' '/Private_key/{print $2}' | xargs)
wpv6=$(echo "$warpurl" | awk -F'：' '/IPV6/{print $2}' | xargs)
res=$(echo "$warpurl" | awk -F'：' '/reserved/{print $2}' | xargs)
fi
if [ -n "$name" ]; then
sxname=$name-
echo "$sxname" > "$HOME/agsbx/name"
echo
echo "所有节点名称前缀：$name"
fi
v4v6
if echo "$v6" | grep -q '^2a09' || echo "$v4" | grep -q '^104.28'; then
s1outtag=direct; s2outtag=direct; x1outtag=direct; x2outtag=direct; xip='"::/0", "0.0.0.0/0"'; sip='"::/0", "0.0.0.0/0"'; wap=warpargo
echo; echo "请注意：你已安装了warp"
else
if [ "$wap" != yes ]; then
s1outtag=direct; s2outtag=direct; x1outtag=direct; x2outtag=direct; xip='"::/0", "0.0.0.0/0"'; sip='"::/0", "0.0.0.0/0"'; wap=warpargo
else
case "$warp" in
""|sx|xs) s1outtag=warp-out; s2outtag=warp-out; x1outtag=warp-out; x2outtag=warp-out; xip='"::/0", "0.0.0.0/0"'; sip='"::/0", "0.0.0.0/0"'; wap=warp ;;
s ) s1outtag=warp-out; s2outtag=warp-out; x1outtag=direct; x2outtag=direct; xip='"::/0", "0.0.0.0/0"'; sip='"::/0", "0.0.0.0/0"'; wap=warp ;;
s4) s1outtag=warp-out; s2outtag=direct; x1outtag=direct; x2outtag=direct; xip='"::/0", "0.0.0.0/0"'; sip='"0.0.0.0/0"'; wap=warp ;;
s6) s1outtag=warp-out; s2outtag=direct; x1outtag=direct; x2outtag=direct; xip='"::/0", "0.0.0.0/0"'; sip='"::/0"'; wap=warp ;;
x ) s1outtag=direct; s2outtag=direct; x1outtag=warp-out; x2outtag=warp-out; xip='"::/0", "0.0.0.0/0"'; sip='"::/0", "0.0.0.0/0"'; wap=warp ;;
x4) s1outtag=direct; s2outtag=direct; x1outtag=warp-out; x2outtag=direct; xip='"0.0.0.0/0"'; sip='"::/0", "0.0.0.0/0"'; wap=warp ;;
x6) s1outtag=direct; s2outtag=direct; x1outtag=warp-out; x2outtag=direct; xip='"::/0"'; sip='"::/0", "0.0.0.0/0"'; wap=warp ;;
s4x4|x4s4) s1outtag=warp-out; s2outtag=direct; x1outtag=warp-out; x2outtag=direct; xip='"0.0.0.0/0"'; sip='"0.0.0.0/0"'; wap=warp ;;
s4x6|x6s4) s1outtag=warp-out; s2outtag=direct; x1outtag=warp-out; x2outtag=direct; xip='"::/0"'; sip='"0.0.0.0/0"'; wap=warp ;;
s6x4|x4s6) s1outtag=warp-out; s2outtag=direct; x1outtag=warp-out; x2outtag=direct; xip='"0.0.0.0/0"'; sip='"::/0"'; wap=warp ;;
s6x6|x6s6) s1outtag=warp-out; s2outtag=direct; x1outtag=warp-out; x2outtag=direct; xip='"::/0"'; sip='"::/0"'; wap=warp ;;
sx4|x4s) s1outtag=warp-out; s2outtag=warp-out; x1outtag=warp-out; x2outtag=direct; xip='"0.0.0.0/0"'; sip='"::/0", "0.0.0.0/0"'; wap=warp ;;
sx6|x6s) s1outtag=warp-out; s2outtag=warp-out; x1outtag=warp-out; x2outtag=direct; xip='"::/0"'; sip='"::/0", "0.0.0.0/0"'; wap=warp ;;
xs4|s4x) s1outtag=warp-out; s2outtag=direct; x1outtag=warp-out; x2outtag=warp-out; xip='"::/0", "0.0.0.0/0"'; sip='"0.0.0.0/0"'; wap=warp ;;
xs6|s6x) s1outtag=warp-out; s2outtag=direct; x1outtag=warp-out; x2outtag=warp-out; xip='"::/0", "0.0.0.0/0"'; sip='"::/0"'; wap=warp ;;
* ) s1outtag=direct; s2outtag=direct; x1outtag=direct; x2outtag=direct; xip='"::/0", "0.0.0.0/0"'; sip='"::/0", "0.0.0.0/0"'; wap=warpargo ;;
esac
fi
fi
case "$warp" in *x4*) wxryx='ForceIPv4' ;; *x6*) wxryx='ForceIPv6' ;; *) wxryx='ForceIPv6v4' ;; esac
if command -v curl >/dev/null 2>&1; then
curl -s4m5 -k "$v46url" >/dev/null 2>&1 && v4_ok=true
elif command -v wget >/dev/null 2>&1; then
timeout 3 wget -4 --tries=2 -qO- "$v46url" >/dev/null 2>&1 && v4_ok=true
fi
if command -v curl >/dev/null 2>&1; then
curl -s6m5 -k "$v46url" >/dev/null 2>&1 && v6_ok=true
elif command -v wget >/dev/null 2>&1; then
timeout 3 wget -6 --tries=2 -qO- "$v46url" >/dev/null 2>&1 && v6_ok=true
fi
if [ "$v4_ok" = true ] && [ "$v6_ok" = true ]; then
case "$warp" in *s4*) sbyx='prefer_ipv4' ;; *) sbyx='prefer_ipv6' ;; esac
case "$warp" in *x4*) xryx='ForceIPv4v6' ;; *x*) xryx='ForceIPv6v4' ;; *) xryx='ForceIPv4v6' ;; esac
elif [ "$v4_ok" = true ] && [ "$v6_ok" != true ]; then
case "$warp" in *s4*|x) sbyx='ipv4_only' ;; *) sbyx='prefer_ipv6' ;; esac
case "$warp" in *x4*) xryx='ForceIPv4' ;; *x*) xryx='ForceIPv6v4' ;; *) xryx='ForceIPv4v6' ;; esac
elif [ "$v4_ok" != true ] && [ "$v6_ok" = true ]; then
case "$warp" in *s6*|x) sbyx='ipv6_only' ;; *) sbyx='prefer_ipv4' ;; esac
case "$warp" in *x6*) xryx='ForceIPv6' ;; *x*) xryx='ForceIPv4v6' ;; *) xryx='ForceIPv6v4' ;; esac
fi
}
download_file(){
url="$1"
out="$2"
(command -v curl >/dev/null 2>&1 && curl -fL -o "$out" -# --retry 2 --connect-timeout 10 --max-time 180 "$url") || (command -v wget >/dev/null 2>&1 && timeout 180 wget -O "$out" --timeout=20 --tries=2 "$url")
}
verify_checksum_file(){
checksum_file="$1"
archive_file="$2"
asset_name="$3"
expected_hash=$(grep -F "$asset_name" "$checksum_file" 2>/dev/null | grep -Eo '[0-9A-Fa-f]{64}' | head -n 1)
[ -n "$expected_hash" ] || expected_hash=$(grep -i 'SHA2-256\|SHA256' "$checksum_file" 2>/dev/null | grep -Eo '[0-9A-Fa-f]{64}' | head -n 1)
[ -n "$expected_hash" ] || return 2
actual_hash=$(sha256sum "$archive_file" 2>/dev/null | awk '{print $1}')
[ "$(printf '%s' "$actual_hash" | tr 'A-F' 'a-f')" = "$(printf '%s' "$expected_hash" | tr 'A-F' 'a-f')" ]
}
github_latest_tag(){
repo="$1"
api="https://api.github.com/repos/${repo}/releases/latest"
tag=""
if command -v curl >/dev/null 2>&1; then
tag=$(curl -fsSL "$api" 2>/dev/null | tr -d '\r\n' | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)
elif command -v wget >/dev/null 2>&1; then
tag=$(wget -qO- "$api" 2>/dev/null | tr -d '\r\n' | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)
fi
if [ -z "$tag" ] && command -v curl >/dev/null 2>&1; then
tag=$(curl -Ls -o /dev/null -w '%{url_effective}' "https://github.com/${repo}/releases/latest" | awk -F/ '{print $NF}')
fi
echo "$tag"
}
upxray(){
case "$cpu" in
amd64) xray_file='Xray-linux-64.zip' ;;
arm64) xray_file='Xray-linux-arm64-v8a.zip' ;;
*) echo "Xray does not support $(uname -m) architecture yet"; return 1 ;;
esac
xray_tag="$XRAY_VERSION"
case "$xray_tag" in v*) ;; *) xray_tag="v$xray_tag" ;; esac
url="https://github.com/XTLS/Xray-core/releases/download/${xray_tag}/${xray_file}"
tmpdir="$HOME/agsbx/xray_tmp"
rm -rf "$tmpdir" && mkdir -p "$tmpdir"
archive="$tmpdir/xray.zip"
echo "Downloading pinned official Xray core (${xray_tag}): $url"
download_file "$url" "$archive" || { echo "Xray download failed"; rm -rf "$tmpdir"; return 1; }
checksum="$tmpdir/xray.dgst"
if download_file "${url}.dgst" "$checksum" >/dev/null 2>&1; then
verify_checksum_file "$checksum" "$archive" "$xray_file"; checksum_rc=$?
[ "$checksum_rc" = 0 ] || { echo "Xray SHA256 checksum validation failed"; rm -rf "$tmpdir"; return 1; }
else
echo "Xray checksum file unavailable; continuing with executable validation."
fi
unzip -o -q "$archive" -d "$tmpdir" || { echo "Xray unzip failed"; rm -rf "$tmpdir"; return 1; }
[ -f "$tmpdir/xray" ] || { echo "Xray binary was not found in archive"; rm -rf "$tmpdir"; return 1; }
chmod +x "$tmpdir/xray"
"$tmpdir/xray" version >/dev/null 2>&1 || { echo "Xray binary validation failed"; rm -rf "$tmpdir"; return 1; }
mv -f "$tmpdir/xray" "$HOME/agsbx/xray.new" && mv -f "$HOME/agsbx/xray.new" "$HOME/agsbx/xray" || { rm -rf "$tmpdir"; return 1; }
rm -rf "$tmpdir"
sbcore=$("$HOME/agsbx/xray" version 2>/dev/null | awk '/^Xray/{print $2}')
echo "Installed pinned official Xray core: $sbcore"
}
upsingbox(){
case "$cpu" in
amd64|arm64)
if command -v apk >/dev/null 2>&1; then
singbox_suffix="linux-${cpu}-musl"
else
singbox_suffix="linux-${cpu}"
fi
;;
*) echo "Sing-box does not support $(uname -m) architecture yet"; return 1 ;;
esac
singbox_tag="$SINGBOX_VERSION"
case "$singbox_tag" in v*) ;; *) singbox_tag="v$singbox_tag" ;; esac
singbox_version=${singbox_tag#v}
url="https://github.com/SagerNet/sing-box/releases/download/${singbox_tag}/sing-box-${singbox_version}-${singbox_suffix}.tar.gz"
tmpdir="$HOME/agsbx/singbox_tmp"
rm -rf "$tmpdir" && mkdir -p "$tmpdir"
archive="$tmpdir/sing-box.tar.gz"
echo "Downloading pinned official Sing-box core (${singbox_tag}): $url"
download_file "$url" "$archive" || { echo "Sing-box download failed"; rm -rf "$tmpdir"; return 1; }
checksum="$tmpdir/sing-box-checksums.txt"
checksum_url="https://github.com/SagerNet/sing-box/releases/download/${singbox_tag}/sing-box-${singbox_version}-checksums.txt"
if download_file "$checksum_url" "$checksum" >/dev/null 2>&1; then
verify_checksum_file "$checksum" "$archive" "sing-box-${singbox_version}-${singbox_suffix}.tar.gz"; checksum_rc=$?
[ "$checksum_rc" = 0 ] || { echo "Sing-box SHA256 checksum validation failed"; rm -rf "$tmpdir"; return 1; }
else
echo "Sing-box checksum file unavailable; continuing with executable validation."
fi
tar -xzf "$archive" -C "$tmpdir" || { echo "Sing-box extract failed"; rm -rf "$tmpdir"; return 1; }
bin=$(find "$tmpdir" -type f -name sing-box | head -n 1)
[ -n "$bin" ] || { echo "Sing-box binary was not found in archive"; rm -rf "$tmpdir"; return 1; }
chmod +x "$bin"
"$bin" version >/dev/null 2>&1 || { echo "Sing-box binary validation failed"; rm -rf "$tmpdir"; return 1; }
mv -f "$bin" "$HOME/agsbx/sing-box.new" && mv -f "$HOME/agsbx/sing-box.new" "$HOME/agsbx/sing-box" || { rm -rf "$tmpdir"; return 1; }
rm -rf "$tmpdir"
sbcore=$("$HOME/agsbx/sing-box" version 2>/dev/null | awk '/version/{print $NF}')
echo "Installed pinned official Sing-box core: $sbcore"
}
insuuid(){
if [ -z "$uuid" ] && [ ! -e "$HOME/agsbx/uuid" ]; then
if [ -e "$HOME/agsbx/sing-box" ]; then
uuid=$("$HOME/agsbx/sing-box" generate uuid)
else
uuid=$("$HOME/agsbx/xray" uuid)
fi
echo "$uuid" > "$HOME/agsbx/uuid"
elif [ -n "$uuid" ]; then
echo "$uuid" > "$HOME/agsbx/uuid"
fi
uuid=$(cat "$HOME/agsbx/uuid")
echo "UUID密码：$uuid"
}
inssocks5auth(){
if [ ! -e "$HOME/agsbx/socks5_auth" ]; then
socks5_auth=$(tr -dc 'A-Za-z0-9' < /dev/urandom 2>/dev/null | head -c 12)
[ ${#socks5_auth} -lt 12 ] && socks5_auth=$(date +%s%N | sha256sum | tr -dc 'A-Za-z0-9' | head -c 12)
echo "$socks5_auth" > "$HOME/agsbx/socks5_auth"
fi
socks5_auth=$(cat "$HOME/agsbx/socks5_auth")
}
random_url_token(){
token=$(tr -dc 'A-Za-z0-9' < /dev/urandom 2>/dev/null | head -c 32)
if [ ${#token} -lt 32 ]; then
if command -v openssl >/dev/null 2>&1; then
token=$(openssl rand -hex 24 2>/dev/null)
else
token=$(date +%s%N | sha256sum | awk '{print $1}')
fi
fi
printf '%s\n' "$token"
}
showqrcode(){
qrtext="$1"
qrname="$2"
[ -z "$qrname" ] && qrname="node"
if ! command -v qrencode >/dev/null 2>&1; then
if command -v apt-get >/dev/null 2>&1; then
prepare_apt_noninteractive
apt_run 180 update -y >/dev/null 2>&1 || true
apt_run 180 install -y qrencode >/dev/null 2>&1 || true
elif command -v apk >/dev/null 2>&1; then
apk add --no-cache qrencode >/dev/null 2>&1
elif command -v yum >/dev/null 2>&1; then
yum install -y qrencode >/dev/null 2>&1
elif command -v dnf >/dev/null 2>&1; then
dnf install -y qrencode >/dev/null 2>&1
fi
fi
if command -v qrencode >/dev/null 2>&1; then
mkdir -p "$HOME/agsbx/qrcodes"
chmod 700 "$HOME/agsbx" "$HOME/agsbx/qrcodes" 2>/dev/null || true
qrfile="$HOME/agsbx/qrcodes/${qrname}.png"
printf '%s\n' "$qrtext" > "$HOME/agsbx/qrcodes/${qrname}.txt"
chmod 600 "$HOME/agsbx/qrcodes/${qrname}.txt" 2>/dev/null || true
if command -v timeout >/dev/null 2>&1; then
timeout 10 qrencode -t PNG -m 2 -s 6 -l L -o "$qrfile" "$qrtext" 2>/dev/null || echo "节点信息汇总页图片生成失败，请使用上方节点分享链接手动导入。"
else
qrencode -t PNG -m 2 -s 6 -l L -o "$qrfile" "$qrtext" 2>/dev/null || echo "节点信息汇总页图片生成失败，请使用上方节点分享链接手动导入。"
fi
[ -s "$qrfile" ] && echo "$qrfile"
else
echo "qrencode 未安装，节点信息汇总页将只保留分享链接。"
fi
}
html_escape(){
printf '%s' "$1" | sed 's/\&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g; s/"/\&quot;/g'
}
qr_display_name(){
case "$1" in
vless-xhttp-reality) echo "Vless XHTTP Reality" ;;
vless-xhttp) echo "Vless XHTTP" ;;
vless-xhttp-cdn) echo "Vless XHTTP CDN" ;;
vless-ws) echo "Vless WS" ;;
vless-ws-cdn) echo "Vless WS CDN" ;;
vless-reality) echo "Vless TCP Reality Vision" ;;
shadowsocks) echo "Shadowsocks" ;;
vmess-ws) echo "Vmess WS" ;;
vmess-ws-cdn) echo "Vmess WS CDN" ;;
anytls) echo "AnyTLS" ;;
anytls-reality) echo "AnyTLS Reality" ;;
hysteria2) echo "Hysteria2" ;;
tuic5) echo "Tuic5" ;;
socks5) echo "Socks5" ;;
argo-vmess-tls) echo "Argo Vmess TLS" ;;
argo-vless-tls) echo "Argo Vless TLS" ;;
argo-vmess) echo "Argo Vmess" ;;
argo-vless) echo "Argo Vless" ;;
*) echo "$1" ;;
esac
}
generate_qr_index(){
qrdir="$HOME/agsbx/qrcodes"
indexfile="$qrdir/index.html"
[ -d "$qrdir" ] || return
cat > "$indexfile" <<'EOF'
<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>节点信息汇总</title>
<style>
*{box-sizing:border-box}
body{margin:0;background:#0b1020;color:#eef3ff;font-family:Arial,"Microsoft YaHei",sans-serif}
.wrap{max-width:1120px;margin:0 auto;padding:24px}
.head{display:flex;align-items:flex-end;justify-content:space-between;gap:14px;margin-bottom:18px;border-bottom:1px solid #243153;padding-bottom:14px}
h1{font-size:26px;margin:0 0 6px}
.tip{color:#a9b8d6;margin:0;font-size:14px}
.badge{border:1px solid #2f477b;color:#93c5fd;border-radius:999px;padding:6px 10px;font-size:13px;white-space:nowrap}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(280px,1fr));gap:16px}
.card{background:#121a33;border:1px solid #26345f;border-radius:8px;padding:14px;box-shadow:0 10px 26px rgba(0,0,0,.22)}
.socks-card{grid-column:1/-1}
.sub-card{grid-column:1/-1}
.compact-card{padding-top:13px}
.card-head{display:flex;justify-content:center;margin-bottom:12px}
.compact-head{display:flex;align-items:center;justify-content:space-between;gap:12px;margin-bottom:8px}
.protocol-pill{color:#c4b5fd;background:#1d1739;border:1px solid #4c3b82;border-radius:999px;padding:5px 10px;font-size:12px;line-height:1;white-space:nowrap}
.qrbox{min-height:248px;display:flex;align-items:center;justify-content:center;margin-bottom:12px}
img{width:220px;height:220px;object-fit:contain;background:#fff;padding:8px;border-radius:6px;display:block}
.noqr{width:220px;min-height:120px;border:1px dashed #36527f;border-radius:6px;color:#fbbf24;display:flex;align-items:center;justify-content:center;text-align:center;padding:14px;background:#0c1328}
.socks-layout{display:grid;gap:10px}
.socks-info{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:8px;margin-bottom:12px}
.socks-info div{border:1px solid #263b6c;background:#0c1328;border-radius:7px;padding:9px 10px;min-width:0}
.socks-info span{display:block;color:#94a3b8;font-size:12px;margin-bottom:5px}
.socks-info strong{display:block;color:#86efac;font-size:13px;word-break:break-all}
.socks-fields{display:grid;gap:10px}
.label{font-size:12px;color:#facc15;margin-bottom:6px}
.copy-row{display:flex;align-items:center;justify-content:space-between;gap:10px;margin-bottom:6px}
.copy-btn{border:1px solid #2f477b;background:#17244a;color:#dbeafe;border-radius:6px;padding:7px 10px;font-size:12px;cursor:pointer}
.copy-btn.done{border-color:#22c55e;color:#86efac;background:#12351f}
textarea{width:100%;min-height:126px;resize:vertical;border:1px solid #2d3b68;border-radius:6px;background:#0c1328;color:#86efac;padding:10px;font-size:12px;line-height:1.45}
.socks-card textarea{min-height:46px}
.sub-card textarea{min-height:48px;overflow:hidden}
@media(max-width:720px){.wrap{padding:16px}.head{display:block}.badge{display:inline-block;margin-top:10px}.socks-info{grid-template-columns:1fr 1fr}img{width:200px;height:200px}.noqr{width:200px}}
</style>
</head>
<body>
<div class="wrap">
<div class="head">
<div>
<h1>节点信息汇总</h1>
<p class="tip">请使用网页浏览器打开本页找回节点信息；支持扫码的协议会显示二维码。Socks5 不生成二维码。</p>
</div>
<div class="badge">一键节点脚本生成</div>
</div>
<div class="grid">
EOF
socks_txt=""
for qrtxt in "$qrdir"/*.txt; do
[ -f "$qrtxt" ] || continue
qrbase=$(basename "$qrtxt" .txt)
if [ "$qrbase" = "socks5" ]; then
socks_txt="$qrtxt"
continue
fi
qrpng="$qrdir/$qrbase.png"
qrtxt="$qrdir/$qrbase.txt"
qrlink=$(cat "$qrtxt" 2>/dev/null)
escname=$(html_escape "$qrbase")
display_name=$(qr_display_name "$qrbase")
escdisplay=$(html_escape "$display_name")
esclink=$(html_escape "$qrlink")
cat >> "$indexfile" <<EOF
<div class="card">
<div class="card-head"><div class="protocol-pill">$escname</div></div>
<div class="qrbox">
EOF
if [ -f "$qrpng" ]; then
cat >> "$indexfile" <<EOF
<img src="$escname.png" alt="$escname">
EOF
else
cat >> "$indexfile" <<'EOF'
<div class="noqr">该协议不生成二维码<br>请使用下方节点信息</div>
EOF
fi
cat >> "$indexfile" <<EOF
</div>
<div class="copy-row"><div class="label">节点分享链接</div><button class="copy-btn" type="button" data-copy="node-$escname">复制</button></div>
<textarea id="node-$escname" readonly>$esclink</textarea>
</div>
EOF
done
if [ -n "$socks_txt" ] && [ -f "$socks_txt" ]; then
qrbase="socks5"
escname="socks5"
qrlink=$(cat "$socks_txt" 2>/dev/null)
esclink=$(html_escape "$qrlink")
SOCKS5_IP=$(html_escape "$(sed -n 's/^客户端IP：//p' "$socks_txt" | head -n 1)")
SOCKS5_PORT=$(html_escape "$(sed -n 's/^端口号：//p' "$socks_txt" | head -n 1)")
SOCKS5_USER=$(html_escape "$(sed -n 's/^用户名：//p' "$socks_txt" | head -n 1)")
SOCKS5_PASS=$(html_escape "$(sed -n 's/^密码：//p' "$socks_txt" | head -n 1)")
SOCKS5_FP=$(html_escape "$(sed -n 's/^指纹浏览器格式：//p' "$socks_txt" | head -n 1)")
SOCKS5_LINK=$(html_escape "$(sed -n 's/^节点分享链接：//p' "$socks_txt" | head -n 1)")
cat >> "$indexfile" <<EOF
<div class="card socks-card compact-card">
<div class="compact-head"><div class="label">Socks5 节点信息</div></div>
<div class="socks-layout">
<div class="socks-info">
<div><span>客户端IP</span><strong>$SOCKS5_IP</strong></div>
<div><span>端口号</span><strong>$SOCKS5_PORT</strong></div>
<div><span>用户名</span><strong>$SOCKS5_USER</strong></div>
<div><span>密码</span><strong>$SOCKS5_PASS</strong></div>
</div>
<div class="socks-fields">
<div>
<div class="copy-row"><div class="label">指纹浏览器格式</div><button class="copy-btn" type="button" data-copy="socks-format">复制</button></div>
<textarea id="socks-format" readonly>$SOCKS5_FP</textarea>
</div>
<div>
<div class="copy-row"><div class="label">节点分享链接</div><button class="copy-btn" type="button" data-copy="socks-link">复制</button></div>
<textarea id="socks-link" readonly>$SOCKS5_LINK</textarea>
</div>
</div>
</div>
</div>
EOF
fi
clash_sub_url=$(qr_index_web_url 2>/dev/null | sed 's#/qrcodes/index.html#/clmi.yaml#')
if [ -n "$clash_sub_url" ]; then
esc_clash_sub_url=$(html_escape "$clash_sub_url")
cat >> "$indexfile" <<EOF
<div class="card sub-card compact-card">
<div class="compact-head"><div class="label">Clash/Mihomo 订阅链接</div><button class="copy-btn" type="button" data-copy="clash-sub">复制</button></div>
<textarea id="clash-sub" readonly>$esc_clash_sub_url</textarea>
</div>
EOF
fi
cat >> "$indexfile" <<'EOF'
</div>
</div>
<script>
document.querySelectorAll("[data-copy]").forEach(function(button){
  button.addEventListener("click", function(){
    var target = document.getElementById(button.getAttribute("data-copy"));
    if (!target) return;
    var value = target.value;
    function done(){
      button.textContent = "已复制";
      button.classList.add("done");
      setTimeout(function(){button.textContent = "复制"; button.classList.remove("done");}, 1600);
    }
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(value).then(done).catch(function(){
        target.select();
        document.execCommand("copy");
        done();
      });
    } else {
      target.select();
      document.execCommand("copy");
      done();
    }
  });
});
</script>
</body>
</html>
EOF
}
qr_web_url(){
qrname="$1"
showsubport=$(cat "$HOME/agsbx/subport.log" 2>/dev/null)
showsubtoken=$(cat "$HOME/agsbx/subtoken.log" 2>/dev/null)
subip=$(cat "$HOME/agsbx/server_ip.log" 2>/dev/null)
[ -n "$showsubport" ] || return 1
[ -n "$showsubtoken" ] || return 1
[ -n "$subip" ] || return 1
echo "http://$subip:$showsubport/$showsubtoken/qrcodes/${qrname}.png"
}
qr_index_web_url(){
showsubport=$(cat "$HOME/agsbx/subport.log" 2>/dev/null)
showsubtoken=$(cat "$HOME/agsbx/subtoken.log" 2>/dev/null)
subip=$(cat "$HOME/agsbx/server_ip.log" 2>/dev/null)
[ -n "$showsubport" ] || return 1
[ -n "$showsubtoken" ] || return 1
[ -n "$subip" ] || return 1
echo "http://$subip:$showsubport/$showsubtoken/qrcodes/index.html"
}
save_node_info(){
node_name="$1"
node_info="$2"
[ -z "$node_name" ] && node_name="node"
mkdir -p "$HOME/agsbx/qrcodes"
printf '%s\n' "$node_info" > "$HOME/agsbx/qrcodes/${node_name}.txt"
chmod 700 "$HOME/agsbx" "$HOME/agsbx/qrcodes" 2>/dev/null || true
chmod 600 "$HOME/agsbx/qrcodes/${node_name}.txt" 2>/dev/null || true
generate_qr_index
}
print_section(){
printf '\n\033[1;36m%s\033[0m\n' "============================================================"
printf '\033[1;36m%s\033[0m\n' ">> $1"
printf '\033[1;36m%s\033[0m\n' "============================================================"
}
print_link(){
plink_title="$1"
plink_url="$2"
plink_name="$3"
[ -z "$plink_url" ] && return
[ -z "$plink_name" ] && plink_name=$(printf '%s' "$plink_url" | sha256sum | awk '{print substr($1,1,16)}')
printf '\033[1;33m%s\033[0m\n' "$plink_title"
printf '\033[0;32m%s\033[0m\n' "$plink_url"
save_node_info "$plink_name" "$plink_url"
qr_path=$(showqrcode "$plink_url" "$plink_name" | tail -n 1)
if [ -n "$qr_path" ] && [ -s "$qr_path" ]; then
generate_qr_index
fi
echo
}
reality_candidates(){
cat <<EOF
www.openssl.org
www.hostdime.com
www.wolfram.com
www.hetzner.com
www.ovhcloud.com
www.debian.org
www.postgresql.org
www.intel.com
www.nvidia.com
www.amd.com
www.oracle.com
www.ibm.com
www.asus.com
www.microchip.com
www.arm.com
www.analog.com
www.mathworks.com
www.leaseweb.com
www.datapacket.com
EOF
}
reality_target_priority(){
case "$1" in
www.openssl.org|www.hostdime.com|www.wolfram.com|www.hetzner.com|www.ovhcloud.com|www.debian.org|www.postgresql.org) echo 0 ;;
*) echo 1 ;;
esac
}
reality_target_ms(){
rt_domain="$1"
rt_start=$(date +%s%3N 2>/dev/null || date +%s)
if command -v timeout >/dev/null 2>&1; then
rt_out=$(timeout 4 openssl s_client -connect "$rt_domain:443" -servername "$rt_domain" -tls1_3 -alpn h2 </dev/null 2>&1)
else
rt_out=$(openssl s_client -connect "$rt_domain:443" -servername "$rt_domain" -tls1_3 -alpn h2 </dev/null 2>&1)
fi
rt_rc=$?
rt_end=$(date +%s%3N 2>/dev/null || date +%s)
[ "$rt_rc" = 0 ] || return 1
echo "$rt_out" | grep -qi 'TLSv1.3' || return 1
echo "$rt_out" | grep -qi 'Verify return code: 0' || return 1
rt_ms=$((rt_end - rt_start))
[ "$rt_ms" -ge 0 ] 2>/dev/null || return 1
echo "$rt_ms"
}
reality_target_probe(){
rt_probe_domain="$1"
[ -x "$HOME/agsbx/xray" ] || return 2
command -v curl >/dev/null 2>&1 || return 2
rt_probe_dir=$(mktemp -d "${TMPDIR:-/tmp}/proxy-reality.XXXXXX") || return 2
rt_probe_server_port=$(allocate_port) || { rm -rf "$rt_probe_dir"; return 2; }
rt_probe_socks_port=$(allocate_port) || { rm -rf "$rt_probe_dir"; return 2; }
while [ "$rt_probe_socks_port" = "$rt_probe_server_port" ]; do
rt_probe_socks_port=$(allocate_port) || { rm -rf "$rt_probe_dir"; return 2; }
done
rt_probe_uuid=$(cat /proc/sys/kernel/random/uuid 2>/dev/null)
rt_probe_keys=$($HOME/agsbx/xray x25519 2>/dev/null)
rt_probe_private=$(printf '%s\n' "$rt_probe_keys" | awk -F: '/PrivateKey|Private key/ {sub(/^[[:space:]]*/, "", $2); print $2; exit}')
rt_probe_password=$(printf '%s\n' "$rt_probe_keys" | awk -F: '/Password|PublicKey|Public key/ {sub(/^[[:space:]]*/, "", $2); print $2; exit}')
rt_probe_sid=$(date +%s%N | sha256sum | cut -c 1-8)
if [ -z "$rt_probe_uuid" ] || [ -z "$rt_probe_private" ] || [ -z "$rt_probe_password" ]; then
rm -rf "$rt_probe_dir"
return 2
fi
cat > "$rt_probe_dir/server.json" <<EOF
{"log":{"loglevel":"warning"},"inbounds":[{"listen":"127.0.0.1","port":$rt_probe_server_port,"protocol":"vless","settings":{"clients":[{"id":"$rt_probe_uuid","flow":"xtls-rprx-vision"}],"decryption":"none"},"streamSettings":{"network":"tcp","security":"reality","realitySettings":{"dest":"$rt_probe_domain:443","serverNames":["$rt_probe_domain"],"privateKey":"$rt_probe_private","shortIds":["$rt_probe_sid"]}}}],"outbounds":[{"protocol":"freedom","tag":"direct"}]}
EOF
cat > "$rt_probe_dir/client.json" <<EOF
{"log":{"loglevel":"warning"},"inbounds":[{"listen":"127.0.0.1","port":$rt_probe_socks_port,"protocol":"socks","settings":{"auth":"noauth","udp":false}}],"outbounds":[{"protocol":"vless","settings":{"vnext":[{"address":"127.0.0.1","port":$rt_probe_server_port,"users":[{"id":"$rt_probe_uuid","encryption":"none","flow":"xtls-rprx-vision"}]}]},"streamSettings":{"network":"tcp","security":"reality","realitySettings":{"fingerprint":"chrome","serverName":"$rt_probe_domain","password":"$rt_probe_password","shortId":"$rt_probe_sid","spiderX":"/"}}}]}
EOF
$HOME/agsbx/xray run -config "$rt_probe_dir/server.json" > "$rt_probe_dir/server.log" 2>&1 &
rt_probe_server_pid=$!
sleep 1
if ! kill -0 "$rt_probe_server_pid" 2>/dev/null; then
rm -rf "$rt_probe_dir"
return 1
fi
$HOME/agsbx/xray run -config "$rt_probe_dir/client.json" > "$rt_probe_dir/client.log" 2>&1 &
rt_probe_client_pid=$!
sleep 1
rt_probe_code=""
for rt_probe_url in https://cp.cloudflare.com/generate_204 https://www.gstatic.com/generate_204; do
rt_probe_code=$(curl -4 -sS --max-time 8 --socks5-hostname "127.0.0.1:$rt_probe_socks_port" -o /dev/null -w '%{http_code}' "$rt_probe_url" 2>/dev/null || true)
[ "$rt_probe_code" = 204 ] && break
done
kill "$rt_probe_client_pid" "$rt_probe_server_pid" 2>/dev/null || true
wait "$rt_probe_client_pid" "$rt_probe_server_pid" 2>/dev/null || true
rm -rf "$rt_probe_dir"
[ "$rt_probe_code" = 204 ]
}
select_reality_domain(){
if ! openssl s_client -help 2>&1 | grep -q -- '-tls1_3'; then
echo "当前系统的 OpenSSL 不支持 TLS 1.3，无法检测 REALITY 候选域名，已停止安装。" >&2
echo "请先备份数据，换用 Ubuntu 22.04 LTS 或 Debian 12（或更新版本），再重新运行脚本。" >&2
return 1
fi
best_domain=""
best_ms=""
echo "正在检测 Reality 候选域名，请稍等..." >&2
rt_rank_file=$(mktemp "${TMPDIR:-/tmp}/proxy-reality-rank.XXXXXX") || return 1
rt_sorted_file=$(mktemp "${TMPDIR:-/tmp}/proxy-reality-sort.XXXXXX") || { rm -f "$rt_rank_file"; return 1; }
for rt_domain in $(reality_candidates); do
rt_ms=$(reality_target_ms "$rt_domain" 2>/dev/null || true)
if [ -n "$rt_ms" ]; then
echo "  可用: $rt_domain ${rt_ms}ms" >&2
rt_priority=$(reality_target_priority "$rt_domain")
printf '%s %s %s\n' "$rt_priority" "$rt_ms" "$rt_domain" >> "$rt_rank_file"
if [ -z "$best_ms" ] || [ "$rt_ms" -lt "$best_ms" ] 2>/dev/null; then
best_domain="$rt_domain"
best_ms="$rt_ms"
fi
fi
done
if [ -z "$best_domain" ]; then
rm -f "$rt_rank_file" "$rt_sorted_file"
echo "Reality候选域名 TLS 检测全部失败，已停止安装，避免生成不可用节点。" >&2
return 1
fi
sort -n -k1,1 -k2,2 "$rt_rank_file" > "$rt_sorted_file"
if [ -x "$HOME/agsbx/xray" ] && command -v curl >/dev/null 2>&1; then
echo "正在进行 Reality 真实握手验证..." >&2
while read -r rt_priority rt_ms rt_domain; do
[ -n "$rt_domain" ] || continue
if reality_target_probe "$rt_domain"; then
rm -f "$rt_rank_file" "$rt_sorted_file"
if [ "$rt_priority" = 0 ]; then rt_level="优先候选"; else rt_level="备用候选"; fi
echo "Reality优选域名：$rt_domain (${rt_ms}ms，$rt_level，真实握手通过)" >&2
echo "$rt_domain"
return 0
fi
echo "  跳过: $rt_domain（Reality 握手失败）" >&2
done < "$rt_sorted_file"
rm -f "$rt_rank_file" "$rt_sorted_file"
echo "Reality候选域名真实握手全部失败，已停止安装，避免生成不可用节点。" >&2
return 1
fi
rm -f "$rt_rank_file" "$rt_sorted_file"
echo "Reality优选域名：$best_domain (${best_ms}ms，仅完成 TLS 检测)" >&2
echo "$best_domain"
}
installxray(){
echo
echo "=========启用xray内核========="
mkdir -p "$HOME/agsbx/xrk"
if [ ! -e "$HOME/agsbx/xray" ]; then
upxray || return 1
fi
cat > "$HOME/agsbx/xr.json" <<EOF
{
  "log": {
  "loglevel": "none"
  },
  "dns": {
    "disableFallback": false,
    "servers": [
      {"address":"https+local://1.1.1.1/dns-query","timeoutMs":1000},
      {"address":"https+local://8.8.8.8/dns-query","timeoutMs":2000}
    ]
  },
  "inbounds": [
EOF
insuuid
if [ -n "$xhp" ] || [ -n "$vlp" ]; then
if [ -z "$ym_vl_re" ]; then
ym_vl_re=$(select_reality_domain) || return 1
fi
echo "$ym_vl_re" > "$HOME/agsbx/ym_vl_re"
echo "Reality域名：$ym_vl_re"
if [ ! -e "$HOME/agsbx/xrk/private_key" ]; then
key_pair=$("$HOME/agsbx/xray" x25519)
private_key=$(echo "$key_pair" | awk -F':' '/PrivateKey/ {print $2}' | xargs)
public_key=$(echo "$key_pair" | awk -F':' '/Password/ {print $2}' | xargs)
short_id=$(date +%s%N | sha256sum | cut -c 1-8)
echo "$private_key" > "$HOME/agsbx/xrk/private_key"
echo "$public_key" > "$HOME/agsbx/xrk/public_key"
echo "$short_id" > "$HOME/agsbx/xrk/short_id"
fi
private_key_x=$(cat "$HOME/agsbx/xrk/private_key")
public_key_x=$(cat "$HOME/agsbx/xrk/public_key")
short_id_x=$(cat "$HOME/agsbx/xrk/short_id")
fi
if [ -n "$xhp" ] || [ -n "$vxp" ] || [ -n "$vwp" ]; then
if [ ! -e "$HOME/agsbx/xrk/dekey" ]; then
vlkey=$("$HOME/agsbx/xray" vlessenc)
dekey=$(echo "$vlkey" | grep '"decryption":' | sed -n '2p' | cut -d' ' -f2- | tr -d '"')
enkey=$(echo "$vlkey" | grep '"encryption":' | sed -n '2p' | cut -d' ' -f2- | tr -d '"')
echo "$dekey" > "$HOME/agsbx/xrk/dekey"
echo "$enkey" > "$HOME/agsbx/xrk/enkey"
fi
dekey=$(cat "$HOME/agsbx/xrk/dekey")
enkey=$(cat "$HOME/agsbx/xrk/enkey")
fi

if [ -n "$xhp" ]; then
xhp=xhpt
if [ -z "$port_xh" ] && [ ! -e "$HOME/agsbx/port_xh" ]; then
port_xh=$(allocate_port) || exit 1
echo "$port_xh" > "$HOME/agsbx/port_xh"
elif [ -n "$port_xh" ]; then
echo "$port_xh" > "$HOME/agsbx/port_xh"
fi
port_xh=$(cat "$HOME/agsbx/port_xh")
echo "Vless-xhttp-reality-enc端口：$port_xh"
cat >> "$HOME/agsbx/xr.json" <<EOF
    {
      "tag":"xhttp-reality",
      "listen": "::",
      "port": ${port_xh},
      "protocol": "vless",
      "settings": {
        "clients": [
          {
            "id": "${uuid}"
          }
        ],
        "decryption": "${dekey}"
      },
      "streamSettings": {
        "network": "xhttp",
        "security": "reality",
        "realitySettings": {
          "fingerprint": "chrome",
          "target": "${ym_vl_re}:443",
          "serverNames": [
            "${ym_vl_re}"
          ],
          "privateKey": "$private_key_x",
          "shortIds": ["$short_id_x"]
        },
        "xhttpSettings": {
          "host": "",
          "path": "${uuid}-xh",
          "mode": "auto"
        }
      },
      "sniffing": {
        "enabled": true,
        "destOverride": ["http", "tls", "quic"],
        "metadataOnly": false
      }
    },
EOF
else
xhp=xhptargo
fi
if [ -n "$vxp" ]; then
vxp=vxpt
if [ -z "$port_vx" ] && [ ! -e "$HOME/agsbx/port_vx" ]; then
port_vx=$(allocate_port) || exit 1
echo "$port_vx" > "$HOME/agsbx/port_vx"
elif [ -n "$port_vx" ]; then
echo "$port_vx" > "$HOME/agsbx/port_vx"
fi
port_vx=$(cat "$HOME/agsbx/port_vx")
echo "Vless-xhttp-enc端口：$port_vx"
if [ -n "$cdnym" ]; then
echo "$cdnym" > "$HOME/agsbx/cdnym"
echo "80系CDN或者回源CDN的host域名 (确保IP已解析在CF域名)：$cdnym"
fi
cat >> "$HOME/agsbx/xr.json" <<EOF
    {
      "tag":"vless-xhttp",
      "listen": "::",
      "port": ${port_vx},
      "protocol": "vless",
      "settings": {
        "clients": [
          {
            "id": "${uuid}"
          }
        ],
        "decryption": "${dekey}"
      },
      "streamSettings": {
        "network": "xhttp",
        "xhttpSettings": {
          "host": "",
          "path": "${uuid}-vx",
          "mode": "auto"
        }
      },
        "sniffing": {
        "enabled": true,
        "destOverride": ["http", "tls", "quic"],
        "metadataOnly": false
      }
    },
EOF
else
vxp=vxptargo
fi
if [ -n "$vwp" ]; then
vwp=vwpt
if [ -z "$port_vw" ] && [ ! -e "$HOME/agsbx/port_vw" ]; then
port_vw=$(allocate_port) || exit 1
echo "$port_vw" > "$HOME/agsbx/port_vw"
elif [ -n "$port_vw" ]; then
echo "$port_vw" > "$HOME/agsbx/port_vw"
fi
port_vw=$(cat "$HOME/agsbx/port_vw")
echo "Vless-ws-enc端口：$port_vw"
if [ -n "$cdnym" ]; then
echo "$cdnym" > "$HOME/agsbx/cdnym"
echo "80系CDN或者回源CDN的host域名 (确保IP已解析在CF域名)：$cdnym"
fi
cat >> "$HOME/agsbx/xr.json" <<EOF
    {
      "tag":"vless-ws",
      "listen": "::",
      "port": ${port_vw},
      "protocol": "vless",
      "settings": {
        "clients": [
          {
            "id": "${uuid}"
          }
        ],
        "decryption": "${dekey}"
      },
      "streamSettings": {
        "network": "ws",
        "wsSettings": {
          "path": "${uuid}-vw"
        }
      },
        "sniffing": {
        "enabled": true,
        "destOverride": ["http", "tls", "quic"],
        "metadataOnly": false
      }
    },
EOF
else
vwp=vwptargo
fi
if [ -n "$vlp" ]; then
vlp=vlpt
echo "$vision" > "$HOME/agsbx/vision_mode"
if [ -z "$port_vl_re" ] && [ ! -e "$HOME/agsbx/port_vl_re" ]; then
port_vl_re=$(allocate_port) || exit 1
echo "$port_vl_re" > "$HOME/agsbx/port_vl_re"
elif [ -n "$port_vl_re" ]; then
echo "$port_vl_re" > "$HOME/agsbx/port_vl_re"
fi
port_vl_re=$(cat "$HOME/agsbx/port_vl_re")
echo "Vless-tcp-reality-v端口：$port_vl_re"
cat >> "$HOME/agsbx/xr.json" <<EOF
        {
            "tag":"reality-vision",
            "listen": "::",
            "port": $port_vl_re,
            "protocol": "vless",
            "settings": {
                "clients": [
                    {
                        "id": "${uuid}"$(if [ "$vision" = "y" ]; then printf ',\n                        "flow": "xtls-rprx-vision"'; fi)
                    }
                ],
                "decryption": "none"
            },
            "streamSettings": {
                "network": "tcp",
                "security": "reality",
                "realitySettings": {
                    "fingerprint": "chrome",
                    "dest": "${ym_vl_re}:443",
                    "serverNames": [
                      "${ym_vl_re}"
                    ],
                    "privateKey": "$private_key_x",
                    "shortIds": ["$short_id_x"]
                }
            },
          "sniffing": {
          "enabled": true,
          "destOverride": ["http", "tls", "quic"],
          "metadataOnly": false
      }
    },  
EOF
else
vlp=vlptargo
fi
}

installsb(){
echo
echo "=========启用Sing-box内核========="
if [ ! -e "$HOME/agsbx/sing-box" ]; then
upsingbox || return 1
fi
sb_dns_rules=
sb_dns_final=dns-cloudflare
sb_core_version=$("$HOME/agsbx/sing-box" version | awk 'NR==1 {print $3}')
if printf '%s\n' "$sb_core_version" | awk -F. '$1 == 1 && $2 >= 14 {ok=1} END {exit !ok}'; then
sb_dns_rules='"rules": [
      {"action":"evaluate","server":"dns-cloudflare","timeout":"1s"},
      {"match_response":true,"response_rcode":"NOERROR","action":"respond"},
      {"match_response":true,"response_rcode":"NXDOMAIN","action":"respond"}
    ],'
sb_dns_final=dns-google
else
echo "当前 Sing-box 内核不支持 DNS 自动切换，仅启用 Cloudflare DoH。"
fi
cat > "$HOME/agsbx/sb.json" <<EOF
{
"log": {
    "disabled": false,
    "level": "info",
    "timestamp": true
  },
  "dns": {
    "servers": [
      {
        "type": "https",
        "tag": "dns-cloudflare",
        "server": "1.1.1.1",
        "server_port": 443,
        "path": "/dns-query",
        "tls": {"enabled": true, "server_name": "cloudflare-dns.com"}
      },
      {
        "type": "https",
        "tag": "dns-google",
        "server": "8.8.8.8",
        "server_port": 443,
        "path": "/dns-query",
        "tls": {"enabled": true, "server_name": "dns.google"}
      }
    ],
    ${sb_dns_rules}
    "final": "${sb_dns_final}",
    "strategy": "prefer_ipv4"
  },
  "inbounds": [
EOF
insuuid
if [ ! -f "$HOME/agsbx/SHA256.txt" ]; then
command -v openssl >/dev/null 2>&1 && openssl ecparam -genkey -name prime256v1 -out "$HOME/agsbx/private.key" >/dev/null 2>&1
command -v openssl >/dev/null 2>&1 && openssl req -new -x509 -days 36500 -key "$HOME/agsbx/private.key" -out "$HOME/agsbx/cert.crt" -subj "/CN=www.bing.com" >/dev/null 2>&1
#if [ ! -f "$HOME/agsbx/private.key" ]; then
#echo "fc6dca8cfc4081102aa9655d0d4805c27d7266f605541d242ad66ad00a284a35" > "$HOME/agsbx/SHA256.txt"
#else
SHA256=$(openssl x509 -in $HOME/agsbx/cert.crt -outform DER | sha256sum | awk '{print $1}')
echo "$SHA256" > "$HOME/agsbx/SHA256.txt"
#fi
fi
if [ -n "$hyp" ]; then
hyp=hypt
if [ -z "$port_hy2" ] && [ ! -e "$HOME/agsbx/port_hy2" ]; then
port_hy2=$(allocate_port) || exit 1
echo "$port_hy2" > "$HOME/agsbx/port_hy2"
elif [ -n "$port_hy2" ]; then
echo "$port_hy2" > "$HOME/agsbx/port_hy2"
fi
port_hy2=$(cat "$HOME/agsbx/port_hy2")
echo "Hysteria2端口：$port_hy2"
cat >> "$HOME/agsbx/sb.json" <<EOF
    {
        "type": "hysteria2",
        "tag": "hy2-sb",
        "listen": "::",
        "listen_port": ${port_hy2},
        "users": [
            {
                "password": "${uuid}"
            }
        ],
        "ignore_client_bandwidth":false,
        "tls": {
            "enabled": true,
            "alpn": [
                "h3"
            ],
            "certificate_path": "$HOME/agsbx/cert.crt",
            "key_path": "$HOME/agsbx/private.key"
        }
    },
EOF
else
hyp=hyptargo
fi
if [ -n "$tup" ]; then
tup=tupt
if [ -z "$port_tu" ] && [ ! -e "$HOME/agsbx/port_tu" ]; then
port_tu=$(allocate_port) || exit 1
echo "$port_tu" > "$HOME/agsbx/port_tu"
elif [ -n "$port_tu" ]; then
echo "$port_tu" > "$HOME/agsbx/port_tu"
fi
port_tu=$(cat "$HOME/agsbx/port_tu")
echo "Tuic端口：$port_tu"
cat >> "$HOME/agsbx/sb.json" <<EOF
        {
            "type":"tuic",
            "tag": "tuic5-sb",
            "listen": "::",
            "listen_port": ${port_tu},
            "users": [
                {
                    "uuid": "${uuid}",
                    "password": "${uuid}"
                }
            ],
            "congestion_control": "bbr",
            "tls":{
                "enabled": true,
                "alpn": [
                    "h3"
                ],
                "certificate_path": "$HOME/agsbx/cert.crt",
                "key_path": "$HOME/agsbx/private.key"
            }
        },
EOF
else
tup=tuptargo
fi
if [ -n "$anp" ]; then
anp=anpt
if [ -z "$port_an" ] && [ ! -e "$HOME/agsbx/port_an" ]; then
port_an=$(allocate_port) || exit 1
echo "$port_an" > "$HOME/agsbx/port_an"
elif [ -n "$port_an" ]; then
echo "$port_an" > "$HOME/agsbx/port_an"
fi
port_an=$(cat "$HOME/agsbx/port_an")
echo "Anytls端口：$port_an"
cat >> "$HOME/agsbx/sb.json" <<EOF
        {
            "type":"anytls",
            "tag":"anytls-sb",
            "listen":"::",
            "listen_port":${port_an},
            "users":[
                {
                  "password":"${uuid}"
                }
            ],
            "padding_scheme":[],
            "tls":{
                "enabled": true,
                "certificate_path": "$HOME/agsbx/cert.crt",
                "key_path": "$HOME/agsbx/private.key"
            }
        },
EOF
else
anp=anptargo
fi
if [ -n "$arp" ]; then
arp=arpt
if [ -z "$ym_vl_re" ]; then
ym_vl_re=$(select_reality_domain) || return 1
fi
echo "$ym_vl_re" > "$HOME/agsbx/ym_vl_re"
echo "Reality域名：$ym_vl_re"
mkdir -p "$HOME/agsbx/sbk"
if [ ! -e "$HOME/agsbx/sbk/private_key" ]; then
key_pair=$("$HOME/agsbx/sing-box" generate reality-keypair)
private_key=$(echo "$key_pair" | awk '/PrivateKey/ {print $2}' | tr -d '"')
public_key=$(echo "$key_pair" | awk '/PublicKey/ {print $2}' | tr -d '"')
short_id=$("$HOME/agsbx/sing-box" generate rand --hex 4)
echo "$private_key" > "$HOME/agsbx/sbk/private_key"
echo "$public_key" > "$HOME/agsbx/sbk/public_key"
echo "$short_id" > "$HOME/agsbx/sbk/short_id"
fi
private_key_s=$(cat "$HOME/agsbx/sbk/private_key")
public_key_s=$(cat "$HOME/agsbx/sbk/public_key")
short_id_s=$(cat "$HOME/agsbx/sbk/short_id")
if [ -z "$port_ar" ] && [ ! -e "$HOME/agsbx/port_ar" ]; then
port_ar=$(allocate_port) || exit 1
echo "$port_ar" > "$HOME/agsbx/port_ar"
elif [ -n "$port_ar" ]; then
echo "$port_ar" > "$HOME/agsbx/port_ar"
fi
port_ar=$(cat "$HOME/agsbx/port_ar")
echo "Any-Reality端口：$port_ar"
cat >> "$HOME/agsbx/sb.json" <<EOF
        {
            "type":"anytls",
            "tag":"anyreality-sb",
            "listen":"::",
            "listen_port":${port_ar},
            "users":[
                {
                  "password":"${uuid}"
                }
            ],
            "padding_scheme":[],
            "tls": {
            "enabled": true,
            "server_name": "${ym_vl_re}",
             "reality": {
              "enabled": true,
              "handshake": {
              "server": "${ym_vl_re}",
              "server_port": 443
             },
             "private_key": "$private_key_s",
             "short_id": ["$short_id_s"]
            }
          }
        },
EOF
else
arp=arptargo
fi
if [ -n "$ssp" ]; then
ssp=sspt
if [ ! -e "$HOME/agsbx/sskey" ]; then
sskey=$(tr -dc 'A-Za-z0-9' < /dev/urandom 2>/dev/null | head -c 16)
echo "$sskey" > "$HOME/agsbx/sskey"
fi
if [ -z "$port_ss" ] && [ ! -e "$HOME/agsbx/port_ss" ]; then
port_ss=$(allocate_port) || exit 1
echo "$port_ss" > "$HOME/agsbx/port_ss"
elif [ -n "$port_ss" ]; then
echo "$port_ss" > "$HOME/agsbx/port_ss"
fi
sskey=$(cat "$HOME/agsbx/sskey")
port_ss=$(cat "$HOME/agsbx/port_ss")
echo "Shadowsocks端口：$port_ss"
cat >> "$HOME/agsbx/sb.json" <<EOF
        {
            "type": "shadowsocks",
            "tag":"ss",
            "listen": "::",
            "listen_port": $port_ss,
            "method": "aes-256-gcm",
            "password": "$sskey"
    },  
EOF
else
ssp=ssptargo
fi
}

xrsbvm(){
if [ -n "$vmp" ]; then
vmp=vmpt
if [ -z "$port_vm_ws" ] && [ ! -e "$HOME/agsbx/port_vm_ws" ]; then
port_vm_ws=$(allocate_port) || exit 1
echo "$port_vm_ws" > "$HOME/agsbx/port_vm_ws"
elif [ -n "$port_vm_ws" ]; then
echo "$port_vm_ws" > "$HOME/agsbx/port_vm_ws"
fi
port_vm_ws=$(cat "$HOME/agsbx/port_vm_ws")
echo "Vmess-ws端口：$port_vm_ws"
if [ -n "$cdnym" ]; then
echo "$cdnym" > "$HOME/agsbx/cdnym"
echo "80系CDN或者回源CDN的host域名 (确保IP已解析在CF域名)：$cdnym"
fi
if [ -e "$HOME/agsbx/xr.json" ]; then
cat >> "$HOME/agsbx/xr.json" <<EOF
        {
            "tag": "vmess-xr",
            "listen": "::",
            "port": ${port_vm_ws},
            "protocol": "vmess",
            "settings": {
                "clients": [
                    {
                        "id": "${uuid}"
                    }
                ]
            },
            "streamSettings": {
                "network": "ws",
                "security": "none",
                "wsSettings": {
                  "path": "${uuid}-vm"
            }
        },
            "sniffing": {
            "enabled": true,
            "destOverride": ["http", "tls", "quic"],
            "metadataOnly": false
            }
         }, 
EOF
else
cat >> "$HOME/agsbx/sb.json" <<EOF
{
        "type": "vmess",
        "tag": "vmess-sb",
        "listen": "::",
        "listen_port": ${port_vm_ws},
        "users": [
            {
                "uuid": "${uuid}",
                "alterId": 0
            }
        ],
        "transport": {
            "type": "ws",
            "path": "${uuid}-vm",
            "max_early_data":2048,
            "early_data_header_name": "Sec-WebSocket-Protocol"
        }
    },
EOF
fi
else
vmp=vmptargo
fi
}

xrsbso(){
if [ -n "$sop" ]; then
sop=sopt
if [ -z "$port_so" ] && [ ! -e "$HOME/agsbx/port_so" ]; then
port_so=$(allocate_port) || exit 1
echo "$port_so" > "$HOME/agsbx/port_so"
elif [ -n "$port_so" ]; then
echo "$port_so" > "$HOME/agsbx/port_so"
fi
port_so=$(cat "$HOME/agsbx/port_so")
inssocks5auth
echo "Socks5端口：$port_so"
if [ -e "$HOME/agsbx/xr.json" ]; then
cat >> "$HOME/agsbx/xr.json" <<EOF
        {
         "tag": "socks5-xr",
         "port": ${port_so},
         "listen": "::",
         "protocol": "socks",
         "settings": {
            "auth": "password",
             "accounts": [
               {
               "user": "${socks5_auth}",
               "pass": "${socks5_auth}"
               }
            ],
            "udp": true
          },
            "sniffing": {
            "enabled": true,
            "destOverride": ["http", "tls", "quic"],
            "metadataOnly": false
            }
         }, 
EOF
else
cat >> "$HOME/agsbx/sb.json" <<EOF
    {
      "tag": "socks5-sb",
      "type": "socks",
      "listen": "::",
      "listen_port": ${port_so},
      "users": [
      {
      "username": "${socks5_auth}",
      "password": "${socks5_auth}"
      }
     ]
    },
EOF
fi
else
sop=soptargo
fi
}

xrsbout(){
if [ -e "$HOME/agsbx/xr.json" ]; then
sed -i '${s/,\s*$//}' "$HOME/agsbx/xr.json"
cat >> "$HOME/agsbx/xr.json" <<EOF
  ],
  "outbounds": [
    {
      "protocol": "freedom",
      "tag": "direct",
      "settings": {
      "domainStrategy":"${xryx}"
     }
    },
    {
      "tag": "x-warp-out",
      "protocol": "wireguard",
      "settings": {
        "secretKey": "${pvk}",
        "address": [
          "172.16.0.2/32",
          "${wpv6}/128"
        ],
        "peers": [
          {
            "publicKey": "bmXOC+F1FxEMF9dyiK2H5/1SUtzH0JuVo51h2wPfgyo=",
            "allowedIPs": [
              "0.0.0.0/0",
              "::/0"
            ],
            "endpoint": "${xendip}:2408"
          }
        ],
        "reserved": ${res}
        }
    },
    {
      "tag":"warp-out",
      "protocol":"freedom",
        "settings":{
        "domainStrategy":"${wxryx}"
       },
       "proxySettings":{
       "tag":"x-warp-out"
     }
}
  ],
  "routing": {
    "domainStrategy": "IPOnDemand",
    "rules": [
      {
        "type": "field",
        "ip": [ ${xip} ],
        "network": "tcp,udp",
        "outboundTag": "${x1outtag}"
      },
      {
        "type": "field",
        "network": "tcp,udp",
        "outboundTag": "${x2outtag}"
      }
    ]
  }
}
EOF
if ! "$HOME/agsbx/xray" run -test -c "$HOME/agsbx/xr.json" >/dev/null 2>&1; then
echo "Xray 配置检查失败，已停止启动。"
"$HOME/agsbx/xray" run -test -c "$HOME/agsbx/xr.json"
return 1
fi
if pidof systemd >/dev/null 2>&1 && [ "$(id -u 2>/dev/null)" = "0" ]; then
cat > /etc/systemd/system/xr.service <<EOF
[Unit]
Description=xr service
After=network.target
[Service]
Type=simple
NoNewPrivileges=yes
TimeoutStartSec=0
ExecStart=/root/agsbx/xray run -c /root/agsbx/xr.json
Restart=on-failure
RestartSec=5s
StandardOutput=journal
StandardError=journal
[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload >/dev/null 2>&1
systemctl enable xr >/dev/null 2>&1
systemctl start xr >/dev/null 2>&1 || { systemctl status xr --no-pager -l; return 1; }
elif command -v rc-service >/dev/null 2>&1 && [ "$(id -u 2>/dev/null)" = "0" ]; then
cat > /etc/init.d/xray <<EOF
#!/sbin/openrc-run
description="xr service"
command="/root/agsbx/xray"
command_args="run -c /root/agsbx/xr.json"
command_background=yes
pidfile="/run/xray.pid"
command_background="yes"
depend() {
need net
}
EOF
chmod +x /etc/init.d/xray >/dev/null 2>&1
rc-update add xray default >/dev/null 2>&1
rc-service xray start >/dev/null 2>&1 || return 1
else
nohup "$HOME/agsbx/xray" run -c "$HOME/agsbx/xr.json" >/dev/null 2>&1 &
fi
fi
if [ -e "$HOME/agsbx/sb.json" ]; then
sed -i '${s/,\s*$//}' "$HOME/agsbx/sb.json"
cat >> "$HOME/agsbx/sb.json" <<EOF
  ],
  "outbounds": [
    {
      "type": "direct",
      "tag": "direct"
    }
  ],
  "endpoints": [
    {
      "type": "wireguard",
      "tag": "warp-out",
      "address": [
        "172.16.0.2/32",
        "${wpv6}/128"
      ],
      "private_key": "${pvk}",
      "peers": [
        {
          "address": "${sendip}",
          "port": 2408,
          "public_key": "bmXOC+F1FxEMF9dyiK2H5/1SUtzH0JuVo51h2wPfgyo=",
          "allowed_ips": [
            "0.0.0.0/0",
            "::/0"
          ],
          "reserved": $res
        }
      ]
    }
  ],
  "route": {
    "default_domain_resolver": "dns-cloudflare",
    "rules": [
       {
          "action": "sniff"
        },
       {
        "action": "resolve",
         "strategy": "${sbyx}"
       },
      {
        "ip_cidr": [ ${sip} ],         
        "outbound": "${s1outtag}"
      }
    ],
    "final": "${s2outtag}"
  }
}
EOF
if ! "$HOME/agsbx/sing-box" check -c "$HOME/agsbx/sb.json" >/dev/null 2>&1; then
echo "Sing-box 配置检查失败，已停止启动。"
"$HOME/agsbx/sing-box" check -c "$HOME/agsbx/sb.json"
return 1
fi
if pidof systemd >/dev/null 2>&1 && [ "$(id -u 2>/dev/null)" = "0" ]; then
cat > /etc/systemd/system/sb.service <<EOF
[Unit]
Description=sb service
After=network.target
[Service]
Type=simple
NoNewPrivileges=yes
TimeoutStartSec=0
ExecStart=/root/agsbx/sing-box run -c /root/agsbx/sb.json
Restart=on-failure
RestartSec=5s
StandardOutput=journal
StandardError=journal
[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload >/dev/null 2>&1
systemctl enable sb >/dev/null 2>&1
systemctl start sb >/dev/null 2>&1 || { systemctl status sb --no-pager -l; return 1; }
elif command -v rc-service >/dev/null 2>&1 && [ "$(id -u 2>/dev/null)" = "0" ]; then
cat > /etc/init.d/sing-box <<EOF
#!/sbin/openrc-run
description="sb service"
command="/root/agsbx/sing-box"
command_args="run -c /root/agsbx/sb.json"
command_background=yes
pidfile="/run/sing-box.pid"
command_background="yes"
depend() {
need net
}
EOF
chmod +x /etc/init.d/sing-box >/dev/null 2>&1
rc-update add sing-box default >/dev/null 2>&1
rc-service sing-box start >/dev/null 2>&1 || return 1
else
nohup "$HOME/agsbx/sing-box" run -c "$HOME/agsbx/sb.json" >/dev/null 2>&1 &
fi
fi
}
ins(){
show_progress 42 "开始生成节点核心配置"
if [ "$hyp" != yes ] && [ "$tup" != yes ] && [ "$anp" != yes ] && [ "$arp" != yes ] && [ "$ssp" != yes ]; then
show_progress 45 "安装或检查 Xray 内核"
installxray || exit 1
show_progress 58 "生成 Xray 协议配置"
xrsbvm
xrsbso
show_progress 68 "配置出站和网络分流"
warpsx
xrsbout || exit 1
hyp="hyptargo"; tup="tuptargo"; anp="anptargo"; arp="arptargo"; ssp="ssptargo"
elif [ "$xhp" != yes ] && [ "$vlp" != yes ] && [ "$vxp" != yes ] && [ "$vwp" != yes ]; then
show_progress 45 "安装或检查 Sing-box 内核"
installsb || exit 1
show_progress 58 "生成 Sing-box 协议配置"
xrsbvm
xrsbso
show_progress 68 "配置出站和网络分流"
warpsx
xrsbout || exit 1
xhp="xhptargo"; vlp="vlptargo"; vxp="vxptargo"; vwp="vwptargo"
else
show_progress 45 "安装或检查 Sing-box 内核"
installsb || exit 1
show_progress 55 "安装或检查 Xray 内核"
installxray || exit 1
show_progress 65 "生成协议配置"
xrsbvm
xrsbso
show_progress 72 "配置出站和网络分流"
warpsx
xrsbout || exit 1
fi
if [ -n "$argo" ] && [ -n "$vmag" ]; then
show_progress 76 "配置 Argo 隧道"
echo
echo "=========启用Cloudflared-argo内核========="
if [ ! -e "$HOME/agsbx/cloudflared" ]; then
argocore=$({ command -v curl >/dev/null 2>&1 && curl -Ls https://data.jsdelivr.com/v1/package/gh/cloudflare/cloudflared || wget -qO- https://data.jsdelivr.com/v1/package/gh/cloudflare/cloudflared; } | grep -Eo '"[0-9.]+"' | sed -n 1p | tr -d '",')
echo "下载Cloudflared-argo最新正式版内核：$argocore"
url="https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-$cpu"; out="$HOME/agsbx/cloudflared"; (command -v curl>/dev/null 2>&1 && curl -Lo "$out" -# --retry 2 "$url") || (command -v wget>/dev/null 2>&1 && timeout 3 wget -O "$out" --tries=2 "$url")
chmod +x "$HOME/agsbx/cloudflared"
fi
if [ "$argo" = "vmpt" ]; then argoport=$(cat "$HOME/agsbx/port_vm_ws" 2>/dev/null); echo "Vmess" > "$HOME/agsbx/vlvm"; elif [ "$argo" = "vwpt" ]; then argoport=$(cat "$HOME/agsbx/port_vw" 2>/dev/null); echo "Vless" > "$HOME/agsbx/vlvm"; fi; echo "$argoport" > "$HOME/agsbx/argoport.log"
if [ -n "${ARGO_DOMAIN}" ] && [ -n "${ARGO_AUTH}" ]; then
argoname='固定'
if pidof systemd >/dev/null 2>&1 && [ "$(id -u 2>/dev/null)" = "0" ]; then
cat > /etc/systemd/system/argo.service <<EOF
[Unit]
Description=argo service
After=network.target
[Service]
Type=simple
NoNewPrivileges=yes
TimeoutStartSec=0
ExecStart=/root/agsbx/cloudflared tunnel --no-autoupdate --edge-ip-version auto --protocol http2 run --token "${ARGO_AUTH}"
Restart=on-failure
RestartSec=5s
[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload >/dev/null 2>&1
systemctl enable argo >/dev/null 2>&1
systemctl start argo >/dev/null 2>&1
elif command -v rc-service >/dev/null 2>&1 && [ "$(id -u 2>/dev/null)" = "0" ]; then
cat > /etc/init.d/argo <<EOF
#!/sbin/openrc-run
description="argo service"
command="/root/agsbx/cloudflared tunnel"
command_args="--no-autoupdate --edge-ip-version auto --protocol http2 run --token ${ARGO_AUTH}"
pidfile="/run/argo.pid"
command_background="yes"
depend() {
need net
}
EOF
chmod +x /etc/init.d/argo >/dev/null 2>&1
rc-update add argo default >/dev/null 2>&1
rc-service argo start >/dev/null 2>&1
else
nohup "$HOME/agsbx/cloudflared" tunnel --no-autoupdate --edge-ip-version auto --protocol http2 run --token "${ARGO_AUTH}" >/dev/null 2>&1 &
fi
echo "${ARGO_DOMAIN}" > "$HOME/agsbx/sbargoym.log"
echo "${ARGO_AUTH}" > "$HOME/agsbx/sbargotoken.log"
else
argoname='临时'
nohup "$HOME/agsbx/cloudflared" tunnel --url http://localhost:$(cat $HOME/agsbx/argoport.log) --edge-ip-version auto --no-autoupdate --protocol http2 > $HOME/agsbx/argo.log 2>&1 &
fi
echo "申请Argo$argoname隧道中……请稍等"
sleep 15
if [ -n "${ARGO_DOMAIN}" ] && [ -n "${ARGO_AUTH}" ]; then
argodomain=$(cat "$HOME/agsbx/sbargoym.log" 2>/dev/null)
else
argodomain=$(grep -a trycloudflare.com "$HOME/agsbx/argo.log" 2>/dev/null | awk 'NR==2{print}' | awk -F// '{print $2}' | awk '{print $1}')
fi
if [ -n "${argodomain}" ]; then
echo "Argo$argoname隧道申请成功"
else
echo "Argo$argoname隧道申请失败，请稍后再试"
fi
fi
sleep 5
echo
if find /proc/*/exe -type l 2>/dev/null | grep -E '/proc/[0-9]+/exe' | xargs -r readlink 2>/dev/null | grep -Eq 'agsbx/(s|x)' || pgrep -f 'agsbx/(s|x)' >/dev/null 2>&1 ; then
[ -f ~/.bashrc ] || touch ~/.bashrc
sed -i '/# proxy-script begin/,/# proxy-script end/d; /检测到系统可能中断过.*一键节点脚本/d; /^export PATH="\$HOME\/bin:\$PATH"$/d' ~/.bashrc
SCRIPT_PATH="$HOME/bin/proxy"
mkdir -p "$HOME/bin"
(command -v curl >/dev/null 2>&1 && curl -sL "$proxyurl" -o "$SCRIPT_PATH") || (command -v wget >/dev/null 2>&1 && wget -qO "$SCRIPT_PATH" "$proxyurl")
chmod +x "$SCRIPT_PATH"
echo '# proxy-script begin' >> ~/.bashrc
if ! pidof systemd >/dev/null 2>&1 && ! command -v rc-service >/dev/null 2>&1; then
echo "if ! find /proc/*/exe -type l 2>/dev/null | grep -E '/proc/[0-9]+/exe' | xargs -r readlink 2>/dev/null | grep -Eq 'agsbx/(s|x)' && ! pgrep -f 'agsbx/(s|x)' >/dev/null 2>&1; then echo '检测到系统可能中断过，或者变量格式错误？建议在SSH对话框输入 reboot 重启下服务器。现在自动执行一键节点脚本的节点恢复操作，请稍等……'; sleep 6; export cfip="${cfip}" hyjpt="${hyjpt}" cdnym="${cdnym}" name="${name}" ippz="${ippz}" argo="${argo}" uuid="${uuid}" $wap="${warp}" $xhp="${port_xh}" $vxp="${port_vx}" $ssp="${port_ss}" $sop="${port_so}" $anp="${port_an}" $arp="${port_ar}" $vlp="${port_vl_re}" $vwp="${port_vw}" $vmp="${port_vm_ws}" $hyp="${port_hy2}" $tup="${port_tu}" reym="${ym_vl_re}" agn="${ARGO_DOMAIN}" agk="${ARGO_AUTH}"; bash "$HOME/bin/proxy"; fi" >> ~/.bashrc
fi
sed -i '/export PATH="\$HOME\/bin:\$PATH"/d' ~/.bashrc
echo 'export PATH="$HOME/bin:$PATH"' >> "$HOME/.bashrc"
[ "$(tail -n 1 ~/.bashrc 2>/dev/null)" = '# proxy-script end' ] || echo '# proxy-script end' >> ~/.bashrc
grep -qxF 'source ~/.bashrc' ~/.bash_profile 2>/dev/null || echo 'source ~/.bashrc' >> ~/.bash_profile
. ~/.bashrc 2>/dev/null
new_temp_file || return 1
cron_tmp="$proxy_tmp_file"
crontab -l 2>/dev/null > "$cron_tmp"
if ! pidof systemd >/dev/null 2>&1 && ! command -v rc-service >/dev/null 2>&1; then
sed -i '/agsbx\/sing-box/d' "$cron_tmp"
sed -i '/agsbx\/xray/d' "$cron_tmp"
if find /proc/*/exe -type l 2>/dev/null | grep -E '/proc/[0-9]+/exe' | xargs -r readlink 2>/dev/null | grep -q 'agsbx/s' || pgrep -f 'agsbx/s' >/dev/null 2>&1 ; then
echo '@reboot sleep 10 && /bin/sh -c "nohup $HOME/agsbx/sing-box run -c $HOME/agsbx/sb.json >/dev/null 2>&1 &"' >> "$cron_tmp"
fi
if find /proc/*/exe -type l 2>/dev/null | grep -E '/proc/[0-9]+/exe' | xargs -r readlink 2>/dev/null | grep -q 'agsbx/x' || pgrep -f 'agsbx/x' >/dev/null 2>&1 ; then
echo '@reboot sleep 10 && /bin/sh -c "nohup $HOME/agsbx/xray run -c $HOME/agsbx/xr.json >/dev/null 2>&1 &"' >> "$cron_tmp"
fi
fi
sed -i '/agsbx\/cloudflared/d' "$cron_tmp"
if [ -n "$argo" ] && [ -n "$vmag" ]; then
if [ -n "${ARGO_DOMAIN}" ] && [ -n "${ARGO_AUTH}" ]; then
if ! pidof systemd >/dev/null 2>&1 && ! command -v rc-service >/dev/null 2>&1; then
echo '@reboot sleep 10 && /bin/sh -c "nohup $HOME/agsbx/cloudflared tunnel --no-autoupdate --edge-ip-version auto --protocol http2 run --token $(cat $HOME/agsbx/sbargotoken.log 2>/dev/null) >/dev/null 2>&1 &"' >> "$cron_tmp"
fi
else
if command -v apk >/dev/null 2>&1; then
cat > /etc/local.d/alpineargosbx.start <<EOF
#!/bin/bash
sleep 10
nohup $HOME/agsbx/cloudflared tunnel --url http://localhost:\$(cat $HOME/agsbx/argoport.log) --edge-ip-version auto --no-autoupdate --protocol http2 > $HOME/agsbx/argo.log 2>&1 &
sleep 10
HOME="$HOME" $HOME/bin/proxy list >/dev/null 2>&1
EOF
chmod +x /etc/local.d/alpineargosbx.start
rc-update add local default >/dev/null 2>&1
else
echo '@reboot sleep 10 && /bin/bash -c "nohup $HOME/agsbx/cloudflared tunnel --url http://localhost:$(cat $HOME/agsbx/argoport.log) --edge-ip-version auto --no-autoupdate --protocol http2 > $HOME/agsbx/argo.log 2>&1 & sleep 10 && bash $HOME/bin/proxy list >/dev/null 2>&1"' >> "$cron_tmp"
fi
fi
fi
crontab "$cron_tmp" >/dev/null 2>&1
echo "一键节点脚本生成" && sleep 2
else
echo "一键节点脚本生成" && exit
fi
if [ -n "$cfip" ]; then
set -- $cfip
cdnip1="$1"
cdnip2="$2"
echo "$cdnip1" > "$HOME/agsbx/cdnip1"
echo "$cdnip2" > "$HOME/agsbx/cdnip2"
else
if [ -s "$HOME/agsbx/cdnip1" ] && [ -s "$HOME/agsbx/cdnip2" ]; then
cdnip1=$(cat "$HOME/agsbx/cdnip1")
cdnip2=$(cat "$HOME/agsbx/cdnip2")
else
cdnip1="cdn1.YOUR_CDN_DOMAIN"
cdnip2="cdn6.YOUR_CDN_DOMAIN"
fi
fi
}
argosbxstatus(){
echo "=========当前三大内核运行状态========="
procs=$(find /proc/*/exe -type l 2>/dev/null | grep -E '/proc/[0-9]+/exe' | xargs -r readlink 2>/dev/null)
if echo "$procs" | grep -Eq 'agsbx/s' || pgrep -f 'agsbx/s' >/dev/null 2>&1; then
echo "Sing-box (版本V$("$HOME/agsbx/sing-box" version 2>/dev/null | awk '/version/{print $NF}'))：运行中"
else
echo "Sing-box：未启用"
fi
if echo "$procs" | grep -Eq 'agsbx/x' || pgrep -f 'agsbx/x' >/dev/null 2>&1; then
echo "Xray (版本V$("$HOME/agsbx/xray" version 2>/dev/null | awk '/^Xray/{print $2}'))：运行中"
else
echo "Xray：未启用"
fi
if echo "$procs" | grep -Eq 'agsbx/c' || pgrep -f 'agsbx/c' >/dev/null 2>&1; then
echo "Argo (版本V$("$HOME/agsbx/cloudflared" version 2>/dev/null | awk '{print $3}'))：运行中"
else
echo "Argo：未启用"
fi
}
cip(){
rm -rf "$HOME/agsbx/qrcodes"
mkdir -p "$HOME/agsbx/qrcodes"
chmod 700 "$HOME/agsbx" "$HOME/agsbx/qrcodes" 2>/dev/null || true
ipbest(){
serip=$(detect_public_ipv4 2>/dev/null || true)
[ -n "$serip" ] || serip=$(detect_public_ipv6 2>/dev/null || true)
if [ -z "$serip" ]; then
saved_server_ip=$(clean_ip_response "$(cat "$HOME/agsbx/server_ip.log" 2>/dev/null)")
if is_valid_server_ip "$saved_server_ip"; then
server_ip="$saved_server_ip"
echo "公网IP探测暂时失败，继续使用上次保存的有效IP：$server_ip"
return 0
fi
echo "错误：多个公网IP接口均未返回有效地址，已停止生成节点信息。"
echo "请检查服务器网络或DNS，确认恢复后重新运行 proxy list。"
return 1
fi
if is_valid_ipv6 "$serip"; then
server_ip="[$serip]"
echo "$server_ip" > "$HOME/agsbx/server_ip.log"
else
server_ip="$serip"
echo "$server_ip" > "$HOME/agsbx/server_ip.log"
fi
}
set_node_hostname(){
node_ip="$server_ip"
node_ip=${node_ip#\[}
node_ip=${node_ip%\]}
node_country=$(geo_country "$node_ip")
[ -z "$node_country" ] && node_country=$(printf '%s' "$location" | awk '{print $1}')
[ -z "$node_country" ] && node_country="未知"
node_country=$(printf '%s' "$node_country" | sed 's/[[:space:]]//g')
hostname="${node_country}-${node_ip}"
echo "$hostname" > "$HOME/agsbx/node_name"
}
ipchange(){
v4v6
if [ -z "$v4" ]; then
vps_ipv4='无IPV4'
vps_ipv6="$v6"
location="$v6dq"
elif [ -n "$v4" ] && [ -n "$v6" ]; then
vps_ipv4="$v4"
vps_ipv6="$v6"
location="$v4dq"
else
vps_ipv4="$v4"
vps_ipv6='无IPV6'
location="$v4dq"
fi
if echo "$v6" | grep -q '^2a09'; then
w6="【WARP】"
fi
if echo "$v4" | grep -q '^104.28'; then
w4="【WARP】"
fi
echo
argosbxstatus
echo
echo "=========当前服务器本地IP情况========="
echo "本地IPV4地址：$vps_ipv4 $w4"
echo "本地IPV6地址：$vps_ipv6 $w6"
echo "服务器地区：$location"
echo
sleep 2
if [ "$ippz" = "4" ]; then
if [ -z "$v4" ]; then
ipbest || return 1
else
server_ip="$v4"
echo "$server_ip" > "$HOME/agsbx/server_ip.log"
fi
elif [ "$ippz" = "6" ]; then
if [ -z "$v6" ]; then
ipbest || return 1
else
server_ip="[$v6]"
echo "$server_ip" > "$HOME/agsbx/server_ip.log"
fi
else
ipbest || return 1
fi
}
ipchange || exit 1
rm -rf "$HOME/agsbx/jhsub.txt"
uuid=$(cat "$HOME/agsbx/uuid" 2>/dev/null)
server_ip=$(cat "$HOME/agsbx/server_ip.log")
set_node_hostname
sxname=$(cat "$HOME/agsbx/name" 2>/dev/null)
xvvmcdnym=$(cat "$HOME/agsbx/cdnym" 2>/dev/null)
clname_vl="${server_ip}-Reality"
clname_ss="${server_ip}-SS"
clname_vm="${server_ip}-Vmess"
clname_an="${server_ip}-AnyTLS"
clname_hy="${server_ip}-Hysteria2"
clname_tu="${server_ip}-TUIC"
clname_argo_tls="${server_ip}-ArgoTLS"
clname_argo="${server_ip}-Argo"
echo "*********************************************************"
echo "*********************************************************"
echo "一键节点脚本生成"
echo
case "$server_ip" in
104.28*|\[2a09*) echo "检测到有WARP的IP作为客户端地址 (104.28或者2a09开头的IP)，请把客户端地址上的WARP的IP手动更换为VPS本地IPV4或者IPV6地址" && sleep 3 ;;
esac
echo
ym_vl_re=$(cat "$HOME/agsbx/ym_vl_re" 2>/dev/null)
cfipsj() { echo $((RANDOM % 13 + 1)); }
if [ -e "$HOME/agsbx/xray" ]; then
private_key_x=$(cat "$HOME/agsbx/xrk/private_key" 2>/dev/null)
public_key_x=$(cat "$HOME/agsbx/xrk/public_key" 2>/dev/null)
short_id_x=$(cat "$HOME/agsbx/xrk/short_id" 2>/dev/null)
enkey=$(cat "$HOME/agsbx/xrk/enkey" 2>/dev/null)
fi
if [ -e "$HOME/agsbx/sing-box" ]; then
private_key_s=$(cat "$HOME/agsbx/sbk/private_key" 2>/dev/null)
public_key_s=$(cat "$HOME/agsbx/sbk/public_key" 2>/dev/null)
short_id_s=$(cat "$HOME/agsbx/sbk/short_id" 2>/dev/null)
sskey=$(cat "$HOME/agsbx/sskey" 2>/dev/null)
fi
if grep xhttp-reality "$HOME/agsbx/xr.json" >/dev/null 2>&1; then
print_section "Vless XHTTP Reality ENC"
port_xh=$(cat "$HOME/agsbx/port_xh")
vl_xh_link="vless://$uuid@$server_ip:$port_xh?encryption=$enkey&security=reality&sni=$ym_vl_re&fp=chrome&pbk=$public_key_x&sid=$short_id_x&type=xhttp&path=$uuid-xh&mode=auto#$hostname"
echo "$vl_xh_link" >> "$HOME/agsbx/jhsub.txt"
print_link "节点分享链接：" "$vl_xh_link" "vless-xhttp-reality"
fi
if grep vless-xhttp "$HOME/agsbx/xr.json" >/dev/null 2>&1; then
print_section "Vless XHTTP ENC"
port_vx=$(cat "$HOME/agsbx/port_vx")
vl_vx_link="vless://$uuid@$server_ip:$port_vx?encryption=$enkey&type=xhttp&path=$uuid-vx&mode=auto#$hostname"
echo "$vl_vx_link" >> "$HOME/agsbx/jhsub.txt"
print_link "节点分享链接：" "$vl_vx_link" "vless-xhttp"
if [ -f "$HOME/agsbx/cdnym" ]; then
print_section "Vless XHTTP ENC CDN"
echo "Tip: replace cdn*.YOUR_CDN_DOMAIN with your CDN domain if needed."
vl_vx_cdn_link="vless://$uuid@cdn$(cfipsj).YOUR_CDN_DOMAIN:$port_vx?encryption=$enkey&type=xhttp&host=$xvvmcdnym&path=$uuid-vx&mode=auto#$hostname"
echo "$vl_vx_cdn_link" >> "$HOME/agsbx/jhsub.txt"
print_link "节点分享链接：" "$vl_vx_cdn_link" "vless-xhttp-cdn"
fi
fi
if grep vless-ws "$HOME/agsbx/xr.json" >/dev/null 2>&1; then
print_section "Vless WS ENC"
port_vw=$(cat "$HOME/agsbx/port_vw")
vl_vw_link="vless://$uuid@$server_ip:$port_vw?encryption=$enkey&type=ws&path=$uuid-vw#$hostname"
echo "$vl_vw_link" >> "$HOME/agsbx/jhsub.txt"
print_link "节点分享链接：" "$vl_vw_link" "vless-ws"
if [ -f "$HOME/agsbx/cdnym" ]; then
print_section "Vless WS ENC CDN"
echo "Tip: replace cdn*.YOUR_CDN_DOMAIN with your CDN domain if needed."
vl_vw_cdn_link="vless://$uuid@cdn$(cfipsj).YOUR_CDN_DOMAIN:$port_vw?encryption=$enkey&type=ws&host=$xvvmcdnym&path=$uuid-vw#$hostname"
echo "$vl_vw_cdn_link" >> "$HOME/agsbx/jhsub.txt"
print_link "节点分享链接：" "$vl_vw_cdn_link" "vless-ws-cdn"
fi
fi
if grep reality-vision "$HOME/agsbx/xr.json" >/dev/null 2>&1; then
port_vl_re=$(cat "$HOME/agsbx/port_vl_re")
if grep -q '"flow"[[:space:]]*:[[:space:]]*"xtls-rprx-vision"' "$HOME/agsbx/xr.json" 2>/dev/null; then
vl_vision_enabled=yes
vl_flow_query="&flow=xtls-rprx-vision"
print_section "Vless TCP Reality Vision"
else
vl_vision_enabled=no
vl_flow_query=""
print_section "Vless TCP Reality"
fi
vl_link="vless://$uuid@$server_ip:$port_vl_re?encryption=none${vl_flow_query}&security=reality&sni=$ym_vl_re&fp=chrome&pbk=$public_key_x&sid=$short_id_x&type=tcp&headerType=none#$hostname"
echo "$vl_link" >> "$HOME/agsbx/jhsub.txt"
print_link "节点分享链接：" "$vl_link" "vless-reality"
sbvlpt(){
cat <<EOF
    {
      "type": "vless",
      "tag": "$hostname",
      "server": "$server_ip",
      "server_port": $port_vl_re,
      "uuid": "$uuid",
$(if [ "$vl_vision_enabled" = "yes" ]; then printf '      "flow": "xtls-rprx-vision",'; fi)
      "tls": {
        "enabled": true,
        "server_name": "$ym_vl_re",
        "utls": {
          "enabled": true,
          "fingerprint": "chrome"
        },
      "reality": {
          "enabled": true,
          "public_key": "$public_key_x",
          "short_id": "$short_id_x"
        }
      }
    },
EOF
}
sbvlpt1(){
echo "\"$hostname\","
}
clvlpt(){
vl_flow_yaml=""
[ "$vl_vision_enabled" = "yes" ] && vl_flow_yaml=", flow: xtls-rprx-vision"
printf '%s\n' "- { name: \"$clname_vl\", server: \"$server_ip\", port: $port_vl_re, type: vless, uuid: \"$uuid\", tls: true, tfo: false${vl_flow_yaml}, skip-cert-verify: false, reality-opts: { public-key: \"$public_key_x\", short-id: \"$short_id_x\" }, servername: \"$ym_vl_re\", client-fingerprint: chrome, network: tcp, udp: true }"
}
clvlpt1(){
echo "- \"$clname_vl\""
}
fi
if grep '"tag":"ss"' "$HOME/agsbx/sb.json" >/dev/null 2>&1; then
print_section "Shadowsocks"
port_ss=$(cat "$HOME/agsbx/port_ss")
ss_userinfo=$(printf '%s' "aes-256-gcm:$sskey" | base64 | tr -d '\n' | tr '+/' '-_' | tr -d '=')
ss_link="ss://${ss_userinfo}@${server_ip}:${port_ss}#$hostname"
echo "$ss_link" >> "$HOME/agsbx/jhsub.txt"
print_link "节点分享链接：" "$ss_link" "shadowsocks"
sbsspt(){
cat <<EOF
{
       "type": "shadowsocks",
       "tag": "$hostname",
       "server": "$server_ip",
       "server_port": $port_ss,
       "method": "aes-256-gcm",
       "password": "$sskey",
       "udp_over_tcp": {
        "enabled": true,
        "version": 2
      }
     },
EOF
}
sbsspt1(){
echo "\"$hostname\","
}
clsspt(){
printf '%s\n' "- { name: \"$clname_ss\", server: \"$server_ip\", port: $port_ss, type: ss, cipher: aes-256-gcm, password: \"$sskey\", udp: true, udp-over-tcp: true, udp-over-tcp-version: 2 }"
}
clsspt1(){
echo "- \"$clname_ss\""
}
fi
if grep vmess-xr "$HOME/agsbx/xr.json" >/dev/null 2>&1 || grep vmess-sb "$HOME/agsbx/sb.json" >/dev/null 2>&1; then
print_section "Vmess WS"
port_vm_ws=$(cat "$HOME/agsbx/port_vm_ws")
vm_link="vmess://$(echo "{ "v": "2", "ps": "$hostname", "add": "$server_ip", "port": "$port_vm_ws", "id": "$uuid", "aid": "0", "scy": "auto", "net": "ws", "type": "none", "host": "www.bing.com", "path": "/$uuid-vm", "tls": ""}" | base64 -w0)"
echo "$vm_link" >> "$HOME/agsbx/jhsub.txt"
print_link "节点分享链接：" "$vm_link" "vmess-ws"
sbvmpt(){
cat <<EOF
{
            "server": "$server_ip",
            "server_port": $port_vm_ws,
            "tag": "$hostname",
            "tls": {
                "enabled": false,
                "server_name": "www.bing.com",
                "insecure": false,
                "utls": {
                    "enabled": true,
                    "fingerprint": "chrome"
                }
            },
            "packet_encoding": "packetaddr",
            "transport": {
                "headers": {
                    "Host": [
                        "www.bing.com"
                    ]
                },
                "path": "$uuid-vm",
                "type": "ws"
            },
            "type": "vmess",
            "security": "auto",
            "uuid": "$uuid"
        },
EOF
}
sbvmpt1(){
echo "\"$hostname\","
}
clvmpt(){
printf '%s\n' "- { name: \"$clname_vm\", server: \"$server_ip\", port: $port_vm_ws, type: vmess, uuid: \"$uuid\", alterId: 0, cipher: auto, udp: true, tls: false, network: ws, servername: www.bing.com, ws-opts: { path: \"$uuid-vm\", headers: { Host: www.bing.com } } }"
}
clvmpt1(){
echo "- \"$clname_vm\""
}
if [ -f "$HOME/agsbx/cdnym" ]; then
print_section "Vmess WS CDN"
echo "Tip: replace cdn*.YOUR_CDN_DOMAIN with your CDN domain if needed."
vm_cdn_link="vmess://$(echo "{ "v": "2", "ps": "$hostname", "add": "cdn$(cfipsj).YOUR_CDN_DOMAIN", "port": "$port_vm_ws", "id": "$uuid", "aid": "0", "scy": "auto", "net": "ws", "type": "none", "host": "$xvvmcdnym", "path": "/$uuid-vm", "tls": ""}" | base64 -w0)"
echo "$vm_cdn_link" >> "$HOME/agsbx/jhsub.txt"
print_link "节点分享链接：" "$vm_cdn_link" "vmess-ws-cdn"
fi
fi
if grep anytls-sb "$HOME/agsbx/sb.json" >/dev/null 2>&1; then
print_section "AnyTLS"
port_an=$(cat "$HOME/agsbx/port_an")
an_link="anytls://$uuid@$server_ip:$port_an?insecure=1#$hostname"
echo "$an_link" >> "$HOME/agsbx/jhsub.txt"
print_link "节点分享链接：" "$an_link" "anytls"
sbanpt(){
cat <<EOF
         {
            "type": "anytls",
            "tag": "$hostname",
            "server": "$server_ip",
            "server_port": $port_an,
            "password": "$uuid",
            "idle_session_check_interval": "30s",
            "idle_session_timeout": "30s",
            "min_idle_session": 5,
            "tls": {
                "enabled": true,
                "insecure": true,
                "server_name": "www.bing.com"
            }
         },
EOF
}
sbanpt1(){
echo "\"$hostname\","
}
clanpt(){
printf '%s\n' "- { name: \"$clname_an\", server: \"$server_ip\", port: $port_an, type: anytls, password: \"$uuid\", client-fingerprint: chrome, udp: true, idle-session-check-interval: 30, idle-session-timeout: 30, sni: www.bing.com, skip-cert-verify: true }"
}
clanpt1(){
echo "- \"$clname_an\""
}
fi
if grep anyreality-sb "$HOME/agsbx/sb.json" >/dev/null 2>&1; then
print_section "AnyTLS Reality"
port_ar=$(cat "$HOME/agsbx/port_ar")
ar_link="anytls://$uuid@$server_ip:$port_ar?security=reality&sni=$ym_vl_re&fp=chrome&pbk=$public_key_s&sid=$short_id_s&type=tcp&headerType=none#$hostname"
echo "$ar_link" >> "$HOME/agsbx/jhsub.txt"
print_link "节点分享链接：" "$ar_link" "anytls-reality"
sbarpt(){
cat <<EOF
    {
        "type": "anytls",
        "tag": "$hostname",
        "server": "$server_ip",
        "server_port": $port_ar,
        "password": "$uuid",
        "idle_session_check_interval": "30s",
        "idle_session_timeout": "30s",
        "min_idle_session": 5,
        "tls": {
        "enabled": true,
        "server_name": "$ym_vl_re",
        "utls": {
          "enabled": true,
          "fingerprint": "chrome"
        },
      "reality": {
          "enabled": true,
          "public_key": "$public_key_s",
          "short_id": "$short_id_s"
        }
      }
         },
EOF
}
sbarpt1(){
echo "\"$hostname\","
}
fi
if grep hy2-sb "$HOME/agsbx/sb.json" >/dev/null 2>&1; then
print_section "Hysteria2"
SHA256=$(cat "$HOME/agsbx/SHA256.txt")
port_hy2=$(cat "$HOME/agsbx/port_hy2")
hy2_ports=$(iptables -t nat -nL --line 2>/dev/null | grep -w "$port_hy2" | awk '{print $8}' | sed 's/dpts://; s/dpt://' | tr '\n' ',' | sed 's/,$//')
if [ -n "$hy2_ports" ] || [ -n "$hyjpt" ]; then
echo "Hysteria2跳跃端口已开启：$hy2_ports"
cmhy2pt=$(echo $hy2_ports | tr ':' '-')
hyps="&mport=$cmhy2pt"
sbhy2pt=$(echo "$hy2_ports" | grep -o '[0-9]\+:[0-9]\+' | sed 's/.*/"&"/' | paste -sd,)
sbhy2ports(){
    cat <<EOF
  "server_ports": [ $sbhy2pt ],
EOF
}
else
hyps=
fi
hy2_link="hysteria2://$uuid@$server_ip:$port_hy2?security=tls&alpn=h3&pinSHA256=$SHA256$hyps&sni=www.bing.com#$hostname"
echo "$hy2_link" >> "$HOME/agsbx/jhsub.txt"
print_link "节点分享链接：" "$hy2_link" "hysteria2"
sbhypt(){
cat <<EOF
    {
        "type": "hysteria2",
        "tag": "$hostname",
        "server": "$server_ip",
        "server_port": $port_hy2,
$(sbhy2ports 2>/dev/null)
        "password": "$uuid",
        "tls": {
            "enabled": true,
            "server_name": "www.bing.com",
            "insecure": true,
            "alpn": [
                "h3"
            ]
        }
    },
EOF
}
sbhypt1(){
echo "\"$hostname\","
}
clhypt(){
hy2_ports_yaml=""
[ -n "$cmhy2pt" ] && hy2_ports_yaml=", ports: \"$cmhy2pt\""
printf '%s\n' "- { name: \"$clname_hy\", server: \"$server_ip\", port: $port_hy2${hy2_ports_yaml}, type: hysteria2, password: \"$uuid\", alpn: [h3], sni: www.bing.com, skip-cert-verify: true, fast-open: true }"
}
clhypt1(){
echo "- \"$clname_hy\""
}
fi
if grep tuic5-sb "$HOME/agsbx/sb.json" >/dev/null 2>&1; then
print_section "Tuic"
port_tu=$(cat "$HOME/agsbx/port_tu")
tuic5_link="tuic://$uuid:$uuid@$server_ip:$port_tu?congestion_control=bbr&udp_relay_mode=native&alpn=h3&sni=www.bing.com&insecure=1#$hostname"
echo "$tuic5_link" >> "$HOME/agsbx/jhsub.txt"
print_link "节点分享链接：" "$tuic5_link" "tuic5"
sbtupt(){
cat <<EOF
        {
            "type":"tuic",
            "tag": "$hostname",
            "server": "$server_ip",
            "server_port": $port_tu,
            "uuid": "$uuid",
            "password": "$uuid",
            "congestion_control": "bbr",
            "udp_relay_mode": "native",
            "udp_over_stream": false,
            "zero_rtt_handshake": false,
            "heartbeat": "10s",
            "tls":{
                "enabled": true,
                "server_name": "www.bing.com",
                "insecure": true,
                "alpn": [
                    "h3"
                ]
            }
        },
EOF
}
sbtupt1(){
echo "\"$hostname\","
}
cltupt(){
printf '%s\n' "- { name: \"$clname_tu\", server: \"$server_ip\", port: $port_tu, type: tuic, uuid: \"$uuid\", password: \"$uuid\", alpn: [h3], disable-sni: true, reduce-rtt: true, udp-relay-mode: native, congestion-controller: bbr, sni: www.bing.com, skip-cert-verify: true }"
}
cltupt1(){
echo "- \"$clname_tu\""
}
fi
if grep socks5-xr "$HOME/agsbx/xr.json" >/dev/null 2>&1 || grep socks5-sb "$HOME/agsbx/sb.json" >/dev/null 2>&1; then
print_section "Socks5"
port_so=$(cat "$HOME/agsbx/port_so")
inssocks5auth
socks5_link="socks://$(printf '%s' "${socks5_auth}:${socks5_auth}" | base64 | tr -d '\n=')@${server_ip}:${port_so}#$hostname"
echo "$socks5_link" >> "$HOME/agsbx/jhsub.txt"
socks5_info=$(printf '客户端IP：%s\n端口号：%s\n用户名：%s\n密码：%s\n指纹浏览器格式：%s\n节点分享链接：%s' "$server_ip" "$port_so" "$socks5_auth" "$socks5_auth" "${server_ip}:${port_so}:${socks5_auth}:${socks5_auth}" "$socks5_link")
save_node_info "socks5" "$socks5_info"
printf '\033[1;33m%s\033[0m\n' "客户端IP：$server_ip"
printf '\033[1;33m%s\033[0m\n' "端口号：$port_so"
printf '\033[1;33m%s\033[0m\n' "用户名：$socks5_auth"
printf '\033[1;33m%s\033[0m\n' "密码：$socks5_auth"
printf '\033[1;37m%s\033[0m\n' "------------------------------------------------------------"
printf '\033[1;36m%s\033[0m' "指纹浏览器格式："
printf '\033[1;32m%s\033[0m\n' "${server_ip}:${port_so}:${socks5_auth}:${socks5_auth}"
echo "温馨提示：socks5使用一般需要海外环境。"
printf '\033[1;33m%s\033[0m\n' "节点分享链接："
printf '\033[0;32m%s\033[0m\n' "$socks5_link"
fi
argodomain=$(cat "$HOME/agsbx/sbargoym.log" 2>/dev/null)
[ -z "$argodomain" ] && argodomain=$(grep -a trycloudflare.com "$HOME/agsbx/argo.log" 2>/dev/null | awk 'NR==2{print}' | awk -F// '{print $2}' | awk '{print $1}')
if [ -n "$argodomain" ]; then
vlvm=$(cat $HOME/agsbx/vlvm 2>/dev/null)
if [ "$vlvm" = "Vmess" ]; then
vmatls_link1="vmess://$(echo "{ "v": "2", "ps": "$hostname", "add": "$cdnip1", "port": "443", "id": "$uuid", "aid": "0", "scy": "auto", "net": "ws", "type": "none", "host": "$argodomain", "path": "/$uuid-vm", "tls": "tls", "sni": "$argodomain", "alpn": "", "fp": "chrome"}" | base64 -w0)"
echo "$vmatls_link1" >> "$HOME/agsbx/jhsub.txt"
vmatls_link2="vmess://$(echo "{ "v": "2", "ps": "$hostname", "add": "cdn2.YOUR_CDN_DOMAIN", "port": "8443", "id": "$uuid", "aid": "0", "scy": "auto", "net": "ws", "type": "none", "host": "$argodomain", "path": "/$uuid-vm", "tls": "tls", "sni": "$argodomain", "alpn": "", "fp": "chrome"}" | base64 -w0)"
echo "$vmatls_link2" >> "$HOME/agsbx/jhsub.txt"
vmatls_link3="vmess://$(echo "{ "v": "2", "ps": "$hostname", "add": "cdn3.YOUR_CDN_DOMAIN", "port": "2053", "id": "$uuid", "aid": "0", "scy": "auto", "net": "ws", "type": "none", "host": "$argodomain", "path": "/$uuid-vm", "tls": "tls", "sni": "$argodomain", "alpn": "", "fp": "chrome"}" | base64 -w0)"
echo "$vmatls_link3" >> "$HOME/agsbx/jhsub.txt"
vmatls_link4="vmess://$(echo "{ "v": "2", "ps": "$hostname", "add": "cdn4.YOUR_CDN_DOMAIN", "port": "2083", "id": "$uuid", "aid": "0", "scy": "auto", "net": "ws", "type": "none", "host": "$argodomain", "path": "/$uuid-vm", "tls": "tls", "sni": "$argodomain", "alpn": "", "fp": "chrome"}" | base64 -w0)"
echo "$vmatls_link4" >> "$HOME/agsbx/jhsub.txt"
vmatls_link5="vmess://$(echo "{ "v": "2", "ps": "$hostname", "add": "cdn5.YOUR_CDN_DOMAIN", "port": "2087", "id": "$uuid", "aid": "0", "scy": "auto", "net": "ws", "type": "none", "host": "$argodomain", "path": "/$uuid-vm", "tls": "tls", "sni": "$argodomain", "alpn": "", "fp": "chrome"}" | base64 -w0)"
echo "$vmatls_link5" >> "$HOME/agsbx/jhsub.txt"
vmatls_link6="vmess://$(echo "{ "v": "2", "ps": "$hostname", "add": "[2606:4700::0]", "port": "2096", "id": "$uuid", "aid": "0", "scy": "auto", "net": "ws", "type": "none", "host": "$argodomain", "path": "/$uuid-vm", "tls": "tls", "sni": "$argodomain", "alpn": "", "fp": "chrome"}" | base64 -w0)"
echo "$vmatls_link6" >> "$HOME/agsbx/jhsub.txt"
vma_link7="vmess://$(echo "{ "v": "2", "ps": "$hostname", "add": "$cdnip2", "port": "80", "id": "$uuid", "aid": "0", "scy": "auto", "net": "ws", "type": "none", "host": "$argodomain", "path": "/$uuid-vm", "tls": ""}" | base64 -w0)"
echo "$vma_link7" >> "$HOME/agsbx/jhsub.txt"
vma_link8="vmess://$(echo "{ "v": "2", "ps": "$hostname", "add": "cdn7.YOUR_CDN_DOMAIN", "port": "8080", "id": "$uuid", "aid": "0", "scy": "auto", "net": "ws", "type": "none", "host": "$argodomain", "path": "/$uuid-vm", "tls": ""}" | base64 -w0)"
echo "$vma_link8" >> "$HOME/agsbx/jhsub.txt"
vma_link9="vmess://$(echo "{ "v": "2", "ps": "$hostname", "add": "cdn8.YOUR_CDN_DOMAIN", "port": "8880", "id": "$uuid", "aid": "0", "scy": "auto", "net": "ws", "type": "none", "host": "$argodomain", "path": "/$uuid-vm", "tls": ""}" | base64 -w0)"
echo "$vma_link9" >> "$HOME/agsbx/jhsub.txt"
vma_link10="vmess://$(echo "{ "v": "2", "ps": "$hostname", "add": "cdn9.YOUR_CDN_DOMAIN", "port": "2052", "id": "$uuid", "aid": "0", "scy": "auto", "net": "ws", "type": "none", "host": "$argodomain", "path": "/$uuid-vm", "tls": ""}" | base64 -w0)"
echo "$vma_link10" >> "$HOME/agsbx/jhsub.txt"
vma_link11="vmess://$(echo "{ "v": "2", "ps": "$hostname", "add": "cdn10.YOUR_CDN_DOMAIN", "port": "2082", "id": "$uuid", "aid": "0", "scy": "auto", "net": "ws", "type": "none", "host": "$argodomain", "path": "/$uuid-vm", "tls": ""}" | base64 -w0)"
echo "$vma_link11" >> "$HOME/agsbx/jhsub.txt"
vma_link12="vmess://$(echo "{ "v": "2", "ps": "$hostname", "add": "cdn11.YOUR_CDN_DOMAIN", "port": "2086", "id": "$uuid", "aid": "0", "scy": "auto", "net": "ws", "type": "none", "host": "$argodomain", "path": "/$uuid-vm", "tls": ""}" | base64 -w0)"
echo "$vma_link12" >> "$HOME/agsbx/jhsub.txt"
vma_link13="vmess://$(echo "{ "v": "2", "ps": "$hostname", "add": "[2400:cb00:2049::0]", "port": "2095", "id": "$uuid", "aid": "0", "scy": "auto", "net": "ws", "type": "none", "host": "$argodomain", "path": "/$uuid-vm", "tls": ""}" | base64 -w0)"
echo "$vma_link13" >> "$HOME/agsbx/jhsub.txt"
sbvmargopt(){
cat <<EOF
{
            "server": "$cdnip1",
            "server_port": 443,
            "tag": "$hostname",
            "tls": {
                "enabled": true,
                "server_name": "$argodomain",
                "insecure": false,
                "utls": {
                    "enabled": true,
                    "fingerprint": "chrome"
                }
            },
            "packet_encoding": "packetaddr",
            "transport": {
                "headers": {
                    "Host": [
                        "$argodomain"
                    ]
                },
                "path": "$uuid-vm",
                "type": "ws"
            },
            "type": "vmess",
            "security": "auto",
            "uuid": "$uuid"
        },
{
            "server": "$cdnip2",
            "server_port": 80,
            "tag": "$hostname",
            "tls": {
                "enabled": false,
                "server_name": "$argodomain",
                "insecure": false,
                "utls": {
                    "enabled": true,
                    "fingerprint": "chrome"
                }
            },
            "packet_encoding": "packetaddr",
            "transport": {
                "headers": {
                    "Host": [
                        "$argodomain"
                    ]
                },
                "path": "$uuid-vm",
                "type": "ws"
            },
            "type": "vmess",
            "security": "auto",
            "uuid": "$uuid"
        },
EOF
}
sbvmargopt1(){
echo "\"$hostname\","
echo "\"$hostname\","
}
clvmargopt(){
printf '%s\n' "- { name: \"$clname_argo_tls\", server: \"$cdnip1\", port: 443, type: vmess, uuid: \"$uuid\", alterId: 0, cipher: auto, udp: true, tls: true, network: ws, servername: \"$argodomain\", ws-opts: { path: \"$uuid-vm\", headers: { Host: \"$argodomain\" } } }"
printf '%s\n' "- { name: \"$clname_argo\", server: \"$cdnip2\", port: 80, type: vmess, uuid: \"$uuid\", alterId: 0, cipher: auto, udp: true, tls: false, network: ws, servername: \"$argodomain\", ws-opts: { path: \"$uuid-vm\", headers: { Host: \"$argodomain\" } } }"
}
clvmargopt1(){
echo "- \"$clname_argo_tls\""
echo "- \"$clname_argo\""
}
elif [ "$vlvm" = "Vless" ]; then
vwatls_link1="vless://$uuid@$cdnip1:443?encryption=$enkey&type=ws&host=$argodomain&path=$uuid-vw&security=tls&sni=$argodomain&fp=chrome&insecure=0#$hostname"
echo "$vwatls_link1" >> "$HOME/agsbx/jhsub.txt"
vwa_link2="vless://$uuid@$cdnip2:80?encryption=$enkey&type=ws&host=$argodomain&path=$uuid-vw&security=none#$hostname"
echo "$vwa_link2" >> "$HOME/agsbx/jhsub.txt"
fi
sbtk=$(cat "$HOME/agsbx/sbargotoken.log" 2>/dev/null)
if [ -n "$sbtk" ]; then
nametn="Argo固定隧道token：$sbtk"
fi
argoshow=$(
echo "Argo隧道端口正在使用$vlvm-ws主协议端口：$(cat $HOME/agsbx/argoport.log 2>/dev/null)
Argo域名：$argodomain
$nametn

1、💣443端口的$vlvm-ws-tls-argo节点(优选IP与443系端口随便换)
${vmatls_link1}${vwatls_link1}

2、💣80端口的$vlvm-ws-argo节点(优选IP与80系端口随便换)
${vma_link7}${vwa_link2}
"
)
fi

get_func() {
local f=$1
if type "$f" >/dev/null 2>&1; then
local out
out=$($f)
[ -n "$out" ] && printf "%s\n" "$out"
fi
}
sbxy="$(get_func sbvlpt; get_func sbsspt; get_func sbanpt; get_func sbarpt; get_func sbvmpt; get_func sbhypt; get_func sbtupt; get_func sbvmargopt)"
clxy="$(get_func clvlpt; get_func clsspt; get_func clanpt; get_func clvmpt; get_func clhypt; get_func cltupt; get_func clvmargopt)"
sbgz="$(get_func sbvlpt1; get_func sbsspt1; get_func sbanpt1; get_func sbarpt1; get_func sbvmpt1; get_func sbhypt1; get_func sbtupt1; get_func sbvmargopt1)"
clgz_inline="$({ get_func clvlpt1; get_func clsspt1; get_func clanpt1; get_func clvmpt1; get_func clhypt1; get_func cltupt1; get_func clvmargopt1; } | sed 's/^- //' | paste -sd, -)"
sbgz=$(printf "%s\n" "$sbgz" | sed '$ s/,$//')
cat > $HOME/agsbx/sbox.json <<EOF
{
    "log": {
        "disabled": false,
        "level": "info",
        "timestamp": true
    },
    "experimental": {
        "cache_file": {
            "enabled": true,
            "path": "./cache.db",
            "store_fakeip": true
        },
        "clash_api": {
            "external_controller": "127.0.0.1:9090",
            "external_ui": "ui",
            "default_mode": "Rule"
        }
    },
    "dns": {
        "servers": [
            {
                "tag": "aliDns",
                "type": "https",
                "server": "dns.alidns.com",
                "path": "/dns-query",
                "domain_resolver": "local"
            },
            {
                "tag": "local",
                "type": "udp",
                "server": "223.5.5.5"
            },
            {
                "tag": "proxyDns",
                "type": "https",
                "server": "dns.google",
                "path": "/dns-query",
	              "domain_resolver": "aliDns",
                "detour": "proxy"
            },
           {
        "type": "fakeip",
        "tag": "fakeip",
        "inet4_range": "198.18.0.0/15",
        "inet6_range": "fc00::/18"
      }
        ],
        "rules": [
            {
                "rule_set": "geosite-cn",
                "clash_mode": "Rule",
                "server": "aliDns"
            },
            {
                "clash_mode": "Direct",
                "server": "local"
            },
            {
                "clash_mode": "Global",
                "server": "proxyDns"
            },
            {
        "query_type": [
          "A",
          "AAAA"
        ],
        "server": "fakeip"
      }
        ],
        "final": "proxyDns",
        "strategy": "prefer_ipv4"
    },
    "inbounds": [
        {
            "type": "tun",
            "tag": "tun-in",
            "address": [
                "172.19.0.1/30",
                "fd00::1/126"
            ],
            "auto_route": true,
            "strict_route": true
        }
    ],
    "route": {
        "rules": [
            {
	 "inbound": "tun-in",
                "action": "sniff"
            },
            {
                "type": "logical",
                "mode": "or",
                "rules": [
                    {
                        "port": 53
                    },
                    {
                        "protocol": "dns"
                    }
                ],
                "action": "hijack-dns"
            },
         {
          "clash_mode": "Global",
          "outbound": "proxy"
         },
        {
        "rule_set": "geosite-cn",
        "clash_mode": "Rule",
        "outbound": "direct"
       },
     {
    "rule_set": "geoip-cn",
    "clash_mode": "Rule",
    "outbound": "direct"
      },
     {
    "ip_is_private": true,
    "clash_mode": "Rule",
    "outbound": "direct"
    },
     {
      "clash_mode": "Direct",
      "outbound": "direct"
     }		
        ],
        "rule_set": [
            {
                "tag": "geosite-cn",
                "type": "remote",
                "format": "binary",
                "url": "https://cdn.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@sing/geo/geosite/geolocation-cn.srs",
                "download_detour": "direct"
            },
            {
                "tag": "geoip-cn",
                "type": "remote",
                "format": "binary",
                "url": "https://cdn.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@sing/geo/geoip/cn.srs",
                "download_detour": "direct"
            }
        ],
        "final": "proxy",
        "auto_detect_interface": true,
        "default_domain_resolver": {
        "server": "aliDns"
        }
    },
  "outbounds": [
   $sbxy
        {
            "tag": "proxy",
            "type": "selector",
            "default": "auto",
            "outbounds": [
        "auto",
        $sbgz
            ]
        },
        {
            "tag": "auto",
            "type": "urltest",
            "outbounds": [
            $sbgz
            ],
            "url": "http://www.gstatic.com/generate_204",
            "interval": "10m",
            "tolerance": 50
        },
        {
            "type": "direct",
            "tag": "direct"
        }
    ]
}
EOF

cat > $HOME/agsbx/clmi.yaml <<EOF
port: 7890
allow-lan: true
mode: rule
log-level: info
unified-delay: true
geodata-mode: true
geo-auto-update: true
geodata-loader: standard
geo-update-interval: 24
geox-url:
  geoip: https://testingcf.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@release/geoip.dat
  geosite: https://testingcf.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@release/geosite.dat
  mmdb: https://testingcf.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@release/country.mmdb
  asn: https://github.com/xishang0128/geoip/releases/download/latest/GeoLite2-ASN.mmdb
rule-providers:
  category-ai-!cn:
    type: http
    format: mrs
    behavior: domain
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geosite/category-ai-!cn.mrs
    path: ./ruleset/category-ai-!cn.mrs
    interval: 86400
  youtube:
    type: http
    format: mrs
    behavior: domain
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geosite/youtube.mrs
    path: ./ruleset/youtube.mrs
    interval: 86400
  google:
    type: http
    format: mrs
    behavior: domain
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geosite/google.mrs
    path: ./ruleset/google.mrs
    interval: 86400
  github:
    type: http
    format: mrs
    behavior: domain
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geosite/github.mrs
    path: ./ruleset/github.mrs
    interval: 86400
  gitlab:
    type: http
    format: mrs
    behavior: domain
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geosite/gitlab.mrs
    path: ./ruleset/gitlab.mrs
    interval: 86400
  facebook:
    type: http
    format: mrs
    behavior: domain
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geosite/facebook.mrs
    path: ./ruleset/facebook.mrs
    interval: 86400
  instagram:
    type: http
    format: mrs
    behavior: domain
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geosite/instagram.mrs
    path: ./ruleset/instagram.mrs
    interval: 86400
  twitter:
    type: http
    format: mrs
    behavior: domain
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geosite/twitter.mrs
    path: ./ruleset/twitter.mrs
    interval: 86400
  tiktok:
    type: http
    format: mrs
    behavior: domain
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geosite/tiktok.mrs
    path: ./ruleset/tiktok.mrs
    interval: 86400
  linkedin:
    type: http
    format: mrs
    behavior: domain
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geosite/linkedin.mrs
    path: ./ruleset/linkedin.mrs
    interval: 86400
  geolocation-cn:
    type: http
    format: mrs
    behavior: domain
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geosite/geolocation-cn.mrs
    path: ./ruleset/geolocation-cn.mrs
    interval: 86400
  cn:
    type: http
    format: mrs
    behavior: domain
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geosite/cn.mrs
    path: ./ruleset/cn.mrs
    interval: 86400
  geolocation-!cn:
    type: http
    format: mrs
    behavior: domain
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geosite/geolocation-!cn.mrs
    path: ./ruleset/geolocation-!cn.mrs
    interval: 86400
  private-ip:
    type: http
    format: mrs
    behavior: ipcidr
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geoip/private.mrs
    path: ./ruleset/private-ip.mrs
    interval: 86400
  cn-ip:
    type: http
    format: mrs
    behavior: ipcidr
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geoip/cn.mrs
    path: ./ruleset/cn-ip.mrs
    interval: 86400
  google-ip:
    type: http
    format: mrs
    behavior: ipcidr
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geoip/google.mrs
    path: ./ruleset/google-ip.mrs
    interval: 86400
  telegram-ip:
    type: http
    format: mrs
    behavior: ipcidr
    url: https://gh-proxy.com/https://github.com/MetaCubeX/meta-rules-dat/raw/refs/heads/meta/geo/geoip/telegram.mrs
    path: ./ruleset/telegram-ip.mrs
    interval: 86400
dns:
  enable: true 
  listen: "0.0.0.0:1053"
  ipv6: true
  prefer-h3: false
  respect-rules: true
  use-system-hosts: false
  cache-algorithm: "arc"
  enhanced-mode: "fake-ip"
  fake-ip-range: "198.18.0.1/16"
  fake-ip-filter:
    - "+.lan"
    - "+.local"
    - "+.msftconnecttest.com"
    - "+.msftncsi.com"
    - "localhost.ptlogin2.qq.com"
    - "localhost.sec.qq.com"
    - "+.in-addr.arpa"
    - "+.ip6.arpa"
    - "time.*.com"
    - "time.*.gov"
    - "pool.ntp.org"
    - "localhost.work.weixin.qq.com"
  nameserver:
    - "https://120.53.53.53/dns-query"
    - "https://223.5.5.5/dns-query"
  proxy-server-nameserver:
    - "https://120.53.53.53/dns-query"
    - "https://223.5.5.5/dns-query"
  nameserver-policy:
    geosite:cn,private:
      - "https://120.53.53.53/dns-query"
      - "https://223.5.5.5/dns-query"
    geosite:geolocation-!cn:
      - "https://dns.cloudflare.com/dns-query"
      - "https://dns.google/dns-query"

proxies:
$clxy

proxy-groups:
- { name: "Proxy", type: select, proxies: ["Auto", $clgz_inline, DIRECT, REJECT] }
- { name: "Auto", type: url-test, proxies: [$clgz_inline], url: https://www.gstatic.com/generate_204, interval: 300, lazy: false, tolerance: 50 }
- { name: "AI Services", type: select, proxies: ["Proxy", $clgz_inline, DIRECT, REJECT] }
- { name: "YouTube", type: select, proxies: ["Proxy", $clgz_inline, DIRECT, REJECT] }
- { name: "Google", type: select, proxies: ["Proxy", $clgz_inline, DIRECT, REJECT] }
- { name: "GitHub", type: select, proxies: ["Proxy", $clgz_inline, DIRECT, REJECT] }
- { name: "Social Media", type: select, proxies: ["Proxy", $clgz_inline, DIRECT, REJECT] }
- { name: "Telegram", type: select, proxies: ["Proxy", $clgz_inline, DIRECT, REJECT] }
- { name: "Private", type: select, proxies: [DIRECT, "Proxy", $clgz_inline, REJECT] }
- { name: "China", type: select, proxies: [DIRECT, "Proxy", $clgz_inline, REJECT] }
- { name: "Non-China", type: select, proxies: ["Proxy", $clgz_inline, DIRECT, REJECT] }
- { name: "Fallback", type: select, proxies: ["Proxy", $clgz_inline, DIRECT, REJECT] }
rules:
  - RULE-SET,category-ai-!cn,AI Services
  - RULE-SET,youtube,YouTube
  - RULE-SET,google,Google
  - RULE-SET,github,GitHub
  - RULE-SET,gitlab,GitHub
  - RULE-SET,facebook,Social Media
  - RULE-SET,instagram,Social Media
  - RULE-SET,twitter,Social Media
  - RULE-SET,tiktok,Social Media
  - RULE-SET,linkedin,Social Media
  - RULE-SET,telegram-ip,Telegram,no-resolve
  - RULE-SET,private-ip,Private,no-resolve
  - RULE-SET,geolocation-cn,China
  - RULE-SET,cn,China
  - RULE-SET,cn-ip,China,no-resolve
  - RULE-SET,geolocation-!cn,Non-China
  - RULE-SET,google-ip,Google,no-resolve
  - MATCH,Fallback
EOF
echo "---------------------------------------------------------"
echo "$argoshow"
[ -n "$vmatls_link1" ] && print_link "Argo TLS 443 节点分享链接：" "$vmatls_link1" "argo-vmess-tls"
[ -n "$vwatls_link1" ] && print_link "Argo TLS 443 节点分享链接：" "$vwatls_link1" "argo-vless-tls"
[ -n "$vma_link7" ] && print_link "Argo 80 节点分享链接：" "$vma_link7" "argo-vmess"
[ -n "$vwa_link2" ] && print_link "Argo 80 节点分享链接：" "$vwa_link2" "argo-vless"
echo
if [ -s $HOME/agsbx/subport.log ]; then
showsubport=$(cat $HOME/agsbx/subport.log)
if ps -ef 2>/dev/null | grep "$showsubport" | grep -v grep >/dev/null; then
showsubtoken=$(cat $HOME/agsbx/subtoken.log 2>/dev/null)
subip=$(cat $HOME/agsbx/server_ip.log 2>/dev/null)
suburl="$subip:$showsubport/$showsubtoken"
echo "**********************************************************"
echo "**********************************************************"
generate_qr_index
printf '\033[1;33m%s\033[0m\n' "二维码请在游览器打开下面网址"
printf '\033[1;32m%s\033[0m\n' "http://$suburl/qrcodes/index.html"
printf '\033[1;36m%s\033[0m\n' "提示：请用网页浏览器打开上方汇总网页，可查看全部节点信息并复制使用。"
echo "**********************************************************"
echo "**********************************************************"
echo
echo
echo "**********************************************************"
echo "Clash/Mihomo本地IP订阅地址：http://$suburl/clmi.yaml"
echo "**********************************************************"
fi
fi
echo
echo "---------------------------------------------------------"
printf '\033[1;31m%s\033[0m\n' "↑↑↑↑↑↑↑↑↑↑↑↑↑↑↑↑↑↑↑↑"
printf '\033[1;31m%s\033[0m\n' "向上翻看节点分享链接和二维码网页地址"
printf '\033[1;31m%s\033[0m\n' "↑↑↑↑↑↑↑↑↑↑↑↑↑↑↑↑↑↑↑↑"
echo "聚合节点文件：$HOME/agsbx/jhsub.txt"
echo "查看节点命令：cat $HOME/agsbx/jhsub.txt"
echo "========================================================="
echo "快捷命令如下："
showmode
}
cleandel(){
for P in /proc/[0-9]*; do if [ -L "$P/exe" ]; then TARGET=$(readlink -f "$P/exe" 2>/dev/null); if echo "$TARGET" | grep -qE '/agsbx/c|/agsbx/s|/agsbx/x'; then PID=$(basename "$P"); kill "$PID" 2>/dev/null; fi; fi; done
kill -15 $(pgrep -f 'agsbx/s' 2>/dev/null) $(pgrep -f 'agsbx/c' 2>/dev/null) $(pgrep -f 'agsbx/x' 2>/dev/null) $(pgrep -f 'websbx' 2>/dev/null) >/dev/null 2>&1
sed -i '/# proxy-script begin/,/# proxy-script end/d; /检测到系统可能中断过.*一键节点脚本/d; /^export PATH="\$HOME\/bin:\$PATH"$/d; /alias agsbx=/d; /alias proxy=/d' ~/.bashrc
. ~/.bashrc 2>/dev/null
new_temp_file || return 1
cron_tmp="$proxy_tmp_file"
crontab -l 2>/dev/null | sed '/agsbx\/sing-box/d; /agsbx\/xray/d; /agsbx\/cloudflared/d; /websbx/d' > "$cron_tmp"
crontab "$cron_tmp" >/dev/null 2>&1
rm -rf "$HOME/bin/proxy" "$HOME/bin/agsbx"
if pidof systemd >/dev/null 2>&1; then
for svc in xr sb argo; do
systemctl stop "$svc" >/dev/null 2>&1
systemctl disable "$svc" >/dev/null 2>&1
done
rm -rf /etc/systemd/system/{xr.service,sb.service,argo.service}
elif command -v rc-service >/dev/null 2>&1; then
for svc in sing-box xray argo; do
rc-service "$svc" stop >/dev/null 2>&1
rc-update del "$svc" default >/dev/null 2>&1
done
rm -rf /etc/init.d/{sing-box,xray,argo} /etc/local.d/alpineargosbx.start /etc/local.d/alpinesubsbx.start
remove_hy2_chain
netfilter-persistent save >/dev/null 2>&1
rc-service iptables save >/dev/null 2>&1
rc-service ip6tables save >/dev/null 2>&1
fi
}
xrestart(){
if pidof systemd >/dev/null 2>&1; then
systemctl restart xr >/dev/null 2>&1 && systemctl is-active --quiet xr
elif command -v rc-service >/dev/null 2>&1; then
rc-service xray restart >/dev/null 2>&1
else
kill -15 $(pgrep -f 'agsbx/x' 2>/dev/null) >/dev/null 2>&1
nohup $HOME/agsbx/xray run -c $HOME/agsbx/xr.json >/dev/null 2>&1 &
sleep 1
pgrep -f 'agsbx/xray.*xr.json' >/dev/null 2>&1
fi
}
sbrestart(){
if pidof systemd >/dev/null 2>&1; then
systemctl restart sb >/dev/null 2>&1 && systemctl is-active --quiet sb
elif command -v rc-service >/dev/null 2>&1; then
rc-service sing-box restart >/dev/null 2>&1
else
kill -15 $(pgrep -f 'agsbx/s' 2>/dev/null) >/dev/null 2>&1
nohup $HOME/agsbx/sing-box run -c $HOME/agsbx/sb.json >/dev/null 2>&1 &
sleep 1
pgrep -f 'agsbx/sing-box.*sb.json' >/dev/null 2>&1
fi
}
port_read(){
[ -f "$HOME/agsbx/$1" ] && cat "$HOME/agsbx/$1" 2>/dev/null
}
port_add_option(){
opt_name="$1"
opt_file="$2"
opt_key="$3"
opt_core="$4"
opt_port=$(port_read "$opt_file")
[ -n "$opt_port" ] || return
port_i=$((port_i + 1))
printf '%s|%s|%s|%s|%s\n' "$port_i" "$opt_name" "$opt_file" "$opt_key" "$opt_core" >> "$port_menu_file"
printf '\033[1;36m%2s.\033[0m %-28s 当前端口：\033[1;32m%s\033[0m\n' "$port_i" "$opt_name" "$opt_port"
}
port_build_menu(){
port_menu_file="/tmp/proxy_ports.$$"
rm -f "$port_menu_file"
port_i=0
echo "============================================================"
echo "当前已安装协议端口如下："
echo "============================================================"
if grep -q 'xhttp-reality' "$HOME/agsbx/xr.json" 2>/dev/null; then port_add_option "Vless XHTTP Reality" "port_xh" "xhp" "xray"; fi
if grep -q 'vless-xhttp' "$HOME/agsbx/xr.json" 2>/dev/null; then port_add_option "Vless XHTTP" "port_vx" "vxp" "xray"; fi
if grep -q 'vless-ws' "$HOME/agsbx/xr.json" 2>/dev/null; then port_add_option "Vless WS" "port_vw" "vwp" "xray"; fi
if grep -q 'reality-vision' "$HOME/agsbx/xr.json" 2>/dev/null; then port_add_option "Vless TCP Reality Vision" "port_vl_re" "vlp" "xray"; fi
if grep -q 'vmess-xr' "$HOME/agsbx/xr.json" 2>/dev/null || grep -q 'vmess-sb' "$HOME/agsbx/sb.json" 2>/dev/null; then port_add_option "Vmess WS" "port_vm_ws" "vmp" "both"; fi
if grep -q 'socks5-xr' "$HOME/agsbx/xr.json" 2>/dev/null || grep -q 'socks5-sb' "$HOME/agsbx/sb.json" 2>/dev/null; then port_add_option "Socks5" "port_so" "sop" "both"; fi
if grep -q '"tag"[[:space:]]*:[[:space:]]*"hy2-sb"' "$HOME/agsbx/sb.json" 2>/dev/null; then port_add_option "Hysteria2" "port_hy2" "hyp" "sing-box"; fi
if grep -q '"tag"[[:space:]]*:[[:space:]]*"tuic5-sb"' "$HOME/agsbx/sb.json" 2>/dev/null; then port_add_option "Tuic" "port_tu" "tup" "sing-box"; fi
if grep -q '"tag"[[:space:]]*:[[:space:]]*"anytls-sb"' "$HOME/agsbx/sb.json" 2>/dev/null; then port_add_option "AnyTLS" "port_an" "anp" "sing-box"; fi
if grep -q '"tag"[[:space:]]*:[[:space:]]*"anyreality-sb"' "$HOME/agsbx/sb.json" 2>/dev/null; then port_add_option "AnyTLS Reality" "port_ar" "arp" "sing-box"; fi
if grep -q '"tag"[[:space:]]*:[[:space:]]*"ss"' "$HOME/agsbx/sb.json" 2>/dev/null; then port_add_option "Shadowsocks" "port_ss" "ssp" "sing-box"; fi
if [ "$port_i" -eq 0 ]; then
echo "未检测到已安装的协议端口，请先安装节点。"
rm -f "$port_menu_file"
return 1
fi
echo "============================================================"
}
port_used_by_other_protocol(){
new_port="$1"
skip_file="$2"
for pf in port_vl_re port_vm_ws port_vw port_hy2 port_tu port_xh port_vx port_an port_ar port_ss port_so subport.log; do
[ "$pf" = "$skip_file" ] && continue
oldp=$(port_read "$pf")
[ -n "$oldp" ] && [ "$oldp" = "$new_port" ] && return 0
done
return 1
}
detect_installed_protocol_flags(){
old_has_xray=no
old_has_singbox=no
xhp=; vxp=; vwp=; vlp=; vmp=; sop=; hyp=; tup=; anp=; arp=; ssp=
if grep -q 'xhttp-reality' "$HOME/agsbx/xr.json" 2>/dev/null; then xhp=xhpt; old_has_xray=yes; fi
if grep -q 'vless-xhttp' "$HOME/agsbx/xr.json" 2>/dev/null; then vxp=vxpt; old_has_xray=yes; fi
if grep -q 'vless-ws' "$HOME/agsbx/xr.json" 2>/dev/null; then vwp=vwpt; old_has_xray=yes; fi
if grep -q 'reality-vision' "$HOME/agsbx/xr.json" 2>/dev/null; then vlp=vlpt; old_has_xray=yes; fi
if grep -q 'vmess-xr' "$HOME/agsbx/xr.json" 2>/dev/null; then vmp=vmpt; old_has_xray=yes; fi
if grep -q 'socks5-xr' "$HOME/agsbx/xr.json" 2>/dev/null; then sop=sopt; old_has_xray=yes; fi
if grep -q 'vmess-sb' "$HOME/agsbx/sb.json" 2>/dev/null; then vmp=vmpt; old_has_singbox=yes; fi
if grep -q 'socks5-sb' "$HOME/agsbx/sb.json" 2>/dev/null; then sop=sopt; old_has_singbox=yes; fi
if grep -q '"tag"[[:space:]]*:[[:space:]]*"hy2-sb"' "$HOME/agsbx/sb.json" 2>/dev/null; then hyp=hypt; old_has_singbox=yes; fi
if grep -q '"tag"[[:space:]]*:[[:space:]]*"tuic5-sb"' "$HOME/agsbx/sb.json" 2>/dev/null; then tup=tupt; old_has_singbox=yes; fi
if grep -q '"tag"[[:space:]]*:[[:space:]]*"anytls-sb"' "$HOME/agsbx/sb.json" 2>/dev/null; then anp=anpt; old_has_singbox=yes; fi
if grep -q '"tag"[[:space:]]*:[[:space:]]*"anyreality-sb"' "$HOME/agsbx/sb.json" 2>/dev/null; then arp=arpt; old_has_singbox=yes; fi
if grep -q '"tag"[[:space:]]*:[[:space:]]*"ss"' "$HOME/agsbx/sb.json" 2>/dev/null; then ssp=sspt; old_has_singbox=yes; fi
}
current_hy2_jump_ports(){
hy2_now="$1"
[ -n "$hy2_now" ] || return
iptables -t nat -nL PROXY_HY2 2>/dev/null | grep -w "$hy2_now" | awk '{print $8}' | sed 's/dpts://; s/dpt://' | tr ',' ' ' | tr '\n' ' '
}
prepare_hy2_chain(){
table_cmd="$1"
command -v "$table_cmd" >/dev/null 2>&1 || return 0
"$table_cmd" -t nat -N PROXY_HY2 >/dev/null 2>&1 || true
"$table_cmd" -t nat -C PREROUTING -j PROXY_HY2 >/dev/null 2>&1 || "$table_cmd" -t nat -A PREROUTING -j PROXY_HY2 >/dev/null 2>&1
"$table_cmd" -t nat -F PROXY_HY2 >/dev/null 2>&1
}
remove_hy2_chain(){
for table_cmd in iptables ip6tables; do
command -v "$table_cmd" >/dev/null 2>&1 || continue
"$table_cmd" -t nat -D PREROUTING -j PROXY_HY2 >/dev/null 2>&1 || true
"$table_cmd" -t nat -F PROXY_HY2 >/dev/null 2>&1 || true
"$table_cmd" -t nat -X PROXY_HY2 >/dev/null 2>&1 || true
done
}
refresh_hy2_jump_ports(){
[ -n "$1" ] || return
[ -n "$2" ] || return
prepare_hy2_chain iptables
prepare_hy2_chain ip6tables
for hp in $1; do
hp=$(printf '%s' "$hp" | tr '-' ':')
iptables -t nat -A PROXY_HY2 -p udp --dport "$hp" -j DNAT --to-destination :"$2" >/dev/null 2>&1
command -v ip6tables >/dev/null 2>&1 && ip6tables -t nat -A PROXY_HY2 -p udp --dport "$hp" -j DNAT --to-destination :"$2" >/dev/null 2>&1
done
netfilter-persistent save >/dev/null 2>&1
rc-service iptables save >/dev/null 2>&1
rc-service ip6tables save >/dev/null 2>&1
}
rebuild_after_port_change(){
detect_installed_protocol_flags
changed_file="$1"
new_port="$2"
old_hy2_port=$(port_read port_hy2)
hy2_jump_ports=$(current_hy2_jump_ports "$old_hy2_port")
port_backup_dir=$(mktemp -d "${TMPDIR:-/tmp}/proxy-port.XXXXXX") || return 1
cp -p "$HOME/agsbx/$changed_file" "$port_backup_dir/port.old" 2>/dev/null || true
cp -p "$HOME/agsbx/xr.json" "$port_backup_dir/xr.json" 2>/dev/null || true
cp -p "$HOME/agsbx/sb.json" "$port_backup_dir/sb.json" 2>/dev/null || true
echo "$new_port" > "$HOME/agsbx/$changed_file"
ym_vl_re=$(cat "$HOME/agsbx/ym_vl_re" 2>/dev/null)
cdnym=$(cat "$HOME/agsbx/cdnym" 2>/dev/null)
rm -f "$HOME/agsbx/xr.json" "$HOME/agsbx/sb.json"
build_ok=yes
if [ "$old_has_singbox" = no ]; then
installxray
xrsbvm
xrsbso
warpsx
xrsbout || build_ok=no
elif [ "$old_has_xray" = no ]; then
installsb
xrsbvm
xrsbso
warpsx
xrsbout || build_ok=no
else
installsb
installxray
xrsbvm
xrsbso
warpsx
xrsbout || build_ok=no
fi
if [ "$build_ok" != yes ]; then
echo "新端口配置生成失败，正在恢复原配置。"
[ -f "$port_backup_dir/port.old" ] && cp -p "$port_backup_dir/port.old" "$HOME/agsbx/$changed_file"
[ -f "$port_backup_dir/xr.json" ] && cp -p "$port_backup_dir/xr.json" "$HOME/agsbx/xr.json"
[ -f "$port_backup_dir/sb.json" ] && cp -p "$port_backup_dir/sb.json" "$HOME/agsbx/sb.json"
[ "$old_has_xray" = yes ] && xrestart >/dev/null 2>&1 || true
[ "$old_has_singbox" = yes ] && sbrestart >/dev/null 2>&1 || true
rm -rf "$port_backup_dir"
return 1
fi
if [ "$changed_file" = "port_hy2" ] && [ -n "$hy2_jump_ports" ]; then
refresh_hy2_jump_ports "$hy2_jump_ports" "$new_port"
fi
if [ "$old_has_xray" = yes ]; then xrestart || { echo "Xray 重启失败，已保留诊断信息。"; rm -rf "$port_backup_dir"; return 1; }; fi
if [ "$old_has_singbox" = yes ]; then sbrestart || { echo "Sing-box 重启失败，已保留诊断信息。"; rm -rf "$port_backup_dir"; return 1; }; fi
rm -rf "$port_backup_dir"
sleep 2
cip
}
change_node_port(){
if [ ! -d "$HOME/agsbx" ]; then
echo "未检测到脚本安装目录，请先安装节点。"
exit 1
fi
port_build_menu || exit 1
printf '请输入要修改的协议编号：'
read choice
selected_line=$(grep "^${choice}|" "$port_menu_file" 2>/dev/null)
rm -f "$port_menu_file"
if [ -z "$selected_line" ]; then
echo "选择无效，已取消。"
exit 1
fi
selected_name=$(printf '%s' "$selected_line" | cut -d'|' -f2)
selected_file=$(printf '%s' "$selected_line" | cut -d'|' -f3)
old_port=$(port_read "$selected_file")
echo
echo "请选择 $selected_name 的端口更换方式："
echo "  1. 随机更换为新的可用端口（默认）"
echo "  2. 输入指定端口"
printf '请输入选项 [1]：'
read port_change_mode
[ -n "$port_change_mode" ] || port_change_mode=1
case "$port_change_mode" in
1)
new_port=$(allocate_port) || exit 1
echo "已随机选择新端口：$new_port"
;;
2)
printf '请输入 %s 的新端口：' "$selected_name"
read new_port
if ! port_valid "$new_port"; then
echo "端口格式错误，请输入 1-65535 之间的数字。"
exit 1
fi
if [ "$new_port" = "$old_port" ]; then
echo "新端口和当前端口相同，无需修改。"
exit 0
fi
if port_used_by_other_protocol "$new_port" "$selected_file"; then
echo "端口 $new_port 已被当前脚本的其它协议或订阅服务使用，请换一个端口。"
exit 1
fi
if ss -lntup 2>/dev/null | grep -Eq "[:.]${new_port}[[:space:]]"; then
echo "端口 $new_port 当前已被系统占用，请换一个端口。"
exit 1
fi
;;
*)
echo "选择无效，已取消。"
exit 1
;;
esac
echo "正在将 $selected_name 端口从 $old_port 修改为 $new_port，请稍等..."
rebuild_after_port_change "$selected_file" "$new_port" || { echo "端口修改失败，已停止后续操作。"; exit 1; }
echo
echo "端口修改完成：$selected_name $old_port -> $new_port"
echo "节点分享链接、二维码汇总网页和 Clash/Mihomo 订阅已同步更新。"
}
if [ "$1" = "del" ]; then
cleandel
rm -rf sbx_update "$HOME/agsbx" "$HOME/websbx"
rm -f /etc/sysctl.d/99-proxy-tuning.conf
rm -f /etc/security/limits.d/99-proxy-limits.conf
echo "卸载完成"
echo "欢迎继续使用一键节点脚本生成" && sleep 2
echo
showmode
exit
elif [ "$1" = "rep" ] || [ "$PROXY_EXISTING_REBUILD" = 1 ]; then
rep_backup_dir=$(mktemp -d "${TMPDIR:-/tmp}/proxy-rep.XXXXXX") || exit 1
[ -d "$HOME/agsbx" ] && cp -a "$HOME/agsbx" "$rep_backup_dir/agsbx"
if pidof systemd >/dev/null 2>&1; then mkdir -p "$rep_backup_dir/systemd"; cp -p /etc/systemd/system/xr.service /etc/systemd/system/sb.service "$rep_backup_dir/systemd/" 2>/dev/null || true; fi
rep_restore_pending=1
cleandel
rm -rf "$HOME/agsbx"/{sb.json,xr.json,sbargoym.log,sbargotoken.log,argo.log,argoport.log,cdnym,name}
echo "一键节点脚本生成" && sleep 2
echo
elif [ "$1" = "list" ]; then
cip
exit
elif [ "$1" = "port" ]; then
change_node_port
exit
elif [ "$1" = "upx" ]; then
[ -x "$HOME/agsbx/xray" ] && cp -p "$HOME/agsbx/xray" "$HOME/agsbx/xray.rollback"
if upxray && { [ ! -f "$HOME/agsbx/xr.json" ] || "$HOME/agsbx/xray" run -test -c "$HOME/agsbx/xr.json" >/dev/null 2>&1; } && xrestart; then
rm -f "$HOME/agsbx/xray.rollback"
echo "Xray内核更新完成"; sleep 2; cip
else
echo "Xray更新或重启失败，正在恢复旧内核。"
if [ -f "$HOME/agsbx/xray.rollback" ]; then mv -f "$HOME/agsbx/xray.rollback" "$HOME/agsbx/xray"; chmod +x "$HOME/agsbx/xray"; xrestart || true; fi
exit 1
fi
exit
elif [ "$1" = "ups" ]; then
[ -x "$HOME/agsbx/sing-box" ] && cp -p "$HOME/agsbx/sing-box" "$HOME/agsbx/sing-box.rollback"
if upsingbox && { [ ! -f "$HOME/agsbx/sb.json" ] || "$HOME/agsbx/sing-box" check -c "$HOME/agsbx/sb.json" >/dev/null 2>&1; } && sbrestart; then
rm -f "$HOME/agsbx/sing-box.rollback"
echo "Sing-box内核更新完成"; sleep 2; cip
else
echo "Sing-box更新或重启失败，正在恢复旧内核。"
if [ -f "$HOME/agsbx/sing-box.rollback" ]; then mv -f "$HOME/agsbx/sing-box.rollback" "$HOME/agsbx/sing-box"; chmod +x "$HOME/agsbx/sing-box"; sbrestart || true; fi
exit 1
fi
exit
elif [ "$1" = "res" ]; then
for P in /proc/[0-9]*; do
[ -L "$P/exe" ] || continue
TARGET=$(readlink -f "$P/exe" 2>/dev/null) || continue
case "$TARGET" in
*"/agsbx/s"*)
kill "$(basename "$P")" 2>/dev/null
sbrestart
;;
*"/agsbx/x"*)
kill "$(basename "$P")" 2>/dev/null
xrestart
;;
*"/agsbx/c"*)
kill "$(basename "$P")" 2>/dev/null
kill -15 $(pgrep -f 'agsbx/c' 2>/dev/null) >/dev/null 2>&1
if [ -e "$HOME/agsbx/sbargotoken.log" ]; then
if pidof systemd >/dev/null 2>&1; then
systemctl restart argo >/dev/null 2>&1
elif command -v rc-service >/dev/null 2>&1; then
rc-service argo restart >/dev/null 2>&1
else
nohup $HOME/agsbx/cloudflared tunnel --no-autoupdate --edge-ip-version auto --protocol http2 run --token $(cat $HOME/agsbx/sbargotoken.log 2>/dev/null) >/dev/null 2>&1 &
fi
else
nohup $HOME/agsbx/cloudflared tunnel --url http://localhost:$(cat $HOME/agsbx/argoport.log 2>/dev/null) --edge-ip-version auto --no-autoupdate --protocol http2 > $HOME/agsbx/argo.log 2>&1 &
fi
;;
esac
done
sleep 5 && echo "重启完成" && sleep 3 && cip
exit
fi
if ! find /proc/*/exe -type l 2>/dev/null | grep -E '/proc/[0-9]+/exe' | xargs -r readlink 2>/dev/null | grep -Eq 'agsbx/(s|x)' && ! pgrep -f 'agsbx/(s|x)' >/dev/null 2>&1; then
for P in /proc/[0-9]*; do if [ -L "$P/exe" ]; then TARGET=$(readlink -f "$P/exe" 2>/dev/null); if echo "$TARGET" | grep -qE '/agsbx/c|/agsbx/s|/agsbx/x'; then PID=$(basename "$P"); kill "$PID" 2>/dev/null && echo "Killed $PID ($TARGET)" || echo "Could not kill $PID ($TARGET)"; fi; fi; done
kill -15 $(pgrep -f 'agsbx/s' 2>/dev/null) $(pgrep -f 'agsbx/c' 2>/dev/null) $(pgrep -f 'agsbx/x' 2>/dev/null) >/dev/null 2>&1
if [ -z "$( (command -v curl >/dev/null 2>&1 && curl -s4m5 -k "$v46url" 2>/dev/null) || (command -v wget >/dev/null 2>&1 && timeout 3 wget -4 -qO- --tries=2 "$v46url" 2>/dev/null) )" ]; then
repair_dns_if_needed "$1" || true
fi
if [ -n "$( (command -v curl >/dev/null 2>&1 && curl -s6m5 -k "$v46url" 2>/dev/null) || (command -v wget >/dev/null 2>&1 && timeout 3 wget -6 -qO- --tries=2 "$v46url" 2>/dev/null) )" ]; then
sendip="2606:4700:d0::a29f:c001"
xendip="[2606:4700:d0::a29f:c001]"
else
sendip="162.159.192.1"
xendip="162.159.192.1"
fi
echo "VPS系统：$op"
echo "CPU架构：$cpu"
echo "一键节点脚本生成" && sleep 1
show_progress 40 "准备下载内核和写入配置"
ins
if [ -n "$sub" ]; then
show_progress 82 "生成订阅文件和本地订阅服务"
subtokenipsub(){
if [ -z "$subid" ]; then
if [ -s "$HOME/agsbx/subtoken.log" ]; then
subtoken=$(cat "$HOME/agsbx/subtoken.log")
else
subtoken=$(random_url_token)
fi
else
subtoken="$subid"
fi
case "$subtoken" in
*[!A-Za-z0-9._-]*|"")
echo "订阅路径 token 只能包含字母、数字、点、下划线和横线。"
exit 1
;;
esac
old_subtoken=$(cat "$HOME/agsbx/subtoken.log" 2>/dev/null)
case "$old_subtoken" in
""|"$subtoken") ;;
*) rm -rf "$HOME/websbx/$old_subtoken" ;;
esac
printf '%s\n' "$subtoken" > "$HOME/agsbx/subtoken.log"
}
subportipsub(){
if [ -z "$subpt" ]; then
if [ -n "$(cat "$HOME/agsbx/subport.log" 2>/dev/null)" ]; then
subport=$(cat $HOME/agsbx/subport.log)
else
subport=$(allocate_port) || exit 1
fi
else
subport="$subpt"
fi
if ! port_valid "$subport"; then
echo "订阅端口必须是 1-65535 之间的数字。"
exit 1
fi
old_subport=$(cat "$HOME/agsbx/subport.log" 2>/dev/null)
if port_used_by_other_protocol "$subport" "subport.log"; then
echo "订阅端口 $subport 已被节点协议使用。"
exit 1
fi
if [ "$subport" != "$old_subport" ] && ss -lntup 2>/dev/null | grep -Eq "[:.]${subport}[[:space:]]"; then
echo "订阅端口 $subport 已被系统其他程序占用。"
exit 1
fi
echo "$subport" > "$HOME/agsbx/subport.log"
}
subtokenipsub && subportipsub
echo "请稍后…………"
kill -15 $(pgrep -f 'websbx' 2>/dev/null) >/dev/null 2>&1
web_token=$(cat "$HOME/agsbx/subtoken.log" 2>/dev/null)
mkdir -p "$HOME/websbx/$web_token"
chmod 711 "$HOME/websbx" "$HOME/websbx/$web_token" 2>/dev/null || true
ln -sf "$HOME/agsbx/clmi.yaml" "$HOME/websbx/$web_token/clmi.yaml"
rm -f "$HOME/websbx/$web_token/sbox.json" "$HOME/websbx/$web_token/jhsub.txt"
ln -sfn "$HOME/agsbx/qrcodes" "$HOME/websbx/$web_token/qrcodes"
if command -v apk >/dev/null 2>&1; then
busybox-extras httpd -f -p "$(cat $HOME/agsbx/subport.log 2>/dev/null)" -h $HOME/websbx > /dev/null 2>&1 &
else
busybox httpd -f -p "$(cat $HOME/agsbx/subport.log 2>/dev/null)" -h $HOME/websbx > /dev/null 2>&1 &
fi
sleep 5
if ! ss -lntp 2>/dev/null | grep -Eq "[:.]$(cat "$HOME/agsbx/subport.log")[[:space:]]"; then
echo "订阅网页服务启动失败，端口未监听。"
exit 1
fi
if command -v apk >/dev/null 2>&1; then
cat > /etc/local.d/alpinesubsbx.start <<EOF
#!/bin/bash
sleep 10
busybox-extras httpd -f -p \$(cat $HOME/agsbx/subport.log 2>/dev/null) -h $HOME/websbx > /dev/null 2>&1 &
EOF
chmod +x /etc/local.d/alpinesubsbx.start
rc-update add local default >/dev/null 2>&1
else
new_temp_file || exit 1
cron_tmp="$proxy_tmp_file"
crontab -l 2>/dev/null | sed '/websbx/d' > "$cron_tmp"
echo '@reboot sleep 10 && /bin/bash -c "busybox httpd -f -p $(cat $HOME/agsbx/subport.log 2>/dev/null) -h $HOME/websbx > /dev/null 2>&1 &"' >> "$cron_tmp"
crontab "$cron_tmp" >/dev/null 2>&1
fi
echo "本地IP订阅链接已更新完成"
fi
if [ -n "$hyjpt" ] && [ -n "$hyp" ]; then
show_progress 88 "配置 Hysteria2 跳跃端口"
echo
echo "设置Hysteria2协议的跳跃端口：$hyjpt"
hyport=$(cat "$HOME/agsbx/port_hy2")
refresh_hy2_jump_ports "$hyjpt" "$hyport"
netfilter-persistent save >/dev/null 2>&1
if command -v rc-service >/dev/null 2>&1 && command -v rc-update >/dev/null 2>&1; then
rc-update show default 2>/dev/null | grep -q 'iptables' || rc-update add iptables >/dev/null 2>&1
rc-update show default 2>/dev/null | grep -q 'ip6tables' || rc-update add ip6tables >/dev/null 2>&1
rc-service iptables save >/dev/null 2>&1
rc-service ip6tables save >/dev/null 2>&1
fi
fi
show_progress 92 "整理节点分享链接和汇总网页"
cip
show_progress 100 "安装完成"
rep_restore_pending=0
echo
else
echo "一键节点脚本生成"
echo
argosbxstatus
echo
echo "快捷命令如下："
showmode
exit
fi
