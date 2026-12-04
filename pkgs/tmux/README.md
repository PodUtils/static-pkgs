# tmux

tmux 3.8, the terminal multiplexer, fully static with musl, for a Linux
host (each of `hosts` in `pkg.toml`). It links libevent 2.1.13 and ncurses 6.6, each
built from its signed tarball.

## Terminals

tmux reads the terminfo entry of the terminal of each client (`TERM`).
ncurses looks for it in `TERMINFO`, `~/.terminfo`, `TERMINFO_DIRS`, and
then in `/etc/terminfo`, `/lib/terminfo`, `/usr/share/terminfo` and
`/usr/lib/terminfo`. A host with no terminfo database (a distroless
host) can use the entries in the binary (the fallbacks of ncurses):
`xterm-256color`, `xterm`, `screen-256color`, `screen`, `tmux-256color`,
`tmux`, `linux`, `vt100`, `vt220`, `ansi`, `dumb`, `alacritty`, `kitty`,
`foot`, `wezterm`, `st-256color` and `ghostty`. For another terminal, set
`TERM` to one of these, or install its entry.

## Assets

For each host ARCH (each of `hosts` in `pkg.toml`) and release RELEASE (`3.8`, or
`3.8.N` for a rebuild):

| Asset | Member or contents |
| --- | --- |
| `tmux-RELEASE-linux-ARCH.tar.gz` | `./bin/tmux` |
| `tmux-RELEASE-linux-ARCH.linked.txt` | each input file of the static link, its owner, its licence and its source asset |
| `tmux-RELEASE-linux-ARCH.components.txt` | each package of Alpine in the build, its version and licence |

The source, one copy for all hosts:

| Asset | Contents |
| --- | --- |
| `tmux-3.8.tar.gz` | the release tarball of upstream |
| `libevent-2.1.13-stable.tar.gz`, `libevent-2.1.13-stable.tar.gz.asc` | the release tarball of libevent and its signature |
| `ncurses-6.6.tar.gz`, `ncurses-6.6.tar.gz.sig` | the release tarball of ncurses and its signature |

## Build

`build.sh` runs in `alpine:3.24.4` (pinned by digest in `pkg.toml`):

1. It runs `apk upgrade` and installs `gcc`, `make`, `musl-dev`,
   `linux-headers` and `pkgconf`. The Alpine packages are not pinned:
   `components.txt` records them.
2. It downloads the tarball of tmux and checks the SHA-256 of `pkg.toml`
   (the digest of the asset of the GitHub release). Upstream signs no
   tarball.
3. It fetches the tag `3.8`, checks that it is the commit
   `7f2a35ad3321f9ba57a1062ca73b1f3ff26aca53`, and checks that each file
   of the commit has the same bytes in the tarball. The tarball adds the
   files of autotools.
4. It downloads the tarballs of libevent and ncurses and their
   signatures, and checks the SHA-256 of `pkg.toml` and each signature
   (`keys/`):
   * libevent: `2133BC600AB133E1D826D173FE43009C4607B1FB`, Nick
     Mathewson, who made the release (a subkey signs). The Tor Project
     lists the key (support.torproject.org, "verify little-t-tor"); the
     key comes from keys.openpgp.org.
   * ncurses: `19882D92DDA4C400C22C0D56CC2AF4472167BE03`, Thomas E.
     Dickey, the maintainer. The key comes from
     <https://invisible-island.net/public/dickey@invisible-island.net-rsa3072.asc>.
5. It builds the static libraries of libevent (`--disable-shared
   --disable-openssl`).
6. It builds ncurses two times from the same source. The first build
   gives `tic` and `infocmp`. The second build runs them to compile
   `misc/terminfo.src` of the source into the fallbacks of the library,
   and installs the static `libtinfow.a`, the headers and the files of
   pkg-config. Both builds use `--without-shared --with-termlib
   --disable-db-install`, and the terminfo directories above.
7. It runs `./configure --enable-static` and `make` of tmux.
8. It strips `tmux`, checks that it is static and that it reports
   `tmux 3.8`, and writes the archive. It moves the terminfo directories
   of the container away, and attaches a client with
   `TERM=xterm-256color` from a pane: the client uses the fallback in the
   library, as on a host with no terminfo database.
9. It reads the map that GNU ld writes for the link of `tmux`
   (`scripts/link-inputs.py`), and writes `linked.txt`.

`scripts/pkg.py env` gives no signature and no signer of a `[[dep]]`:
`build.sh` reads them from `pkg.toml` with `tomllib`.

`check.sh` runs on the runner after the build: the member of the archive,
`check-static.sh` of podcrates, `-V`, a server on a socket in a temporary
directory with a pane that runs a command, a client with
`TERM=xterm-256color` that attaches from a second session, `kill-server`,
`-V` in a `scratch` container with no network (`docker import` of the
archive; the step is skipped with a message when there is no `docker`
command), and `scripts/pkg.py linked` on `linked.txt`.

## Licence

tmux is ISC (`COPYING` of the source); some files of `compat/` are BSD.
libevent is BSD-3-Clause (`LICENSE` of its source). ncurses is
X11-distribute-modifications-variant, an MIT-style licence (`COPYING` of
its source). None asks for the source of a static link; the tarball of
each is an asset all the same. The binary also links musl (MIT) and the
runtime of GCC (`libgcc.a`, `libgcc_eh.a`, `crtbeginS.o`, `crtendS.o`):
the GCC Runtime Library Exception 3.1 allows their static link with no
condition on the source (`[[exception]]` of `pkg.toml`).

The recipe is of this repository (0BSD).
