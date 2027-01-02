#!/bin/bash
#
# Copyright (c) 2019-2025 SmallProgram <https://github.com/smallprogram>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#
# https://github.com/smallprogram/OpenWrtAction
# File name: diy-part2.sh
# Description: OpenWrt DIY script part 2 (After Update feeds)
#

# Add patches
if [ "$GITHUB_ACTIONS" = "true" ] && [ -n "$GITHUB_RUN_ID" ] && [ -n "$GITHUB_WORKFLOW" ]; then
    PATCHES_SRC_DIR="$GITHUB_WORKSPACE"
else
    PATCHES_SRC_DIR="../OpenWrtAction"
fi

#------------------------------------------------------移植包------------------------------------------------------------
# --- 拉取上游仓库 ---
rm -rf temp_resp

# =================================================================
# 极速拉取并注入 Feeds 树的函数
# =================================================================
inject_feed() {
    local repo_url="$1"
    local feed_dir="$2"
    shift 2
    local paths=("$@")

    echo "🚀 正在从 $repo_url 极速拉取至 $feed_dir ..."
    
    # 使用稀疏检出极速下载（不会拉取无关代码）
    git clone --filter=blob:none --sparse --depth=1 "$repo_url" temp_repo > /dev/null 2>&1
    cd temp_repo
    git sparse-checkout set "${paths[@]}" > /dev/null 2>&1
    
    # 提取上游最新的 Commit 时间戳 (作为兜底时间)
    local fallback_time=$(git log -1 --format=%cd --date=unix 2>/dev/null)
    cd ..

    for p in "${paths[@]}"; do
        if [ -d "temp_repo/$p" ]; then
            local pkg_name=$(basename "$p")
            local dest_path="$feed_dir/$pkg_name"
            
            # 1. 动态清理 OpenWrt 软链接 (防止文件类型冲突)
            local feed_name=$(echo "$feed_dir" | cut -d'/' -f2)
            local symlink_path="package/feeds/$feed_name/$pkg_name"
            if [ -h "$symlink_path" ] || [ -d "$symlink_path" ]; then
                rm -rf "$symlink_path"
            fi

            # 2. 清理并覆盖目标目录
            rm -rf "$dest_path"
            cp -r "temp_repo/$p" "$dest_path"

            # 3. 尝试提取文件真实时间戳，如果失败则使用整个库的 commit 时间
            local file_time=$(cd temp_repo && git log -1 --format=%cd --date=unix -- "$p" 2>/dev/null)
            if [ -z "$file_time" ]; then
                file_time=$fallback_time
            fi
            
            # 修改时间戳，欺骗 OpenWrt 编译缓存
            find "$dest_path" -exec touch -m -d @"$file_time" {} +
            
            echo "✅ 已成功注入并伪装时间戳: $pkg_name"
        fi
    done

    rm -rf temp_repo
}

# =================================================================
# 执行注入任务 (注意这里的目标目录直接是 feeds 对应的实际目录)
# =================================================================

# 1. 注入基础依赖包
inject_feed "https://github.com/openwrt/packages.git" "feeds/packages/lang" \
    "lang/golang"

# inject_feed "https://github.com/openwrt/luci.git" "feeds/luci/modules" \
#     "modules/luci-mod-dashboard"

inject_feed "https://github.com/immortalwrt/packages.git" "feeds/packages/net" \
    "net/vlmcsd" \
    "net/udp2raw"

# 2. 注入 LuCI 界面
inject_feed "https://github.com/immortalwrt/luci.git" "feeds/luci/applications" \
    "applications/luci-app-diskman" \
    "applications/luci-app-ramfree" \
    "applications/luci-app-vlmcsd"

echo "🎉 所有插件注入完毕，保持了原汁原味的 Makefile 相对路径！"
#--------------------------------------------------------------end 移植包--------------------------------------------------------

#-----------------------------------------------修改脚本------------------------------------------------------------
test -f feeds/packages/net/udp2raw/Makefile || { echo "Missing udp2raw backend" >&2; exit 1; }
mkdir -p dl
cp -r "$PATCHES_SRC_DIR"/library/* ./dl/
bash "$PATCHES_SRC_DIR/custom/network.sh" || exit 1

# --- Enable BBR ---
mkdir -p files/etc/sysctl.d
cat << 'EOF' > files/etc/sysctl.d/99-bbr.conf
net.ipv4.tcp_congestion_control=bbr
EOF
# --- End BBR Configuration ---

#------------------------------------------------end 修改脚本-------------------------------------------------------

echo "DIY2 is complate!"
