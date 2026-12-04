"""Writes the Terrain Map's sea: KuroKit/Media/Sea<continent>_<page>.tga and
KuroKit/Data/MinimapSea.lua.

The game's minimap tiles don't show water: they show the ground under it,
deep sea nearly black (not evenly: bands of navy run through it, some tiles
are a flat grey), the sea bed near land dark or bright green or sand, and
lakes and rivers likewise; and there are no tiles at all further out. The
Terrain Map turns that into water, without touching the land: over each
tile with water it draws a picture of the sea's colour, a pixel for every
8 yards (1/64 of a tile), whose alpha says how much of the water's own look
is left:

    what shows = the tile, lifted to the sea's colour where darker, x (1 - alpha) + the sea's colour x alpha

with an alpha of SHALLOW where the water starts, growing with its depth
(what is left of the bed halves about every FADE x 0.7 yards). So water is
never darker than the sea, and what the tiles draw brighter than the sea
(the bed of shallow water) shows near the shore and fades with the depth.
(The lift is in the
picture's colour: brighter than the sea's by what the tile lacks, times
(1 - alpha) / alpha.) Land has alpha 0, and the colour of the nearest
water, so the game's smoothing leaves no dark rim.

Where the water is and how deep comes from the game's own terrain
(tools/wow_water.py): its water's level against the ground's height. Not
counted: lava and slime (liquid types whose places look red or bright green
in the tiles), and what stands over the water (piers, bridges, ships,
rocks). The tiles draw the bed darker and greener the deeper it lies (as
bright as land under a yard of water, black under some 60), so what stands
over the water is told by any of:
  * being narrow and of another colour than the water round it, and not
    green (kelp and reefs on the bed are narrow and green)
  * being brighter than the bed gets at that depth (BED_BRIGHT, measured:
    a little over the brightest 3% of all water at each depth)
  * being redder than the bed gets at that depth (wood, stone: BED_RED)

Tiles that lie wholly in the open sea (further than REACH from land) aren't
drawn at all (`hidden`): the map's own colour, SEA_DEEP, shows there. The
sea's colour is lighter near land and settles to SEA_DEEP at REACH.

The tiles and the terrain are read from the game on this machine
(tools/casc.py); the tiles by the file IDs in KuroKit/Data/MinimapTiles.lua:
run tools/make_minimap_tiles.py first. No picture of the land ends up in
the output: only the sea's colour and where it lies. Needs numpy and scipy
in the tools' Python.

    tools/.venv/Scripts/python.exe -I tools/make_minimap_sea.py <game folder> [debug folder]

(<game folder>: the one with .build.info in it.) With a debug folder, a PNG
per continent of the tiles under the sea is saved there, 64 pixels a tile.
"""
import io
import os
import re
import struct
import sys
import zlib

import numpy as np
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import casc  # noqa: E402
import wow_water  # noqa: E402

GRID = 64               # tiles a side of a continent
YARDS = 1600 / 3        # a tile
PX = 64                 # pixels a tile
WIDE, HIGH = 32, 64     # tiles looked at: the columns with the continent in them, and every row
SEA_DEEP = (20, 46, 70)     # the open sea
SEA_COAST = (32, 68, 94)    # the sea at the coast
REACH = 800             # yards from land where the sea is SEA_DEEP
SHALLOW = 0.4           # how much of the water is the sea's colour where it starts
FADE = 6                # yards of depth over which the bed's share falls to 37%
# What stands over the water: narrower than half of OVER_WIDE pixels, and of another colour than the water
# round it by OVER_LOW (a little of it) to OVER_HIGH (all of it); not green.
OVER_WIDE, OVER_LOW, OVER_HIGH = 9, 18, 40
# The brightest the bed gets (the brightest of its red, green and blue) by the water's depth in yards.
BED_BRIGHT = ((0, 3, 5, 7.5, 11, 16, 25, 40, 75, 150), (185, 155, 145, 128, 115, 100, 85, 65, 45, 30))
# How much redder than green the bed gets, by depth: from this on something stands over the water, wholly so
# 8 more; only from 4 yards of water on (shallower, the bed has the land's own colours).
BED_RED = ((4, 13), (4, 0))
CELL, PAGE, ROW = PX + 2, 1024, 15  # a tile's picture with the pixel round it, a page of them, tiles a row

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.join(HERE, "..", "KuroKit")


