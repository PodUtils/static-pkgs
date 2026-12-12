"""Check the upstream archive against the Git tag before a pin change."""

import hashlib
import os
import re
import subprocess
import tarfile
from pathlib import Path


def entries(tar, prefix):
    """Compare names, file bytes, executable bits and link targets."""
    result = {}
    for member in tar:
        parts = member.name.split("/")
        if parts[0] != prefix or any(s in ("", ".", "..", ".git") for s in parts):
            raise ValueError(f"unexpected path {member.name!r}")
        if member.isdir():
            continue
        name = "/".join(parts[1:])
        if name in result:
            raise ValueError(f"duplicate file {member.name!r}")
        if member.issym():
            value = ("link", member.linkname)
        elif member.isfile():
            with tar.extractfile(member) as f:
                value = ("file", bool(member.mode & 0o111), hashlib.file_digest(f, "sha256").digest())
        else:
            raise ValueError(f"unexpected type of {member.name!r}")
        result[name] = value
    if not result:
        raise ValueError("empty archive")
    return result


def verify_archive(work: Path, repo: str, tag: str, commit: str, tarball: Path) -> None:
    """Fetch the tag again. Do not check out or run upstream code."""
    git = work / "git"
    git.mkdir()
    env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_") and k not in ("GH_TOKEN", "GITHUB_TOKEN")}

    def run(*args, stdout=subprocess.PIPE):
        return subprocess.run(["git", *args], cwd=git, env=env, check=True, stdout=stdout).stdout

    run("init", "--bare", "-q")
    run("fetch", "--quiet", "--no-tags", "--depth=1", repo, f"refs/tags/{tag}")
    got = run("rev-parse", "--verify", "FETCH_HEAD^{commit}").decode().strip()
    if got != commit:
        raise ValueError(f"{tag} moved from {commit} to {got}")
    source = work / "commit.tar"
    with source.open("wb") as f:
        run("archive", "--prefix=source/", commit, stdout=f)
    with tarfile.open(source) as tar:
        expected = entries(tar, "source")
    with tarfile.open(tarball, "r:gz") as tar:
        actual = entries(tar, f"tailscale-{tag[1:]}")
    if expected != actual:
        mismatch = min(k for k in expected.keys() | actual.keys() if expected.get(k) != actual.get(k))
        raise ValueError(f"{mismatch!r} differs from commit {commit}")


def queue(manifest: Path, pkg: dict) -> list[Path]:
    """Return the queue in manifest order. Reject omitted or repeated patches."""
    root = manifest.resolve().parent
    names = pkg.get("patches")
    actual = {p.relative_to(root).as_posix() for p in (root / "patches").glob("*.patch")}
    if not names or not isinstance(names, list) or set(names) != actual or len(names) != len(actual):
        raise ValueError("list each patch once in pkg.toml")
    paths = [root / n for n in names]
    for p in paths:
        if not p.is_file() or p.resolve() != p:
            raise ValueError(f"invalid patch path {p}")
    return paths


def ids(patches: list[Path]) -> list[str]:
    """One test is necessary for each P number, including a split patch."""
    groups = {}
    for p in patches:
        number = re.search(r"-p([1-9][0-9]*)", p.name)
        if not number:
            raise ValueError(f"{p.name} has no P number")
        text = p.read_text(encoding="utf-8")
        if not re.search("^diff --git ", text, re.M):
            raise ValueError(f"{p.name} has no Git diff")
        groups.setdefault(number[1], []).append(text)
    for number, parts in groups.items():
        pattern = rf"^\+func TestRelayPatchP{number}[^0-9]"
        if not any(re.search(pattern, p, re.M) for p in parts):
            raise ValueError(f"P{number} adds no test")
    return list(groups)
