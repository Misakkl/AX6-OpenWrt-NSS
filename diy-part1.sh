#!/bin/bash
#
# diy-part1.sh —— 在更新 feeds 之前执行
#
# OpenWrt 官方源里没有下列包，需要从第三方引入：
#   1. LuCI 主题 Vantage（本仓库默认主题）
#   2. helloworld —— luci-app-ssr-plus / mihomo / xray-core / chinadns-ng 等
#   3. luci-app-openclash —— vernesong/OpenClash
#   4. ImmortalWrt 的 6 个 LuCI 应用（cpufreq / diskman / autoreboot / vlmcsd /
#      wifischedule / appfilter）
#   5. 仓库内 packages/ 目录里的本地小包（cpufreq / vlmcsd / open-app-filter）
#
# 这些目录必须位于 package/ 下，make 才能扫到。
#

set -e

# 本脚本由 CI 在 openwrt 源码目录内调用（cd openwrt && <repo>/diy-part1.sh），
# 因此「构建树」= 当前目录，「仓库目录」= 脚本自身所在目录（含 packages/）。
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$(pwd)"
cd "$BUILD_DIR"
mkdir -p package

echo "=============================================="
echo " DIY part 1: 引入第三方包"
echo "=============================================="

# ------------------------------------------------------------------
# 0. 仓库自带的本地包（不需要联网）
# ------------------------------------------------------------------
if [ -d "$SCRIPT_DIR/packages" ]; then
	for d in "$SCRIPT_DIR"/packages/*/; do
		name=$(basename "$d")
		if [ ! -d "package/$name" ]; then
			echo "--- 本地包: $name ---"
			cp -r "$d" "package/$name"
		fi
	done
fi

# ------------------------------------------------------------------
# 1. LuCI 主题 Vantage（本仓库默认主题）
# ------------------------------------------------------------------
if [ ! -d "package/luci-theme-vantage" ]; then
	echo "--- clone luci-theme-vantage ---"
	git clone --depth 1 https://github.com/anothaDev/luci-theme-vantage /tmp/vantage-src
	cp -r /tmp/vantage-src/luci-theme-vantage package/
	cp -r /tmp/vantage-src/luci-app-vantage package/
	cp -r /tmp/vantage-src/luci-app-vantage-traffic package/
	rm -rf /tmp/vantage-src
fi

# ------------------------------------------------------------------
# 2. helloworld —— 提供 luci-app-ssr-plus、mihomo、xray-core 等
# ------------------------------------------------------------------
if [ ! -d "package/helloworld" ]; then
	echo "--- clone helloworld ---"
	git clone --depth 1 https://github.com/fw876/helloworld.git package/helloworld
fi

# ------------------------------------------------------------------
# 3. luci-app-openclash —— 只要 luci-app-openclash 这一个目录
# ------------------------------------------------------------------
if [ ! -d "package/luci-app-openclash" ]; then
	echo "--- clone luci-app-openclash ---"
	git clone --depth 1 https://github.com/vernesong/OpenClash.git /tmp/openclash-src
	cp -r /tmp/openclash-src/luci-app-openclash package/
	rm -rf /tmp/openclash-src
fi

# ------------------------------------------------------------------
# 4. ImmortalWrt 的 LuCI 应用
#    （只取需要的目录，避免整份 feeds 与 openwrt-25.12 冲突）
# ------------------------------------------------------------------
IM_APPS="luci-app-appfilter luci-app-autoreboot luci-app-cpufreq \
	luci-app-diskman luci-app-vlmcsd luci-app-wifischedule"

need_im=0
for a in $IM_APPS; do
	[ -d "package/$a" ] || need_im=1
done

if [ "$need_im" = "1" ]; then
	echo "--- clone immortalwrt/luci ---"
	git clone --depth 1 --filter=blob:none --sparse \
		https://github.com/immortalwrt/luci.git /tmp/imluci-src
	(
		cd /tmp/imluci-src
		git sparse-checkout set applications
	)
	for a in $IM_APPS; do
		if [ ! -d "package/$a" ] && [ -d "/tmp/imluci-src/applications/$a" ]; then
			echo "    取 $a"
			cp -r "/tmp/imluci-src/applications/$a" "package/$a"
		fi
	done
	rm -rf /tmp/imluci-src
fi

# ------------------------------------------------------------------
# 5. 检查：LuCI 包依赖 feeds/luci/luci.mk，先建个占位避免 make 早期报错
#    （真正的 luci.mk 由后续 ./scripts/feeds install luci 提供）
# ------------------------------------------------------------------
echo "--- 已引入的第三方目录 ---"
for d in luci-theme-vantage luci-app-vantage luci-app-vantage-traffic helloworld \
	luci-app-openclash luci-app-appfilter luci-app-autoreboot luci-app-cpufreq \
	luci-app-diskman luci-app-vlmcsd luci-app-wifischedule \
	cpufreq vlmcsd open-app-filter; do
	[ -d "package/$d" ] && echo "    ✅ package/$d"
done

echo "DIY part 1 完成。"
