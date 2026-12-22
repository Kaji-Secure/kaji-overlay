#!/bin/bash
# Make the dependency tarball of a Go package: scripts/go-vendor.sh NAME VERSION GITHUB-OWNER/REPO
# Writes NAME-VERSION-vendor.tar.xz (it unpacks to NAME-VERSION/vendor, which go-module.eclass
# builds from) to the current directory. Upload it to the release "distfiles" of this repo.
set -euo pipefail
name=$1 version=$2 repo=$3
work=$(mktemp -d)
trap 'chmod -R u+w "$work"; rm -rf "$work"' EXIT
git clone -q --depth 1 --branch "v$version" "https://github.com/$repo" "$work/src"
(cd "$work/src" && GOMODCACHE="$work/go-mod" GOFLAGS=-modcacherw go mod vendor)
mkdir -p "$work/t/$name-$version"
mv "$work/src/vendor" "$work/t/$name-$version/vendor"
XZ_OPT='-T0 -9' tar -C "$work/t" -acf "$PWD/$name-$version-vendor.tar.xz" "$name-$version"
