"""Makes KuroKit/Data/DungeonMaps.lua: the maps of the inside of the dungeons, and where on them each boss is, for
the Dungeon Card (Modules/DungeonCard.lua, Modules/DungeonMap.lua).

    python tools/make_dungeon_maps.py "<game folder>" [--refresh]

Why from elsewhere: this client's own tables have no maps of the inside of a dungeon (its UiMap table holds zones,
continents and battlegrounds only), yet the pictures of the classic dungeons' maps are still in its storage (the
same files every client since has drawn them with). Which picture is which dungeon's floor, how its tiles lie, and
where on it each boss stands come from the tables of Mists of Pandaria Classic, whose Encounter Journal has the
classic dungeons, as published on wago.tools (UiMap, UiMapAssignment, UiMapXMapArt, UiMapArt, UiMapArtStyleLayer,
UiMapArtTile, UiMapGroupMember, JournalInstance, JournalEncounter, JournalEncounterXMapLoc); a boss Mists Classic
doesn't place is looked up in the retail game's journal (it has the classic raids), on the same floor. Facts only:
the pictures are referred to by their file IDs, never copied.
What stays:
  - a floor only when every tile of its picture is in this client's storage (tools/casc.py);
  - a boss's mark only where it is one of Polestar's bosses of that dungeon (tools/dungeon_bosses.py), by its
    encounter's ID or else its name: a dungeon the journal knows in a later shape (the Deadmines, Shadowfang Keep,
    Scholomance, the Scarlet Monastery) keeps only the bosses that are still the same.
  - a dungeon the game has no map of (this client's own) gets one from the game's own minimap pictures: the part
    of its terrain set in tools/dungeon_minimap.json (in terrain tiles of 533 1/3 yards: x east, y south, from the
    world's corner), drawn from its tiles' minimap pictures by file ID. Their list is the instance's WDT (Map's
    WdtFileDataID, Forever's tables on wago.tools); where this client keeps it encrypted, wago.tools' copy of the
    same build's file is read (cached). The game draws the pictures itself: it has their keys.
  - a dungeon in tools/dungeon_art.json is drawn with Santiago Reyes's maps instead (his permission for addons:
    whole, only scaled, credit shown; tools/make_dungeon_art.py makes the textures), its spots as floor, x, y.
  - plus the marks in tools/dungeon_pins.json: bosses the journals don't place, each with where the spot came from:
      { "<dungeon key>": [ { "boss": "<Polestar's name>", "floor": n, "x": 0..1, "y": 0..1, "source": "..." },
                           { "boss": "...", "world": [x, y, z], "source": "..." } ] }
    ("world" with a "floor": put on that floor; stacked floors can't be told apart by the spot alone)
    a spot in the world's coordinates (a spawn's x, y, z on the instance's map) is put on the floor whose box holds
    it. Each floor keeps its boxes (UiMapAssignment: a part of the world and where on the floor it is drawn), for
    the game to place you on it where it tells where you are.
The downloaded tables are kept in tools/.cache/wago/<product>/<build>/ (git-ignored); --refresh fetches them
again for the newest builds. The game folder is the one with .build.info in it.
"""
import collections
import csv
import io
import json
import os
import sys
import struct
import time
import urllib.error
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import casc            # noqa: E402
import dungeon_bosses  # noqa: E402

OUT = os.path.join(HERE, "..", "KuroKit", "Data", "DungeonMaps.lua")
CACHE = os.path.join(HERE, ".cache", "wago")
EXTRA = os.path.join(HERE, "dungeon_pins.json")
MINIMAP = os.path.join(HERE, "dungeon_minimap.json")
ART = os.path.join(HERE, "dungeon_art.json")
ART_PATH = "Interface\\\\AddOns\\\\KuroKit\\\\Media\\\\Dungeons\\\\"   # (as written in Lua: doubled backslashes)
ART_W, ART_H = 3000, 2000  # (his maps' size: drawn at 3:2, whatever size the texture is)
ART_LAYOUT = "art1"        # (marks set by hand on a map of another layout are set aside)
FOREVER = "wowf"          # this client on wago.tools: its Map table, its files
TILE = 1600 / 3           # yards a terrain tile
TABLES = ["UiMap", "UiMapAssignment", "UiMapXMapArt", "UiMapArt", "UiMapArtStyleLayer", "UiMapArtTile",
          "UiMapGroupMember", "JournalInstance", "JournalEncounter", "JournalEncounterXMapLoc"]
