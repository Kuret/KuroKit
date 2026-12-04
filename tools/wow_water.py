"""Where the game's world has water and how deep it is, read from the game's
own terrain files (through tools/casc.py).

    tiles = wow_water.tiles(game, 775971)          # { (x, y): (root file ID, minimap file ID) } of a continent
    depth, kind = wow_water.depths(game.read(root_id))

`depth`: 128 x 128 floats for a tile (north at the top), the water's depth in
yards at each spot, 0 where there is none (the ground is above it, or there
is no water there). `kind`: the liquid's type there (the game's LiquidType
ID), 0 for none.

The files, as far as they are read here (from the public descriptions of
the formats):
  * a continent's table (WDT, by file ID: Azeroth 775971, Kalimdor 782779):
    chunk MAID lists, for each of its 64 x 64 tiles, the file IDs of the
    tile's terrain files and of its minimap picture
  * a tile's terrain (root ADT): 16 x 16 chunks (MCNK), each with its base
    height and the heights of its 8 x 8 squares (MCVT: rows of 9 corner
    heights and 8 middle heights by turns; the middle ones are used); and
    MH2O, the water: for each chunk a number of layers, each a rectangle of
    those squares with a liquid type, a height (level, or a height for each
    corner) and optionally which squares of it exist
"""
import struct

import numpy as np

CONTINENTS = {0: 775971, 1: 782779}  # the game's continent (as in MinimapTiles.lua) -> its table's file ID


def chunks(d, pos=0, end=None):
    end = len(d) if end is None else end
    while pos + 8 <= end:
        size = struct.unpack_from("<I", d, pos + 4)[0]
        yield d[pos:pos + 4][::-1], pos + 8, size
        pos += 8 + size


def tiles(game, table_id):
    d = game.read(table_id)
    assert d, "the continent's table isn't on this machine"
    out = {}
    for tag, at, size in chunks(d):
        if tag == b"MAID":
            ids = struct.unpack_from("<%dI" % (size // 4), d, at)
            for y in range(64):
                for x in range(64):
                    entry = ids[(y * 64 + x) * 8:(y * 64 + x) * 8 + 8]
                    if entry[0]:
                        out[(x, y)] = (entry[0], entry[7])
    return out


def depths(adt):
    ground = np.zeros((128, 128), dtype=np.float32)
    level = np.full((128, 128), -1e9, dtype=np.float32)   # the water's height, where there is any
    kind = np.zeros((128, 128), dtype=np.uint16)
    for tag, at, size in chunks(adt):
        if tag == b"MCNK":
            cx, cy = struct.unpack_from("<II", adt, at + 4)
            base = struct.unpack_from("<f", adt, at + 0x68 + 8)[0]
            for sub, sat, ssize in chunks(adt, at + 0x80, at + size):
                if sub == b"MCVT":
                    heights = np.frombuffer(adt, dtype="<f4", count=145, offset=sat)
                    middle = heights[:136].reshape(8, 17)[:, 9:]
                    ground[cy * 8:cy * 8 + 8, cx * 8:cx * 8 + 8] = base + middle
                    break
        elif tag == b"MH2O":
            for i in range(256):
                offset, layers, _ = struct.unpack_from("<III", adt, at + i * 12)
                cy, cx = divmod(i, 16)
                for layer in range(layers):
                    (liquid, _, low, high, x0, y0, w, h, exists_at,
                     vertex_at) = struct.unpack_from("<HHffBBBBII", adt, at + offset + layer * 24)
                    if w == 0 or h == 0 or x0 + w > 8 or y0 + h > 8:
                        continue
                    water = np.full((h, w), low, dtype=np.float32)
                    if vertex_at and at + vertex_at + (w + 1) * (h + 1) * 4 <= len(adt):
                        # (a height for each corner, unless this liquid has none and these bytes are
                        # something else: then they don't lie between the layer's lowest and highest)
                        corners = np.frombuffer(adt, dtype="<f4", count=(w + 1) * (h + 1),
                                                offset=at + vertex_at).reshape(h + 1, w + 1)
                        if np.isfinite(corners).all() and corners.min() >= low - 0.5 and corners.max() <= high + 0.5:
                            water = (corners[:-1, :-1] + corners[1:, :-1] + corners[:-1, 1:] + corners[1:, 1:]) / 4
                    there = np.ones((h, w), dtype=bool)
                    if exists_at:
                        bits = np.frombuffer(adt, dtype=np.uint8, count=(w * h + 7) // 8, offset=at + exists_at)
                        there = np.unpackbits(bits, bitorder="little")[:w * h].reshape(h, w).astype(bool)
                    rows = slice(cy * 8 + y0, cy * 8 + y0 + h)
                    cols = slice(cx * 8 + x0, cx * 8 + x0 + w)
                    higher = there & (water > level[rows, cols])
                    level[rows, cols] = np.where(higher, water, level[rows, cols])
                    kind[rows, cols] = np.where(higher, liquid, kind[rows, cols])
    depth = np.clip(level - ground, 0, None)
    return depth, np.where(depth > 0, kind, 0).astype(np.uint16)
