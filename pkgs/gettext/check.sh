#!/bin/sh
# shellcheck disable=SC2154,SC2016 # pkgchecklib.sh sets root, work and version.
# Check the assets of a build of GNU gettext tools on the host that built them.
#
#   CHECK_STATIC=PATH sh pkgs/gettext/check.sh DIST RELEASE ARCH
#
# The archive holds each program of gettext-tools and gettext-runtime in
# ./bin, each a static ELF. Each program reports the version of pkg.toml.
# xgettext extracts a string from C, msginit and msgmerge make a catalog,
# msgfmt compiles it, msgunfmt reads it back, msgcat, msggrep, msgattrib
# and msgconv run, and envsubst and gettext run. msgfmt reports its
# version in a scratch container.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=/dev/null # scripts/pkgchecklib.sh of the repository.
. "$here/../../scripts/pkgchecklib.sh"
ck_start "$here" "$@"
ck_members gettext ./bin/gettext ./bin/ngettext ./bin/printf_gettext ./bin/printf_ngettext ./bin/envsubst ./bin/msgattrib ./bin/msgcat ./bin/msgcmp ./bin/msgcomm ./bin/msgconv ./bin/msgen ./bin/msgexec ./bin/msgfilter ./bin/msgfmt ./bin/msggrep ./bin/msginit ./bin/msgmerge ./bin/msgpre ./bin/msgunfmt ./bin/msguniq ./bin/recode-sr-latin ./bin/xgettext
ck_static
b=$root/bin
for p in gettext ngettext printf_gettext printf_ngettext envsubst msgattrib msgcat msgcmp msgcomm msgconv msgen msgexec msgfilter msgfmt msggrep msginit msgmerge msgpre msgunfmt msguniq recode-sr-latin xgettext; do
    ck_line "$version" "$b/$p" --version
done
printf '#include <libintl.h>\nint main(void) { puts(gettext("Hello static")); return 0; }\n' > "$work/h.c"
"$b/xgettext" -k_ -kgettext -o "$work/h.pot" "$work/h.c" || die "xgettext fails"
grep -q 'msgid "Hello static"' "$work/h.pot" || die "xgettext extracts no string"
"$b/msginit" --no-translator -l de_DE.UTF-8 -i "$work/h.pot" -o "$work/de.po" > /dev/null 2>&1 || die "msginit fails"
sed -i 's/^msgstr ""$/msgstr "Hallo statisch"/; 1,/^msgstr/s/^msgstr "Hallo statisch"$/msgstr ""/' "$work/de.po"
"$b/msgmerge" -q -o "$work/m.po" "$work/de.po" "$work/h.pot" || die "msgmerge fails"
"$b/msgfmt" -c -o "$work/de.mo" "$work/m.po" || die "msgfmt fails"
"$b/msgunfmt" "$work/de.mo" | grep -q 'Hallo statisch' || die "msgunfmt fails"
"$b/msgcat" "$work/m.po" "$work/m.po" > /dev/null || die "msgcat fails"
"$b/msggrep" -K -e Hello "$work/m.po" | grep -q Hello || die "msggrep fails"
"$b/msgattrib" --translated "$work/m.po" | grep -q Hallo || die "msgattrib fails"
"$b/msgconv" -t UTF-8 "$work/m.po" > /dev/null || die "msgconv fails"
[ "$(X=static "$b/envsubst" '$X tools' < /dev/null; echo '$X' | X=static "$b/envsubst")" = static ] || die "envsubst fails"
[ "$("$b/gettext" -s 'plain text')" = 'plain text' ] || die "gettext fails"
echo "check: xgettext, msginit, msgmerge, msgfmt, msgunfmt, msgcat, msggrep, msgattrib, msgconv, envsubst and gettext run"
ck_scratch "msgfmt (GNU gettext-tools) $version" /bin/msgfmt --version
ck_end
