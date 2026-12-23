# Copyright 2026 kaji
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DESCRIPTION="The generic initramfs of KajiOS for one kernel, made when the package is built"
HOMEPAGE="https://kaji.systems"
S="${WORKDIR}"

LICENSE="GPL-2"
SLOT="0"
KEYWORDS="amd64 arm64"

# The version is above 6.18.68, the last one that was named after a kernel: an atom
# with no version takes the highest, and those binary packages are still on the binhost.
# One initramfs belongs to one kernel (its modules are inside), but the package does
# not name the kernel: it is made for each kernel the build root has, and
# virtual/dist-kernel:= rebuilds it when the kernel changes (the subslot of the virtual
# is the kernel's version). A change of the module, or of a program it copies, without
# a new kernel is a new revision (-r1 ...): nothing rebuilds it by itself.
# yip too: the stages boot and network are run by the booted system
RDEPEND="
	virtual/dist-kernel:=
	kaji-boot/yip
"
# the kernel is gentoo-kernel-bin: dist-kernel alone would build one from source
# sys-fs/lvm2: dmsetup and the device-mapper udev rules, for the dm module of dracut
BDEPEND="
	sys-kernel/gentoo-kernel-bin
	virtual/dist-kernel:=
	sys-kernel/dracut
	kaji-boot/yip
	sys-apps/util-linux
	sys-fs/e2fsprogs
	sys-fs/xfsprogs
	sys-fs/lvm2
	sys-fs/squashfs-tools
"

# dracut copies programs and libraries from the root and runs ldconfig on the
# initramfs, which wants uid 0; the file is made, not stripped
RESTRICT="strip userpriv"

src_compile() {
	# dracut looks for modules in its own directory: a copy of it, with ours added,
	# so that nothing outside ${WORKDIR} is written
	cp -a "${BROOT}/usr/lib/dracut" "${WORKDIR}/dracut" || die
	mkdir "${WORKDIR}/dracut/modules.d/90kajios" || die
	cp "${FILESDIR}"/{module-setup.sh,kajimount.sh} "${WORKDIR}/dracut/modules.d/90kajios/" || die
	chmod 0755 "${WORKDIR}"/dracut/modules.d/90kajios/* || die
	mkdir "${WORKDIR}/conf" || die

	local dir kver n=0
	for dir in "${BROOT}"/lib/modules/*/; do
		[[ -f ${dir}modules.dep ]] || continue
		kver=${dir%/}
		kver=${kver##*/}
		einfo "initramfs for kernel ${kver}"
		# --confdir: the host's own dracut config (modules, drivers for this machine) is not ours
		dracutbasedir="${WORKDIR}/dracut" LC_ALL=C dracut --force --no-hostonly \
			--no-hostonly-cmdline --confdir "${WORKDIR}/conf" --tmpdir "${T}" \
			--kver "${kver}" --kmoddir "${dir%/}" \
			--add "dmsquash-live kajios" --compress xz \
			"${WORKDIR}/initramfs-${kver}.img" || die "dracut failed for ${kver}"
		[[ -s ${WORKDIR}/initramfs-${kver}.img ]] || die "dracut left no initramfs for ${kver}"
		n=$((n + 1))
	done
	[[ ${n} -gt 0 ]] || die "no kernel modules in ${BROOT}/lib/modules"
}

src_install() {
	# the initramfs made, the one a KajiOS build copies next to the kernel
	insinto /usr/share/kajios
	doins "${WORKDIR}"/initramfs-*.img
	# and the module, so that dracut can make it again in a root that has dracut
	insinto /usr/lib/dracut/modules.d/90kajios
	insopts -m0755
	doins "${FILESDIR}"/{module-setup.sh,kajimount.sh}
}
