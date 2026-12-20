#!/usr/bin/env python3
"""Self-contained automated test suite for POSIX awk patchers and shell scripts."""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MOD = os.path.join(ROOT, "module")
COMMON = os.path.join(MOD, "common")

ALL_PKGS = [
    "com.miHoYo.Yuanshen",
    "com.miHoYo.GenshinImpact",
    "com.miHoYo.ys.bilibili",
    "com.miHoYo.ys.mi",
]

SAMPLE_GRAPHIC_STOCK = """{
    "version": 2025082201,
    "feature": {
        "colorx": {
            "cx_package_name": "com.oneplus.colorx",
            "default_vulkan_list": [
                "com.miHoYo.GenshinImpact",
                "com.activision.callofduty.shooter"
            ],
            "edr3_white_list": [
                "com.miHoYo.GenshinImpact",
                "com.tencent.ig"
            ],
            "edr3_white_list_v2": [
                {
                    "pkg": "com.miHoYo.GenshinImpact",
                    "graphic_api": "gles"
                },
                {
                    "pkg": "com.miHoYo.GenshinImpact",
                    "graphic_api": "vulkan"
                }
            ],
            "osr_1_0_white_list": [
                {
                    "pkg": "com.tencent.ig"
                }
            ],
            "rus_file": {
                "sys_coolex_gamedata_yuanshen_hdr": [
                    "com.miHoYo.GenshinImpact"
                ],
                "sys_coolex_gamedata_common_vulkan_hdr": [
                    "com.miHoYo.GenshinImpact",
                    "com.activision.callofduty.shooter"
                ]
            }
        }
    }
}
"""

SAMPLE_GMAN_STOCK = """{
\t"version": 2024090501,
\t"feature": {
\t\t"colorx": {
\t\t\t"edr3_white_list": [
\t\t\t\t"com.miHoYo.Yuanshen"
\t\t\t]
\t\t},
\t\t"frameQuality": {
\t\t\t"version": "2024081501",
\t\t\t"deviceId": "dodge-export",
\t\t\t"frameQualityConfig": {
\t\t\t\t"com.miHoYo.Yuanshen": {
\t\t\t\t\t"frameFirst": {
\t\t\t\t\t\t"high": {
\t\t\t\t\t\t\t"49": {
\t\t\t\t\t\t\t\t"60": {
\t\t\t\t\t\t\t\t\t"frameInsert": 9,
\t\t\t\t\t\t\t\t\t"superResolution": "OFF"
\t\t\t\t\t\t\t\t}
\t\t\t\t\t\t\t}
\t\t\t\t\t\t}
\t\t\t\t\t}
\t\t\t\t}
\t\t\t},
\t\t\t"resv1": "",
\t\t\t"resv2": "",
\t\t\t"resv3": ""
\t\t}
\t}
}
"""

SAMPLE_XML_STOCK = """<oplus-config>
    <oplus-feature name="oplus.software.display.game.ofrc_enable"/>
    <oplus-feature name="oplus.software.display.game.osr_enable"/>
    <oplus-feature name="oplus.software.display.game.support_vulkan"/>
</oplus-config>
"""


def is_windows() -> bool:
    return os.name == "nt"


def to_posix_path(path: str) -> str:
    if not is_windows():
        return path
    drive = path[0].lower()
    rest = path[2:].replace("\\", "/")
    return f"/mnt/{drive}{rest}"


def run_shell(cmd: str):
    if is_windows():
        res = subprocess.run(["bash", "-c", cmd], capture_output=True)
    else:
        res = subprocess.run(["sh", "-c", cmd], capture_output=True)
    return res.returncode, res.stdout.decode("utf-8"), res.stderr.decode("utf-8", errors="replace")


def run_awk(engine: str, awk_file: str, input_text: str):
    with tempfile.NamedTemporaryFile("w", encoding="utf-8", newline="\n", delete=False, suffix=".tmp") as tf:
        tf.write(input_text)
        tmp_path = tf.name
    try:
        cmd = f"{engine} -f '{to_posix_path(awk_file)}' '{to_posix_path(tmp_path)}'"
        return run_shell(cmd)
    finally:
        os.remove(tmp_path)


def verify_graphic(obj: dict, label: str):
    assert obj["version"] == 2099010101, f"{label}: version mismatch"
    cx = obj["feature"]["colorx"]
    for arr_key in ("default_vulkan_list", "edr3_white_list"):
        for p in ALL_PKGS:
            assert p in cx[arr_key], f"{label}: missing {p} in {arr_key}"
        assert len(cx[arr_key]) == len(set(cx[arr_key])), f"{label}: duplicates in {arr_key}"
    for arr_key in ("edr3_white_list_v2", "ofrc_2_0_white_list", "osr_2_0_white_list"):
        pairs = [(e["pkg"], e.get("graphic_api")) for e in cx[arr_key]]
        assert len(pairs) == len(set(pairs)), f"{label}: duplicates in {arr_key}: {pairs}"
        for p in ALL_PKGS:
            for api in ("vulkan", "gles"):
                assert (p, api) in pairs, f"{label}: missing {(p, api)} in {arr_key}"
        if arr_key == "osr_2_0_white_list":
            for e in cx[arr_key]:
                if e["pkg"] in ALL_PKGS:
                    assert e["extreme"] == 1200 and e["extreme_60"] == 1200 and e["extreme_X60"] == 1200
    rf = cx["rus_file"]
    for rk in ("sys_coolex_gamedata_yuanshen_hdr", "sys_coolex_gamedata_common_vulkan_hdr"):
        if rk in rf:
            for p in ALL_PKGS:
                assert p in rf[rk], f"{label}: missing {p} in rus_file.{rk}"
            assert len(rf[rk]) == len(set(rf[rk])), f"{label}: duplicates in rus_file.{rk}"


