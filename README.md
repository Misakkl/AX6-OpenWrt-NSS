# Redmi AX6 · OpenWrt NSS 固件

基于 [qosmio/openwrt-ipq](https://github.com/qosmio/openwrt-ipq) `25.12-nss` 分支自动编译，
带 **Qualcomm NSS 硬件加速**。

## 和另一个仓库的区别

| | 本仓库 | [AX6-ImmortalWrt](https://github.com/Misakkl/AX6-ImmortalWrt) |
| --- | --- | --- |
| 基础 | OpenWrt `25.12-nss`（qosmio fork） | ImmortalWrt `openwrt-25.12` |
| **NSS 硬件加速** | ✅ 有 | ❌ 无 |
| 包管理器 | apk | apk |
| 适用 | 想跑满千兆 / 看重 NAT 性能 | 想要 ImmortalWrt 生态 |

NSS 是什么：Qualcomm 的 Network Subsystem，把 NAT、PPPoE、桥接、VLAN、
WiFi 转发这些活儿从 CPU 卸载到专用硬件核。IPQ8071A 不开 NSS 跑千兆 NAT
会比较吃力，开了之后 CPU 占用通常个位数。

> 参考：[qosmio/openwrt-ipq 的 NSS 支持矩阵](https://github.com/qosmio/openwrt-ipq#nss-support-matrix)

## 硬件参数

| 项目 | 值 |
| --- | --- |
| SoC | Qualcomm IPQ8071A（4×Cortex-A53 @1.4GHz） |
| 内存 | 512MB |
| 闪存 | 128MB NAND |
| 无线 | ath11k（2.4G + 5G，Wi-Fi 6） |
| 有线 | 3×LAN + 1×WAN，全千兆 |

## 默认地址

| 项目 | 值 |
| --- | --- |
| LuCI | **http://10.10.14.1** |
| SSH | `ssh root@10.10.14.1` |
| DHCP 池 | `10.10.14.100` ~ `10.10.14.249` |

首次登录无密码，**进去第一件事设 root 密码**。

## ⚠️ 分区布局（重要）

本仓库已按**本机第三方 U-Boot 的实际分区**打补丁：

| 分区 | 偏移 | 大小 |
| --- | --- | --- |
| `0:sbl1` | 0x0 | 1MB |
| `0:mibib` | 0x100000 | 1MB |
| `0:qsee` | 0x200000 | 3MB |
| `0:devcfg` / `0:rpm` / `0:cdt` | 0x500000 / 0x580000 / 0x600000 | 各 512KB |
| `0:appsblenv` | 0x680000 | 512KB |
| **`0:appsbl`**（U-Boot） | **0x700000** | 1MB |
| **`0:art`**（无线校准） | **0x800000** | 512KB |
| `bdata` | 0x880000 | 512KB |
| `crash` / `crash_syslog` | 0x900000 / 0x980000 | 各 512KB |
| **`rootfs`**（UBI） | **0xa00000** | **102.25MB** |
| `rsvd0` | 0x7040000 | 512KB |

OpenWrt / ImmortalWrt 的 DTS 默认是 `ubi_kernel(35.75MB) + rootfs(82MB)`，
与上面**不一致**。所以：

- ❌ **不要刷其它来源的 AX6 固件**
- ❌ 不要换成默认布局，内核会在 `0x2dc0000` 找不到 UBI 而起不来

补丁实现在 [`scripts/patch-ax6-parts.py`](scripts/patch-ax6-parts.py)，
编译时会自动打，并校验生效。

## 刷机

### 前置：确认当前 U-Boot

```bash
cat /proc/mtd
```

应能看到 `0:appsbl` 在 `0x700000`、`rootfs` 在 `0xa00000`。
如果不同，说明你的机器不是这套布局，**先别刷**。

### 备份（必做）

```bash
mkdir -p /tmp/bak
for i in 1 7 8; do
  dd if=/dev/mtdblock$i of=/tmp/bak/mtd$i.bin bs=64k
done
sha256sum /tmp/bak/*.bin
# 把文件下载到电脑保存
```

`mtd1` = mibib（分区表）、`mtd7` = appsbl（U-Boot）、`mtd8` = art（无线校准）。
**art 丢了 WiFi 就废了**，务必另存一份。

### 刷入

**方式 A：U-Boot Web（推荐）**

1. 断电 → 网线接 LAN 口
2. 按住 reset 不放 → 插电 → 等指示灯闪烁后松手
3. 电脑设静态 IP `192.168.1.2/24`，浏览器开 `http://192.168.1.1`
4. 在 **Firmware update** 页上传 `*squashfs-sysupgrade.bin`
5. 自动重启后访问 `http://10.10.14.1`

**方式 B：系统内升级（已经是 OpenWrt 时）**

```bash
sysupgrade -n /tmp/*squashfs-sysupgrade.bin
```

### 变砖了怎么办

AX6 **没有**小米官方修复工具可用，只能：

- TTL 串口（1.8V 电平，接 `0:appsbl` 的串口针脚）
- 或编程器直刷 NAND

所以备份比什么都重要。

## 自动编译

| 触发方式 | 说明 |
| --- | --- |
| 手动 | Actions → Build Redmi AX6 Firmware (NSS) → Run workflow |
| 上游更新 | 推送 / 定时任务检测到 qosmio 仓库有新提交时自动编译 |

## NSS 使用注意

1. **不要**在「防火墙 → 流量分载」里额外开软件分载，会和 NSS 冲突
2. **不要**用 `config bridge-vlan` 做桥接 VLAN 过滤，NSS WiFi offload 不支持
3. 大流量时 CPU 占用很低是正常的，说明 NSS 在工作
4. 想看 NSS 状态：`cat /sys/kernel/debug/ecm/ecm_db/connection_count`（需先 mount debugfs）

## 目录结构

```
config/256m.config              编译配置（qosmio seed + 本仓库定制）
diy-part1.sh                    加第三方主题
diy-part2.sh                    分区补丁 / 产物命名
scripts/patch-ax6-parts.py      AX6 分区表补丁
files/etc/uci-defaults/         默认 LAN 地址兜底
```

## 致谢

- [qosmio/openwrt-ipq](https://github.com/qosmio/openwrt-ipq) —— NSS 支持与 seed 配置
- [qosmio/nss-packages](https://github.com/qosmio/nss-packages) —— NSS 驱动包
- [anothaDev/luci-theme-vantage](https://github.com/anothaDev/luci-theme-vantage) —— 主题

## License

GPL-2.0
