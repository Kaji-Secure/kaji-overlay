# kaji overlay

Packages that kaji builds for its public binary repository (https://kaji-bins.repo.kaji.systems).

* `kaji-libs/gcc-libs`: the runtime libraries of GCC (libstdc++.so.6, libgcc_s.so.1, ...) without the compiler.
  Gentoo ships them only inside `sys-devel/gcc`, which is 150 MiB; a root built from a few atoms needs the
  libraries only. `pap` finds the package by the libraries it provides.
