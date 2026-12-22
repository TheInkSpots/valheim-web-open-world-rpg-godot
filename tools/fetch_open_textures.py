#!/usr/bin/env python3
"""Download CC0 terrain textures (Poly Haven) and MIT water textures (mrdoob/three.js).

Outputs 13 seamless 512x512 PNGs into assets/textures/terrain/:
- grass_albedo.png, grass_normal.png
- forest_albedo.png, forest_normal.png
- path_albedo.png, path_normal.png
- snow_albedo.png, snow_normal.png
- rock_albedo.png, rock_normal.png
- ripple_normal_a.png, ripple_normal_b.png
- water_foam.png

Uses OpenGL (+Y) normal maps (`nor_gl`) strictly — never DirectX `nor_dx`.
Writes provenance metadata into assets/raw_imports/textures_manifest.json.
"""
import json
import math
import os
import struct
import subprocess
import urllib.request
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW_DIR = os.path.join(ROOT, "assets", "raw_imports", "textures")
OUT_DIR = os.path.join(ROOT, "assets", "textures", "terrain")
UA = "ValheimWebEditionAssetFetcher/1.0 (+https://github.com/valheim-web-open-world-rpg-godot)"

POLYHAVEN_TARGETS = {
    "grass": ["leafy_grass", "forest_grass", "grass_medium_01", "grass_path_2", "aerial_grass_rock"],
    "forest": ["forest_leaves_02", "forrest_ground_01", "forest_floor", "forest_leaves_03"],
    "path": ["brown_mud_02", "dirt_floor", "coast_sand_01", "dry_ground_rocks"],
    "snow": ["snow_02", "snow_01", "snow_field_aerial"],
    "rock": ["rock_face", "rock_wall_04", "rock_wall_08", "aerial_rocks_02"],
}

THREEJS_WATER = {
    "ripple_normal_a": "https://raw.githubusercontent.com/mrdoob/three.js/dev/examples/textures/waternormals.jpg",
    "ripple_normal_b": "https://raw.githubusercontent.com/mrdoob/three.js/dev/examples/textures/water/Water_1_M_Normal.jpg",
    "water_foam_src": "https://raw.githubusercontent.com/mrdoob/three.js/dev/examples/textures/water/Water_2_M_Normal.jpg",
}


def http_get(url):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=60) as resp:
        return resp.read()


def to_512_png(src_path, dst_path):
    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
    subprocess.run(
        ["sips", "-s", "format", "png", "-z", "512", "512", src_path, "--out", dst_path],
        check=True,
        stdout=subprocess.DEVNULL,
    )


def pick_polyhaven_file(files_json, map_key):
    entry = files_json.get(map_key, {})
    for res in ("1k", "2k"):
        res_d = entry.get(res, {})
        for fmt in ("png", "jpg"):
            if fmt in res_d and "url" in res_d[fmt]:
                return res_d[fmt]["url"], fmt
    return None, None


def find_existing_raw(prefix):
    for ext in ("png", "jpg", "jpeg"):
        p = os.path.join(RAW_DIR, f"{prefix}.{ext}")
        if os.path.exists(p) and os.path.getsize(p) > 0:
            return p
    return None


def fetch_polyhaven(manifest):
    print("[TEX] Ensuring Poly Haven CC0 terrain textures...")
    assets = None
    for slot, candidates in POLYHAVEN_TARGETS.items():
        alb_raw = find_existing_raw(f"{slot}_albedo_raw")
        nrm_raw = find_existing_raw(f"{slot}_normal_raw")
        chosen = candidates[0]
        if alb_raw and nrm_raw:
            print(f"[TEX] Reusing cached Poly Haven raw files for {slot} ({chosen})")
        else:
            if assets is None:
                assets = json.loads(http_get("https://api.polyhaven.com/assets?t=textures"))
            chosen = next((c for c in candidates if c in assets), None)
            if not chosen:
                raise RuntimeError(f"Could not find Poly Haven texture for '{slot}'")
            print(f"[TEX] Downloading Poly Haven {slot} -> {chosen}")
            files = json.loads(http_get(f"https://api.polyhaven.com/files/{chosen}"))
            alb_url, alb_fmt = pick_polyhaven_file(files, "Diffuse")
            nrm_url, nrm_fmt = pick_polyhaven_file(files, "nor_gl")
            if not alb_url or not nrm_url:
                raise RuntimeError(f"Missing Diffuse or nor_gl on '{chosen}'")
            alb_raw = os.path.join(RAW_DIR, f"{slot}_albedo_raw.{alb_fmt}")
            nrm_raw = os.path.join(RAW_DIR, f"{slot}_normal_raw.{nrm_fmt}")
            with open(alb_raw, "wb") as f:
                f.write(http_get(alb_url))
            with open(nrm_raw, "wb") as f:
                f.write(http_get(nrm_url))

        alb_out = os.path.join(OUT_DIR, f"{slot}_albedo.png")
        nrm_out = os.path.join(OUT_DIR, f"{slot}_normal.png")
        to_512_png(alb_raw, alb_out)
        to_512_png(nrm_raw, nrm_out)

        authors = ["Poly Haven"]
        if assets and chosen in assets and isinstance(assets[chosen].get("authors"), dict):
            authors = list(assets[chosen]["authors"].keys())
        manifest["polyhaven"][slot] = {
            "id": chosen,
            "url": f"https://polyhaven.com/a/{chosen}",
            "authors": authors,
            "license": "CC0 1.0",
        }


