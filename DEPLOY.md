# DS 部署说明（基于 2026-12-17 上游源码重建）

本目录 DS/ 只包含**需要改动**的 9 个文件，按 fork 仓库的相对路径放置。
上游原件 OpenWrt/OpenWrtAction-main 未做任何改动；部署时把这 9 个文件覆盖到你的 fork 仓库同路径即可。

本批（2026-12-17 源码）两个 `X86.config` 都有变化：上游新增 1 个默认开启的插件 `luci-app-vantage-updater`（两份 config 都是 =y，已按精简规则关停），并新增 5 条默认关闭的 vantage 各组件 `-fa` 语言包行。其余 7 个脚本与 2026-12-12 批**逐字节相同**（SHA 未变）；这次要覆盖两个 config，整批 9 个一起覆盖同样安全。

- 重建脚本：OpenWrt/tools/x3_build.py（从 OpenWrtAction-main 读源码，改写后写入 DS）
- 关包清单：OpenWrt/tools/disable_openwrt.json（115 项）、disable_immortalwrt.json（120 项）
- 校验脚本：OpenWrt/tools/x11_verify.py（关键词残留 / workflow 结构 / 目标表比对）、OpenWrt/tools/x12_keep.py（保留清单逐项）
- 上一批产物已归档：OpenWrt/BAK/2026-12-12（10 个文件，与归档前 DS 逐字节一致）
- 本批工作日期：2026-12-18
- 上游源码时间戳：2026-12-17 23:06

## 1. 文件清单与 SHA-256（部署后可用 x10_verify_repo.ps1 比对）

| 文件 | 字节 | SHA-256 |
| --- | --- | --- |
| .github/workflows/Build_Multi_Platform(V6).yml | 30207 | 63e84a6e16c5282a4346ed4b67e71dbf8431f0d96e9cfaf1a7241d4423ea992a |
| .github/workflows/Cache_Multi_Platform(V6).yml | 18042 | 0ca73f3ee2c741f7fcdc779a4933d5d8ebc654ef9d095e47f2e3c28e333ac221 |
| compile_script/platforms.sh | 1968 | 7a8b10fd914f5b7eb7ec458a4730fef24053277232d1d927fb9fa2442cf0959f |
| platform_function.sh | 47805 | 29048b58b244f7d3b2e9f89022080850987c27bce3c6a183c199b6598bbca88f |
| diy_script/custom_feeds_and_packages.sh | 4714 | 5e3fc1a4c2b01e5357e70211e46ec32a494479215a1f64af8f7c9c3a5e180853 |
| diy_script/openwrt_diy/diy-part2.sh | 7042 | cb34d6faadde935680a9682b0813e4ecca3cb5880d142dd40559a3c1233ff2ca |
| diy_script/immortalwrt_diy/diy-part2.sh | 6643 | 0ada4e10d807cb73c2c4eb8c7c33382633b5189fa598f6843d3d74867a5c8369 |
| config/openwrt_config/X86.config | 352995 | 739af6d69d517f37462d26533606f922e65a6bd45591b8dcfe1bbc6339dcc296 |
| config/immortalwrt_config/X86.config | 368727 | 7cdd5cfbf87a9a8f85627dcc4ba04d3f689618ba9e007df1b8162b7d58f4185e |

## 2. 每个文件改了什么

### .github/workflows/Build_Multi_Platform(V6).yml（824 → 792 行，+3 / -36）
- 编译机依赖清单下载地址：`smallprogram/OpenWrtAction` → `${{ github.repository }}`（:381）。
- ghcr 缓存镜像名 ×2（:474 拉取、:636 推送）：`ghcr.io/smallprogram/...` → `ghcr.io/${REPO_OWNER}/openwrt-base-cache-$PLATFORM_NAME:latest`，`REPO_OWNER` 已由脚本 `tr '[:upper:]' '[:lower:]'` 归一化。
- 删除 compile 步骤里的 rustdesk 段（原 :667-671，`chmod/source DIY_P4_SH` + `install_rustdesk_server`）。
- 删除整个 `final-execution-jobs`（原 :795-824），含 `peter-evans/repository-dispatch@v4` 与 `secrets.MY_SECRET_PAT`。

### .github/workflows/Cache_Multi_Platform(V6).yml（472 → 472 行，+3 / -3）
- 同样的依赖 URL 替换（:192）与 ghcr 镜像名 ×2（:285、:443）。

### compile_script/platforms.sh（68 → 57 行，+4 / -15）
- `source_code_platforms=(openwrt immortalwrt)`：删掉 lede 源与 lede_value。
- `openwrt_platforms=(X86)`、`immortalwrt_platforms=(X86)`：矩阵从 36 个编译任务降到 2 个编译任务 + 2 个 source_init。
- openwrt_value 删除 `DIY_P4_SH` 键。

