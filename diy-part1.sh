#!/bin/bash
#
# diy-part1.sh —— 在更新 feeds 之前执行
#
# OpenWrt 官方源里没有 LuCI 主题 Vantage，需要从第三方 clone 到 package/。
#

set -e

echo "=============================================="
echo " DIY part 1: 添加第三方主题"
echo "=============================================="

# ------------------------------------------------------------------
# LuCI 主题 Vantage（本仓库默认主题）
# ------------------------------------------------------------------
if [ ! -d "package/luci-theme-vantage" ]; then
	echo "--- clone luci-theme-vantage ---"
	git clone --depth 1 https://github.com/anothaDev/luci-theme-vantage /tmp/vantage-src
	mkdir -p package
	cp -r /tmp/vantage-src/luci-theme-vantage package/
	cp -r /tmp/vantage-src/luci-app-vantage package/
	cp -r /tmp/vantage-src/luci-app-vantage-traffic package/
	rm -rf /tmp/vantage-src
fi

echo "DIY part 1 完成。"
