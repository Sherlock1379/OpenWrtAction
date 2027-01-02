#!/usr/bin/env bash
# Run from the OpenWrt source root, before and after 'make prepare'.
set -euo pipefail
fail() { echo "::error::sched-bpf: $*" >&2; exit 1; }
check_flags() {
    local flag
    for flag in CONFIG_NET_SCHED=y CONFIG_NET_CLS_ACT=y CONFIG_NET_CLS_BPF=m CONFIG_NET_ACT_BPF=m; do
        grep -Fxq "$flag" "$1" || fail "$1 lacks $flag"
    done
    echo "sched-bpf: $1 enables traffic control and both BPF modules"
}

case "$1" in
    overrides)
        # Use the same metadata conversion as include/kernel-defaults.mk.
        patchver=$(awk -F ':=' '/^KERNEL_PATCHVER[[:space:]]*:=/ {print $2; exit}' target/linux/x86/Makefile)
        [[ -n "$patchver" ]] || fail "cannot identify x86 kernel version"
        perl scripts/package-metadata.pl kconfig tmp/.packageinfo .config "$patchver" > tmp/sched-kconfig
        check_flags tmp/sched-kconfig
        ;;
    modules)
        shopt -s nullglob
        kernels=(build_dir/target-*/linux-x86_64/linux-[0-9]*/.config)
        [[ ${#kernels[@]} == 1 ]] || fail "expected one configured x86_64 kernel, got ${#kernels[@]}"
        check_flags "${kernels[0]}"
        for mod in cls_bpf act_bpf; do
            path="${kernels[0]%/.config}/net/sched/$mod.ko"
            [[ -s "$path" ]] || fail "missing $path"
            echo "Verified $path"
        done
        ;;
    *) fail "expected overrides or modules" ;;
esac
