#!/usr/bin/env python3
"""Check source icons, design token contrast and packaged macOS icon metadata."""
import argparse
import json
import pathlib
import plistlib
import re
import struct
import zlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
ASSETS = ROOT / "StreamHub" / "Assets.xcassets"
BRAND = ROOT / "docs" / "brand"
REQUIRED_SLOTS = {(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2),
                  (256, 1), (256, 2), (512, 1), (512, 2)}

def require(condition, message):
    if not condition:
        raise SystemExit(message)

def inspect_png(path, size):
    raw = path.read_bytes()
    require(raw[:8] == b"\x89PNG\r\n\x1a\n", f"{path.name}: invalid PNG")
    offset, data, header, ended = 8, bytearray(), None, False
    while offset + 12 <= len(raw):
        length = struct.unpack_from(">I", raw, offset)[0]
        end = offset + 12 + length
        require(end <= len(raw), f"{path.name}: truncated chunk")
        kind = raw[offset+4:offset+8]
        payload = raw[offset+8:end-4]
        crc = struct.unpack_from(">I", raw, end-4)[0]
        require(zlib.crc32(kind + payload) == crc, f"{path.name}: bad CRC")
        if kind == b"IHDR":
            header = struct.unpack(">IIBBBBB", payload)
        elif kind == b"IDAT":
            data.extend(payload)
        elif kind == b"IEND":
            ended = True
            break
        offset = end
    require(ended and header == (size, size, 8, 6, 0, 0, 0), f"{path.name}: wrong RGBA dimensions")
    pixels = zlib.decompress(data)
    stride = size * 4 + 1
    require(len(pixels) == stride * size, f"{path.name}: invalid decompressed size")
    # The checked-in mark uses PNG Sub filter. Recover channels for pixel checks.
    colors = set()
    alphas = set()
    for y in range(size):
        row = bytearray(pixels[y*stride+1:(y+1)*stride])
        require(pixels[y*stride] == 1, f"{path.name}: unexpected row filter")
        for i in range(4, len(row)):
            row[i] = (row[i] + row[i-4]) & 255
        for i in range(0, len(row), 4):
            alphas.add(row[i+3])
            if row[i+3] == 255:
                colors.add(tuple(row[i:i+3]))
    require(0 in alphas and 255 in alphas, f"{path.name}: missing transparent/opaque pixels")
    require((34,37,42) in colors and (244,243,239) in colors,
            f"{path.name}: missing brand colors")

def check_icons():
    folder = ASSETS / "AppIcon.appiconset"
    config = json.loads((folder / "Contents.json").read_text())
    slots = set()
    checked = set()
    for entry in config["images"]:
        require(entry["idiom"] == "mac", "unexpected app icon idiom")
        size = int(entry["size"].split("x")[0])
        scale = int(entry["scale"][0])
        slots.add((size, scale))
        n = size * scale
        name = entry.get("filename")
        require(name == f"Watchvane-{n}.png", f"missing or wrong icon filename for {size}@{scale}x")
        if n not in checked:
            inspect_png(folder / name, n)
            checked.add(n)
    require(slots == REQUIRED_SLOTS and len(config["images"]) == len(REQUIRED_SLOTS), "missing or duplicate macOS icon slots")
    print(f"Native icon: {len(slots)} slots, {len(checked)} valid PNG sizes")

def luminance(value):
    srgb = [int(value[i:i+2], 16) / 255 for i in (0,2,4)]
    linear = [v/12.92 if v <= 0.04045 else ((v+0.055)/1.055)**2.4 for v in srgb]
    return sum(v*w for v,w in zip(linear, (0.2126,0.7152,0.0722)))

def ratio(first, second):
    a, b = sorted((luminance(first), luminance(second)))
    return (b+0.05)/(a+0.05)

def check_colors():
    text = (BRAND / "tokens.css").read_text()
    schemes = []
    for key, value in re.findall(r"--wv-([\w-]+):\s*#([0-9A-Fa-f]{6})\s*;", text):
        if key == "bg":
            schemes.append({})
        schemes[-1][key] = value.upper()
    require(len(schemes) == 2, "expected light and dark palette")
    pairs = [(role, surface, 4.5) for role in ("text","muted","accent","error","success")
             for surface in ("bg","surface")]
    pairs += [(role, surface, 3.0) for role in ("border","focus") for surface in ("bg","surface")]
    pairs += [("on-accent","accent",4.5)]
    config = json.loads((ASSETS / "AccentColor.colorset" / "Contents.json").read_text())
    require(len(config["colors"]) == 2, "expected native light and dark accents")
    for index, (name, tokens) in enumerate(zip(("light","dark"), schemes)):
        ratios = []
        for first, second, minimum in pairs:
            actual = ratio(tokens[first], tokens[second])
            require(actual >= minimum, f"{name}: {first}/{second}: {actual:.2f} < {minimum}")
            ratios.append(actual)
        native = config["colors"][index]
        require(native.get("appearances", []) == ([] if index == 0 else [{"appearance":"luminosity","value":"dark"}]),
                f"{name}: native appearance mismatch")
        require(native["color"]["color-space"] == "srgb", "expected sRGB")
        components = native["color"]["components"]
        actual = "".join(f"{round(float(components[channel])*255):02X}" for channel in ("red","green","blue"))
        require(actual == tokens["accent"] and float(components["alpha"]) == 1, f"{name}: native/web accent mismatch")
        print(f"{name}: {len(pairs)} contrast pairs passed; minimum ratio {min(ratios):.2f}:1")

def check_package(app):
    contents = pathlib.Path(app) / "Contents"
    with (contents / "Info.plist").open("rb") as file:
        info = plistlib.load(file)
    require(info.get("CFBundleIdentifier") == "com.aniket.StreamHub", "bundle identity changed")
    require(info.get("CFBundleDisplayName") == "Watchvane", "wrong display name")
    resources = contents / "Resources"
    icon = info.get("CFBundleIconFile")
    if icon:
        file = resources / icon
        if not file.suffix:
            file = file.with_suffix(".icns")
        require(file.is_file() and file.read_bytes()[:4] == b"icns", "missing compiled native icon")
    else:
        require(info.get("CFBundleIconName") == "AppIcon" and (resources / "Assets.car").is_file(),
                "missing compiled app icon metadata")
    print("Packaged icon and preserved bundle identity verified")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--app")
    args = parser.parse_args()
    check_icons()
    check_colors()
    if args.app:
        check_package(args.app)
