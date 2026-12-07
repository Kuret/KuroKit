"""Makes KuroKit/Media/Dungeons/*.blp: Santiago Reyes's maps of this client's own dungeons (Atlas de Azeroth:
Forever), listed in tools/dungeon_art.json, as game textures for the Dungeon Card's maps.

    python tools/make_dungeon_art.py [--refresh]

Each map is fetched from his site's own download (cached in tools/.cache/art/, git-ignored; --refresh fetches them
again), scaled whole to WIDTH x HEIGHT (shown at its 3:2 again in game; nothing cropped, nothing drawn over it,
the watermark and credits as they are, as his terms for addons ask) and written as a BLP texture (DXT1, one mip).
Needs Pillow and numpy in tools/.venv. Their notice: KuroKit/Media/Dungeons/NOTICE.md.
"""
import io
import json
import os
import struct
import sys
import urllib.request

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SPEC = os.path.join(HERE, "dungeon_art.json")
CACHE = os.path.join(HERE, ".cache", "art")
OUT = os.path.join(HERE, "..", "KuroKit", "Media", "Dungeons")
WIDTH, HEIGHT = 2048, 1024    # (a power of two each way, as game textures are safest; shown at 3:2 again)
AGENT = "Mozilla/5.0 (KuroKit map art)"


def fetch(url, path):
    request = urllib.request.Request(url, headers={"User-Agent": AGENT})
    with urllib.request.urlopen(request, timeout=180) as answer:
        open(path, "wb").write(answer.read())


def rgb565(c):
    c = c.astype(np.uint32)
    r, g, b = (c[..., 0] * 31 + 127) // 255, (c[..., 1] * 63 + 127) // 255, (c[..., 2] * 31 + 127) // 255
    return (r << 11) | (g << 5) | b


def unpack565(v):
    return np.stack([(v >> 11) * (255 / 31), ((v >> 5) & 63) * (255 / 63), (v & 31) * (255 / 31)], axis=-1)


def dxt1(pixels):
    """RGB pixels (h x w x 3, multiples of 4) -> DXT1 blocks: per 4x4 block the two end colours along its range
    (the corners of its colours' bounding box, nudged in), and each pixel's nearest of the four."""
    h, w, _ = pixels.shape
    blocks = pixels.reshape(h // 4, 4, w // 4, 4, 3).transpose(0, 2, 1, 3, 4).reshape(-1, 16, 3).astype(np.float64)
    lo, hi = blocks.min(axis=1), blocks.max(axis=1)
    inset = (hi - lo) / 16
    lo, hi = lo + inset, hi - inset
    # (the block's colours run more along one diagonal of the box than the other: flip the ends where they do)
    mean = blocks.mean(axis=1, keepdims=True)
    cov_rg = ((blocks[..., 0] - mean[..., 0]) * (blocks[..., 1] - mean[..., 1])).sum(axis=1)
    cov_rb = ((blocks[..., 0] - mean[..., 0]) * (blocks[..., 2] - mean[..., 2])).sum(axis=1)
    flip_g, flip_b = cov_rg < 0, cov_rb < 0
    a, b = hi.copy(), lo.copy()
    a[flip_g, 1], b[flip_g, 1] = lo[flip_g, 1], hi[flip_g, 1]
    a[flip_b, 2], b[flip_b, 2] = lo[flip_b, 2], hi[flip_b, 2]
    c0, c1 = rgb565(np.clip(a, 0, 255)), rgb565(np.clip(b, 0, 255))
    swap = c0 < c1
    c0, c1 = np.where(swap, c1, c0), np.where(swap, c0, c1)
    p0, p1 = unpack565(c0), unpack565(c1)
    palette = np.stack([p0, p1, (2 * p0 + p1) / 3, (p0 + 2 * p1) / 3], axis=1)        # 4-colour mode (c0 > c1)
    same = c0 == c1
    dist = ((blocks[:, :, None, :] - palette[:, None, :, :]) ** 2).sum(axis=-1)
    index = dist.argmin(axis=-1)
    index[same] = 0
    bits = np.zeros(len(blocks), dtype=np.uint32)
    for k in range(16):
        bits |= index[:, k].astype(np.uint32) << (2 * k)
    out = np.zeros((len(blocks), 8), dtype=np.uint8)
    out[:, 0], out[:, 1] = c0 & 255, c0 >> 8
    out[:, 2], out[:, 3] = c1 & 255, c1 >> 8
    for k in range(4):
        out[:, 4 + k] = (bits >> (8 * k)) & 255
    return out.tobytes()


def blp(pixels):
    h, w, _ = pixels.shape
    data = dxt1(pixels)
    header = b"BLP2" + struct.pack("<IBBBBII", 1, 2, 0, 0, 0, w, h)
    offsets = [148 + 1024] + [0] * 15
    sizes = [len(data)] + [0] * 15
    header += struct.pack("<16I", *offsets) + struct.pack("<16I", *sizes) + bytes(1024)
    return header + data


def main():
    spec = json.load(open(SPEC, encoding="utf-8"))
    os.makedirs(CACHE, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    for key, floors in spec["maps"].items():
        for floor in floors:
            src = os.path.join(CACHE, floor["file"] + ".jpg")
            if "--refresh" in sys.argv or not os.path.exists(src):
                print("fetching", floor["file"])
                fetch(floor["url"], src)
            im = Image.open(src).convert("RGB")
            scaled = im.resize((WIDTH, HEIGHT), Image.LANCZOS)
            io.open(os.path.join(OUT, floor["file"] + ".blp"), "wb").write(blp(np.asarray(scaled)))
            print("%-28s %-18s %dx%d -> %dx%d" % (key, floor["file"], im.size[0], im.size[1], WIDTH, HEIGHT))


if __name__ == "__main__":
    main()
