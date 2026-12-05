# The release workflow

`.github/workflows/release.yml` builds a package of `pkgs/` and publishes
it. Its jobs:

```text
Build a package of pkgs/ and publish it as the GitHub release NAME-RELEASE
(README.md, "Releases"). The inputs: the package, the release (the
version of pkgs/NAME/pkg.toml, or VERSION.N for a rebuild), dry_run, and
assets_run (only for the run on the tag, which the run on main starts).

The run on main:
* plan: checks the inputs and pkg.toml, and that the tag is new; gives
  the matrix of the hosts of the package.
* build: one job for each host: scripts/build.sh in the pinned container,
  then pkgs/NAME/<build.check> with scripts/check-static.sh of podcrates
  (no PT_INTERP, no DT_NEEDED) at a tag, checked by its SHA-256.
* assemble: scripts/assemble.sh: the assets of each host, the source
  (the same bytes on each host), SHA256SUMS and the notes.
* image: the FROM scratch image of each host (scripts/image.sh), built to
  files and compared with the archives. Nothing is pushed.
* tag (not in a dry run): the tag NAME-RELEASE at this commit, and the
  run of this workflow on the tag, with assets_run = this run.

The run on the tag (no build):
* publish: the assets of the run assets_run (the run on main of the same
  commit), checked against SHA256SUMS; the keyless cosign signature of
  SHA256SUMS (SHA256SUMS.sigstore.json, identity: this workflow at the
  tag); the release with each asset.
* push: the image index ghcr.io/podutils/static-pkgs:NAME-RELEASE, each
  platform pulled by digest and compared with the archives, its
  provenance in the registry, and its digests in the body of the release.

With the package all (a dry run only), the job all starts one dry run of
this workflow for each package of pkgs/, and this run builds nothing.

Each action is pinned by its commit. Only all, tag, publish and push may
write. The inputs go to the shell through env, never into the script text.
```

The build job restores the shared build cache of its host (`actions/cache`,
the key `build-cache-ARCH-`), mounts it at `/cache` (`STATIC_PKGS_CACHE`,
`scripts/prelude.sh`), and saves it after the build. The cache holds the
objects of ccache, the downloads (`/cache/src`), and the prefixes of the
`[[dep]]` libraries (`/cache/deps`, `dep_hit` of `scripts/pkglib2.sh`).
