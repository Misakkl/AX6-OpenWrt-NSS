#!/bin/bash
#
# diy-part2.sh —— 在 make defconfig 之前执行
#
# 作用：产物日期后缀、Rust LLVM 开关、AX6 分区表补丁
#

set -e

echo "=============================================="
echo " DIY part 2: 源码微调"
echo "=============================================="

# ------------------------------------------------------------------
# 1) 产物文件名加日期后缀
# ------------------------------------------------------------------
if ! grep -q '^BUILD_DATE' include/image.mk; then
	sed -i -e '/^IMG_PREFIX:=/i BUILD_DATE := $(shell date +%Y%m%d)' \
	       -e '/^IMG_PREFIX:=/ s/\($(SUBTARGET)\)/\1-$(BUILD_DATE)/' include/image.mk
fi

# ------------------------------------------------------------------
# 2) Rust 工具链：不要下载 CI 预编译 LLVM
# ------------------------------------------------------------------
if [ -f feeds/packages/lang/rust/Makefile ]; then
	sed -i 's/llvm\.download-ci-llvm=true/llvm.download-ci-llvm=false/g' feeds/packages/lang/rust/Makefile
fi

# ------------------------------------------------------------------
# 3) 【关键】AX6 分区表补丁
#
#    本机（Redmi AX6 128MB）的第三方 U-Boot 用「单 UBI 扩容」布局：
#        rootfs @ 0xa00000  大小 0x6640000 (102.25MB)
#    而 OpenWrt / qosmio-NSS 的 DTS 默认是：
#        pstore     @ 0x900000  1MB
#        ubi_kernel @ 0xa00000  35.75MB
#        rootfs     @ 0x2dc0000  82MB
#
#    偏移不同，不纠正直接刷会因内核在 0x2dc0000 找不到 UBI 而起不来。
# ------------------------------------------------------------------
PATCH_SCRIPT="$GITHUB_WORKSPACE/scripts/patch-ax6-parts.py"
if [ -f "$PATCH_SCRIPT" ]; then
	echo "--- 应用 AX6 分区表补丁 ---"
	python3 "$PATCH_SCRIPT" .
else
	echo "!!! 找不到 $PATCH_SCRIPT，中止编译 !!!"
	exit 1
fi

echo "DIY part 2 完成。"
