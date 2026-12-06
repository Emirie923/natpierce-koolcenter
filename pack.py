#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""皎月连 KoolCenter 插件打包脚本：将 natpierce/ 打包为离线安装包。"""

import hashlib
import os
import re
import sys
import tarfile

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "scripts"))
import fetch_core  # noqa: E402

if sys.platform == "win32":
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except Exception:
        pass


def main():
    base_dir = "natpierce"
    tar_name = "natpierce.tar.gz"
    md5_name = "natpierce.tar.gz.md5"

    if not os.path.isdir(base_dir):
        print("[ERROR] 找不到目录 " + base_dir)
        return

    fetch_core.ensure_icon()
    core_version = fetch_core.read_core_version()
    if not fetch_core.verify_local(verbose=False):
        print("[ERROR] 二进制与 %s/bin/SHA256SUMS 不一致，请先运行:" % base_dir)
        print("       python scripts/fetch_core.py")
        return

    version_refs = {
        "config.json.js": r'"core_version"\s*:\s*"%s"' % re.escape(core_version),
        "install.sh": r'CORE_VERSION="%s"' % re.escape(core_version),
        "webs/Module_natpierce.asp": re.escape(core_version),
    }
    for rel_path, pattern in version_refs.items():
        path = os.path.join(base_dir, rel_path)
        if not os.path.isfile(path):
            print("[ERROR] 缺少文件: " + path)
            return
        with open(path, encoding="utf-8") as f:
            if not re.search(pattern, f.read()):
                print("[ERROR] %s 中的核心版本与 CORE_VERSION (%s) 不一致" % (rel_path, core_version))
                return

    print("========================================")
    print(" 正在打包皎月连 KoolCenter 插件 (Core v%s) ..." % core_version)
    print("========================================")

    text_extensions = ('.sh', '.js', '.asp', '.conf', '.txt')
    for root, dirs, files in os.walk(base_dir):
        for file in files:
            path = os.path.join(root, file)
            if file.endswith(text_extensions) or file.startswith('.'):
                try:
                    with open(path, 'rb') as f:
                        content = f.read()
                    if b'\r\n' in content:
                        with open(path, 'wb') as f:
                            f.write(content.replace(b'\r\n', b'\n'))
                        print("[OK] 转换换行符 (CRLF -> LF): " + path)
                except Exception as exc:
                    print("[WARN] 读取错误: %s: %s" % (path, exc))

    def filter_tarinfo(info):
        info.uid = 0
        info.gid = 0
        info.uname = "root"
        info.gname = "root"
        name = info.name.replace("\\", "/")
        info.name = name
        if info.isdir():
            info.mode = 0o755
        elif name.endswith(".sh") or name.endswith("/natpierce"):
            info.mode = 0o755
        else:
            info.mode = 0o644
        return info

    with tarfile.open(tar_name, "w:gz") as tar:
        tar.add(base_dir, arcname="natpierce", filter=filter_tarinfo)

    with open(tar_name, "rb") as f:
        md5_val = hashlib.md5(f.read()).hexdigest()

    with open(md5_name, "w", newline="\n") as f:
        f.write("%s  %s\n" % (md5_val, tar_name))

    print("========================================")
    print("[SUCCESS] 打包完成: " + tar_name)
    print("[INFO] 文件大小: %.2f MB" % (os.path.getsize(tar_name) / (1024 * 1024)))
    print("[INFO] MD5: " + md5_val)
    print("========================================")


if __name__ == "__main__":
    main()
