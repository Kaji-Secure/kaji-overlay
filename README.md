# kaji overlay

Packages that kaji builds for its public binary repository (https://kaji-bins.repo.kaji.systems).

* `kaji-libs/gcc-libs`: the runtime libraries of GCC (libstdc++.so.6, libgcc_s.so.1, ...) without the compiler.
  Gentoo ships them only inside `sys-devel/gcc`, which is 150 MiB; a root built from a few atoms needs the
  libraries only. `pap` finds the package by the libraries it provides.
* `kaji-boot/yip`: [yip](https://github.com/mudler/yip), declarative boot config, a static binary.
  Its Go modules are fetched at build time (`go mod vendor`; needs a network, nothing to host).
* `kaji-boot/kajios-initramfs`: the generic initramfs of KajiOS, one per kernel of the build root
  (rebuilt with `virtual/dist-kernel:=`), made with dracut when the package is built, and the dracut module `90kajios`
  (`files/` is the source of truth; `waldmeister` keeps a copy as a fallback, a test compares them).
  Install it with `gentoo-kernel-bin`; no dracut is needed in the root.
