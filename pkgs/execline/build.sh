#!/bin/sh
# shellcheck disable=SC2154,SC2034,SC2016 # pkglib.sh sets tree, dir, deps and src.
# Build the static execline in the pinned Alpine container
# (scripts/build.sh starts it). scripts/pkglib.sh has the common functions.
#
# Out: /out/source: the source of execline and of each [[dep]]. /out/dist:
#   execline-RELEASE-linux-ARCH.tar.gz  ./bin/execline, ./bin/background, ./bin/backtick, ./bin/case, ./bin/cd, ./bin/define, ./bin/dollarat, ./bin/dollarsharp, ./bin/elgetopt, ./bin/elgetpositionals, ./bin/elglob, ./bin/eltest, ./bin/emptyenv, ./bin/envfile, ./bin/exec, ./bin/execlineb, ./bin/exit, ./bin/export, ./bin/export-array, ./bin/fdblock, ./bin/fdclose, ./bin/fdmove, ./bin/fdreserve, ./bin/fdswap, ./bin/forbacktickx, ./bin/foreground, ./bin/forstdin, ./bin/forx, ./bin/getcwd, ./bin/getpid, ./bin/heredoc, ./bin/homeof, ./bin/if, ./bin/ifelse, ./bin/ifte, ./bin/ifthenelse, ./bin/importas, ./bin/loopwhilex, ./bin/multidefine, ./bin/multisubstitute, ./bin/pipeline, ./bin/piperw, ./bin/redirfd, ./bin/runblock, ./bin/shift, ./bin/trap, ./bin/tryexec, ./bin/umask, ./bin/unexport, ./bin/wait, ./bin/withstdinas
#   execline-RELEASE-linux-ARCH.linked.txt  each input file of the links
#   execline-RELEASE-linux-ARCH.components.txt  each package of Alpine
set -eu
# shellcheck source=/dev/null # scripts/pkglib.sh, at /scripts in the container.
. /scripts/pkglib.sh
# shellcheck source=/dev/null # scripts/pkglib2.sh, at /scripts in the container.
. /scripts/pkglib2.sh

start
pkg_source
apply_patches
export PKG_CONFIG="pkgconf --static"
dep_source skalibs
cd "$dir"
./configure --prefix="$deps/skalibs" --libdir="$deps/skalibs/lib" --disable-shared --enable-static
make -j"$(nproc)"
make install
cd /

# execline: the multicall binary (one program, a link for each command),
# fully static (--enable-static-libc), skalibs as a static library. The
# patch adds --version to the multicall binary. GNU ld writes the map of
# the link to /work/maps/execline.map.
cd "$tree"
./configure --prefix=/usr --enable-multicall --enable-static-libc --disable-shared \
    --with-sysdeps="$deps/skalibs/lib/skalibs/sysdeps" --with-include="$deps/skalibs/include" \
    --with-lib="$deps/skalibs/lib" LDFLAGS="-Wl,-Map=/work/maps/" || ac_fail
make -j"$(nproc)" execline
cd /
cp "$tree/execline" /work/stage/bin/execline
ln -s execline /work/stage/bin/background
ln -s execline /work/stage/bin/backtick
ln -s execline /work/stage/bin/case
ln -s execline /work/stage/bin/cd
ln -s execline /work/stage/bin/define
ln -s execline /work/stage/bin/dollarat
ln -s execline /work/stage/bin/dollarsharp
ln -s execline /work/stage/bin/elgetopt
ln -s execline /work/stage/bin/elgetpositionals
ln -s execline /work/stage/bin/elglob
ln -s execline /work/stage/bin/eltest
ln -s execline /work/stage/bin/emptyenv
ln -s execline /work/stage/bin/envfile
ln -s execline /work/stage/bin/exec
ln -s execline /work/stage/bin/execlineb
ln -s execline /work/stage/bin/exit
ln -s execline /work/stage/bin/export
ln -s execline /work/stage/bin/export-array
ln -s execline /work/stage/bin/fdblock
ln -s execline /work/stage/bin/fdclose
ln -s execline /work/stage/bin/fdmove
ln -s execline /work/stage/bin/fdreserve
ln -s execline /work/stage/bin/fdswap
ln -s execline /work/stage/bin/forbacktickx
ln -s execline /work/stage/bin/foreground
ln -s execline /work/stage/bin/forstdin
ln -s execline /work/stage/bin/forx
ln -s execline /work/stage/bin/getcwd
ln -s execline /work/stage/bin/getpid
ln -s execline /work/stage/bin/heredoc
ln -s execline /work/stage/bin/homeof
ln -s execline /work/stage/bin/if
ln -s execline /work/stage/bin/ifelse
ln -s execline /work/stage/bin/ifte
ln -s execline /work/stage/bin/ifthenelse
ln -s execline /work/stage/bin/importas
ln -s execline /work/stage/bin/loopwhilex
ln -s execline /work/stage/bin/multidefine
ln -s execline /work/stage/bin/multisubstitute
ln -s execline /work/stage/bin/pipeline
ln -s execline /work/stage/bin/piperw
ln -s execline /work/stage/bin/redirfd
ln -s execline /work/stage/bin/runblock
ln -s execline /work/stage/bin/shift
ln -s execline /work/stage/bin/trap
ln -s execline /work/stage/bin/tryexec
ln -s execline /work/stage/bin/umask
ln -s execline /work/stage/bin/unexport
ln -s execline /work/stage/bin/wait
ln -s execline /work/stage/bin/withstdinas
stage_check
b=/work/stage/bin
export PATH="$b:$PATH"
line=$($b/execline --version | head -n1)
[ "$line" = "execline $PKG_VERSION" ] || die "execline --version gives '$line'"
[ "$($b/execlineb -Pc 'define x 42 echo $x')" = 42 ] || die "execlineb fails"
pack execline /work/stage
linked dep:skalibs
finish
