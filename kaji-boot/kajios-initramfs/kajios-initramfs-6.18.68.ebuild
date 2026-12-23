# Copyright 2026 kaji
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DESCRIPTION="The generic initramfs of KajiOS for one kernel, made when the package is built"
HOMEPAGE="https://kaji.systems"
S="${WORKDIR}"

LICENSE="GPL-2"
SLOT="0"
KEYWORDS="amd64 arm64"

# One initramfs belongs to one kernel (its modules are inside), so the version is the
# kernel's: this package and the kernel are installed together, and a new kernel is a
# new version of this package. A change of the module, or of a program it copies,
# without a new kernel is a new revision (-r1 ...): nothing rebuilds it by itself.
KERNEL="sys-kernel/gentoo-kernel-bin"
# yip too: the stages boot and network are run by the booted system
RDEPEND="
	~${KERNEL}-${PV}
	kaji-boot/yip
"
BDEPEND="
	~${KERNEL}-${PV}
	sys-kernel/dracut
	kaji-boot/yip
	sys-apps/util-linux
	sys-fs/e2fsprogs
	sys-fs/xfsprogs
	# dmsetup and the device-mapper udev rules: dracut's dm module, which dmsquash-live needs
	sys-fs/lvm2
	sys-fs/squashfs-tools
"

# dracut copies programs and libraries from the root and runs ldconfig on the
# initramfs, which wants uid 0; the file is made, not stripped
RESTRICT="strip userpriv"

src_compile() {
	local kver
	kver=$(cd "${BROOT}/lib/modules" 2>/dev/null && printf '%s\n' ${PV}-* | head -n1)
	[[ -d ${BROOT}/lib/modules/${kver} ]] || die "no kernel modules of ${PV} in ${BROOT}/lib/modules"

	# dracut looks for modules in its own directory: a copy of it, with ours added,
	# so that nothing outside ${WORKDIR} is written
	cp -a "${BROOT}/usr/lib/dracut" "${WORKDIR}/dracut" || die
	mkdir "${WORKDIR}/dracut/modules.d/90kajios" || die
	cp "${FILESDIR}"/{module-setup.sh,kajimount.sh} "${WORKDIR}/dracut/modules.d/90kajios/" || die
	chmod 0755 "${WORKDIR}"/dracut/modules.d/90kajios/* || die
	mkdir "${WORKDIR}/conf" || die

	echo "${kver}" > "${WORKDIR}/kver" || die
	# --confdir: the host's own dracut config (modules, drivers for this machine) is not ours
	dracutbasedir="${WORKDIR}/dracut" LC_ALL=C dracut --force --no-hostonly \
		--no-hostonly-cmdline --confdir "${WORKDIR}/conf" --tmpdir "${T}" \
		--kver "${kver}" --kmoddir "${BROOT}/lib/modules/${kver}" \
		--add "dmsquash-live kajios" --compress xz \
		"${WORKDIR}/initramfs.img" || die "dracut failed"
	[[ -s ${WORKDIR}/initramfs.img ]] || die "dracut left no initramfs"
}

src_install() {
	local kver
	kver=$(<"${WORKDIR}/kver")
	# the initramfs made, the one a KajiOS build copies next to the kernel
	insinto /usr/share/kajios
	newins "${WORKDIR}/initramfs.img" "initramfs-${kver}.img"
	# and the module, so that dracut can make it again in a root that has dracut
	insinto /usr/lib/dracut/modules.d/90kajios
	insopts -m0755
	doins "${FILESDIR}"/{module-setup.sh,kajimount.sh}
}