PRODUCT = "wow_classic"   # Mists of Pandaria Classic on wago.tools
RETAIL = "wow"            # the retail game: its journal, for the bosses Mists Classic doesn't place
JOURNAL = ["JournalInstance", "JournalEncounter", "JournalEncounterXMapLoc"]
DUNGEON_TYPES = {4, 6}    # a UiMap of a dungeon (4), or one standing alone (6, some floors)
AGENT = "Mozilla/5.0 (KuroKit map data generator)"


def fetch(url):
    request = urllib.request.Request(url, headers={"User-Agent": AGENT})
    with urllib.request.urlopen(request, timeout=180) as answer:
        return answer.read()


def tables(refresh, product=PRODUCT, names=TABLES):
    """A product's tables: { name: [row dict, ...] }, and the build they're of."""
    root = os.path.join(CACHE, product)
    os.makedirs(root, exist_ok=True)
    builds = sorted(os.listdir(root), key=lambda b: [int(x) for x in b.split(".")])
    if refresh or not builds:
        build = json.loads(fetch("https://wago.tools/api/builds"))[product][0]["version"]
    else:
        build = builds[-1]
    folder = os.path.join(root, build)
    os.makedirs(folder, exist_ok=True)
    out = {}
    for name in names:
        path = os.path.join(folder, name + ".csv")
        if not os.path.exists(path):
            print("fetching %s (%s)" % (name, build))
            data = fetch("https://wago.tools/db2/%s/csv?build=%s" % (name, build))
            open(path, "wb").write(data)
        out[name] = list(csv.DictReader(io.open(path, encoding="utf-8")))
    return out, build


def num(value):
    try:
        return int(value)
    except (TypeError, ValueError):
        return float(value)


