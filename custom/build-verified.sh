#!/usr/bin/env bash
# Fail before package compilation if Kconfig discarded a required action.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
logs="$RUNNER_TEMP/firmware-logs"
mkdir -p "$logs"
cp .config "$logs/firmware.config"
bash "$root/custom/check-sched.sh" overrides 2>&1 | tee "$logs/preflight.log"
cp tmp/sched-kconfig "$logs/kernel-overrides.config"
build() {
    local phase=$1
    shift
    # Keep verbose compiler output off the GitHub UI, but retain it on failure.
    make -j"$(nproc)" V=s "$@" 2>&1 | tee "$logs/$phase.log" |
        awk 'NR % 2000 == 1 || /(^ERROR:|: error:|fatal error:|\*\*\* \[|Entering directory .*package\/kernel\/linux)/ {print substr($0,1,500); fflush()}'
}
build kernel prepare
for config in build_dir/target-*/linux-x86_64/linux-[0-9]*/.config; do
    if [[ -f "$config" ]]; then cp "$config" "$logs/kernel.config"; fi
done
bash "$root/custom/check-sched.sh" modules 2>&1 | tee "$logs/sched-check.log"
build firmware world
