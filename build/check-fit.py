#!/usr/bin/env python3
"""Validate the V11 FIT layout, image data and both padded copies offline."""
import hashlib
import sys
from pathlib import Path
from subprocess import check_output


def require(ok, name):
    if not ok:
        raise SystemExit("FIT check failed: " + name)


def get(path, prop, fmt="s"):
    return check_output(["fdtget", "-t", fmt, "uboot.itb", path, prop], text=True).strip()


fit = Path("uboot.itb").read_bytes()
require(4096 < len(fit) <= 2 * 1024**2, "slot size")
require(get("/configurations", "default") == "conf", "default")
conf = "/configurations/conf"
for key, expected in (("description", "rk3528-evb"), ("firmware", "atf-1"),
                      ("fdt", "fdt"), ("loadables", "uboot atf-2 atf-3 optee")):
    require(get(conf, key) == expected, key)
payload = {}
end = 4096
for name, addr in (("uboot", 0x200000), ("atf-1", 0x80000), ("atf-2", 0xfe48d000),
                   ("atf-3", 0xfe490000), ("optee", 0x8400000), ("fdt", None)):
    node = "/images/" + name
    if addr is not None:
        require(get(node, "load", "x") == f"{addr:x}", name + " load")
    start = int(get(node, "data-position", "u"))
    size = int(get(node, "data-size", "u"))
    require(start >= end and size > 0 and start + size <= len(fit), name + " bounds")
    end = start + size
    payload[name] = fit[start:end]
    require(get(node + "/hash", "algo") == "sha256", name + " algorithm")
    digest = bytes.fromhex("".join(x.zfill(2) for x in get(node + "/hash", "value", "bx").split()))
    require(hashlib.sha256(payload[name]).digest() == digest, name + " hash")
require(payload["fdt"] == Path("u-boot.dtb").read_bytes(), "U-Boot DTB")
require(Path("u-boot.bin").read_bytes().startswith(payload["uboot"] + payload["fdt"]), "U-Boot binary")
expected = fit.ljust(2 * 1024**2, b"\0") * 2
img = Path("uboot.img")
if sys.argv[1:] == ["--pack"]:
    with img.open("xb") as stream:
        stream.write(expected)
require(img.read_bytes() == expected, "two 2 MiB slots")
print("RK3528 FIT OK (6 components, 2 copies)")