def wdt_pictures(wdt):
    """A WDT's minimap pictures: (tile x, tile y) -> file ID (its MAID chunk, the 8th file of each tile)."""
    at, out = 0, {}
    while at + 8 <= len(wdt):
        tag, size = wdt[at:at + 4][::-1], struct.unpack_from("<I", wdt, at + 4)[0]
        if tag == b"MAID":
            for i in range(4096):
                picture = struct.unpack_from("<8I", wdt, at + 8 + i * 32)[7]
                if picture:
                    out[(i % 64, i // 64)] = picture
        at += 8 + size
    return out


def wago_file(fid, build):
    """A file of this client's build as wago.tools has it (decrypted), cached."""
    folder = os.path.join(CACHE, FOREVER, build, "files")
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, "%d.bin" % fid)
    if not os.path.exists(path):
        for wait in (1, 5, 15, 40):
            time.sleep(wait)
            try:
                open(path, "wb").write(fetch("https://wago.tools/api/casc/%d?version=%s" % (fid, build)))
                break
            except urllib.error.HTTPError as error:
                if error.code != 429:
                    raise
    return open(path, "rb").read()


def place(floors, wx, wy, wz=None):
    """A spot in the world (the instance map's x, y, z) -> (floor number, x, y on it); nil: no box holds it. A box:
    the world's x0, y0, z0, x1, y1, z1 and where it is drawn, u0, v0, u1, v1 (x runs north, y west: across the
    picture goes against y, down it against x). Of the boxes that hold it, the one whose floor starts nearest below
    it (floors over one another share their x and y and differ by the height they start at, z0; a z0 of -10000
    says none), then the smallest."""
    best = None
    for number, f in enumerate(floors, 1):
        if f.get("minimap"):
            # (a floor of minimap pictures: its part of the terrain, in tiles)
            tx, ty = 32 - wy / TILE, 32 - wx / TILE
            x0, y0, x1, y1 = f["region"]
            u, v = (tx - x0) / (x1 - x0), (ty - y0) / (y1 - y0)
            rank = (1e9, (x1 - x0) * (y1 - y0) * TILE * TILE)
            if 0 <= u <= 1 and 0 <= v <= 1 and (best is None or rank < best[0]):
                best = (rank, number, u, v)
            continue
        for x0, y0, z0, x1, y1, z1, u0, v0, u1, v1 in f["boxes"]:
            if x0 <= wx <= x1 and y0 <= wy <= y1 and (wz is None or z0 <= wz <= z1):
                rank = ((wz - z0) if (wz is not None and z0 > -9999) else 1e9, (x1 - x0) * (y1 - y0))
                if best is None or rank < best[0]:
                    u = u0 + (y1 - wy) / (y1 - y0) * (u1 - u0)
                    v = v0 + (x1 - wx) / (x1 - x0) * (v1 - v0)
                    best = (rank, number, u, v)
    return best and best[1:]


def fold(name):
    return "".join(c for c in (name or "").lower() if c.isalnum())


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    folder = sys.argv[1]
    t, build = tables("--refresh" in sys.argv)
    rt, retail = tables("--refresh" in sys.argv, RETAIL, JOURNAL)
    ft, forever = tables("--refresh" in sys.argv, FOREVER, ["Map"])
    wdt_of = {num(x["ID"]): num(x["WdtFileDataID"]) for x in ft["Map"]}
    minimap = json.load(open(MINIMAP, encoding="utf-8")) if os.path.exists(MINIMAP) else {}
    game = casc.Game(folder)
    game._root()
    dungeons = dungeon_bosses.read(folder)
    extra = json.load(open(EXTRA, encoding="utf-8")) if os.path.exists(EXTRA) else {}
    artwork = json.load(open(ART, encoding="utf-8")) if os.path.exists(ART) else {"maps": {}}

    uimap = {num(r["ID"]): r for r in t["UiMap"]}
    on_map = collections.defaultdict(set)              # instance map -> its dungeon UiMaps
    boxes = collections.defaultdict(list)              # (UiMap, instance map) -> its boxes in the world
    for r in t["UiMapAssignment"]:
        ui = num(r["UiMapID"])
        if ui in uimap and num(uimap[ui]["Type"]) in DUNGEON_TYPES:
            on_map[num(r["MapID"])].add(ui)
            box = [round(num(r["Region_%d" % i]), 1) for i in range(6)] + \
                [round(num(r[k]), 4) for k in ("UiMin_0", "UiMin_1", "UiMax_0", "UiMax_1")]
            u0, v0, u1, v1 = box[6:]
            if not (0 <= u0 < u1 <= 1 and 0 <= v0 < v1 <= 1):
                continue  # (a stand-in box over the whole world, drawn off the picture)
            if box not in boxes[(ui, num(r["MapID"]))]:
                boxes[(ui, num(r["MapID"]))].append(box)
    art_of = {}
    for r in t["UiMapXMapArt"]:
        if num(r["PhaseID"]) == 0 or num(r["UiMapID"]) not in art_of:
            art_of[num(r["UiMapID"])] = num(r["UiMapArtID"])
    style_of = {num(r["ID"]): num(r["UiMapArtStyleID"]) for r in t["UiMapArt"]}
    layer = {num(r["UiMapArtStyleID"]): r for r in t["UiMapArtStyleLayer"] if num(r["LayerIndex"]) == 0}
    tiles = collections.defaultdict(dict)
    for r in t["UiMapArtTile"]:
        if num(r["LayerIndex"]) == 0:
            tiles[num(r["UiMapArtID"])][(num(r["RowIndex"]), num(r["ColIndex"]))] = num(r["FileDataID"])
    floor_name, floor_index = {}, {}
    for r in t["UiMapGroupMember"]:
        floor_name[num(r["UiMapID"])] = r["Name_lang"]
        floor_index[num(r["UiMapID"])] = num(r["FloorIndex"])
    # (each journal's encounters, with their instance's map and their spots: Mists Classic's first)
    journals = []
    for source in (t, rt):
        instance_of = {num(x["ID"]): num(x["MapID"]) for x in source["JournalInstance"]}
        spots = collections.defaultdict(list)          # journal encounter -> [(uimap, x, y)]
        encounters = []
        for x in source["JournalEncounter"]:
            jid = num(x["ID"])
            encounters.append((num(x["OrderIndex"]), jid, x, instance_of.get(num(x["JournalInstanceID"]))))
            if num(x["UiMapID"]) and (num(x["Map_0"]) or num(x["Map_1"])):
                spots[jid].append((num(x["UiMapID"]), num(x["Map_0"]), num(x["Map_1"])))
        for x in source["JournalEncounterXMapLoc"]:
            spots[num(x["JournalEncounterID"])].append((num(x["UiMapID"]), num(x["Map_0"]), num(x["Map_1"])))
        journals.append((sorted(encounters, key=lambda e: (e[0], e[1])), spots))

    here_cache = {}

    def here(fid):
        if fid not in here_cache:
            here_cache[fid] = fid in game.root and game.read(fid) is not None
        return here_cache[fid]

    out, report = [], []
    for d in dungeons:
        m = d["map"]
        floors = []
        for ui in sorted(on_map.get(m, ()), key=lambda u: (floor_index.get(u, 99), u)):
            art = art_of.get(ui)
            style = layer.get(style_of.get(art))
            grid = tiles.get(art)
            if not (style and grid):
                continue
            rows = max(r for r, _ in grid) + 1
            cols = max(c for _, c in grid) + 1
            fids = [grid.get((r, c)) for r in range(rows) for c in range(cols)]
            if not all(fids) or not all(here(f) for f in fids):
                continue
            floors.append({"ui": ui, "name": floor_name.get(ui) or uimap[ui]["Name_lang"],
                           "w": num(style["LayerWidth"]), "h": num(style["LayerHeight"]),
                           "tw": num(style["TileWidth"]), "th": num(style["TileHeight"]),
                           "cols": cols, "rows": rows, "tiles": fids, "boxes": boxes.get((ui, m), [])})
        if not floors and d["key"] in minimap and wdt_of.get(m):
            wdt = game.read(wdt_of[m]) or wago_file(wdt_of[m], forever)
            pictures = wdt_pictures(wdt)
            for part in minimap[d["key"]]:
                x0, y0, x1, y1 = part["region"]
                inside = {xy: fid for xy, fid in pictures.items()
                          if x0 - 1 < xy[0] < x1 and y0 - 1 < xy[1] < y1}
                if inside:
                    floors.append({"name": part.get("name") or d["name"], "minimap": True,
                                   "region": [x0, y0, x1, y1], "tiles": inside})
        layout = None
        if d["key"] in artwork["maps"]:
            # (a dungeon Santiago Reyes has drawn: his maps instead, whole, one texture a floor; tools/dungeon_art.json
            # and tools/make_dungeon_art.py. Spots on them come from dungeon_pins.json, as floor, x, y.)
            floors = [{"name": a["name"], "art": a["file"], "w": ART_W, "h": ART_H}
                      for a in artwork["maps"][d["key"]]]
            layout = ART_LAYOUT
        if not floors:
            report.append("%-28s no map in this client" % d["key"])
            continue
        index = {f["ui"]: i + 1 for i, f in enumerate(floors) if "ui" in f}
        by_encounter = {b["encounter"]: b for b in d["bosses"] if b.get("encounter")}
        by_name = {fold(b["name"]): b for b in d["bosses"]}
        pins, unplaced = [], []
        placed = set()
        for encounters, spots in journals:
            for _, jid, row, on in encounters:
                if on != m:
                    continue
                boss = by_encounter.get(num(row["DungeonEncounterID"])) or by_name.get(fold(row["Name_lang"]))
                if not boss:
                    unplaced.append(row["Name_lang"])
                    continue
                for ui, x, y in spots.get(jid, ()):
                    if ui in index and boss["name"] not in placed and 0 < x < 1 and 0 < y < 1:
                        pins.append({"floor": index[ui], "x": round(x, 4), "y": round(y, 4),
                                     "boss": boss["name"]})
                        placed.add(boss["name"])
        for pin in extra.get(d["key"], []):
            if pin["boss"] in placed:
                continue
            if "world" in pin and layout:
                report.append("  ! %s: %s's world spot can't go on a drawn map" % (d["key"], pin["boss"]))
                continue
            if "world" in pin:
                # (a floor given with it: put on that floor; floors stacked over one another can't be told apart
                # by the spot alone)
                if "floor" in pin and pin["floor"] <= len(floors):
                    got = place([floors[pin["floor"] - 1]], *pin["world"][:2])
                    spot = got and (pin["floor"], got[1], got[2])
                else:
                    spot = place(floors, *pin["world"])
                if not spot:
                    report.append("  ! %s: %s's world spot is on none of its floors" % (d["key"], pin["boss"]))
                    continue
                floor, x, y = spot
            else:
                floor, x, y = pin.get("floor", 1), pin["x"], pin["y"]
            if floor <= len(floors):
                pins.append({"floor": floor, "x": round(x, 4), "y": round(y, 4), "boss": pin["boss"]})
                placed.add(pin["boss"])
        missing = [b["name"] for b in d["bosses"] if b["name"] not in placed and not b.get("role")]
        out.append({"key": d["key"], "map": m, "name": d["name"], "floors": floors, "pins": pins,
                    "layout": layout})
        report.append("%-28s %d floor(s)%s, %2d of %2d bosses placed%s" % (
            d["key"], len(floors), " from minimap pictures" if floors[0].get("minimap") else
            " (Santiago Reyes's maps)" if layout else "",
            len(pins), len(d["bosses"]),
            ("; not placed: " + ", ".join(missing)) if missing else ""))

    lua = ['-- The maps of the inside of the dungeons and where on them each boss is: for the Dungeon Card.',
           '-- Made by tools/make_dungeon_maps.py; do not edit by hand (bosses the journal does not place go in',
           ('-- tools/dungeon_pins.json); for game version %s. The floors and the bosses\' spots from the tables of'
            % game.version),
           '-- Mists of Pandaria Classic build %s and retail build %s (wago.tools); the pictures by their file' % (
               build, retail),
           '-- IDs in this client.',
           '--   ns.DungeonMaps[instance map] = { key, floors = { { name, w, h (the picture, px), tw, th (a tile),',
           '--       cols, rows, tiles = { file ID, ... row by row }, boxes = { { x0, y0, z0, x1, y1, z1, u0, v0,',
           '--       u1, v1 }: a part of the world (x north, y west) and where on the floor it is drawn } } },',
           '--       pins = { { floor, x, y (0..1), boss } } }',
           '--   a floor of the game\'s minimap pictures (a dungeon it has no map of): { name, minimap = true,',
           '--       region = { x0, y0, x1, y1 } (terrain tiles: x east, y south),',
           '--       tiles = { [x * 64 + y] = file ID } }',
           '--   a dungeon with layout = "%s": its floors are Santiago Reyes\'s maps (Atlas de Azeroth: Forever,' % (
               ART_LAYOUT),
           '--       used whole as his terms ask; Media/Dungeons/NOTICE.md): { name, art = texture, w, h }; its pins',
           '--       are on those maps; credit = the line shown with them',
           'local _, ns = ...', 'ns.DungeonMaps = {']
    for d in out:
        lua.append('    [%d] = { key = "%s", -- %s' % (d["map"], d["key"], d["name"]))
        if d["layout"]:
            lua.append('        layout = "%s", credit = %s,' % (d["layout"], json.dumps(artwork["credit"])))
        lua.append('        floors = {')
        for f in d["floors"]:
            if f.get("art"):
                lua.append('            { name = %s, w = %d, h = %d,' % (json.dumps(f["name"]), f["w"], f["h"]))
                lua.append('                art = "%s%s" },' % (ART_PATH, f["art"]))
                continue
            if f.get("minimap"):
                lua.append('            { name = %s, minimap = true, region = { %s },'
                           % (json.dumps(f["name"]), ", ".join("%g" % v for v in f["region"])))
                lua.append('                tiles = {')
                items = ["[%d] = %d" % (x * 64 + y, fid) for (x, y), fid in sorted(f["tiles"].items())]
                for i in range(0, len(items), 5):
                    lua.append('                    %s,' % ", ".join(items[i:i + 5]))
                lua.append('                } },')
                continue
            lua.append('            { name = %s, w = %d, h = %d, tw = %d, th = %d, cols = %d, rows = %d,'
                       % (json.dumps(f["name"]), f["w"], f["h"], f["tw"], f["th"], f["cols"], f["rows"]))
            lua.append('                tiles = {')
            for row in range(f["rows"]):
                part = f["tiles"][row * f["cols"]:(row + 1) * f["cols"]]
                lua.append('                    %s,' % ", ".join(str(x) for x in part))
            lua.append('                },')
            lua.append('                boxes = {')
            for b in f["boxes"]:
                lua.append('                    { %s },' % ", ".join(("%g" % v) for v in b))
            lua.append('                } },')
        lua.append('        },')
        lua.append('        pins = {')
        for p in d["pins"]:
            lua.append('            { floor = %d, x = %s, y = %s, boss = %s },'
                       % (p["floor"], p["x"], p["y"], json.dumps(p["boss"])))
        lua.append('        },')
        lua.append('    },')
    lua.append('}')
    io.open(OUT, "w", encoding="utf-8", newline="\n").write("\n".join(lua) + "\n")
    for line in report:
        print(line)
    print("%d dungeons with a map -> %s" % (len(out), os.path.normpath(OUT)))


if __name__ == "__main__":
    main()