def write_png_rgb(path, w, h, rgb_rows):
    def chunk(ctype, data):
        c = ctype + data
        return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c) & 0xFFFFFFFF)

    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(rgb_rows[y])
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 6)) + chunk(b"IEND", b""))


def derive_foam_from_normal(src_jpg, dst_png):
    """Convert Water_2_M_Normal into a seamless cellular foam/caustic lace mask via slope divergence."""
    bmp_path = os.path.join(RAW_DIR, "water_foam_tmp.bmp")
    subprocess.run(
        ["sips", "-s", "format", "bmp", "-z", "512", "512", src_jpg, "--out", bmp_path],
        check=True,
        stdout=subprocess.DEVNULL,
    )
    data = open(bmp_path, "rb").read()
    pixel_offset = struct.unpack_from("<I", data, 10)[0]
    w, h = struct.unpack_from("<ii", data, 18)
    bpp = struct.unpack_from("<H", data, 28)[0]
    top_down = h < 0
    h = abs(h)
    bytes_pp = bpp // 8
    row_stride = ((w * bytes_pp + 3) // 4) * 4

    nx = [[0.0] * w for _ in range(h)]
    ny = [[0.0] * w for _ in range(h)]
    for y in range(h):
        sy = y if top_down else (h - 1 - y)
        base = pixel_offset + sy * row_stride
        for x in range(w):
            p = base + x * bytes_pp
            b_val, g_val, r_val = data[p], data[p + 1], data[p + 2]
            nx[y][x] = (r_val / 255.0) * 2.0 - 1.0
            ny[y][x] = (g_val / 255.0) * 2.0 - 1.0

    # Derive cellular foam ridges from wave slope magnitude + negative divergence (wave crests pinching together)
    foam = [[0.0] * w for _ in range(h)]
    for y in range(h):
        ym = (y - 2) % h
        yp = (y + 2) % h
        for x in range(w):
            xm = (x - 2) % w
            xp = (x + 2) % w
            slope = math.sqrt(nx[y][x] * nx[y][x] + ny[y][x] * ny[y][x])
            conv = -((nx[y][xp] - nx[y][xm]) + (ny[yp][x] - ny[ym][x]))
            val = max(0.0, slope * 1.45 + conv * 1.85)
            foam[y][x] = val

    flat = sorted(v for row in foam for v in row)
    p60 = flat[int(len(flat) * 0.55)]
    p99 = flat[int(len(flat) * 0.99)]
    span = max(0.001, p99 - p60)

    rgb_rows = []
    for y in range(h):
        row = bytearray(w * 3)
        for x in range(w):
            t = max(0.0, min(1.0, (foam[y][x] - p60) / span))
            t = t * t * (3.0 - 2.0 * t)
            c = int(t * 255.0)
            i = x * 3
            row[i] = min(255, int(c * 0.96 + 10))
            row[i + 1] = min(255, int(c * 0.99 + 3))
            row[i + 2] = min(255, c)
        rgb_rows.append(row)

    write_png_rgb(dst_png, w, h, rgb_rows)
    if os.path.exists(bmp_path):
        os.remove(bmp_path)


def fetch_threejs_water(manifest):
    print("[TEX] Downloading MIT water normal maps from mrdoob/three.js...")
    for key, url in THREEJS_WATER.items():
        raw_path = os.path.join(RAW_DIR, f"{key}.jpg")
        if not os.path.exists(raw_path) or os.path.getsize(raw_path) == 0:
            with open(raw_path, "wb") as f:
                f.write(http_get(url))
        print(f"[TEX] Downloaded {key} ({os.path.getsize(raw_path)} bytes)")
        manifest["threejs"][key] = {
            "url": url,
            "author": "Three.js contributors",
            "license": "MIT",
        }

    to_512_png(os.path.join(RAW_DIR, "ripple_normal_a.jpg"), os.path.join(OUT_DIR, "ripple_normal_a.png"))
    to_512_png(os.path.join(RAW_DIR, "ripple_normal_b.jpg"), os.path.join(OUT_DIR, "ripple_normal_b.png"))
    derive_foam_from_normal(os.path.join(RAW_DIR, "water_foam_src.jpg"), os.path.join(OUT_DIR, "water_foam.png"))
    print("[TEX] Generated 512x512 ripple_normal_a.png, ripple_normal_b.png, water_foam.png")


def main():
    os.makedirs(RAW_DIR, exist_ok=True)
    os.makedirs(OUT_DIR, exist_ok=True)
    manifest = {"polyhaven": {}, "threejs": {}}
    fetch_polyhaven(manifest)
    fetch_threejs_water(manifest)
    manifest_path = os.path.join(ROOT, "assets", "raw_imports", "textures_manifest.json")
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)
    print(f"[TEX] All 13 512x512 textures ready in {OUT_DIR}")


if __name__ == "__main__":
    main()
