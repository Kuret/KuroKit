"""Writes Zephras Isle for the Terrain Map: KuroKit/Data/MapIsle.lua and KuroKit/Media/Isle<world>_<page>.tga.

Zephras Isle is a world of its own in the game (2991), with a map (2521)
that hangs under the world's map but has no place on it. The Terrain Map
gives it one, in the sea between the continents (AT, a point of the
world's map), and draws it as it does a continent, from:

  * its minimap tiles: the world's own file (its WDT, which the table of
    maps names) lists a tile's files, the minimap's picture among them.
    (Read the same way, the Eastern Kingdoms' file gives exactly the tiles
    KuroKit/Data/MinimapTiles.lua has for them.)
  * the sea round it: the tiles show the island on black, nothing else. Over
    each tile lies a picture of the sea's colour, whole where the tile is
    black from its edge inwards (not a dark lake inside the land), clear on
    the land, as the continents' sea is drawn (tools/make_minimap_sea.py:
    the same pages of pictures, the same colours, lighter near the land).
    A tile of nothing but black far from the land isn't drawn at all.

All of it is read from the game on this machine (tools/casc.py). No picture
of the land ends up in the output: only the sea's colour and where it lies.
Needs numpy and scipy in the tools' Python.

    tools/.venv/Scripts/python.exe -I tools/make_map_isle.py <game folder>

(<game folder>: the one with .build.info in it.)
"""
import io
import os
import struct
import sys

import numpy as np
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import casc      # noqa: E402
import wow_db2   # noqa: E402

ADDON = os.path.join(HERE, "..", "KuroKit")
MAPS = 1349477
WORLD, MAP, OTHER_MAP = 2991, 2521, 2665    # the isle's world, its map under the world's, and its other map
AT = (0.523, 0.738)     # where its middle goes on the world's map: across, down (the sea between the continents)
GRID = 64
YARDS = 1600 / 3
PX = 64                 # pixels a tile
SEA_DEEP = (20, 46, 70)     # the open sea, as tools/make_minimap_sea.py has it
SEA_COAST = (32, 68, 94)    # the sea at the coast
REACH = 800             # yards from land where the sea is SEA_DEEP
BLACK = 6               # a pixel no brighter than this is the black round the island
CELL, PAGE, ROW = PX + 2, 1024, 15  # a tile's picture with the pixel round it, a page of them, tiles a row


def write_tga(path, pixels):
    h, w, _ = pixels.shape
    head = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8)
    io.open(path, "wb").write(head + np.ascontiguousarray(pixels[::-1, :, [2, 1, 0, 3]]).tobytes())