def write_tga(path, pixels):
    """pixels: rows (top first) x columns x (r, g, b, a) bytes; written as the addon's other textures are
    (32 bit, bottom row first)."""
    h, w, _ = pixels.shape
    head = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8)
    io.open(path, "wb").write(head + np.ascontiguousarray(pixels[::-1, :, [2, 1, 0, 3]]).tobytes())


def write_png(path, pixels):
    h, w, _ = pixels.shape
    raw = b"".join(b"\x00" + pixels[y].tobytes() for y in range(h))

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff)
    io.open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                              + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))


def read_tiles():
    """continent -> { (x, y): file ID }."""
    text = io.open(os.path.join(ADDON, "Data", "MinimapTiles.lua"), encoding="utf-8").read()
    tiles, current = {}, None
    for line in text.split("\n"):
        head = re.match(r"^    \[(\d+)\] = \{\s*$", line)
        if head:
            current = tiles.setdefault(int(head.group(1)), {})
        elif current is not None:
            for key, value in re.findall(r"\[(\d+)\] = (\d+)", line):
                current[(int(key) // GRID, int(key) % GRID)] = int(value)
    return tiles


def tile_small(blp):
    """A tile (512 x 512, DXT1) as PX x PX x 3 floats, each the mean of the pixels it stands for."""
    assert blp[:4] == b"BLP2"
    _, packing, _, alpha_packing, _, w, h = struct.unpack_from("<IBBBBII", blp, 4)
    assert (packing, alpha_packing, w, h) == (2, 0, 512, 512), (packing, alpha_packing, w, h)
    offset, size = struct.unpack_from("<I", blp, 20)[0], struct.unpack_from("<I", blp, 84)[0]
    assert size == w * h // 2, size
    blocks = np.frombuffer(blp, dtype=np.uint8, count=size, offset=offset).reshape(-1, 8).astype(np.uint32)
    c0, c1 = blocks[:, 0] | (blocks[:, 1] << 8), blocks[:, 2] | (blocks[:, 3] << 8)
    bits = blocks[:, 4] | (blocks[:, 5] << 8) | (blocks[:, 6] << 16) | (blocks[:, 7] << 24)

    def rgb(c):
        return np.stack([(c >> 11) * (255 / 31), ((c >> 5) & 63) * (255 / 63), (c & 31) * (255 / 31)], axis=1)
    p0, p1 = rgb(c0), rgb(c1)
    four = (c0 > c1)[:, None]
    palette = np.stack([p0, p1, np.where(four, (2 * p0 + p1) / 3, (p0 + p1) / 2),
                        np.where(four, (p0 + 2 * p1) / 3, 0)], axis=1)
    total = np.zeros((len(blocks), 3))
    rows = np.arange(len(blocks))
    for k in range(16):
        total += palette[rows, (bits >> (2 * k)) & 3]
    mean = (total / 16).reshape(h // 4, w // 4, 3)  # (a value a block of 4 x 4 pixels)
    n = h // 4 // PX
    return mean.reshape(PX, n, PX, n, 3).mean(axis=(1, 3))


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def build(game, cont, tiles, debug):
    # The 32 columns of tiles with the most tiles in them.
    middle = sum(x for x, _ in tiles) / len(tiles)
    x0 = max(range(GRID - WIDE + 1), key=lambda c: (sum(1 for x, _ in tiles if c <= x < c + WIDE),
                                                    -abs(c + WIDE / 2 - middle)))
    left_out = sorted(t for t in tiles if not x0 <= t[0] < x0 + WIDE)
    terrain = wow_water.tiles(game, wow_water.CONTINENTS[cont])
    h, w = HIGH * PX, WIDE * PX
    own = np.zeros((h, w, 3), dtype=np.float32)   # what the tiles show
    has = np.zeros((h, w), dtype=bool)
    depth = np.zeros((h, w), dtype=np.float32)    # the water's depth in yards, over the part of the pixel in it
    wet = np.zeros((h, w), dtype=np.float32)      # how much of the pixel is in water
    kind = np.zeros((h, w), dtype=np.uint16)      # the liquid there
    for (x, y), file_id in tiles.items():
        if x0 <= x < x0 + WIDE:
            blp = game.read(file_id)
            adt = game.read(terrain[(x, y)][0]) if (x, y) in terrain else None
            assert blp and adt, "tile %d (%d, %d of continent %d) isn't on this machine" % (file_id, x, y, cont)
            assert terrain[(x, y)][1] == file_id, "tile %d, %d of continent %d: another minimap file" % (x, y, cont)
            at = (slice(y * PX, (y + 1) * PX), slice((x - x0) * PX, (x - x0 + 1) * PX))
            own[at] = tile_small(blp)
            has[at] = True
            deep, liquid = wow_water.depths(adt)
            n = deep.shape[0] // PX
            parts = (PX, n, PX, n)
            wet[at] = (deep > 0).reshape(parts).mean(axis=(1, 3))
            depth[at] = deep.reshape(parts).sum(axis=(1, 3)) / np.maximum((deep > 0).reshape(parts).sum(axis=(1, 3)), 1)
            kind[at] = liquid.reshape(parts).max(axis=(1, 3))
    brightest = own.max(axis=2)
    # Lava and slime: liquids whose places look red or bright green in the tiles.
    other = []
    for liquid in np.unique(kind[kind > 0]):
        r, g, b = own[kind == liquid].mean(axis=0)
        if (r > 120 and r > 2 * g) or (g > 110 and g > 2 * r):
            other.append(int(liquid))
            wet[kind == liquid] = 0
    # Water: at least half the pixel is in it; or there is no tile.
    water = ~has | (wet >= 0.5)
    depth = np.where(has, depth, 1000)
    # What stands over the water (piers, bridges, ships, rocks): narrow, of another colour than the water
    # round it (the middle colour of the water there, the land counting as the water nearest to it), and not
    # green (kelp and reefs on the bed are).
    away = ndimage.distance_transform_edt(~water, return_indices=True)[1]
    filled = np.where(water[..., None], own, own[away[0], away[1]])
    around = np.stack([ndimage.median_filter(filled[..., i], size=OVER_WIDE) for i in range(3)], axis=2)
    stands_out = np.sqrt(((own - around) ** 2).sum(axis=2))
    green = smooth((own[..., 1] - 1.1 * np.maximum(own[..., 0], own[..., 2])) / 15)
    narrow = smooth((stands_out - OVER_LOW) / (OVER_HIGH - OVER_LOW)) * (1 - green)
    bright = smooth((brightest - np.interp(depth, *BED_BRIGHT)) / 25) * (1 - green)
    red = (smooth((own[..., 0] - own[..., 1] - np.interp(depth, *BED_RED)) / 8) * smooth((depth - 4) / 4)
           * smooth((brightest - 20) / 15))
    over = (1 - (1 - narrow) * (1 - bright) * (1 - red)) * has

    # The sea's colour by how far it is from the shore; its alpha by the depth.
    far, _ = ndimage.distance_transform_edt(water, return_indices=True)
    far *= YARDS / PX
    edge = min(far[0].min(), far[-1].min(), far[:, 0].min(), far[:, -1].min())
    assert edge >= REACH, "land %.0f yards from the edge of the tiles looked at" % edge
    t = smooth(far / REACH)[..., None]
    want = np.array(SEA_COAST) + (np.array(SEA_DEEP) - np.array(SEA_COAST)) * t
    alpha = (1 - (1 - SHALLOW) * np.exp(-depth / FADE)) * water * (1 - over)
    lift = np.clip(want - own, 0, None) * has[..., None]
    colour = want + lift * (1 / np.maximum(alpha, SHALLOW) - 1)[..., None]
    # (the land: the colour of the nearest water)
    colour = np.where(water[..., None], colour, colour[away[0], away[1]])
    assert colour.max() <= 255, colour.max()
    picture = np.rint(np.concatenate([colour, alpha[..., None] * 255], axis=2)).astype(np.uint8)

    # A picture for each tile's place (with or without a tile) that has water; the tiles far out aren't drawn.
    cells, hidden, pages = {}, [], []
    for ty in range(HIGH):
        for tx in range(WIDE):
            at = (slice(ty * PX, (ty + 1) * PX), slice(tx * PX, (tx + 1) * PX))
            key = (tx + x0) * GRID + ty
            if far[at].min() >= REACH:
                if has[at].any():
                    hidden.append(key)
                continue
            if not picture[at][..., 3].any():
                continue
            slot = len(cells)
            page, index = divmod(slot, ROW * ROW)
            if page == len(pages):
                pages.append(np.zeros((PAGE, PAGE, 4), dtype=np.uint8))
            py, px = (index // ROW) * CELL, (index % ROW) * CELL
            # (the pixel round it is its own edge again: tiles differ at their edges, and the game smooths a
            # tile's own picture within itself too)
            pages[page][py:py + CELL, px:px + CELL] = np.pad(picture[at], ((1, 1), (1, 1), (0, 0)), mode="edge")
            cells[key] = slot
    names = []
    for i, page in enumerate(pages):
        names.append("Sea%d_%d" % (cont, i + 1))
        write_tga(os.path.join(ADDON, "Media", names[-1] + ".tga"), page)
    if debug:
        a = alpha[..., None]
        shown = np.where(has[..., None], np.minimum(255, own + lift * (alpha > 0)[..., None]), SEA_DEEP)
        look = shown * (1 - a) + want * a
        gone = np.zeros((h, w), dtype=bool)
        for key in hidden:
            tx, ty = key // GRID - x0, key % GRID
            gone[ty * PX:(ty + 1) * PX, tx * PX:(tx + 1) * PX] = True
        look[gone | ~has & (far >= REACH)] = SEA_DEEP
        write_png(os.path.join(debug, "sea_%d.png" % cont), np.rint(look).astype(np.uint8))
    print("continent %d: tiles %d..%d across; %d tiles left out %s; %d tiles with a picture on %d pages, "
          "%d tiles of open sea not drawn; liquids that aren't water: %s"
          % (cont, x0, x0 + WIDE - 1, len(left_out), left_out[:4], len(cells), len(pages), len(hidden), other))
    return names, cells, hidden


def wrapped(lines, items, indent):
    row = indent
    for item in items:
        if len(row) + len(item) + 1 > 118:
            lines.append(row)
            row = indent
        row += " " + item
    lines.append(row)


def main():
    game = casc.Game(sys.argv[1])
    debug = sys.argv[2] if len(sys.argv) > 2 else None
    tiles = read_tiles()
    lines = [
        "-- The Terrain Map's sea, made by tools/make_minimap_sea.py from the game's tiles and terrain (game version",
        "-- %s): run that again, don't edit this. All textures are in Media." % game.version,
        "--   ns.MinimapSea.deep: the open sea's colour, which the map has where nothing is drawn",
        "--   ns.MinimapSea.cell: a tile's picture in a page: its pixels a side (the tile's and one round it), the",
        "--                       page's pixels a side, tiles a row",
        "--   ns.MinimapSea[continent]:",
        "--     pages, cells: the water over a tile, the sea's colour with an alpha that is none on land, some where",
        "--       the water starts and more the deeper it is: cells[x * 64 + y] = where tile (x, y)'s is,",
        "--       counting through the pages from 0",
        "--     hidden: the tiles (x * 64 + y) of open sea, which aren't drawn",
        "local _, ns = ...",
        "",
        "ns.MinimapSea = {",
        "    deep = { %d / 255, %d / 255, %d / 255 }," % SEA_DEEP,
        "    cell = { %d, %d, %d }," % (CELL, PAGE, ROW),
    ]
    for name in os.listdir(os.path.join(ADDON, "Media")):
        if re.match(r"^Sea(Cover|Tint)?\d+(_\d+)?\.tga$", name):
            os.remove(os.path.join(ADDON, "Media", name))
    for cont in sorted(tiles):
        names, cells, hidden = build(game, cont, tiles[cont], debug)
        lines.append('    [%d] = {' % cont)
        lines.append('        pages = { %s },' % ", ".join('"%s"' % name for name in names))
        lines.append('        cells = {')
        wrapped(lines, ["[%d] = %d," % (key, cells[key]) for key in sorted(cells)], "           ")
        lines.append('        },')
        lines.append('        hidden = {')
        wrapped(lines, ["[%d] = true," % key for key in sorted(hidden)], "           ")
        lines += ["        },", "    },"]
    lines += ["}", ""]
    io.open(os.path.join(ADDON, "Data", "MinimapSea.lua"), "w", encoding="utf-8", newline="").write("\n".join(lines))
    print("wrote Data/MinimapSea.lua")


main()
