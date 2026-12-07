"""The bosses' spots KuroKit learned in game, as entries for tools/dungeon_pins.json: the marks you set by hand on a
dungeon's map (KuroKitDB.modules.DungeonCard.placed: a floor and a place on it), and where a boss died, where the
game says where you are (.spots: a place in the world):

    python tools/dungeon_spots.py "<path to SavedVariables/KuroKit.lua>" [--write]

prints each spot; with --write, adds those tools/dungeon_pins.json doesn't have yet (a boss it has stays as it is),
each as { "boss", "floor", "x", "y", "source": "placed by hand in game, <date>" } or { "boss", "world": [x, y, z],
"source": "where it died in game, <date>" } (a mark set by hand goes first). Then run
tools/make_dungeon_maps.py again. The saved file is the game's own (WTF/Account/<account>/SavedVariables): only the
spots are read, and nothing else of it is printed.
"""
import datetime
import io
import json
import os
import sys

import lupa

HERE = os.path.dirname(os.path.abspath(__file__))
PINS = os.path.join(HERE, "dungeon_pins.json")


def spots(path):
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(io.open(path, encoding="utf-8").read())
    db = lua.globals().KuroKitDB
    card = db and db.modules and db.modules.DungeonCard
    found = {}
    for key, bosses in ((card and card.spots) or {}).items():
        for boss, at in bosses.items():
            found.setdefault(key, {})[boss] = {"world": [at.x, at.y] + ([at.z] if at.z is not None else []),
                                               "at": at.at, "how": "where it died in game"}
    for key, bosses in ((card and card.placed) or {}).items():
        for boss, at in bosses.items():
            found.setdefault(key, {})[boss] = {"floor": at.floor, "x": at.x, "y": at.y, "at": at.at,
                                               "how": "placed by hand in game"}
    return found


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    found = spots(sys.argv[1])
    pins = json.load(open(PINS, encoding="utf-8")) if os.path.exists(PINS) else {}
    added = 0
    for key, bosses in sorted(found.items()):
        for boss, spot in sorted(bosses.items()):
            day = datetime.date.fromtimestamp(spot["at"]).isoformat() if spot.get("at") else "?"
            known = any(p["boss"] == boss for p in pins.get(key, []))
            where = ("world %s" % spot["world"]) if "world" in spot else (
                "floor %s at %.4f, %.4f" % (spot["floor"], spot["x"], spot["y"]))
            print("%-28s %-30s %s, %s %s%s" % (key, boss, where, spot["how"], day, "  (in the file)" if known else ""))
            if not known:
                entry = {"boss": boss}
                entry.update({k: spot[k] for k in ("world", "floor", "x", "y") if k in spot})
                entry["source"] = "%s, %s" % (spot["how"], day)
                pins.setdefault(key, []).append(entry)
                added += 1
    if "--write" in sys.argv and added:
        io.open(PINS, "w", encoding="utf-8", newline="\n").write(json.dumps(pins, indent=2) + "\n")
        print("%d added to %s; now run tools/make_dungeon_maps.py" % (added, os.path.normpath(PINS)))


if __name__ == "__main__":
    main()
