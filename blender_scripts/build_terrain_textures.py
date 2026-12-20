"""Generate deterministic seamless 256x256 PBR terrain & water ripple textures.

Outputs into assets/textures/terrain/*.png (pure Python stdlib, no Blender required):
- grass_albedo.png, grass_normal.png
- forest_albedo.png
- path_albedo.png
- snow_albedo.png, snow_normal.png
- rock_albedo.png, rock_normal.png
- ripple_normal_a.png, ripple_normal_b.png
"""
import math
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "textures", "terrain")
SIZE = 256


def write_png(path, w, h, rgb_rows):
    def chunk(ctype, data):
        c = ctype + data
        return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c) & 0xFFFFFFFF)

    raw = bytearray()
    for y in range(h):
        raw.append(0)
        raw.extend(rgb_rows[y])
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 6)) + chunk(b"IEND", b""))


def hash2(ix, iy, seed):
    n = (ix * 374761393 + iy * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def tile_noise(u, v, freq, seed):
    x = u * freq
    y = v * freq
    ix = int(math.floor(x)) % freq
    iy = int(math.floor(y)) % freq
    nx = (ix + 1) % freq
    ny = (iy + 1) % freq
    fx = x - math.floor(x)
    fy = y - math.floor(y)
    sx = fx * fx * (3.0 - 2.0 * fx)
    sy = fy * fy * (3.0 - 2.0 * fy)
    a = hash2(ix, iy, seed)
    b = hash2(nx, iy, seed)
    c = hash2(ix, ny, seed)
    d = hash2(nx, ny, seed)
    return (a + (b - a) * sx) + ((c + (d - c) * sx) - (a + (b - a) * sx)) * sy


def tile_fbm(u, v, base_freq, octaves, seed):
    val = 0.0
    amp = 0.5
    norm = 0.0
    f = base_freq
    for o in range(octaves):
        val += tile_noise(u, v, f, seed + o * 97) * amp
        norm += amp
        amp *= 0.5
        f *= 2
    return val / max(norm, 1e-6)


def height_to_normal_rows(hmap, strength):
    rows = []
    for y in range(SIZE):
        ym = (y - 1) % SIZE
        yp = (y + 1) % SIZE
        row = bytearray(SIZE * 3)
        for x in range(SIZE):
            xm = (x - 1) % SIZE
            xp = (x + 1) % SIZE
            dx = (hmap[y][xp] - hmap[y][xm]) * strength
            dy = (hmap[yp][x] - hmap[ym][x]) * strength
            nx = -dx
            ny = -dy
            nz = 1.0
            inv = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            i = x * 3
            row[i] = max(0, min(255, int((nx * inv * 0.5 + 0.5) * 255.0)))
            row[i + 1] = max(0, min(255, int((ny * inv * 0.5 + 0.5) * 255.0)))
            row[i + 2] = max(0, min(255, int((nz * inv * 0.5 + 0.5) * 255.0)))
        rows.append(row)
    return rows


def color_rows(hmap, col_low, col_high, detail_fn=None):
    rows = []
    for y in range(SIZE):
        row = bytearray(SIZE * 3)
        for x in range(SIZE):
            t = max(0.0, min(1.0, hmap[y][x]))
            if detail_fn is not None:
                t = max(0.0, min(1.0, detail_fn(x, y, t)))
            i = x * 3
            row[i] = max(0, min(255, int(col_low[0] + (col_high[0] - col_low[0]) * t)))
            row[i + 1] = max(0, min(255, int(col_low[1] + (col_high[1] - col_low[1]) * t)))
            row[i + 2] = max(0, min(255, int(col_low[2] + (col_high[2] - col_low[2]) * t)))
        rows.append(row)
    return rows


def gen_hmap(base_freq, octaves, seed, custom=None):
    hmap = [[0.0] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        v = y / SIZE
        for x in range(SIZE):
            u = x / SIZE
            h = tile_fbm(u, v, base_freq, octaves, seed)
            if custom is not None:
                h = custom(u, v, h)
            hmap[y][x] = h
    return hmap


def main():
    # Grass
    grass_h = gen_hmap(8, 4, 11, lambda u, v, h: h * 0.72 + 0.28 * tile_noise(u, v, 32, 19))
    write_png(os.path.join(OUT_DIR, "grass_albedo.png"), SIZE, SIZE, color_rows(grass_h, (66, 112, 46), (118, 168, 76)))
    write_png(os.path.join(OUT_DIR, "grass_normal.png"), SIZE, SIZE, height_to_normal_rows(grass_h, 6.5))

    # Forest floor (pine needles / mossy humus)
    forest_h = gen_hmap(8, 4, 29, lambda u, v, h: h * 0.65 + 0.35 * abs(math.sin((u * 12.0 + v * 6.0) * math.pi + h * 4.0)))
    write_png(os.path.join(OUT_DIR, "forest_albedo.png"), SIZE, SIZE, color_rows(forest_h, (48, 66, 36), (94, 88, 56)))

    # Dirt path
    path_h = gen_hmap(6, 4, 43, lambda u, v, h: h * 0.78 + 0.22 * tile_noise(u, v, 24, 53))
    write_png(os.path.join(OUT_DIR, "path_albedo.png"), SIZE, SIZE, color_rows(path_h, (98, 78, 54), (156, 128, 92)))

    # Snow (wind-rippled alpine drifts)
    snow_h = gen_hmap(4, 3, 61, lambda u, v, h: 0.65 * (0.5 + 0.5 * math.sin((u * 2.0 + v * 1.0) * math.tau + h * 2.8)) + 0.35 * h)
    write_png(os.path.join(OUT_DIR, "snow_albedo.png"), SIZE, SIZE, color_rows(snow_h, (196, 212, 232), (242, 246, 252)))
    write_png(os.path.join(OUT_DIR, "snow_normal.png"), SIZE, SIZE, height_to_normal_rows(snow_h, 5.2))

    # Stratified cliff rock
    def rock_fn(u, v, h):
        strata = 0.5 + 0.5 * math.sin(v * math.tau * 5.0 + h * 4.2)
        cracks = 1.0 - abs(tile_noise(u, v, 10, 83) * 2.0 - 1.0)
        return strata * 0.48 + h * 0.36 + cracks * 0.16

    rock_h = gen_hmap(6, 4, 71, rock_fn)
    write_png(os.path.join(OUT_DIR, "rock_albedo.png"), SIZE, SIZE, color_rows(rock_h, (68, 70, 76), (138, 140, 146)))
    write_png(os.path.join(OUT_DIR, "rock_normal.png"), SIZE, SIZE, height_to_normal_rows(rock_h, 9.5))

    # Dual scrolling ocean ripple normals
    def rip_a_fn(u, v, h):
        return 0.45 * (0.5 + 0.5 * math.sin((u * 3.0 + v * 2.0) * math.tau + h * 2.2)) + 0.55 * h

    def rip_b_fn(u, v, h):
        return 0.45 * (0.5 + 0.5 * math.sin((u * -2.0 + v * 4.0) * math.tau + h * 2.5)) + 0.55 * h

    rip_a = gen_hmap(6, 3, 101, rip_a_fn)
    rip_b = gen_hmap(8, 3, 131, rip_b_fn)
    write_png(os.path.join(OUT_DIR, "ripple_normal_a.png"), SIZE, SIZE, height_to_normal_rows(rip_a, 7.5))
    write_png(os.path.join(OUT_DIR, "ripple_normal_b.png"), SIZE, SIZE, height_to_normal_rows(rip_b, 7.5))
    print(f"[GENERATED] 10 seamless {SIZE}x{SIZE} PNG textures in {OUT_DIR}")


if __name__ == "__main__":
    main()
