# Copyright 2026 kaji
# Distributed under the terms of the Apache License, Version 2.0

EAPI=8

inherit go-module

DESCRIPTION="Declarative config at boot (cloud-init style YAML), a static binary; for KajiOS"
HOMEPAGE="https://github.com/mudler/yip"

# The dependencies are a tarball of `go mod vendor` (see the README of the overlay), not
# EGO_SUM: it unpacks to ${P}/vendor, which go-module.eclass then builds from
SRC_URI="https://github.com/mudler/yip/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz
	https://github.com/Kaji-Secure/kaji-overlay/releases/download/distfiles/${P}-vendor.tar.xz"

LICENSE="Apache-2.0"
# the licenses of the Go modules linked in
LICENSE+=" BSD BSD-2 MIT MPL-2.0 ISC"
SLOT="0"
KEYWORDS="amd64 arm64"

# mkfs.* are run by the layout plugin; they are the caller's: kaji-boot/kajios-initramfs puts them in

src_compile() {
	# static, and not a PIE (Portage's GOFLAGS ask for one, which gets a program
	# interpreter: ld.so): it runs in an initramfs, where no libc may be assumed
	CGO_ENABLED=0 ego build -buildmode=exe -trimpath -ldflags "-s -w" -o yip .
}

src_install() {
	dobin yip
	dodoc README.md
}
