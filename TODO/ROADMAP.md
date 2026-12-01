# Roadmap

The milestones of `static-pkgs`, in order. Open work is recorded in
`TODO/`.

## M0: Multi-package pipeline generalization

Remove single-package `qemu` hardcodes from `scripts/pkg.py` and
`.github/workflows/release.yml`, and extract the shared GNU `ld -Map` to
`linked.txt` writer from `pkgs/qemu/build.sh` (`T-001`).

## M1: Sigstore bundle, release index, and ghcr.io publication

Transition release attestation from `NAME-RELEASE.attestation.jsonl` to
`SHA256SUMS.sigstore.json` (owner ruling 2026-12-01), emit
`release-index.json` (`release-index.v1`), and publish package archives
to `ghcr.io/podutils/static-pkgs` (`T-002`, `T-003`).

## M2: Static musl devbox tool recipes

Add digest-pinned static musl recipes (`x86_64` and `aarch64`) for
`tmux`, `ripgrep`, `fd`, `jq`, `git` (with static TLS
`git-remote-https`), `age`, `busybox`, `socat`, and `bubblewrap`
(`T-004`).

## M3: Verification and consumer rollout

Validate all recipes via `release.yml` dry runs, `check-static.sh`,
copyleft `linked.txt` audits, and `scratch` container `--version` checks,
then publish releases and announce pins to `podcrates`, `podinit`, and
`pods` via COORD.
