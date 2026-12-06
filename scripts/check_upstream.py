#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Check whether the official NatPierce client has a newer release.

Usage:
    python scripts/check_upstream.py --current 1.06

Prints a JSON object with keys: current, version, update, url, source.
Designed for the GitHub Actions auto-update workflow.
"""

import argparse
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fetch_core  # noqa: E402

# Keep stdout pure JSON for GitHub Actions; route fetch logs to stderr.
fetch_core.log = lambda msg: print("[fetch_core] " + msg, file=sys.stderr)

if sys.platform == "win32":
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--current", help="current core version; defaults to natpierce/CORE_VERSION")
    parser.add_argument("--arch", default="arm64")
    args = parser.parse_args()

    current = fetch_core.normalize_version(args.current or fetch_core.read_core_version())
    info, source = fetch_core.load_update_info()
    latest = fetch_core.normalize_version(info.get("latestVersionName", ""))
    if not latest:
        raise SystemExit("[check_upstream] ERROR: no version in official update_info.json")

    urls, _ = fetch_core.resolve_asset(latest, args.arch, info)
    url = urls[0]
    update = fetch_core.version_tuple(latest) > fetch_core.version_tuple(current)

    print(json.dumps({
        "current": current,
        "version": latest,
        "update": update,
        "url": url,
        "source": source,
    }, ensure_ascii=False))


if __name__ == "__main__":
    main()