### platform_function.sh（1034 → 1028 行，-6）
- 本轮上游把 rustdesk 安装从 workflow 搬到了这里（defconfig 之后按 openwrt_dir_front 判断）。DS 版本删掉这 6 行，不再引用 diy-part4.sh。

### diy_script/custom_feeds_and_packages.sh（122 → 113 行，+1 / -10）
- 扩展 feed 只留 4 个：`passwall_packages`、`passwall`、`nikki`（新增，插在第 7 行）、`OpenClash`（本轮要求打开 OpenClash，故保留其 feed）；删除 passwall2、helloworld、ghfu、accesspolicycontroller。
- 本轮上游把 feed 行的 `;main`/`;master` 分支后缀去掉了，DS 插 nikki 的锚点已改成不带后缀的写法。
- 自定义包 clone 保留主题包与 diskman/ramfree/vlmcsd/smartdns 相关；注释掉 mosdns(v5)、netspeedtest、bandix、bandix-plus 的 clone（对应插件本次不保留）。

### diy_script/openwrt_diy/diy-part2.sh（196 → 196 行，+18 / -18）
- 注入列表精简为：lang/golang、lang/rust（编译依赖）、net/vlmcsd；luci-app-diskman、luci-app-ramfree、luci-app-vlmcsd、**luci-app-arpbind**、**luci-app-cifs-mount**（openwrt 源本身没有最后两个，必须靠注入）。
- 删掉上游本轮新加的 ssrp 依赖注入块（`net/3proxy`），随 ssr-plus 一起不保留。
- 默认 IP：`sed 's/192.168.1.1/192.168.89.2/g' package/base-files/files/bin/config_generate`（上游此行原本改的是 10.10.0.253）。
- 删除 rustdesk-server 的 uci-defaults 清理行。
- 新增 `files/etc/uci-defaults/99-set-lan-ip`：`uci set network.lan.ipaddr=192.168.89.2` + netmask 255.255.255.0 + commit，exit 0，不重启网络。

### diy_script/immortalwrt_diy/diy-part2.sh（182 → 189 行，+16 / -9）
- 同样删掉上游新加的 `net/3proxy` 注入块、改默认 IP（:97）、新增 99-set-lan-ip。

### config/openwrt_config/X86.config（9119 → 9126 行，+118 / -110）
- 按 tools/disable_openwrt.json（115 项）+ x3_build.py 内置增补（12 项，实际生效 126 条）关停 109 个 =y 符号（含全部 INCLUDE_* 与 i18n）：passwall2、ssr-plus、homeproxy、mosdns、adguardhome、openvpn、ddns-go、cloudflared、zerotier、tailscale(-community)、udpxy、udp2raw 缺项、nmap-full、accesspolicycontroller、ghfu、hd-idle、keepalived、uhttpd(LuCI 前端，保留 uhttpd 本体)、netspeedtest、wol、wechatpush、bandix(+plus)、eqos、statistics(+collectd 全家)、vnstat2、rustdesk-server、vantage-tailscale（含 i18n）、acl（LuCI 的 ACL 页，12-06 那批上游新开）、**vantage-updater**（Vantage 主题的在线更新插件，本轮上游新开）。
- 强制开启 7 项：nikki、luci-app-nikki、luci-i18n-nikki-zh-cn、luci-app-arpbind、luci-i18n-arpbind-zh-cn、luci-app-cifs-mount、luci-i18n-cifs-mount-zh-cn（openclash 上游本就 =y，保持）。
- `CONFIG_TARGET_PREINIT_IP="192.168.89.2"`。
- 结果：CONFIG_PACKAGE_*.=y 从 777 → 675；全 CONFIG_*.=y 从 1405 → 1303。

### config/immortalwrt_config/X86.config（9528 → 9531 行，+121 / -117）
- 按 tools/disable_immortalwrt.json（120 项）+ x3_build.py 内置增补（14 项，实际生效 133 条）关停 116 个 =y 符号，集合同上（本源还多 rclone 的两个 INCLUDE、zerotier，以及 vantage-updater）。
- 强制开启 nikki 3 项；`CONFIG_TARGET_PREINIT_IP="192.168.89.2"`。
- 结果：CONFIG_PACKAGE_*.=y 从 810 → 697；全 CONFIG_*.=y 从 1473 → 1360。

## 3. 本次保留的插件（用户清单）

