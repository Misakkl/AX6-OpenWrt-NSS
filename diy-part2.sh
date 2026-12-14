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

# ---------------------------------------------------------------------------
# 3.5) 【关键】xray-core 需要 Go >= 1.27
#
#     fw876/helloworld 的 xray-core 26.11.9 的 go.mod 声明 go 1.27，
#     而 openwrt-25.12 的 lang/golang 默认版本是 GO_DEFAULT_VERSION:=1.26
#     （见 golang-values.mk:127），构建时报：
#         go: ../../go.mod requires go >= 1.27
#             (running go 1.26.11; GOTOOLCHAIN=local)
#         make[3]: *** [Makefile:127: .../Xray-core-26.11.9/.built] Error 1
#     GOTOOLCHAIN=local 是 OpenWrt 刻意设的（禁止联网下载工具链），
#     所以只能显式指定用 feeds 里已有的 golang1.27/host。
#     （openwrt/packages 的 openwrt-25.12 分支同时提供 golang1.26 与
#       golang1.27，1.27 对应 Go 1.27.5。）
# ---------------------------------------------------------------------------
echo "--- 3.5 xray-core 改用 golang1.27/host ---"
XR="package/helloworld/xray-core/Makefile"
if [ -f "$XR" ]; then
	if grep -q '^PKG_BUILD_DEPENDS:=golang/host' "$XR"; then
		sed -i 's|^PKG_BUILD_DEPENDS:=golang/host|PKG_BUILD_DEPENDS:=golang1.27/host|' "$XR"
		echo "    xray-core -> $(grep -m1 '^PKG_BUILD_DEPENDS' "$XR")"
	elif grep -q 'golang1\.27/host' "$XR"; then
		echo "    已是 golang1.27/host（幂等）"
	else
		echo "::error::xray-core 的 PKG_BUILD_DEPENDS 不是预期形式，请检查 $XR"
		exit 1
	fi
else
	echo "    xray-core 未引入（跳过）"
fi

echo "DIY part 2 完成。"

# ---------------------------------------------------------------------------
# 4) 修正 zh_Hans 目录的复数形式不一致（关键）
#    luci-app-acme / luci-app-bcp38 的 zh_Hans po 由 Weblate 带出错误的
#    "Plural-Forms: nplurals=2; plural=(n != 1);"，而其余 105 个中文 po 都是
#    nplurals=1; plural=0;
#    lmo_iterate() 会把每个 lmo 的 key 0（复数公式）依次写进前端 window.TR，
#    后写的覆盖先写的 —— acme 的 nplurals=2 会污染整个界面：n>1 时前端去查
#    "…\u0002 1" 形式的键，而所有中文 lmo 只生成了 "\u0002 0"，必然查不到，
#    于是 Vantage 等界面的 "%d radios up" 之类回落到英文。
#    acme/bcp38 这两份 po 的 msgid_plural 数量为 0，改成 nplurals=1 无副作用。
# ---------------------------------------------------------------------------
echo "=== fix-plural-forms: zh_Hans po 复数形式对齐 ==="
for _po in $(find feeds/luci package -path '*po/zh_Hans/*.po' 2>/dev/null); do
	if grep -q 'nplurals=2' "$_po"; then
		sed -i 's/^"Plural-Forms: nplurals=2; plural=(n != 1);\\n"$/"Plural-Forms: nplurals=1; plural=0;\\n"/' "$_po"
		echo "  fixed: $_po -> $(grep -m1 -o 'nplurals=[0-9]*' "$_po")"
	fi
done

# ---------------------------------------------------------------------------
# 5) mihomo → OpenClash 内核软链
#
#    helloworld 的 mihomo 包安装到 /usr/libexec/mihomo（UPX --lzma --best 压缩
#    过，约 20MB），而 OpenClash 只认一个固定路径：
#        /etc/openclash/core/clash_meta
#    （见 openclash_core.sh / openclash_debug.sh 的硬编码）
#
#    这里在 files/ 里放一个一次性的初始化脚本，首启时建软链；因为 /etc/openclash
#    是 overlay 里的目录，不能直接用 files/ 静态软链（overlay 会覆盖）。
# ---------------------------------------------------------------------------
echo '=== mihomo -> OpenClash core 软链 ==='
mkdir -p files/etc/uci-defaults
cat > files/etc/uci-defaults/99-mihomo-core <<'UCI_EOF'
#!/bin/sh
# 把 mihomo 二进制软链成 OpenClash 期望的 clash_meta
if [ -x /usr/libexec/mihomo ]; then
	mkdir -p /etc/openclash/core
	[ -e /etc/openclash/core/clash_meta ] || ln -sf /usr/libexec/mihomo /etc/openclash/core/clash_meta
	# 注意：绝对不要对 /etc/openclash/core/clash_meta 执行 chmod！
	# 它是指向 /usr/libexec/mihomo（squashfs 只读层）的软链，chmod 会跟随到
	# 目标文件上，触发 overlayfs copy-up，把 13MB 二进制复制进只有 14MB 的
	# overlay，直接撑满导致 uci commit / sysupgrade 全部失败。
fi
exit 0
UCI_EOF
chmod +x files/etc/uci-defaults/99-mihomo-core
echo '  已写入 files/etc/uci-defaults/99-mihomo-core'
