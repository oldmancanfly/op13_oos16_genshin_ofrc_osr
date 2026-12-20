#!/usr/bin/env python3
"""Build a reproducible, clean KernelSU / Magisk / APatch flashable zip."""
import hashlib
import os
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MOD_DIR = os.path.join(ROOT, "module")
DIST_DIR = os.path.join(ROOT, "dist")
ZIP_NAME = "op13_oos16_genshin_ofrc_osr_v2.0.zip"
ZIP_PATH = os.path.join(DIST_DIR, ZIP_NAME)

EXEC_FILES = {
    "customize.sh",
    "post-fs-data.sh",
    "service.sh",
    "action.sh",
    "uninstall.sh",
    "META-INF/com/google/android/update-binary",
}

def main():
    os.makedirs(DIST_DIR, exist_ok=True)
    entries = []
    for root, dirs, files in os.walk(MOD_DIR):
        dirs.sort()
        files.sort()
        for fname in files:
            abs_path = os.path.join(root, fname)
            rel_path = os.path.relpath(abs_path, MOD_DIR).replace("\\", "/")
            raw = open(abs_path, "rb").read()
            if b"\r\n" in raw:
                raw = raw.replace(b"\r\n", b"\n")
                open(abs_path, "wb").write(raw)
            entries.append((rel_path, raw))

    with zipfile.ZipFile(ZIP_PATH, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
        for rel_path, raw in entries:
            zi = zipfile.ZipInfo(rel_path, date_time=(2026, 1, 1, 0, 0, 0))
            zi.compress_type = zipfile.ZIP_DEFLATED
            mode = 0o755 if rel_path in EXEC_FILES else 0o644
            zi.external_attr = (0o100000 | mode) << 16
            zf.writestr(zi, raw)

    data = open(ZIP_PATH, "rb").read()
    sha256 = hashlib.sha256(data).hexdigest()
    print(f"Built: {ZIP_PATH}")
    print(f"Size:  {len(data)} bytes")
    print(f"SHA256: {sha256}")
    print("Contents:")
    with zipfile.ZipFile(ZIP_PATH, "r") as zf:
        for info in zf.infolist():
            perm = oct((info.external_attr >> 16) & 0o777)
            print(f"  {perm}  {info.file_size:6d}  {info.filename}")

if __name__ == "__main__":
    main()
