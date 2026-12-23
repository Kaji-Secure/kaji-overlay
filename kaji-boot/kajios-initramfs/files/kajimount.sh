#!/bin/bash
# KajiOS: the persistent part of a root that boots from a squashfs.
#
# dmsquash-live has mounted the image (root=live:/dev/disk/by-label/ROOTS, rd.live.squashimg=NAME.img) and put a RAM overlay on it: /sysroot
# is writable but forgets everything at shutdown. This hook, a dracut "cleanup" hook, mounts the ROOTS partition and puts overlays whose
# upper directories are on the disk over /usr, /etc, /var, /root, /opt, /srv and /data, so changes to them survive a reboot, and mounts /home. The layout is Xenia
# Linux's (docs/architecture/fs-layouts), so the two can share a disk:
#
#   ROOTS                (the image files: NAME.img)
#   ROOTS/overlay/{etc,var,usr,root,opt,srv,data}[SUFFIX]/{etc,etcw}   upper and work directories, one set per image so images do not see each other's changes
#   ROOTS/home
#
# Labels OVERLAY and HOME, if there are such partitions, take the place of those two directories (Xenia's "traditional" layout).
# Kernel arguments: kaji.overlay=NAME (xenia.overlay=N is read too) picks the set; recovery=true boots with RAM only, keeping nothing.
#
# An infected host (kajios-install infect) has no partition labelled ROOTS: KajiOS lives in a directory of the filesystem of the system that was there before.
#   kaji.roots=UUID=<uuid>   the filesystem that holds the directory (LABEL=<label> and a device path work too)
#   kaji.dir=/kajios         the directory on it that has the layout of ROOTS (default: the top of the filesystem)
#   kaji.legacy=NAME         mount the whole filesystem again, read-only, at /legacy-NAME: the old system's files, which nothing in KajiOS can change

LOG=/run/kajimount.log  # copied to ROOTS (kajimount.log) once that is mounted
BY_LABEL=/dev/disk/by-label
BY_UUID=/dev/disk/by-uuid

say() { echo "kajimount: $*"; }

# A live boot (no ROOTS partition: the image from a disk the installer did not make, or a VM's second drive) keeps nothing and asks for no login: the console is a root shell,
# so that the installer can be run from it. An installed system, or one whose ROOTS cannot be mounted, keeps its login.
live_login() {
    say "live: there is no ROOTS partition: nothing is kept, and the console is a root shell with no login"
    mkdir -p /sysroot/etc/systemd/system/serial-getty@.service.d /sysroot/etc/systemd/system/getty@.service.d
    cat > /sysroot/etc/systemd/system/serial-getty@.service.d/autologin.conf <<'EOF'
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin root --noclear --keep-baud 115200,57600,38400,9600 %I $TERM
EOF
    cat > /sysroot/etc/systemd/system/getty@.service.d/autologin.conf <<'EOF'
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin root --noclear %I $TERM
EOF
}

kajimount() {
    say "starting"
    for p in $(getargs recovery=); do
        if [ "$p" = "true" ]; then
            say "recovery: nothing is kept"
            return 0
        fi
    done

    suffix=""
    for p in $(getargs xenia.overlay=) $(getargs kaji.overlay=); do
        if [ "$p" = "1" ]; then suffix=""; else suffix="$p"; fi
    done

    roots_arg=""; dir=""; legacy=""
    for p in $(getargs kaji.roots=); do roots_arg="$p"; done
    for p in $(getargs kaji.dir=); do dir="$p"; done
    for p in $(getargs kaji.legacy=); do legacy="$p"; done

    if [ -n "$roots_arg" ]; then
        # an infected host: the device is named on the command line (UUID=, LABEL= or a path) and the layout of ROOTS is a directory of it
        case "$roots_arg" in
            UUID=*) dev="$BY_UUID/${roots_arg#UUID=}" ;;
            LABEL=*) dev="$BY_LABEL/${roots_arg#LABEL=}" ;;
            *) dev="$roots_arg" ;;
        esac
        [ -e "$dev" ] || { say "kaji.roots=$roots_arg: no such device"; live_login; return 0; }
        mkdir -p /sysroot/hostfs /sysroot/roots /sysroot/overlay /sysroot/home
        mount "$dev" /sysroot/hostfs || { say "FATAL: cannot mount $roots_arg"; return 0; }
        mount -o rw,remount /sysroot/hostfs
        [ -d "/sysroot/hostfs$dir" ] || { say "FATAL: no directory $dir on $roots_arg"; return 0; }
        mount --bind "/sysroot/hostfs$dir" /sysroot/roots
        if [ -n "$legacy" ]; then
            # the filesystem as a whole, and never writable from here: a bind mount made read-only does not make the filesystem itself read-only
            mkdir -p "/sysroot/legacy-$legacy"
            mount --bind /sysroot/hostfs "/sysroot/legacy-$legacy" && mount -o remount,bind,ro "/sysroot/legacy-$legacy"
            say "the old system is in /legacy-$legacy (read-only)"
        fi
        mkdir -p /sysroot/roots/overlay /sysroot/roots/home
        mount --bind /sysroot/roots/overlay /sysroot/overlay
        mount --bind /sysroot/roots/home /sysroot/home
    elif [ ! -e "$BY_LABEL/ROOTS" ]; then
        live_login
        return 0
    else
        mkdir -p /sysroot/roots /sysroot/overlay /sysroot/home
        mount "$BY_LABEL/ROOTS" /sysroot/roots || { say "FATAL: cannot mount ROOTS"; return 0; }
        mount -o rw,remount /sysroot/roots
    fi

    if [ -n "$roots_arg" ]; then
        :  # set up above
    elif [ -e "$BY_LABEL/OVERLAY" ]; then
        say "overlays on their own partition"
        mount "$BY_LABEL/OVERLAY" /sysroot/overlay
        [ -e "$BY_LABEL/HOME" ] && mount "$BY_LABEL/HOME" /sysroot/home
    else
        # directories of ROOTS
        mkdir -p /sysroot/roots/overlay /sysroot/roots/home
        mount --bind /sysroot/roots/overlay /sysroot/overlay
        mount --bind /sysroot/roots/home /sysroot/home
    fi

    # the directories that are kept: /usr is the image's (read-only, below), the others are written to; one that the image does not have is left out
    # /srv and /data are made when missing (a Gentoo root has no /srv): systemd would make a plain one later, on the volatile root, and it would be lost
    mkdir -p /sysroot/srv /sysroot/data
    kept=""
    for d in etc var root opt srv data; do
        [ -d "/sysroot/$d" ] && kept="$kept $d"
    done
    for d in usr $kept; do
        base=/sysroot/overlay/$d$suffix
        [ -d "$base" ] || mkdir -p "$base"
        mkdir -p "$base/$d" "$base/${d}w"
    done
    [ -d "/sysroot/overlay/root$suffix/root" ] && chmod 0700 "/sysroot/overlay/root$suffix/root"  # an overlay's top directory is its upper one: root's home must stay private (ssh refuses a ~/.ssh in a directory others can write)

    say "overlays on /sysroot (set '${suffix:-default}')"
    # /usr is read-only: it is the image's, and what it holds in the upper directory is what an update put there
    mount -t overlay overlay -o "lowerdir=/sysroot/usr,upperdir=/sysroot/overlay/usr$suffix/usr,workdir=/sysroot/overlay/usr$suffix/usrw,ro" /sysroot/usr
    mount -t overlay overlay -o "lowerdir=/sysroot/etc,upperdir=/sysroot/overlay/etc$suffix/etc,workdir=/sysroot/overlay/etc$suffix/etcw,rw" /sysroot/etc
    mount -t overlay overlay -o "lowerdir=/sysroot/var,upperdir=/sysroot/overlay/var$suffix/var,workdir=/sysroot/overlay/var$suffix/varw,rw" /sysroot/var
    # root's home, /opt, /srv and /data: what is written to them (ssh keys, history, software, a site's files, mount points) is kept, under the image's own
    for d in root opt srv data; do
        [ -d "/sysroot/$d" ] && mount -t overlay overlay -o "lowerdir=/sysroot/$d,upperdir=/sysroot/overlay/$d$suffix/$d,workdir=/sysroot/overlay/$d$suffix/${d}w,rw" "/sysroot/$d"
    done
    say "done"
}