def detect_engines():
    engines = []
    for cand in ("mawk", "gawk --posix", "awk"):
        bin_name = cand.split()[0]
        rc, _, _ = run_shell(f"command -v {bin_name} >/dev/null 2>&1")
        if rc == 0:
            engines.append(cand)
            if cand == "awk":
                break
    return engines


def main():
    engines = detect_engines()
    if not engines:
        print("No POSIX awk found (install mawk/gawk or run under Linux/WSL).", file=sys.stderr)
        sys.exit(1)

    print("=== 1. POSIX sh -n syntax checks ===")
    for rel in [
        "customize.sh",
        "post-fs-data.sh",
        "service.sh",
        "action.sh",
        "uninstall.sh",
        os.path.join("META-INF", "com", "google", "android", "update-binary"),
    ]:
        p = os.path.join(MOD, rel)
        raw = open(p, "rb").read()
        assert b"\r\n" not in raw, f"CRLF detected in {rel}!"
        rc, _, err = run_shell(f"sh -n '{to_posix_path(p)}'")
        assert rc == 0, f"sh -n failed for {rel}: {err}"
        print(f"  PASS sh -n: {rel}")

    for f in os.listdir(COMMON):
        p = os.path.join(COMMON, f)
        assert b"\r\n" not in open(p, "rb").read(), f"CRLF detected in common/{f}!"

    synth_obj = json.loads(SAMPLE_GRAPHIC_STOCK)
    synth_obj["version"] = 2026050101
    synth_obj["feature"]["colorx"]["ofrc_2_0_white_list"] = [
        {"pkg": "com.miHoYo.hkrpg", "graphic_api": "vulkan"},
        {"pkg": "com.miHoYo.Yuanshen", "graphic_api": "vulkan"},
    ]
    synth_obj["feature"]["colorx"]["osr_2_0_white_list"] = []
    synth_graphic = json.dumps(synth_obj, indent=4, ensure_ascii=False) + "\n"
    synth_gman = SAMPLE_GMAN_STOCK.replace('"resv1": "",', '"resv1": "com.miHoYo.hkrpg",', 1)

    for eng in engines:
        print(f"\n=== Testing with {eng} ===")
        awk_g = os.path.join(COMMON, "patch_graphic_enhancement.awk")
        for label, src in [
            ("stock_fixture", SAMPLE_GRAPHIC_STOCK),
            ("existing_ofrc2_empty_osr2", synth_graphic),
        ]:
            rc, out, err = run_awk(eng, awk_g, src)
            assert rc == 0, f"{eng} graphic {label} rc={rc} err={err}"
            parsed = json.loads(out)
            verify_graphic(parsed, f"{eng}:{label}")
            if label == "existing_ofrc2_empty_osr2":
                assert any(e["pkg"] == "com.miHoYo.hkrpg" for e in parsed["feature"]["colorx"]["ofrc_2_0_white_list"])
            rc2, out2, _ = run_awk(eng, awk_g, out)
            assert rc2 == 0 and json.loads(out2) == parsed, f"{eng} graphic {label} not idempotent!"
            print(f"  PASS graphic ({label}) + idempotency")

        awk_m = os.path.join(COMMON, "patch_game_manager.awk")
        for label, src, expect_hkrpg in [
            ("stock_fixture", SAMPLE_GMAN_STOCK, False),
            ("nonempty_resv1", synth_gman, True),
        ]:
            rc, out, err = run_awk(eng, awk_m, src)
            assert rc == 0, f"{eng} gman {label} rc={rc} err={err}"
            parsed = json.loads(out)
            assert parsed["version"] == 2099010101
            fq = parsed["feature"]["frameQuality"]
            assert fq["version"] == "2099010101"
            assert "com.miHoYo.Yuanshen" in fq["resv1"]
            assert "com.miHoYo.GenshinImpact" in fq["resv1"]
            if expect_hkrpg:
                assert "com.miHoYo.hkrpg" in fq["resv1"]
            rc2, out2, _ = run_awk(eng, awk_m, out)
            assert rc2 == 0 and out2 == out, f"{eng} gman {label} not idempotent!"
            print(f"  PASS game_manager ({label}) + idempotency")

        awk_x = os.path.join(COMMON, "patch_gameeco_features.awk")
        rc, out, err = run_awk(eng, awk_x, SAMPLE_XML_STOCK)
        assert rc == 0, f"{eng} xml rc={rc} err={err}"
        root = ET.fromstring(out)
        names = [el.attrib.get("name") for el in root.findall("oplus-feature")]
        assert names.count("oplus.software.display.game.otsr_enable") == 1
        rc2, out2, _ = run_awk(eng, awk_x, out)
        assert rc2 == 0 and out2 == out, f"{eng} xml not idempotent!"
        print("  PASS gameeco_features + idempotency")

    print("\nALL TESTS PASSED!")


if __name__ == "__main__":
    main()
