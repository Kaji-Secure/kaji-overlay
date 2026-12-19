# Copyright 2026 kaji
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DESCRIPTION="The runtime libraries of GCC (libstdc++, libgcc_s, ...), without the compiler"
HOMEPAGE="https://gcc.gnu.org/"

S="${WORKDIR}"

LICENSE="GPL-3+ LGPL-3+ || ( GPL-3+ libgcc libstdc++ gcc-runtime-library-exception-3.1 ) FDL-1.3+"
SLOT="0"
KEYWORDS="amd64 arm64"

# the libraries are copied from the compiler of the build root
BDEPEND="~sys-devel/gcc-${PV}"

# copies of libraries that sys-devel/gcc built: nothing to strip or check again
RESTRICT="strip"
QA_PREBUILT="*"

src_install() {
	local gccdir="${BROOT}/usr/lib/gcc/${CHOST}/${PV%%.*}"
	[[ -d ${gccdir} ]] || die "no libraries of GCC ${PV%%.*} in ${gccdir}"

	local dest="/usr/$(get_libdir)" lib found=
	dodir "${dest}"
	for lib in stdc++ gcc_s atomic gomp quadmath; do
		# the soname symlink and the library behind it, as they are (not the .so link and the .a of the compiler)
		local f
		for f in "${gccdir}"/lib${lib}.so.[0-9]*; do
			[[ -e ${f} || -L ${f} ]] || continue
			cp -a "${f}" "${ED}${dest}/" || die
			found=1
		done
	done
	[[ -n ${found} ]] || die "no runtime libraries found in ${gccdir}"
	[[ -e ${ED}${dest}/libstdc++.so.6 ]] || die "libstdc++.so.6 is missing"
	[[ -e ${ED}${dest}/libgcc_s.so.1 ]] || die "libgcc_s.so.1 is missing"
}
