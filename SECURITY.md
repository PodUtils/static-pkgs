# Security

## Report a vulnerability

Do not open a public issue for a vulnerability. Use the private report of
GitHub: open <https://github.com/PodUtils/static-pkgs/security/advisories/new>
and write these items:

* the component and its version (or the commit);
* the steps that show the fault;
* what an attacker can do, and what the attacker must have first.

The maintainer replies in the report. A fix comes in a new release, and
the report becomes a public advisory after the release.

## Supported versions

Only the latest release and `main` get fixes.

## Build inputs and provenance

* Every package recipe in `pkgs/` pins its build container by digest, its
  upstream source by commit or SHA-256, and its upstream signing key when
  upstream signs releases (`scripts/pkg.py check`).
* Every binary in a release is statically linked (`check-static.sh` of
  `PodUtils/podcrates`).
* Every copyleft input of a static link carries its exact source archive
  in the release (`scripts/pkg.py linked`).
