#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
ip="$(python3 "$root/custom/policy.py" lan)"
target=package/base-files/files/bin/config_generate
sed -i "/lan)/s/192\.168\.1\.1/$ip/g" "$target"
grep -F 'lan)' "$target" | grep -Fq "$ip"
mkdir -p files/etc/uci-defaults
cat > files/etc/uci-defaults/99-set-lan-ip <<'EOF'
#!/bin/sh
# Keep an existing non-default IP when upgrading with saved settings.
case "$(uci -q get network.lan.ipaddr)" in
    ""|192.168.1.1|192.168.1.1/24)
        uci set network.lan.ipaddr='@LAN@'
        uci set network.lan.netmask='255.255.255.0'
        uci commit network ;;
esac
if uci -q get dropbear.@dropbear[0] >/dev/null; then
    uci set dropbear.@dropbear[0].Port='2222'
    uci commit dropbear
fi
exit 0
EOF
sed -i "s/@LAN@/$ip/g" files/etc/uci-defaults/99-set-lan-ip
chmod +x files/etc/uci-defaults/99-set-lan-ip
