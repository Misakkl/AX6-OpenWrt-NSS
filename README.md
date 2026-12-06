# Redmi AX6 · OpenWrt 25.12 NSS 固件

给 **Redmi AX6（RA69 / IPQ8071A）** 用的自编译 OpenWrt，带 **Qualcomm NSS 硬件加速**。

![LuCI 概览：温度卡片、代理与 IPv6 状态、NSS 加速中](docs/images/luci-overview.png)

基于 [qosmio/openwrt-ipq](https://github.com/qosmio/openwrt-ipq) 的 `25.12-nss` 分支，
GitHub Actions 自动编译，开箱即用（代理 / 广告拦截 / 硬件加速开关 / 温度监控都已预置）。

- 内核 **6.12**，包管理器 `apk`
- 默认 LAN：**`10.10.14.1`**，SSH `root@10.10.14.1`，首次登录**无密码**
- 固件自带 **mihomo 内核**，OpenClash 不用再单独下内核（省 53MB）

> ⚠️ **本固件只适用于已经刷过「大分区 U-Boot」的 AX6。**
> 分区布局与 OpenWrt 官方 / ImmortalWrt 的默认布局**不同**，详见 [分区布局](#-分区布局重要)。

---

## 目录

- [它做了什么](#它做了什么)
- [硬件参数](#硬件参数)
- [预装软件](#预装软件)
- [⚠️ 分区布局（重要）](#-分区布局重要)
- [📖 完整刷机指南（从小米原厂开始）](#-完整刷机指南从小米原厂开始)
  - [第 0 步 · 风险与准备](#第-0-步--风险与准备)
  - [第 1 步 · 降级到 1.0.16 / 1.0.18](#第-1-步--降级到-1016--1018)
  - [第 2 步 · 解锁 SSH](#第-2-步--解锁-ssh)
  - [第 3 步 · 备份（必做）](#第-3-步--备份必做)
  - [第 4 步 · 刷 QSDK 12 分区底包](#第-4-步--刷-qsdk-12-分区底包)
  - [第 5 步 · 扩容分区表 + 刷 U-Boot](#第-5-步--扩容分区表--刷-u-boot)
  - [第 6 步 · U-Boot Web 刷入本固件](#第-6-步--u-boot-web-刷入本固件)
  - [第 7 步 · 首次进系统](#第-7-步--首次进系统)
- [升级固件](#升级固件)
- [回原厂 / 救砖](#回原厂--救砖)
- [日常使用](#日常使用)
  - [硬件加速开关](#硬件加速开关)
  - [温度](#温度)
  - [IPv6 与代理](#ipv6-与代理)
  - [无线](#无线)
  - [CPU 调频](#cpu-调频)
- [自己编译](#自己编译)
- [目录结构](#目录结构)
- [致谢](#致谢)

---

## 它做了什么

| 项目 | 说明 |
| --- | --- |
| **NSS 硬件加速** | NAT / PPPoE / 桥接 / VLAN / WiFi 转发全部卸载到 NSS 协处理器。千兆 NAT 时 CPU 占用个位数 |
| **160MHz 全开** | 5G 走 `ch36 / HE160`（实测客户端协商到 1921 Mbit/s），2.4G `ch6 / HE20` |
| **大分区布局** | rootfs 扩到 **102.25 MB**（原厂 `0x23c0000` = 35.75 MB），补丁编译时自动打并校验 |
| **mihomo 内置** | 13 MB 的 mihomo 直接进只读 squashfs，`/etc/openclash/core/clash_meta` 已软链好 |
| **硬件加速开关** | LuCI 里多一个 **网络 → 硬件加速** 页面，可视化开关 ECM、看卸载连接数 |
| **温度卡片** | 概览页一行显示 `CPU / 5G / 2.4G / NSS` 四组温度，5 秒刷新 |
| **中文界面齐全** | 29 个中文语言包，Vantage 主题 |

### 和另一个仓库的区别

| | 本仓库 | [AX6-ImmortalWrt](https://github.com/Misakkl/AX6-ImmortalWrt) |
| --- | --- | --- |
| 基础 | OpenWrt `25.12-nss`（qosmio fork） | ImmortalWrt `openwrt-25.12` |
| **NSS 硬件加速** | ✅ 有 | ❌ 无 |
| 分区布局 | 大分区（rootfs 102.25 MB） | 官方默认布局 |
| 适用 | 想跑满千兆 / 看重 NAT 性能 | 想要 ImmortalWrt 生态 |

NSS 是什么：Qualcomm 的 Network Subsystem，把 NAT、PPPoE、桥接、VLAN、WiFi 转发这些活儿
从 CPU 卸载到专用硬件核。IPQ8071A 不开 NSS 跑千兆 NAT 会比较吃力，开了之后 CPU 占用通常个位数。

> 参考：[qosmio/openwrt-ipq 的 NSS 支持矩阵](https://github.com/qosmio/openwrt-ipq#nss-support-matrix)

---

## 硬件参数

| 项目 | 值 |
| --- | --- |
| SoC | Qualcomm IPQ8071A（4×Cortex-A53 @1.4GHz + 双核 NPU） |
| 内存 | 512 MB（系统可见 411,980 kB，其余被 WCNSS / bootloader 预留） |
| 闪存 | 128 MB NAND |
| 无线 | ath11k（2.4G + 5G，Wi-Fi 6，5G 支持 160MHz） |
| 有线 | 3×LAN + 1×WAN，全千兆 |

---

## 预装软件

### 代理

| 包 | 说明 |
| --- | --- |
| `luci-app-ssr-plus` | SSR-Plus（nftables 透明代理，默认使用） |
| `xray-core` | 26.11.9 |
| `luci-app-openclash` | OpenClash 0.48.002，配合内置 mihomo |
| `mihomo` | 1.19.34，装在 `/usr/libexec/mihomo` |
| `mosdns` | 5.3.4，DNS 分流 |
| `shadowsocks-rust-sslocal` / `ssr-libev` | 备用客户端 |
| `dns2tcp` / `ipt2socks` / `microsocks` | 各类中转 |

> SSR-Plus 与 OpenClash **不要同时启用**，两者都抢 80/443 的透明代理端口。

![SSR-Plus 客户端页](docs/images/luci-ssrplus.png)

### 网络与加速

| 包 | 说明 |
| --- | --- |
| `kmod-qca-nss-drv` / `-dp` / `-ecm` | NSS 核心三件套 |
| `kmod-qca-nss-drv-{bridge-mgr,vlan-mgr,wifi-meshmgr,qdisc,igs}` | 桥 / VLAN / WiFi 网格 / 队列 / IGS 卸载 |
| `nss-firmware-ipq807x` | NSS 固件 |
| `ath11k-firmware-ipq8074` / `ipq-wifi-redmi_ax6` | 无线固件与板级校准 |
| `sqm-scripts-nss` | 队列整形（NSS 加速版） |
| `bridger` | eBPF 桥转发加速（与 NSS 互补，可单独停用） |
| `irqbalance` / `zram-swap` | 中断均衡 / 内存压缩 |

### 服务与工具

`adblock`（33 万条域名规则）、`cpufreq`（schedutil 调频）、`diskman`、`vlmcsd`（KMS）、
`autoreboot`、`appfilter`（应用过滤）、`wifischedule`（无线定时）、`nlbwmon`（流量统计）、
`luci-app-statistics`、`ttyd`（网页终端）、`miniupnpd`、`wol`、`ddns`、`watchcat`、`acme`、
`htop` / `btop` / `bash` / `jq` / `curl` / `tcpdump` / `nano`

---

## ⚠️ 分区布局（重要）

本仓库已按**大分区 U-Boot** 的实际分区打补丁（`scripts/patch-ax6-parts.py`，编译时自动打并校验）：

| 分区 | 偏移 | 大小 |
| --- | --- | --- |
| `0:sbl1` | `0x0` | 1 MB |
| `0:mibib` | `0x100000` | 1 MB |
| `0:qsee` | `0x200000` | 3 MB |
| `0:devcfg` / `0:rpm` / `0:cdt` | `0x500000` / `0x580000` / `0x600000` | 各 512 KB |
| `0:appsblenv` | `0x680000` | 512 KB |
| **`0:appsbl`**（U-Boot） | **`0x700000`** | 1 MB |
| **`0:art`**（无线校准） | **`0x800000`** | 512 KB |
| `bdata` | `0x880000` | 512 KB |
| `crash` / `crash_syslog` | `0x900000` / `0x980000` | 各 512 KB |
| **`rootfs`**（UBI） | **`0xa00000`** | **102.25 MB** |
| `rsvd0` | `0x7040000` | 512 KB |

UBI 三卷：`kernel`（47 PEB ≈ 5.9 MB）/ `rootfs`（603 PEB ≈ 75.4 MB）/
`rootfs_data`（144 PEB，带 autoresize，占满剩余空间）。

**和默认布局的差别：**

OpenWrt / ImmortalWrt 的 AX6 DTS 默认是 `ubi_kernel @0xa00000 (35.75MB) + rootfs @0x2dc0000 (82MB)`，
与上表**不一致**。所以：

- ❌ **不要刷其它来源的 AX6 固件**
- ❌ 不要换成默认布局，内核会在 `0x2dc0000` 找不到 UBI 而起不来
- ✅ 想换固件，用本仓库编出来的，或者自己按这个布局编

---

## 📖 完整刷机指南（从小米原厂开始）

> 这一章描述的是 **AX6 从「原厂小米固件」到「跑起本固件」** 的完整路径。
> 全程需要：一台电脑、一根网线、一个能改网段的跳板设备（或者一台 OpenWrt 路由器）。
>
> **不需要 TTL 串口**。但**随时可能变砖**，请把[第 3 步备份](#第-3-步--备份必做)当成硬性要求。

### 第 0 步 · 风险与准备

需要准备的东西：

| 文件 | 用途 |
| --- | --- |
| `miwifi_ra69_firmware_a7244_1.0.16.bin` | AX6 原厂 1.0.16（有 SSH 漏洞） |
| `miwifi_ra69_firmware_45a77_1.0.18.bin` | AX6 原厂 1.0.18（备用，同样有漏洞） |
| [xmir-patcher](https://github.com/openwrt-xiaomi/xmir-patcher) | 解锁 SSH + 全分区备份（自己 clone 即可） |
| `xiaomimtd12.bin` | 过渡用 QSDK OpenWrt 底包（12 分区布局，CRC32 `99e457c6`） |
| `ax6-uboot-mibib.bin` | 扩容分区表（把 12/13/14 合成一个大分区） |
| `ax6-uboot.bin` | 第三方 U-Boot（带 192.168.1.1 web failsafe） |
| 本仓库的 `*-squashfs-factory.ubi` | 最终要刷的固件 |

原厂固件官方地址：

```
http://cdn.cnbj1.fds.api.mi-img.com/xiaoqiang/rom/ra69/miwifi_ra69_firmware_a7244_1.0.16.bin
http://cdn.cnbj1.fds.api.mi-img.com/xiaoqiang/rom/ra69/miwifi_ra69_firmware_45a77_1.0.18.bin
```

U-Boot 相关的两个文件在 [Kirin's Backspace](https://baka.link/zh/posts/ax6-firmware-flash/) 一文里都有直链：

```
https://baka.link/files/xiaomimtd12.bin
https://baka.link/files/ax6-uboot-mibib.bin
https://baka.link/files/ax6-uboot.bin
```

> 第三方文件请自行校验来源。`xiaomimtd12.bin` 的 CRC32 应该是 `99e457c6`。

> **三条铁律**
> 1. 任何**涉及分区表**（`mtd1`）的写入，完成后**必须拔电源重启**，否则必砖。
> 2. 刷 U-Boot（`mtd7`）前，`mtd1`/`mtd7` 的备份必须已经在电脑上存好。
> 3. U-Boot Web 页**只接受 `factory.ubi`**，不接受 `sysupgrade.bin`（它是 tar，这个 U-Boot 不会解）。

### 第 1 步 · 降级到 1.0.16 / 1.0.18

只有这两个版本的固件存在可用的 SSH 解锁漏洞。

1. 电脑连 AX6 的 LAN 口，进 `http://192.168.31.1`
2. **清空所有数据**（恢复出厂）
3. 用后台的「手动升级」，上传 `miwifi_ra69_firmware_a7244_1.0.16.bin`
4. 等它自己重启完，确认后台显示版本 1.0.16

![原厂后台的手动升级，直接传降级固件](docs/images/step-01-downgrade.png)

### 第 2 步 · 解锁 SSH

用 [xmir-patcher](https://github.com/openwrt-xiaomi/xmir-patcher) 一条命令搞定，不用搭跳板、不用算密码。

**准备**：电脑装 Python 3.8+（Windows 还要有 OpenSSL），网线接 AX6 的 LAN 口，
AX6 保持 `192.168.31.1` 的原厂状态（第 1 步做完就是）。

![xmir-patcher 的菜单：先 4 备份，再 2 打洞](docs/images/step-02-xmir-patcher.png)

**跑工具**：

```bash
git clone https://github.com/openwrt-xiaomi/xmir-patcher.git
cd xmir-patcher
pip install -r requirements.txt

# Linux / macOS
./run.sh
# Windows 直接双击 run.bat
```

工具会自己发现路由器（AX6 的内部型号是 `RA69`），选带 `(★)` 的那个进菜单：

```
1 - Install exploit .......... 开 SSH（还有 telnet）
2 - Create backup of all partitions ... 全分区备份
3 - ...
```

- **先跑 `2`**：把 mtd0–mtd18 整个打包下载下来，这是变砖后唯一的退路，务必留好
- **再跑 `1`**：它会用完 SSH 漏洞、顺手 `nvram set` 好启动参数、装上 dropbear，
  最后打印 `SSH server is enabled` 一类的字样，并给出登录方式

**登录**：

```bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedKeyTypes=+ssh-rsa root@192.168.31.1
```

看到 `Welcome to XiaoQiang!` 的 ASCII 图就成了。

> 工具在这一步之后还会问要不要 `Install U-Boot`，**选不要** —— 它自带的 `bootloader/`
> 里只有 MT7621 机型的 bin（`breed_r3g_eng.bin` / `uboot_r3g.bin` / `uboot_r3p.bin` /
> `uboot_rm2100.bin`），没有 AX6 的。AX6 的 U-Boot 走[第 5 步](#第-5-步--扩容分区表--刷-u-boot)手工刷。
>
> 这条路走不通时（旧版本工具不认 `RA69`），再用传统的「跨机备份」跳板法，步骤见
> [Kirin's Backspace 原文](https://baka.link/zh/posts/ax6-firmware-flash/)。

### 第 3 步 · 备份（必做）

```bash
mkdir -p /tmp/bak
for i in 1 6 7 8; do
  dd if=/dev/mtd$i of=/tmp/bak/mtd$i.bin
done

# 想保留「回原厂」的能力，再备份原厂系统本体（35.75 MB，空间够就备）
dd if=/dev/mtd12 of=/tmp/bak/mtd12_rootfs.bin

ls -l /tmp/bak
sha256sum /tmp/bak/*.bin
```

| 分区 | 内容 | 丢了会怎样 |
| --- | --- | --- |
| `mtd1` | **mibib**（分区表） | 分区全乱，只能 TTL |
| `mtd6` | appsblenv（U-Boot 环境变量） | 启动参数丢 |
| `mtd7` | **appsbl**（U-Boot 本体） | 没法进 failsafe |
| `mtd8` | **art**（无线校准） | **WiFi 直接废掉，且无法恢复** |
| `mtd12` | 原厂 rootfs（可选，35.75 MB） | 回不去原厂系统 |

`dd` 出来的文件大小应该正好等于分区大小（`mtd1`/`mtd7` 是 1 MB，`mtd6`/`mtd8` 是 512 KB，
`mtd12` 是 `0x23c0000` = 35.75 MB）。用 scp 把它们拉到电脑上，**存两份**。

### 第 4 步 · 刷 QSDK 12 分区底包

刷完起来是下面这个 QSDK 过渡系统（`192.168.1.1`，root 无密码）：

![过渡 QSDK 系统的 LuCI](docs/images/step-03-qsdk-web.png)

先设 U-Boot 环境变量，保证从 12 分区启动：

```bash
nvram set flag_last_success=0
nvram set flag_boot_rootfs=0
nvram set flag_boot_success=1
nvram set flag_try_sys1_failed=0
nvram set flag_try_sys2_failed=0
nvram set boot_wait=on
nvram set uart_en=1
nvram set telnet_en=1
nvram set ssh_en=1
nvram commit
```

把 `xiaomimtd12.bin` 传到 `/tmp`，写进 `rootfs` 分区（也就是原厂的 12 分区）：

```bash
mtd write /tmp/xiaomimtd12.bin rootfs
```

> 输出 `Unlocking rootfs ...` + `Writing from /tmp/xiaomimtd12.bin to rootfs ...` 就对了。

**然后立刻断电重启**（拔插头，不是 reboot）。起来后浏览器开 `http://192.168.1.1`，
应该看到 QSDK 的 OpenWrt 界面，SSH 是 `root@192.168.1.1`，**密码为空**。

### 第 5 步 · 扩容分区表 + 刷 U-Boot

把 `ax6-uboot-mibib.bin` 和 `ax6-uboot.bin` 传到过渡系统的 `/tmp`。

用 WinSCP（协议选 **SCP**，主机 `192.168.1.1`，用户 `root`，密码留空）把两个文件放进 `/tmp`：

![WinSCP 上传分区表与 U-Boot](docs/images/step-04-winscp.png)

然后开命令行登录（注意要带两个老算法开关，新版本 OpenSSH 默认已经不再接受 rsa-sha1）：

```bash
ssh -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedKeyTypes=+ssh-rsa root@192.168.1.1
```

![SSH 登录过渡系统](docs/images/step-05-ssh.png)

先确认分区对得上：

```bash
cat /proc/mtd
```

要能看到 `mtd1`（`0:MIBIB`）和 `mtd7`（`0:APPSBL`），`mtd12` 是 `rootfs`。

然后**逐条**执行，每写完一行都确认没有报错：

```bash
mtd erase /dev/mtd1
mtd write /tmp/ax6-uboot-mibib.bin /dev/mtd1

mtd erase /dev/mtd7
mtd write /tmp/ax6-uboot.bin /dev/mtd7
```

> 这两步是**合并分区**（12/13/14 → 一个大 `rootfs`，102.25 MB）和**替换引导程序**。
> 写完 **拔电源**。这时候机器里已经没有系统了，下次开机直接进 U-Boot。

**写完如果网口灯不亮、连不上**，先别慌 —— 这不是砖，是链路状态没协商好。按顺序试：

1. 网卡先 **禁用再启用**（Windows：`控制面板 → 网络连接 → 右键禁用 → 再启用`）
2. 用取卡针**捅一下 reset**，等 System 灯常亮后闪几下再常亮（`—–././././././—–`）
3. 拔电源，重新插上，按住 reset 再上电

社区里这种情况相当常见，通常试两三次就能进 U-Boot。

### 第 6 步 · U-Boot Web 刷入本固件

1. 网线接 AX6 的 **LAN 口**（WAN 口不行）
2. **按住 reset 不放 → 插电源 → 等指示灯快闪后松手**
3. 电脑网卡设静态：

   ```
   IP      192.168.1.2
   掩码    255.255.255.0
   网关    192.168.1.1
   ```

4. 浏览器开 `http://192.168.1.1`，应该看到下面这个 **Firmware update** 页面
   （页脚写着 `uboot2.0 version:21.12.26`，链接指向 `pepe2k/u-boot_mod`）

   ![U-Boot web failsafe：只有一个文件框和一个 Update firmware 按钮](docs/images/step-06-uboot.png)

5. **上传 `openwrt-qualcommax-ipq807x-redmi_ax6-squashfs-factory.ubi`**

   > 一定要是 **`factory.ubi`**。这个 U-Boot 没有解 tar 的能力，
   > 传 `sysupgrade.bin` 会直接失败或者刷成一堆废数据。
   > 文件大概 85 MB，上传 + 写入约 1.5 分钟，**中途千万不要断电**。

6. 页面出现 `Update in progress` 后等 3–5 分钟，机器会自己起来

### 第 7 步 · 首次进系统

把电脑网卡改回「自动获取 IP」，访问 **`http://10.10.14.1`**（或者直接 `ssh root@10.10.14.1`）。

首次登录 **root 无密码**，所以第一件事：

```bash
passwd root
```

然后按需：

```bash
# 时区
uci set system.@system[0].timezone='CST-8'
uci set system.@system[0].zonename='Asia/Shanghai'
uci commit system

# 无线（举例：5G 开 160MHz，需要 country 正确否则客户端只肯协商 80MHz）
uci set wireless.radio0.country='US'
uci set wireless.radio0.channel='36'
uci set wireless.radio0.htmode='HE160'
uci commit wireless
wifi reload
```

> `ch36` 是 DFS 信道，每次重启要吃 **60 秒 CAC**，这期间 5G 不广播，
> 客户端会先连到 2.4G。嫌麻烦就退到 `ch149 + HE80`（上限约 1200 Mbit/s）。

---

## 升级固件

### 方式 A：U-Boot Web（最稳）

同[第 6 步](#第-6-步--u-boot-web-刷入本固件)，传 `factory.ubi`。会清空配置。

### 方式 B：系统内 sysupgrade

```bash
sysupgrade /tmp/openwrt-qualcommax-ipq807x-redmi_ax6-squashfs-sysupgrade.bin
```

不加参数就保留配置；想清空配置加 `-n`。刷完机器会自己重启。

### ⚠️ sysupgrade 有一个静默失败的坑

如果新固件的 `rootfs` 比旧的**大**，`sysupgrade` 会**只重启、不换系统**，看起来像「刷了但没变」。

原因（实测）：`/lib/upgrade/nand.sh` 的 `nand_upgrade_prepare_ubi()` 要先删掉 `rootfs_data` 卷腾空间，
但 `rootfs_data` 正作为 overlay 挂着，`ubirmvol` 报 `EBUSY`，脚本用 `|| :` 把错误吞了。
于是只腾出旧 `rootfs` 的 493 PEB，而新 `rootfs` 要 603 PEB —— 建不出来，升级失败但**不报错**。

判断方法：

```bash
ubinfo /dev/ubi0          # 看 Available logical eraseblocks
cat /proc/mtd | grep rootfs
```

如果 `Available` 是 0，说明没有腾挪空间了 → **走方式 A**。

想以后都能在系统内升级，可以限制 `rootfs_data` 的最大占用（在 U-Boot 环境变量里设
`rootfs_data_max`，留出足够给未来固件的余量）。

---

## 回原厂 / 救砖

### 回原厂

思路是**把原厂的分区表和原厂 U-Boot 写回去**：

```bash
# 在一个能起的系统里（过渡 QSDK 系统，或重新刷回来的 OpenWrt）：
mtd erase /dev/mtd1 && mtd write /tmp/mtd1.bin /dev/mtd1
mtd erase /dev/mtd7 && mtd write /tmp/mtd7.bin /dev/mtd7
mtd erase /dev/mtd8 && mtd write /tmp/mtd8.bin /dev/mtd8
```

写完**拔电源**。之后就回到小米原厂 U-Boot 了。

但**原厂 U-Boot 不会给你刷小米官方固件** —— 要真正回到原厂系统，`rootfs` 里得有一个
原厂布局的系统。所以如果你有打算回原厂，**在第 3 步把 `mtd12`（原厂 rootfs）也一并备份**，
需要时：

```bash
mtd erase /dev/mtd12 && mtd write /tmp/mtd12.bin /dev/mtd12
```

没有这份备份的话，只剩 TTL 串口一条路（在 U-Boot 里用 `tftp` 拉固件恢复）。

> 坦白讲：**没备份就别指望能优雅回原厂**。这也是为什么第 3 步要你把备份存两份。

### 救砖

AX6 **没有**小米官方修复工具可用。只剩两条路：

- **TTL 串口**：1.8V 电平，接板上的串口针脚，进 U-Boot 命令行
- **编程器直刷 NAND**：拆片，用编程器写回备份

所以[第 3 步](#第-3-步--备份必做)的备份，比其它任何步骤都重要。

---

## 日常使用

### 硬件加速开关

登录 LuCI → **网络 → 硬件加速**：

![硬件加速开关页](docs/images/luci-nssaccel.png)

- 状态条显示 `运行中 · 加速连接 N 条 · ecm 模块已加载`
- 一个开关控制 `qca-nss-ecm` 服务的启停 + 开机自启
- 高级选项可关流控 / 中断合并 / GRO（排查用，平时别动）

命令行等价：

```bash
/etc/init.d/qca-nss-ecm restart     # 重启
/etc/init.d/qca-nss-ecm stop        # 停（走软件转发）
```

### 看 NSS 状态

```bash
mount -t debugfs none /sys/kernel/debug 2>/dev/null
cat /sys/kernel/debug/ecm/ecm_db/connection_count    # 已卸载的连接数
cat /sys/kernel/debug/ecm/stats/ecm_v4_exception_stats
```

`connection_count` 随流量增长、CPU 占用保持在个位数，说明 NSS 在干活。

### 温度

概览页有一行温度卡片（`CPU / 5G / 2.4G / NSS`）：

![概览页的温度卡片](docs/images/luci-temp.png)

也可以直接读：

```bash
for i in /sys/class/thermal/thermal_zone*; do
  printf '%-22s %s\n' "$(cat $i/type)" "$(cat $i/temp)"
done
```

正常范围：待机 45–52 °C，满载 < 75 °C。

### IPv6 与代理

代理和 IPv6 是冲突的 —— SSR-Plus / OpenClash 只接管 IPv4，客户端一旦拿到公网 IPv6，
浏览器会优先走 IPv6 直连，等于绕过代理裸奔。所以固件里有一个联动服务 `v6guard`：

![代理开着时，概览页会亮红字并弹一次提醒](docs/images/luci-v6guard.png)

| 代理状态 | IPv6 下放 | 说明 |
| --- | --- | --- |
| **没开** | ✅ 开启 | `lan` + `wan` 全走 RA / DHCPv6 / NDP 中继，客户端拿 `2409:...` 公网地址 |
| **开了** | ❌ 关闭 | 自动把三项都设成 `disabled`，并在概览页弹一条提醒 |

`v6guard` 每 5 秒查一次代理进程（`v2ray` / `xray` / `clash_meta` / `ss-local` 等），
**连续 3 次结果一致才动作**（15 秒迟滞），所以切节点或 SSR 重启时不会来回抖。
状态和提醒分别写在 `/var/run/v6guard.state`（`on` / `off`）和 `/var/run/v6guard.notice`，
概览页的「代理与 IPv6」卡片会读这两个文件，提醒是新的（3 分钟内）就弹一次 toast。

**查看 / 手动干预**：

```bash
cat /var/run/v6guard.state          # on = 正在下放，off = 已关闭
cat /var/run/v6guard.notice         # 最近一次切换的说明
logread | grep v6guard              # 切换历史
/etc/init.d/v6guard stop            # 临时停掉联动（之后 v6 状态就固定了）
/etc/init.d/v6guard disable         # 彻底不要这个行为
```

停掉联动后，手动控制：

```bash
# 想强制下发（即使代理在跑）
uci set dhcp.lan.ra='relay'
uci set dhcp.lan.dhcpv6='relay'
uci set dhcp.lan.ndp='relay'
uci -q delete dhcp.lan.ra_slaac
uci -q delete dhcp.lan.ra_flags
uci set dhcp.wan.master='1'
uci set dhcp.wan.ignore='0'
# 关键：wan 段也必须开 ra，否则 odhcpd 根本不会在 wan 上开 RA socket
uci set dhcp.wan.ra='relay'
uci set dhcp.wan.dhcpv6='relay'
uci set dhcp.wan.ndp='relay'
uci commit dhcp
/etc/init.d/odhcpd restart
rm -f /var/run/v6guard.state      # 清掉状态，免得 v6guard 又改回去
```

> 这里踩过一个坑：odhcpd 的 `router_setup_interface()` 第一行就是
> `enable = enable && (iface->ra != MODE_DISABLED);`。
> 只设 `master=1` 而没设 `ra`，wan 上的 RA 监听根本不会建立，中继静默不工作。

**光猫正常委派前缀（PD）时**，不用中继，直接当服务器用更简单：

```bash
uci set dhcp.lan.ra='server'
uci set dhcp.lan.dhcpv6='server'
uci set dhcp.lan.ndp='disabled'
uci set dhcp.lan.ra_slaac='1'
uci commit dhcp
/etc/init.d/odhcpd restart
```

中继生效后，`tcpdump -i br-lan 'icmp6 and ip6[40]==134'` 能看到转发的 RA
（源地址是 AX6 的 `fe80::`），实测从 wan 收到到 br-lan 转发只差 **0.4 毫秒**。
注意上游 RA 的周期不固定（几十秒到几百秒都有），抓包要等够时间。

> `uci -q delete` 对不存在的键会返回非 0，**多条命令不要用 `&&` 串起来**，
> 否则后面的 `uci commit` 会被短路，改动静默丢失。

### 广告拦截

`adblock` 已预置三个 feed（`adguard`、`adguard_tracking`、`certpl`），首次启动约 **8 分钟**
生成 33 万条规则（`/tmp/dnsmasq.*.d/adb_list.overall`）。

如果它一直不生成，检查触发器：

```bash
uci get adblock.global.adb_trig     # 如果是 'wan'，改成空
uci set adblock.global.adb_trig=''
uci commit adblock
rm -f /var/run/adblock/adblock.pid
/usr/bin/adblock.sh start
```

> `adb_trig='wan'` 会让 adblock 永远等一个「wan 上线」的 ubus 事件，
> 而 wan 通常在它注册监听之前就已经 up 了 → 永久挂起。

### 无线

5G 用 `ch36 / HE160`，2.4G 用 `ch6 / HE20`。下面这张是无线概况，两台手机在 5G 上都是 **160MHz**：

![无线概况：5G 160MHz，2.4G 20MHz](docs/images/luci-wireless.png)

几个容易踩的点：

- `country` 必须是 `US`（或其它允许 160MHz 的区码），否则驱动会自己跳到 `ch149`，客户端只肯协商到 80MHz
- `ch36` 属于 DFS 频段，**每次重启要吃 60 秒 CAC**，这期间 5G 不广播，客户端会先连 2.4G，等一分钟手动切回来即可
- 想开机立刻可用，可以退回 `ch149 + HE80`（上限约 1200 Mbit/s）

```bash
uci set wireless.radio0.country='US'
uci set wireless.radio0.channel='36'
uci set wireless.radio0.htmode='HE160'
uci commit wireless && wifi reload
```

### CPU 调频

默认 `schedutil`，1.0176 – 1.3824 GHz。`/etc/rc.local` 里有一行补丁：

```sh
/etc/init.d/cpufreq restart >/dev/null 2>&1
```

因为 `cpufreq` 的 `START=15` 比 cpufreq policy 注册还早，开机时会退回 `performance`，
靠 `S95done` 跑 `rc.local` 再补一次。想看当前值：

```bash
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor
```

---

## 自己编译

### GitHub Actions

| 触发方式 | 说明 |
| --- | --- |
| 手动 | Actions → **Build Redmi AX6 Firmware (NSS)** → Run workflow |
| 上游更新 | 定时检查到 qosmio 仓库有新提交时自动编译 |

产物在 Actions 的 Artifacts 里，同时会传一份到 Release。

### 本地编译

```bash
git clone https://github.com/qosmio/openwrt-ipq -b 25.12-nss openwrt
cd openwrt
cp /path/to/repo/feeds.conf.default .
/path/to/repo/diy-part1.sh          # 拉第三方包（helloworld / OpenClash / 主题 / immortalwrt luci）
./scripts/feeds update -a
./scripts/feeds install -a
/path/to/repo/diy-part2.sh          # 分区补丁 / 中文化修正 / uci-defaults
cp /path/to/repo/config/256m.config .config
make defconfig
make -j$(nproc) download
make -j$(nproc)
```

**几个容易踩的坑：**

- 编译树里**必须**跑过 `scripts/patch-ax6-parts.py`，否则 DTS 还是默认布局，刷进去起不来。
  验证方法：`make defconfig` 后看 `target/linux/qualcommax/files/arch/arm64/boot/dts/qcom/ipq8071-ax6.dts`
  里 `&rootfs` 的覆盖是否已被删掉。
- Go 包（mihomo）在国内直连 `proxy.golang.org` 会挂住 —— 先 `export GOPROXY=https://goproxy.cn,direct`。
- `PATH` 里不能有带空格的路径（比如 `C:\Program Files`），否则 rust 的 `find` 会拒绝执行。
- `tc-full` 和默认的 `tc-tiny` 冲突，要用前者必须先 `# CONFIG_PACKAGE_tc-tiny is not set`。

---

## 目录结构

```
config/256m.config                 编译配置（qosmio seed + 本仓库定制，748 行）
diy-part1.sh                       引入第三方包（helloworld / OpenClash / 主题 / immortalwrt luci）
diy-part2.sh                       分区补丁 / po 修正 / uci-defaults / mihomo 软链
scripts/patch-ax6-parts.py         AX6 大分区布局补丁
packages/                          仓库自带的三个小包（cpufreq / vlmcsd / open-app-filter）
files/etc/uci-defaults/            首次启动的默认值（LAN 地址、mihomo 软链）
files/www/luci-static/.../nss/     硬件加速开关页面
files/www/luci-static/.../15_thermal.js   概览页温度卡片
files/usr/share/luci/menu.d/       菜单项
files/usr/share/rpcd/acl.d/        ACL
.github/workflows/build-firmware.yml
docs/images/                       README 配图（LuCI 截图 + 刷机步骤图）
```

---

## 致谢

- [qosmio/openwrt-ipq](https://github.com/qosmio/openwrt-ipq) —— NSS 支持与 seed 配置
- [qosmio/nss-packages](https://github.com/qosmio/nss-packages) —— NSS 驱动包
- [fw876/helloworld](https://github.com/fw876/helloworld) —— SSR-Plus / mihomo / mosdns
- [vernesong/OpenClash](https://github.com/vernesong/OpenClash) —— OpenClash
- [anothaDev/luci-theme-vantage](https://github.com/anothaDev/luci-theme-vantage) —— 主题
- [openwrt-xiaomi/xmir-patcher](https://github.com/openwrt-xiaomi/xmir-patcher) —— 一键解锁 SSH / 分区备份
- [chenxin527/uboot-qsdk12.5-build](https://github.com/chenxin527/uboot-qsdk12.5-build) —— AX6 可用的 QSDK U-Boot 构建
- 刷机流程参考：[Kirin's Backspace · 给我的 AX6 刷入 U-Boot](https://baka.link/zh/posts/ax6-firmware-flash/)

## 配图说明

- `luci-*.png` 都是本机实际运行截图，SSID / MAC / 公网 IPv6 已打码
- `step-01`、`step-03`～`step-06` 取自 [Kirin's Backspace](https://baka.link/zh/posts/ax6-firmware-flash/)（原文完整流程，图与我们的步骤一一对应）
- `step-02` 取自 [Haade.fr](https://haade.fr/en/blog/unlock-your-xiaomi-router-in-5-minutes-with-xmir-patcher-and-use-openwrt)（xmir-patcher 菜单）

## License

GPL-2.0