def tile_small(blp):
    """A tile (512 x 512, DXT1) as PX x PX x 3 floats, each the mean of the pixels it stands for."""
    assert blp[:4] == b"BLP2"
    _, packing, _, alpha_packing, _, w, h = struct.unpack_from("<IBBBBII", blp, 4)
    assert (packing, alpha_packing, w, h) == (2, 0, 512, 512), (packing, alpha_packing, w, h)
    offset, size = struct.unpack_from("<I", blp, 20)[0], struct.unpack_from("<I", blp, 84)[0]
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
    mean = (total / 16).reshape(h // 4, w // 4, 3)
    n = h // 4 // PX
    return mean.reshape(PX, n, PX, n, 3).mean(axis=(1, 3))


def wdt_tiles(game, world):
    """(x, y) -> the file of that tile's minimap picture, from the world's own file."""
    maps = wow_db2.rows(game.read(MAPS, gaps=True), texts=(0, 1))
    wdt = game.read(maps[world][21], gaps=True)
    at, tiles = 0, {}
    while at + 8 <= len(wdt):
        tag, size = wdt[at:at + 4][::-1], struct.unpack_from("<I", wdt, at + 4)[0]
        if tag == b"MAID":
            for i in range(GRID * GRID):
                picture = struct.unpack_from("<8I", wdt, at + 8 + i * 32)[7]
                if picture:
                    tiles[(i % GRID, i // GRID)] = picture
        at += 8 + size
    return tiles


def wrapped(lines, items, indent):
    row = indent
    for item in items:
        if len(row) + len(item) + 1 > 118:
            lines.append(row)
            row = indent
        row += " " + item
    lines.append(row)


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    game = casc.Game(sys.argv[1])
    tiles = wdt_tiles(game, WORLD)
    xs, ys = [x for x, _ in tiles], [y for _, y in tiles]
    x0, y0, wide, high = min(xs), min(ys), max(xs) - min(xs) + 1, max(ys) - min(ys) + 1
    own = np.zeros((high * PX, wide * PX, 3), dtype=np.float32)
    for (x, y), picture in tiles.items():
        own[(y - y0) * PX:(y - y0 + 1) * PX, (x - x0) * PX:(x - x0 + 1) * PX] = tile_small(game.read(picture))
    # The black round the island: what is black and hangs together with the picture's edge.
    dark = own.max(axis=2) <= BLACK
    parts, _ = ndimage.label(dark)
    edge = set(parts[0, :]) | set(parts[-1, :]) | set(parts[:, 0]) | set(parts[:, -1])
    edge.discard(0)
    void = np.isin(parts, list(edge))
    land = ~void
    # (a pixel into the land's rim, which the tiles draw nearly black, then soft)
    cover = ndimage.binary_dilation(void, iterations=1).astype(np.float32)
    alpha = np.clip(ndimage.gaussian_filter(cover, 0.7) * 1.15, 0, 1)
    alpha[void] = 1
    far = ndimage.distance_transform_edt(~land) * (YARDS / PX)
    near = np.clip(1 - far / REACH, 0, 1)[..., None]
    colour = np.array(SEA_DEEP, dtype=np.float32) * (1 - near) + np.array(SEA_COAST, dtype=np.float32) * near
    picture = np.rint(np.concatenate([colour, alpha[..., None] * 255], axis=2)).astype(np.uint8)

    cells, hidden, pages = {}, [], []
    for (x, y) in sorted(tiles):
        at = (slice((y - y0) * PX, (y - y0 + 1) * PX), slice((x - x0) * PX, (x - x0 + 1) * PX))
        key = x * GRID + y
        if void[at].all() and far[at].min() >= REACH:
            hidden.append(key)
            continue
        if not picture[at][..., 3].any():
            continue
        slot = len(cells)
        page, index = divmod(slot, ROW * ROW)
        if page == len(pages):
            pages.append(np.zeros((PAGE, PAGE, 4), dtype=np.uint8))
        py, px = (index // ROW) * CELL, (index % ROW) * CELL
        pages[page][py:py + CELL, px:px + CELL] = np.pad(picture[at], ((1, 1), (1, 1), (0, 0)), mode="edge")
        cells[key] = slot
    for name in os.listdir(os.path.join(ADDON, "Media")):
        if name.startswith("Isle%d_" % WORLD) and name.endswith(".tga"):
            os.remove(os.path.join(ADDON, "Media", name))
    names = []
    for i, page in enumerate(pages):
        names.append("Isle%d_%d" % (WORLD, i + 1))
        write_tga(os.path.join(ADDON, "Media", names[-1] + ".tga"), page)

    lines = [
        "-- Zephras Isle for the Terrain Map, made by tools/make_map_isle.py from the game's own files (game version",
        "-- %s): run that again, don't edit this. The isle is a world of its own with no place on the world's map;"
        % game.version,
        "-- the Terrain Map gives it one and draws it as it does a continent.",
        "--   ns.MapIsle: its world, its maps (the first hangs under the world's map), and where its middle goes on",
        "--     the world's map (across, down: 0..1)",
        "--   ns.MinimapTiles[its world]: its minimap tiles, as the continents' ([x * 64 + y] = file ID)",
        "--   ns.MinimapSea[its world]: the sea over the black round it, as the continents' (pages in Media)",
        "local _, ns = ...",
        "if not (ns.MinimapTiles and ns.MinimapSea) then return end",
        "",
        "ns.MapIsle = { world = %d, maps = { %d, %d }, at = { %s, %s } }" % (WORLD, MAP, OTHER_MAP, AT[0], AT[1]),
        "ns.MinimapTiles[%d] = {" % WORLD,
    ]
    wrapped(lines, ["[%d] = %d," % (x * GRID + y, tiles[(x, y)]) for (x, y) in sorted(tiles)], "   ")
    lines += ["}", "ns.MinimapSea[%d] = {" % WORLD,
              "    pages = { %s }," % ", ".join('"%s"' % name for name in names), "    cells = {"]
    wrapped(lines, ["[%d] = %d," % (key, cells[key]) for key in sorted(cells)], "       ")
    lines += ["    },", "    hidden = {"]
    wrapped(lines, ["[%d] = true," % key for key in sorted(hidden)], "       ")
    lines += ["    },", "}", ""]
    io.open(os.path.join(ADDON, "Data", "MapIsle.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(lines))
    print("%d tiles (%d..%d across, %d..%d down); land %.0f%% of them; %d with a picture on %d page(s), %d not drawn"
          % (len(tiles), x0, x0 + wide - 1, y0, y0 + high - 1, 100 * land.mean(), len(cells), len(pages), len(hidden)))


main()