# yip (https://github.com/mudler/yip) applies a config, here only its stage "initramfs": it runs in the initramfs, so what it changes is the
# initramfs's own root, not /sysroot. That is right for its layout plugin (partitions and file systems of disks, which are the kernel's, not the root's); files,
# users and the like belong to the stages fs, boot and network, which the booted system runs (units of the root) with the yip in its own root.
# The config of this boot is the first of these, and is copied to /run/kajios/config.yaml, which is where the booted system reads it (/run goes on to it):
#   /kajios-config.yaml    an extra initrd of that name (iPXE: initrd --name kajios-config.yaml URL); no ROOTS and no network are needed
#   QEMU -fw_cfg           name=opt/kajios/config,file=config.yaml (the kernel's qemu_fw_cfg)
#   a disk labelled KAJICONFIG (a cdrom or a USB stick; the file is config.yaml)
#   ROOTS/config.yaml      kajios-install --config
# A failure is logged and the boot goes on: a bad config must not make the machine unbootable.
CONFIG=/run/kajios/config.yaml
FWCFG=/sys/firmware/qemu_fw_cfg/by_name/opt/kajios/config/raw
find_config() {
    mkdir -p /run/kajios
    if [ -f /kajios-config.yaml ]; then
        cp /kajios-config.yaml "$CONFIG" && say "config: the initrd kajios-config.yaml"
    elif { [ -r "$FWCFG" ] || { modprobe qemu_fw_cfg 2>/dev/null; [ -r "$FWCFG" ]; }; } && cp "$FWCFG" "$CONFIG"; then
        say "config: QEMU fw_cfg opt/kajios/config"
    elif dev=$(blkid -L KAJICONFIG 2>/dev/null) && [ -n "$dev" ] && mkdir -p /run/kajios/cfg \
        && mount -o ro "$dev" /run/kajios/cfg 2>/dev/null; then
        cp /run/kajios/cfg/config.yaml "$CONFIG" 2>/dev/null && say "config: the disk $dev (KAJICONFIG)"
        umount /run/kajios/cfg
    elif [ -f /sysroot/roots/config.yaml ]; then
        cp /sysroot/roots/config.yaml "$CONFIG" && say "config: ROOTS/config.yaml"
    fi
    if [ -f "$CONFIG" ] && ! grep -q '^stages:' "$CONFIG"; then
        say "$CONFIG has no top-level 'stages:': it is not a yip config, ignored"
        rm -f "$CONFIG"
    fi
}
run_yip() {
    find_config
    [ -f "$CONFIG" ] || return 0
    command -v yip >/dev/null 2>&1 || { say "there is a config but this initramfs has no yip: ignored"; return 0; }
    say "yip -s initramfs $CONFIG"
    yip -s initramfs "$CONFIG" || say "yip failed (exit $?): the boot goes on"
}

kajimount >> "$LOG" 2>&1
run_yip >> "$LOG" 2>&1
cat "$LOG"  # on the console too
cp "$LOG" /sysroot/roots/kajimount.log 2>/dev/null
