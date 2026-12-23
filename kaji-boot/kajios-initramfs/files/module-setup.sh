#!/bin/bash
# dracut module kajios: after dmsquash-live has made /sysroot (the squashfs under a RAM overlay), put persistent overlays under /usr, /etc and /var.

check() {
    return 255  # only when asked for: dracut --add kajios
}

depends() {
    echo dmsquash-live
    return 0
}

install() {
    inst_multiple -o blkid mount umount mkdir
    # yip (kaji-boot/yip, a static binary) applies the config of ROOTS; its layout plugin runs mkfs.* on the disks it partitions
    inst_multiple -o yip mkfs.ext4 mkfs.xfs
    # a config from QEMU -fw_cfg is read from sysfs, which this module makes (a built-in has none to load: -s)
    instmods -s qemu_fw_cfg
    inst_hook cleanup 50 "$moddir/kajimount.sh"
}
