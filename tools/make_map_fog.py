"""Writes the Terrain Map's fog: KuroKit/Media/Fog<page>.tga and
KuroKit/Data/MapFog.lua.

The game's zone maps come with explored-area pieces: pictures of a part of
the zone, drawn over its map once you have been there. The Terrain Map uses
their shapes the other way round: it dims the land of every piece you have
not explored. For that each piece gets a mask here, a pixel for every
SCALE x SCALE of the zone map's (1002 x 668):

  * a piece's shape is its picture's alpha
  * a zone's fog is where any piece is (the thin seams between pieces
    closed), and each piece gets its share of it: its own shape against all
    the shapes there, so that pieces that overlap don't dim twice, and the
    fog of one that is explored leaves cleanly
  * the masks are put together on pages (white, the share as alpha)
  * each piece is an area of the game's (a village, a lake, a camp): the
    table says which (the area's ID; the game gives its name), and the
    middle of the piece's share is where the Terrain Map writes that name
  * a zone's levels: the game's table of areas (AreaTable) gives each area
    the level it is explored at; a zone's run from the lowest to the highest
    of the areas on its map (a zone that starts at level 5 or under is one
    you start in: from 1)

Which pieces a zone has (their sizes, places and file IDs, by the zone
map's art ID) comes from the OpenMap addon's table of them (Data/Forever/
Reveal.lua, made from the game's tables; MIT licence); the pictures and the
pieces' areas (the tables WorldMapOverlay and AreaTable) are read from the
game on this machine (tools/casc.py, tools/wow_db2.py). No picture ends up in
the output: only the shapes. Needs numpy and scipy in the tools' Python.

    tools/.venv/Scripts/python.exe -I tools/make_map_fog.py <game folder> <OpenMap folder>
"""
import io
import os
import re
import struct
import sys

import numpy as np
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import casc  # noqa: E402
import wow_db2  # noqa: E402

ART_W, ART_H = 1002, 668    # a zone map's art
SCALE = 8                   # art pixels a mask pixel
OVERLAYS = 1134579          # the game's table of explored-area pieces (WorldMapOverlay)
AREAS = 1353545             # and of areas (AreaTable); its field 11 is the level an area is explored at
STARTS = 5                  # a zone whose lowest area is this level or under starts at 1
PAGE = 1024                 # a page's width; its height is the power of two that holds its masks
HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.join(HERE, "..", "KuroKit")

HEADER = """-- The Terrain Map's fog, made by tools/make_map_fog.py: run that again, don't edit this.
--   ns.MapFog.scale: zone map pixels a mask pixel; ns.MapFog.pages: the textures (in Media) and their
--   sizes: { name, width, height }
--   ns.MapFog[zone map's art ID]["x:y"] = { page, its mask's left, top, width, height on the page, its
--     left, top on the zone's map in mask pixels, its middle there (across, down), its size (mask pixels of
--     land), the IDs of the game's areas it is }: the mask of the explored-area piece whose corner is at
--     (x, y) of the zone's map: where the land is dimmed while that piece isn't explored, and where the
--     area's name goes
--   ns.MapFog.levels[zone map's art ID] = { lowest, highest }: the levels of the zone's areas
--
-- Which pieces a zone has is taken from the OpenMap addon (%s),
-- https://github.com/openmap-world/openmap, which is under this licence:
--
-- MIT License
--
-- Copyright (c) 2026 OpenMap contributors
--
-- Permission is hereby granted, free of charge, to any person obtaining a copy
-- of this software and associated documentation files (the "Software"), to deal
-- in the Software without restriction, including without limitation the rights
-- to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
-- copies of the Software, and to permit persons to whom the Software is
-- furnished to do so, subject to the following conditions:
--
-- The above copyright notice and this permission notice shall be included in all
-- copies or substantial portions of the Software.
--
-- THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
-- IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
-- FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
-- AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
-- LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
-- OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
-- SOFTWARE.
local _, ns = ...

ns.MapFog = {
"""


