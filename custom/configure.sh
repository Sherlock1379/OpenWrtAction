#!/usr/bin/env bash
# Run in the OpenWrt source directory after all feeds have been installed.
set -eo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
case "$1:$2" in openwrt:X86|immortalwrt:X86) ;; *) echo "Unexpected target $1:$2" >&2; exit 2 ;; esac
python3 "$root/custom/policy.py" render "$1"
make defconfig
python3 "$root/custom/policy.py" check
bash "$root/custom/check-sched.sh" overrides
ip="$(python3 "$root/custom/policy.py" lan)"
grep -Fq "$ip" package/base-files/files/bin/config_generate
grep -Fq "$ip" files/etc/uci-defaults/99-set-lan-ip
