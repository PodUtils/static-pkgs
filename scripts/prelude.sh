#!/bin/sh
# The start of each build in the container (scripts/build.sh runs it):
# the shared build cache, then the build script of the package.
#
#   /bin/sh /scripts/prelude.sh /recipe/SCRIPT
#
# With /cache (STATIC_PKGS_CACHE of scripts/build.sh): ccache wraps the C
# and C++ compilers (/usr/lib/ccache/bin first in PATH, CCACHE_DIR
# /cache/ccache, at most 2 GiB), Go keeps its build cache in /cache/go,
# cargo its registry in /cache/cargo, get_sum of scripts/pkglib2.sh
# keeps the downloads in /cache/src, and dep_hit and dep_store of
# scripts/pkglib2.sh keep the prefixes of the [[dep]] libraries in
# /cache/deps. A compile with the same input gives the same output, with
# the cache or with no cache.
set -eu
[ "$#" -eq 1 ] || { echo "usage: prelude.sh SCRIPT" >&2; exit 2; }
# i686 on an x86_64 kernel: uname -m gives x86_64, and a configure (of
# OpenSSL: -m64) builds for x86_64. linux32 of busybox sets the personality
# of i686 for the build. Reproduce: Configure of OpenSSL in the Alpine image
# of linux/386 stops with "cc1: sorry, unimplemented: 64-bit mode".
if [ "${PKG_ARCH:-}" = i686 ] && [ "$(uname -m)" = x86_64 ]; then
    exec linux32 /bin/sh "$0" "$@"
fi
if [ -d /cache ] && [ -w /cache ]; then
    n=1
    until apk add --no-cache ccache > /dev/null; do
        [ "$n" -lt 5 ] || { echo "prelude: apk add ccache failed 5 times" >&2; exit 1; }
        sleep $((n * 10))
        n=$((n + 1))
    done
    mkdir -p /cache/ccache /cache/go /cache/cargo
    CCACHE_DIR=/cache/ccache CCACHE_MAXSIZE=2G CCACHE_COMPILERCHECK=content
    GOCACHE=/cache/go CARGO_HOME=/cache/cargo
    PATH=/usr/lib/ccache/bin:$PATH
    export CCACHE_DIR CCACHE_MAXSIZE CCACHE_COMPILERCHECK GOCACHE CARGO_HOME PATH
    ccache --zero-stats > /dev/null
    echo "prelude: the build cache is /cache (ccache, go, cargo)"
    rc=0
    /bin/sh "$1" || rc=$?
    ccache --show-stats | sed 's/^/prelude: ccache: /'
    # The download cache (get_sum of scripts/pkglib2.sh) and the cache of
    # the dep prefixes (dep_hit of scripts/pkglib2.sh): each at most 1 GiB,
    # the files used last stay.
    for d in src deps; do
        [ -d "/cache/$d" ] || continue
        k=0
        # shellcheck disable=SC2012 # The names are SHA-256 values.
        ls -t "/cache/$d" | while read -r f; do
            k=$((k + $(wc -c < "/cache/$d/$f")))
            [ "$k" -le 1073741824 ] || rm -f "/cache/$d/$f"
        done
        echo "prelude: cache $d: $(find "/cache/$d" -type f | wc -l) files"
    done
    [ -z "${PKG_OUT_OWNER:-}" ] || chown -R "$PKG_OUT_OWNER" /cache
    exit "$rc"
fi
exec /bin/sh "$1"
