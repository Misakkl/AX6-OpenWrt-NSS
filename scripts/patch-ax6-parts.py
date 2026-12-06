#!/usr/bin/env python3
"""把 qualcommax 的 AX6 分区表改成「单 UBI 扩容」布局。

为什么需要：
  本机（Redmi AX6 128MB）已被第三方 U-Boot 改成分区：
      rootfs  @ 0xa00000  大小 0x6640000 (102.25MB)
      并额外有 crash / crash_syslog / rsvd0
  而 OpenWrt / ImmortalWrt / qosmio-NSS 的 DTS 默认是：
      pstore      @ 0x900000  1MB
      ubi_kernel  @ 0xa00000  0x23c0000 (35.75MB)
      rootfs      @ 0x2dc0000  0x5220000 (82MB)
  两者偏移不同，直接刷会导致内核在 0x2dc0000 找不到 UBI 而起不来。

做两件事：
  1. ipq8071-ax3600.dtsi：把 pstore/ubi_kernel/rootfs 三节点替换为
     crash + crash_syslog + rootfs(单分区 102MB) + rsvd0
  2. ipq8071-ax6.dts：删掉 &rootfs { reg = ... } 覆盖（否则又改回 82MB）

用法：
  python3 patch-ax6-parts.py <openwrt 源码根目录>
幂等：重复执行不会破坏（检测到已是目标布局就跳过）。
"""
import re
import sys
from pathlib import Path

DTSI_REL = 'target/linux/qualcommax/files/arch/arm64/boot/dts/qcom/ipq8071-ax3600.dtsi'
DTS_REL = 'target/linux/qualcommax/files/arch/arm64/boot/dts/qcom/ipq8071-ax6.dts'

# 目标布局（与实机 /sys/class/mtd 完全一致）
NEW_BLOCK = '''\t\t\tpartition@900000 {
\t\t\t\tlabel = "crash";
\t\t\t\treg = <0x900000 0x80000>;
\t\t\t};

\t\t\tpartition@980000 {
\t\t\t\tlabel = "crash_syslog";
\t\t\t\treg = <0x980000 0x80000>;
\t\t\t};

\t\t\t/* 单 UBI 扩容布局：rootfs 覆盖原 ubi_kernel 区域，
\t\t\t * 与 Redmi AX6 第三方 U-Boot 的分区表保持一致
\t\t\t */
\t\t\trootfs: partition@a00000 {
\t\t\t\tlabel = "rootfs";
\t\t\t\treg = <0xa00000 0x6640000>;
\t\t\t};

\t\t\tpartition@7040000 {
\t\t\t\tlabel = "rsvd0";
\t\t\t\treg = <0x7040000 0x80000>;
\t\t\t};'''


def main():
    root = Path(sys.argv[1] if len(sys.argv) > 1 else '.')
    dtsi = root / DTSI_REL
    dts = root / DTS_REL

    if not dtsi.is_file():
        sys.exit('找不到 %s' % dtsi)

    text = dtsi.read_text(encoding='utf-8')

    # 幂等：已经是目标布局就跳过
    if 'reg = <0xa00000 0x6640000>' in text and 'crash_syslog' in text:
        print('[patch-ax6-parts] dtsi 已是目标布局，跳过')
    else:
        start = text.find('\t\t\tpartition@900000 {')
        end_mark = '\t\t\trootfs: partition@2dc0000 {'
        end = text.find(end_mark)
        if start < 0 or end < 0 or end < start:
            sys.exit('dtsi 结构不符合预期（start=%d end=%d）' % (start, end))
        # 找 rootfs 节点的结束 '};'
        close = text.find('\t\t\t};', end)
        if close < 0:
            sys.exit('找不到 rootfs 节点结束')
        close += len('\t\t\t};')
        text = text[:start] + NEW_BLOCK + text[close:]
        dtsi.write_text(text, encoding='utf-8')
        print('[patch-ax6-parts] dtsi 已替换为单 UBI 扩容布局')

    # 删掉 ax6.dts 里的 &rootfs 覆盖
    if dts.is_file():
        d = dts.read_text(encoding='utf-8')
        m = re.search(r'&rootfs\s*\{[^}]*\};[ \t]*\n', d)
        if m:
            d = d[:m.start()] + d[m.end():]
            dts.write_text(d, encoding='utf-8')
            print('[patch-ax6-parts] 已删除 ax6.dts 的 &rootfs 覆盖')
        elif '&rootfs' in d:
            print('[patch-ax6-parts] 警告：&rootfs 存在但未匹配，需人工检查')
        else:
            print('[patch-ax6-parts] ax6.dts 无 &rootfs 覆盖，跳过')
    else:
        print('[patch-ax6-parts] 未找到 %s' % dts)

    # 3) 关键：修 bootargs-append
    #    单 UBI 扩容布局下 rootfs 是 ubi0 的 vol1（vol0 是 kernel 卷）。
    #    上游写的 root=/dev/ubiblock0_0 只对原厂双分区布局成立；
    #    不改这条，内核会把 kernel 卷当根文件系统挂载，固件必然起不来。
    #    这里也不要加 ubi.mtd=rootfs —— U-Boot 的 fsbootargs 已经带了。
    cur = dtsi.read_text(encoding='utf-8')
    m2 = re.search(r'^([ \t]*)bootargs-append\s*=\s*"[^"]*"\s*;', cur, re.M)
    if not m2:
        sys.exit('dtsi 里找不到 bootargs-append')
    want = ' root=/dev/ubiblock0_1 swiotlb=1 coherent_pool=2M'
    newline = m2.group(1) + 'bootargs-append = "' + want + '";'
    if m2.group(0) == newline:
        print('[patch-ax6-parts] bootargs-append 已是目标值，跳过')
    else:
        cur = cur[:m2.start()] + newline + cur[m2.end():]
        dtsi.write_text(cur, encoding='utf-8')
        print('[patch-ax6-parts] bootargs-append ->' + want)

    # 结果自检
    final = dtsi.read_text(encoding='utf-8')
    checks = [
        ('crash', 'label = "crash";' in final),
        ('crash_syslog', 'label = "crash_syslog";' in final),
        ('rootfs 102MB', 'reg = <0xa00000 0x6640000>' in final),
        ('rsvd0', 'label = "rsvd0";' in final),
        # 只在「非注释行」里检查残留，避免误判自己写的说明注释
        ('无残留 pstore',
         not any('pstore' in ln and not ln.strip().startswith('/*')
                 and not ln.strip().startswith('*') for ln in final.splitlines())),
        ('无残留 ubi_kernel 节点',
         not any('label = "ubi_kernel"' in ln for ln in final.splitlines())),
        ('无残留 82MB', '0x5220000' not in final),
        ('bootargs 指向 ubiblock0_1', 'root=/dev/ubiblock0_1' in final),
        ('bootargs 无 ubiblock0_0', 'ubiblock0_0' not in final),
    ]
    ok = True
    for name, good in checks:
        print('  %s %s' % ('OK  ' if good else 'FAIL', name))
        ok = ok and good
    if not ok:
        sys.exit('分区补丁自检失败')
    print('[patch-ax6-parts] 完成')


if __name__ == '__main__':
    main()
