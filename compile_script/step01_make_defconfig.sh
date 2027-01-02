#!/usr/bin/env bash
# CI builds always render the current fork policy on top of the x86/64 seed.
set -eo pipefail
bash "$GITHUB_WORKSPACE/custom/configure.sh" "$1" X86
cp .config "$GITHUB_WORKSPACE/config/${1}_config/X86.config"
rm -f .config