def blp_alpha(blp):
    """A picture's alpha as rows x columns of 0..1 (DXT1 with a clear colour, DXT3 or DXT5)."""
    assert blp[:4] == b"BLP2"
    _, packing, depth, alpha_packing, _, w, h = struct.unpack_from("<IBBBBII", blp, 4)
    assert packing == 2, packing
    offset = struct.unpack_from("<I", blp, 20)[0]
    bw, bh = (w + 3) // 4, (h + 3) // 4
    size = 8 if alpha_packing == 0 else 16
    blocks = np.frombuffer(blp, dtype=np.uint8, count=bw * bh * size, offset=offset).reshape(-1, size)
    out = np.ones((len(blocks), 16), dtype=np.float32)
    if alpha_packing == 0:
        if depth:
            c0 = blocks[:, 0].astype(np.uint32) | (blocks[:, 1].astype(np.uint32) << 8)
            c1 = blocks[:, 2].astype(np.uint32) | (blocks[:, 3].astype(np.uint32) << 8)
            bits = np.frombuffer(blocks[:, 4:8].tobytes(), dtype="<u4")
            for k in range(16):
                out[:, k] = ~((c0 <= c1) & (((bits >> (2 * k)) & 3) == 3))
    elif alpha_packing == 1:
        for k in range(16):
            out[:, k] = ((blocks[:, k // 2] >> (4 * (k % 2))) & 15) / 15
    elif alpha_packing == 7:
        a0, a1 = blocks[:, 0].astype(np.float32), blocks[:, 1].astype(np.float32)
        steps = [a0, a1]
        for i in range(1, 7):
            steps.append(np.where(a0 > a1, ((7 - i) * a0 + i * a1) / 7,
                                  ((5 - i) * a0 + i * a1) / 5 if i < 5 else (0 if i == 5 else 255)))
        table = np.stack(steps, axis=1)
        bits = np.zeros(len(blocks), dtype=np.uint64)
        for i in range(6):
            bits |= blocks[:, 2 + i].astype(np.uint64) << np.uint64(8 * i)
        rows = np.arange(len(blocks))
        for k in range(16):
            out[:, k] = table[rows, ((bits >> np.uint64(3 * k)) & np.uint64(7)).astype(np.int64)] / 255
    else:
        raise AssertionError(alpha_packing)
    return out.reshape(bh, bw, 4, 4).transpose(0, 2, 1, 3).reshape(bh * 4, bw * 4)[:h, :w]


def write_tga(path, alpha):
    """A white picture with `alpha` (rows x columns of bytes), written as the addon's other textures are."""
    h, w = alpha.shape
    pixels = np.full((h, w, 4), 255, dtype=np.uint8)
    pixels[..., 3] = alpha
    head = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8)
    io.open(path, "wb").write(head + np.ascontiguousarray(pixels[::-1]).tobytes())


def zone_masks(game, pieces):
    """{ (x, y): (left, top, mask, middle across, middle down, size) } in mask pixels for a zone's pieces
    [(w, h, x, y, [file IDs])]."""
    mh, mw = -(-ART_H // SCALE), -(-ART_W // SCALE)
    shapes = []
    for w, h, x, y, files in pieces:
        cols, rows = -(-w // 256), -(-h // 256)
        assert len(files) == cols * rows, (w, h, files)
        full = np.zeros((mh * SCALE + 256 * rows, mw * SCALE + 256 * cols), dtype=np.float32)
        for i, file_id in enumerate(files):
            blp = game.read(file_id)
            assert blp, "picture %d isn't on this machine" % file_id
            alpha = blp_alpha(blp)
            ty, tx = (i // cols) * 256, (i % cols) * 256
            part = alpha[:max(0, min(alpha.shape[0], h - ty)), :max(0, min(alpha.shape[1], w - tx))]
            if x + tx < 0 or y + ty < 0:
                continue
            full[y + ty:y + ty + part.shape[0], x + tx:x + tx + part.shape[1]] = part
        full = full[:mh * SCALE, :mw * SCALE]
        shapes.append(full.reshape(mh, SCALE, mw, SCALE).mean(axis=(1, 3)))
    shapes = np.stack(shapes)
    fog = ndimage.grey_closing(shapes.max(axis=0), size=(3, 3))
    weights = np.stack([ndimage.gaussian_filter(s, 1.0) for s in shapes]) + 1e-6
    shares = weights / weights.sum(axis=0) * fog
    out = {}
    for (w, h, x, y, _), share in zip(pieces, shares):
        mask = np.rint(share * 255).astype(np.uint8)
        rows, cols = np.nonzero(mask.max(axis=1))[0], np.nonzero(mask.max(axis=0))[0]
        if len(rows):
            size = float(share.sum())
            across = float((share.sum(axis=0) * (np.arange(mw) + 0.5)).sum() / size)
            down = float((share.sum(axis=1) * (np.arange(mh) + 0.5)).sum() / size)
            out[(x, y)] = (int(cols[0]), int(rows[0]), mask[rows[0]:rows[-1] + 1, cols[0]:cols[-1] + 1],
                           across, down, size)
    return out


def main():
    game = casc.Game(sys.argv[1])
    openmap = sys.argv[2]
    text = io.open(os.path.join(openmap, "Data", "Forever", "Reveal.lua"), encoding="utf-8").read()
    toc = io.open(os.path.join(openmap, "OpenMap.toc"), encoding="utf-8").read()
    version = re.search(r"^## Version: *(\S+)", toc, re.M)
    build = re.search(r"\(build ([0-9.]+)\)", text)
    origin = "%s, its table for game build %s" % (version.group(1) if version else "version unknown",
                                                  build.group(1) if build else "unknown")
    # (a row of the table: its ID, the art's, the piece's width, height, left, top, four edges of where the
    # cursor counts as over it, a condition, flags, its areas)
    table = game.read(OVERLAYS)
    assert table, "the table of explored-area pieces isn't on this machine"
    areas = {}
    for row in wow_db2.rows(table).values():
        areas.setdefault((row[1], row[4], row[5]), [a for a in row[12] if a > 0])
    # (some of the table of areas is locked, for what isn't out yet: the rest reads)
    table = game.read(AREAS, gaps=True)
    assert table, "the table of areas isn't on this machine"
    explored_at = {area: row[11] for area, row in wow_db2.rows(table).items() if row[11] > 0}
    zones = {}
    for art, body in re.findall(r"^\t\[(\d+)\] = \{(.*)\},?\s*$", text, re.M):
        pieces = [(int(w), int(h), int(x), int(y), [int(f) for f in files.split(",")])
                  for w, h, x, y, files in re.findall(r'\["(\d+):(\d+):(-?\d+):(-?\d+)"\] = "([^"]*)"', body)]
        if pieces:
            assert len({(p[2], p[3]) for p in pieces}) == len(pieces), "art %s: two pieces at one place" % art
            zones[int(art)] = zone_masks(game, pieces)
    # The masks on pages: tallest first, in rows, a clear pixel between them.
    order = sorted(((art, key) for art in zones for key in zones[art]),
                   key=lambda item: -zones[item[0]][item[1]][2].shape[0])
    pages, places = [], {}
    x = y = row = 0
    page = np.zeros((PAGE * 4, PAGE), dtype=np.uint8)
    for art, key in order:
        mask = zones[art][key][2]
        h, w = mask.shape
        if x + w > PAGE:
            x, y, row = 0, y + row + 1, 0
        if y + h > PAGE:
            pages.append((page, PAGE))
            page, x, y, row = np.zeros((PAGE * 4, PAGE), dtype=np.uint8), 0, 0, 0
        page[y:y + h, x:x + w] = mask
        places[(art, key)] = (len(pages) + 1, x, y, w, h)
        x, row = x + w + 1, max(row, h)
    pages.append((page, max(64, 1 << int(np.ceil(np.log2(y + row))))))
    for name in os.listdir(os.path.join(ADDON, "Media")):
        if re.match(r"^Fog\d+\.tga$", name):
            os.remove(os.path.join(ADDON, "Media", name))
    lines = [HEADER % origin + "    scale = %d," % SCALE, "    pages = {"]
    for i, (page, height) in enumerate(pages):
        write_tga(os.path.join(ADDON, "Media", "Fog%d.tga" % (i + 1)), page[:height])
        lines.append('        { "Fog%d", %d, %d },' % (i + 1, PAGE, height))
    lines.append("    },")
    lines.append("    levels = {")
    row = "       "
    for art in sorted(zones):
        levels = sorted(explored_at[area] for key in zones[art] for area in areas.get((art, key[0], key[1]), [])
                        if area in explored_at)
        if levels:
            item = " [%d] = { %d, %d }," % (art, 1 if levels[0] <= STARTS else levels[0], levels[-1])
            if len(row) + len(item) > 118:
                lines.append(row)
                row = "       "
            row += item
    lines += [row, "    },"]
    named = 0
    for art in sorted(zones):
        lines.append("    [%d] = {" % art)
        row = "       "
        for key in sorted(zones[art]):
            left, top, _, across, down, size = zones[art][key]
            item = ' ["%d:%d"] = { %s, %d, %d, %.1f, %.1f, %d%s },' % (
                key[0], key[1], ", ".join(str(v) for v in places[(art, key)]), left, top, across, down,
                round(size), "".join(", %d" % a for a in areas.get((art, key[0], key[1]), [])))
            named += 1 if areas.get((art, key[0], key[1])) else 0
            if len(row) + len(item) > 118:
                lines.append(row)
                row = "       "
            row += item
        lines += [row, "    },"]
    lines += ["}", ""]
    io.open(os.path.join(ADDON, "Data", "MapFog.lua"), "w", encoding="utf-8", newline="").write("\n".join(lines))
    print("wrote Data/MapFog.lua: %d zones, %d pieces (%d with an area), %d pages %s"
          % (len(zones), len(places), named, len(pages), [(PAGE, h) for _, h in pages]))


main()
