#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Fetch and install the official NatPierce (皎月连) core for this plugin.

Usage:
    python scripts/fetch_core.py                 # verify local files; download if stale/missing
    python scripts/fetch_core.py --version 1.06  # replace binary with a specific version
    python scripts/fetch_core.py --verify-only   # only verify local files, never download

The version in natpierce/CORE_VERSION is the single source of truth. Every
successful install synchronizes it into config.json.js, install.sh, the Web UI
and README.md, and writes natpierce/bin/SHA256SUMS for traceability.

Upstream version source (official):
    https://github.com/natpierce/update_resources
"""

import argparse
import base64
import hashlib
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tarfile
import tempfile
import urllib.request

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CORE_VERSION_FILE = os.path.join(REPO_ROOT, "natpierce", "CORE_VERSION")
BIN_DIR = os.path.join(REPO_ROOT, "natpierce", "bin")
MANIFEST_FILE = os.path.join(BIN_DIR, "SHA256SUMS")
ICON_PATH = os.path.join(REPO_ROOT, "natpierce", "res", "icon-natpierce.png")
# 图标以 base64 内嵌，避免仓库保存二进制文件；打包时自动写出。
ICON_B64 = (
    "iVBORw0KGgoAAAANSUhEUgAAAIAAAACACAYAAADDPmHLAAAFj0lEQVR42u3dWXcVRRQF4P4BKo5kvPoqzjPOMyoQCAQCSchEBkhAUWRGRFQEBxQnRMV5noc/4M/yddv0XWCicLu6e5+qrqpz1vrecsmp2ht4SbqTREdHR0dHR0cnwrng6qXQWwgy2GVg01uta9iLlsMVvX1Hc+GiHtSNpiId+jXpRXtC06IGvwK+0vTKhn7tSoRGUzUJ/rpehE5TPm/4qxALTXvOXHT9asQq8uD7oJriC/+G9OBqnkiCXwPVWrjh37gWykyA4fdDFRNO+DetgyrH+/AX3LweqhqPwx+A4vAv/FsGobg0fFX/Eiy4dQhKVo3D3wDX8Pdf/1OHvdhqF/7Ftw3DhXMFfoarnWypUfgjsK1V8M3wR6LgPvzbR2FTXvBZ+JZ3cs1xAcZgg1nwY1FyF/4d6QLCTILPwrewS53ZD3/xOKQZh29hFx9YLcAlizdCimnwZ0ju4hN74d85ASmFwxfcxUeWCjAJCcXDn1T/IR/+XVOQUDh8oT1CIBj+NCQUDb9ZgGnVgkwB7t4EtlLhC+wRGg1fcUtw6T2bwVQm/NPYe4SMW4B7Z8BUugDkPUJGDH8WTOXDn1UFcQpw3xawlA0/KwBxj1gQwt8KpvLhb1UlVSvA/U+CpdLffuIesalUgMvSP4ClSgGYe8SmfPgPPAWWSuET94hVyQJsA0u1AmxTFZUrwINPg6FK+FkBSHvErHj4Dz0DlsoFIO4Ss4IF2A6GquE3C7BdERQqwOUPPwsGRgFYu8SuYAF2gIFTgB2KoFgBHkk/REApAGmX2BUIfycYOOHvVERmBXh0FxgYBchKQNpH7TItwG4w8AqwW5GYFWDJHjDQCkDaR+0xK8AVS/aCgVUA1j5qr2EBHtsHBloBSPuofYYFeDz9YgJaAUj7KOMC7AcDrwD7FYlZAZ54DlWxws8KQNhHNRkW4AAYuCU4oAhyw1+49HmwMAvA3Ct2BiU4CAZuAQ4qAqP/AhYuewEMzAJkJSDtFTPDAhwCA78Ah1RFZgVYnn4xAbsAWQlIu8XKrAA9L4JBpACk3WJlVIC2npfAIFEA1m6xMivAipfBIlIC4n6xMSzAYbBIFKBZgsOqBLMCrHwFLGIFIO4YE8MCHAGLVAGaJTiiCjL+wdC23vQDJKIlIO4ZukI/Ft7WexQskgVoluCoMlCoAO2rXgWTZAHYu4aqYAFeA5P0vwLsfUNUrACrXwebeAkEdg5J4V8Rb+97A0zSBThbBPLeISj1gIj2vmNgs1eCY2qOcgVY8ybYbBUgK4HA/r4q/aCojvTDbDZLcJrEGXxS6TFxHWvfggTrJRA6hw8qFuA4JNguwPwyHLfG1fedq/LjYjv634YElyXIAhE617nOJvm9WqE8LLqj/x1IcV2CfwOSO4vk/eWhPTK+Y927kFKXErQsSMk9Je8tD/WFEZ3r34MkH0pQlPSd5fGqAKGVwHX49AJkJRh4H9KCCN/CPeUReW1c58AJ2OB3+CdqQezlkZ2DH8AWr4K3eC95xF8f2zl4Erb4Ef7J2rDy8ujOoQ9hWy2Dd3APeay9Qr5r6CO4UIfgXZ09T2JzujZ8DJecBO/4zHkS29M1nH5jx6wEX4Nz5klcTdfwKdQJJ/BTXklcTtfIJ/BJFrBnO+dJXE/XyKdQbiR1me7Rz6DsSuo23aOfQ9mR1HW6x76AkpXUfTSkiMM/W4LxL6G4Et+me/wrKI7E12ls/BqqmsT3aUx8A1VOEso0Jr6FKiYJbRqT30GZSUKdxuT3UK0lMUxjKj2smieJbRpTP0A1JTHPldM/IlaJztwi/IRYaNrnK8GmnxE6TdmkCJt/QWg01dJl+BW+0vSYRZhJL9UTmpbwXDXzG+pGU3FVhtnf4Yrefm1L8QfY9FZDLMqWPzVYHR0dHZ0Y5x/8sCprLtwZtgAAAABJRU5ErkJggg=="
)

UPDATE_INFO_URLS = [
    "https://raw.githubusercontent.com/natpierce/update_resources/refs/heads/main/update_info.json",
    "https://gitee.com/natpierce/update_resources/raw/main/update_info.json",
]
# 官网直链优先：国内速度稳定，且官方下载页就是指向这里。
OFFICIAL_DOWNLOAD = "https://download.natpierce.cn/linux/natpierce-{arch}-v{version}.tar.gz"

ELF_MACHINE = {"aarch64": 183, "arm64": 183, "amd64": 62, "x86_64": 62, "arm32": 40, "arm": 40}


def log(msg):
    print("[fetch_core] " + msg)


def fail(msg):
    raise SystemExit("[fetch_core] ERROR: " + msg)


def read_core_version():
    with open(CORE_VERSION_FILE, "r", encoding="utf-8") as f:
        return f.read().strip()


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def download(url, dest):
    """Download a URL. Falls back to PowerShell on Windows when urllib is blocked."""
    req = urllib.request.Request(url, headers={"User-Agent": "natpierce-koolcenter-build"})
    try:
        with urllib.request.urlopen(req, timeout=30) as resp, open(dest, "wb") as out:
            shutil.copyfileobj(resp, out)
        return
    except Exception as exc:
        if sys.platform != "win32":
            raise
        log("urllib download failed (%s), retrying with PowerShell" % exc)

    ps = (
        "$ProgressPreference='SilentlyContinue'; "
        "Invoke-WebRequest -Uri '{url}' -OutFile '{dest}' "
        "-UseBasicParsing -TimeoutSec 600"
    ).format(url=url, dest=dest.replace("'", "''"))
    subprocess.run(["powershell.exe", "-NoProfile", "-NonInteractive", "-Command", ps], check=True)


def load_update_info():
    """Return (info_dict, source_url) from the first reachable official source."""
    last_error = None
    with tempfile.TemporaryDirectory() as tmp:
        for url in UPDATE_INFO_URLS:
            path = os.path.join(tmp, "update_info.json")
            try:
                download(url, path)
                with open(path, "r", encoding="utf-8") as f:
                    info = json.load(f)
                if "latestVersionName" in info:
                    return info, url
            except Exception as exc:  # noqa: BLE001 - try next mirror
                last_error = exc
                log("source unavailable: %s (%s)" % (url, exc))
    fail("cannot read official update_info.json: %s" % last_error)


def normalize_version(version):
    version = str(version).strip().lstrip("vV")
    if not version:
        fail("empty version")
    return version


def version_tuple(version):
    parts = re.split(r"[.\-]", normalize_version(version))
    out = []
    for p in parts:
        out.append(int(p) if p.isdigit() else p)
    return tuple(out)


def resolve_asset(version, arch, info=None):
    """Return (download_url, resolved_version)."""
    if info is None:
        info, _ = load_update_info()

    latest = normalize_version(info.get("latestVersionName", ""))
    if not version:
        version = latest
    version = normalize_version(version)

    # 首选官网直链；若官网不可用，再回退到 update_info.json 中的 GitHub / Gitee 地址。
    official = OFFICIAL_DOWNLOAD.format(arch=arch, version=version)
    endpoints = info.get("endpoints") or {}
    fallbacks = []
    for platform in ("github", "gitee"):
        entry = endpoints.get(platform, {}).get("linux", {}).get(arch)
        if entry:
            fallbacks.append(re.sub(r"-v[\w.\-]+\.tar\.gz$", "-v%s.tar.gz" % version, entry))
    return [official] + fallbacks, version


def check_elf(path, arch):
    expected = ELF_MACHINE.get(arch)
    if expected is None:
        return
    with open(path, "rb") as f:
        header = f.read(64)
    if len(header) < 20 or header[:4] != b"\x7fELF":
        fail("%s is not an ELF binary" % path)
    machine = struct.unpack_from("<H", header, 18)[0]
    if machine != expected:
        fail("%s has ELF machine %d, expected %d for %s" % (path, machine, expected, arch))


def sync_version_files(version):
    replacements = [
        (
            os.path.join(REPO_ROOT, "natpierce", "config.json.js"),
            [(r'("core_version"\s*:\s*")[^\"]+(")', r"\g<1>" + version + r"\g<2>")],
        ),
        (
            os.path.join(REPO_ROOT, "natpierce", "install.sh"),
            [(r'(CORE_VERSION=")[^"]+(")', r"\g<1>" + version + r"\g<2>")],
        ),
        (
            os.path.join(REPO_ROOT, "natpierce", "webs", "Module_natpierce.asp"),
            [
                (
                    r'(dbus\["natpierce_core_version"\]\s*\|\|\s*dbus\["natpierce_version"\]\s*\|\|\s*")[^\"]+(")',
                    r"\g<1>" + version + r"\g<2>",
                ),
                (
                    r'(<span id="natpierce_core_ver"[^>]*>\(Core v)[^<]*(\)<)',
                    r"\g<1>" + version + r"\g<2>",
                ),
            ],
        ),
        (
            os.path.join(REPO_ROOT, "README.md"),
            [
                (
                    r"(\| 内置程序 \| 皎月连官方发布版 v)[^\s|（`]+",
                    r"\g<1>" + version,
                )
            ],
        ),
    ]

    for path, rules in replacements:
        if not os.path.isfile(path):
            continue
        with open(path, "r", encoding="utf-8") as f:
            text = f.read()
        original = text
        for pattern, repl in rules:
            text = re.sub(pattern, repl, text)
        if text != original:
            with open(path, "w", encoding="utf-8", newline="\n") as f:
                f.write(text)
            log("updated " + os.path.relpath(path, REPO_ROOT))

    with open(CORE_VERSION_FILE, "w", encoding="utf-8", newline="\n") as f:
        f.write(version + "\n")


def write_manifest():
    binary = os.path.join(BIN_DIR, "natpierce")
    with open(MANIFEST_FILE, "w", encoding="utf-8", newline="\n") as f:
        f.write("%s  natpierce\n" % sha256(binary))
    log("wrote " + os.path.relpath(MANIFEST_FILE, REPO_ROOT))


def ensure_icon():
    """Write the embedded PNG icon at build time (keeps git text-only)."""
    if os.path.isfile(ICON_PATH) and os.path.getsize(ICON_PATH) > 0:
        return
    os.makedirs(os.path.dirname(ICON_PATH), exist_ok=True)
    with open(ICON_PATH, "wb") as f:
        f.write(base64.b64decode(ICON_B64))
    log("generated plugin icon")


def verify_local(verbose=True):
    if not os.path.isfile(MANIFEST_FILE) or not os.path.isfile(os.path.join(BIN_DIR, "natpierce")):
        if verbose:
            log("no local checksum manifest or binary found")
        return False
    with open(MANIFEST_FILE, "r", encoding="utf-8") as f:
        lines = [line.strip() for line in f if line.strip()]
    if len(lines) != 1:
        return False
    parts = lines[0].split(None, 1)
    if len(parts) != 2 or parts[1] != "natpierce":
        return False
    if sha256(os.path.join(BIN_DIR, "natpierce")) != parts[0]:
        if verbose:
            log("checksum mismatch: natpierce")
        return False
    try:
        check_elf(os.path.join(BIN_DIR, "natpierce"), "arm64")
    except SystemExit:
        return False
    if verbose:
        log("local binary verified")
    return True


def install_release(version, arch):
    info, source = load_update_info()
    urls, version = resolve_asset(version, arch, info)
    log("official source: %s" % source)

    with tempfile.TemporaryDirectory() as tmp:
        archive = os.path.join(tmp, "natpierce.tar.gz")
        last_error = None
        for url in urls:
            try:
                log("downloading natpierce v%s from %s" % (version, url))
                download(url, archive)
                if os.path.getsize(archive) >= 1024:
                    break
                raise RuntimeError("downloaded archive is too small")
            except Exception as exc:  # noqa: BLE001 - try next mirror
                last_error = exc
                log("download failed: %s" % exc)
        else:
            fail("all download mirrors failed: %s" % last_error)

        extracted = None
        with tarfile.open(archive, "r:gz") as tf:
            for member in tf.getmembers():
                if os.path.basename(member.name) == "natpierce" and member.isfile():
                    extracted = tf.extractfile(member).read()
                    break
        if extracted is None:
            fail("archive does not contain a 'natpierce' binary")

        os.makedirs(BIN_DIR, exist_ok=True)
        dest = os.path.join(BIN_DIR, "natpierce")
        with open(dest, "wb") as f:
            f.write(extracted)
        os.chmod(dest, 0o755)
        check_elf(dest, arch)

    sync_version_files(version)
    write_manifest()
    log("installed official NatPierce v%s (%s) into natpierce/bin" % (version, arch))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--version", help="specific client version, e.g. 1.06 (default: official latest)")
    parser.add_argument("--arch", default="arm64", help="release architecture (default: arm64)")
    parser.add_argument("--verify-only", action="store_true", help="only verify local files")
    args = parser.parse_args()

    if args.verify_only:
        if not verify_local():
            fail("local binary failed verification")
        return

    ensure_icon()
    if args.version:
        install_release(args.version, args.arch)
        return

    version = read_core_version()
    if verify_local(verbose=False):
        log("already up to date: NatPierce v%s (%s)" % (version, args.arch))
        return
    log("local binary missing or stale, fetching official NatPierce v%s" % version)
    install_release(version, args.arch)


if __name__ == "__main__":
    main()