- 代理/网络：**passwall**（含 16 个 luci-app-passwall_INCLUDE_* 全部 =y）、**smartdns**、**upnp**、**openclash**、**nikki**。
- 系统/工具：commands、ramfree、diskman、cifs-mount、package-manager、ttyd、vlmcsd、firewall、acme、arpbind、banip、openssh-server、openssh-sftp-server。
- 主题/界面：UI Themes and Interfaces 全保留 —— 7dollar、argon(+argon-config)、kucat(+kucat-config)、carbon、aurora、material3、Arwi、alpha(+alpha-config)、bootstrap、footstrap、material、openwrt、openwrt-2020、vantage app/theme、vantage-aps、vantage-traffic。
- 校验结果：x12_keep.py 两份 config 均 `keep/themes missing_or_off=0`。

## 4. 有意保留、可能被问到的几项

- `openssh-server` / `openssh-sftp-server`：保留。diy-part2 里的 `99-custom-ssh-config` 会给 OpenSSH 写 sshd_config 并在 22 端口起服务，删了这段会报错；不想用可在 SSH 配置生成段落里一并去掉。
- `ruby` 及其 8 个模块：保留（OpenClash 的部分脚本依赖 ruby，关闭后个别功能会异常）。
- `uhttpd`、`uhttpd-mod-ubus`：保留（LuCI 的 Web 服务本体，只关了 LuCI 页面 `luci-app-uhttpd`）。
- `kmod-wireguard` / `wireguard-tools`：保留，只关了 LuCI 前端 `luci-proto-wireguard`。
- `timeout 25m make download -j8`：未改动（改小时可能让部分包下载失败，故障会推迟到编译阶段才暴露）。

## 5. 部署步骤

1. 把这 9 个文件按相同相对路径覆盖到你的 fork 仓库（**两个 .github/workflows/*.yml 必须一起换**，只换 platforms.sh 会重现 `source: ... is a directory` 与 ghcr permission_denied 两个报错）。
2. 提交并推送（建议单独一个 commit，方便回滚）。
3. 手动触发 Build_Multi_Platform(V6)：预期矩阵只有 openwrt-X86、immortalwrt-X86 两个编译任务 + 两个 source_init。
4. 首次运行会在 `ghcr.io/<你的账号小写>` 下新建 `openwrt-base-cache-openwrt-x86`、`openwrt-base-cache-immortalwrt-x86` 两个包，需要 packages:write 权限。
5. 部署后自检（只读）：`powershell -NoProfile -File tools/x10_verify_repo.ps1 -Repo <你的本地 fork 路径>`，应报 9/9 MATCH、关键词 0 命中。
6. 写入本地 fork（覆盖这 9 条路径，其它文件不动）：`powershell -NoProfile -File tools/x9_deploy.ps1 -Repo <你的本地 fork 路径>`，先加 `-WhatIf` 干跑。

## 6. 回滚

- 上一批产物：`OpenWrt/BAK/2026-12-12/`（10 个文件，含旧 DEPLOY.md），目录结构与 DS 一致。
- 仓库侧回滚：`git revert <本次 commit>`，或直接从上游拉回同名文件。
- 上游当前源码仍在 `OpenWrt/OpenWrtAction-main`，未被修改。

## 7. 已知风险

- 两个 X86.config 是从「上游最新 config + 批量关停」生成的，上游若继续新增默认开启的插件，下次更新时不会自动进入关停清单，需要在 tools/disable_*.json 里补条目。
- 26 个被关应用的 INCLUDE_*/i18n 已一并处理；若 defconfig 因依赖把它们重新打开，说明有保留包依赖它，需要看日志确认。
- 默认 LAN IP 由三处共同保证：config 的 `CONFIG_TARGET_PREINIT_IP`、config_generate 的 sed、首次启动的 99-set-lan-ip。三处一致改，避免只改一处导致刷机后仍是默认 IP。
- 上游每次更新都可能新增默认 =y 的插件。本轮（2026-12-17 源码）新开 1 个：`luci-app-vantage-updater`（两份 config 都是 =y），已补进 x3_build.py 的 ADD_BOTH；此外上游加了 5 条默认关闭的 vantage `-fa` 语言包行（不影响构建）。更早补过：12-06 那批新开 13 个（luci-app-acl + 中文 i18n、tailscale、attendedsysupgrade 三件、cloudflared 两件、netdata 三件、rclone 两个 INCLUDE）已补进 ADD_BOTH / ADD_IMMORTAL；12-02 那批 11 个补在 disable_*.json 里。所以每次拉新源码后先看 =y 增量、核对这些清单，再重跑 x3_build.py。
- diy_script/openwrt_diy/diy-part4.sh 现在是死文件（没有任何地方再 source/调用它），保留不影响构建。
