"""The bosses' spots KuroKit learned in game, as entries for tools/dungeon_pins.json: the marks set by hand on a
dungeon's map (a floor and a place on it), and where a boss died, where the game says where you are (a place in the
world). From your own saved variables, or from lines other players shared (/kk dungeoncard share, pasted in the
repository's "Boss spots" issue form):

    python tools/dungeon_spots.py "<path to SavedVariables/KuroKit.lua>" [--write]
    python tools/dungeon_spots.py --text <file with the pasted line(s)> [--from "issue #12"] [--write]

prints each spot; with --write, adds those tools/dungeon_pins.json doesn't have yet (a boss it has stays as it is),
each as { "boss", "floor", "x", "y", "source": "placed by hand in game, <date>" } or { "boss", "world": [x, y, z],
"source": "where it died in game, <date>" } (a mark set by hand goes first); a shared one's source says so and where
it came from. Then run tools/make_dungeon_maps.py again.

Your saved file is the game's own (WTF/Account/<account>/SavedVariables): only the spots are read, and nothing else of
it is printed. A shared line is somebody else's text: it is only parsed (never run), and a spot is taken only where
its dungeon and boss are Polestar's (tools/dungeon_bosses.py) and its numbers are in range; the rest is reported and
left out.
A dungeon drawn with Santiago Reyes's maps (tools/dungeon_art.json) has a layout: a mark set by hand counts only on
that layout (one set on the maps it had before is set aside), and a spot in the world can't go on it (left out).
"""
import datetime
import io
import json
import os
import re
import sys

import lupa

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
PINS = os.path.join(HERE, "dungeon_pins.json")
GAME = "C:/Games/World of Warcraft"
MARKER = re.compile(r"KuroKit boss spots 1 \(v([0-9.]{1,12})\):\s*(.*)")
NUMBER = re.compile(r"^-?\d{1,6}(\.\d{1,6})?$")


def layouts():
    """{ dungeon key: its maps' layout } for the dungeons drawn with Santiago Reyes's maps."""
    from make_dungeon_maps import ART, ART_LAYOUT
    art = json.load(open(ART, encoding="utf-8")) if os.path.exists(ART) else {"maps": {}}
    return {key: ART_LAYOUT for key in art["maps"]}


def spots(path):
    """Your own saved variables: { key: { boss: spot } }."""
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(io.open(path, encoding="utf-8").read())
    db = lua.globals().KuroKitDB
    card = db and db.modules and db.modules.DungeonCard
    found, layout = {}, layouts()
    for key, bosses in ((card and card.spots) or {}).items():
        if key in layout:
            continue   # (a spot in the world: none on a drawn map)
        for boss, at in bosses.items():
            found.setdefault(key, {})[boss] = {"world": [at.x, at.y] + ([at.z] if at.z is not None else []),
                                               "at": at.at, "how": "where it died in game"}
    for key, bosses in ((card and card.placed) or {}).items():
        for boss, at in bosses.items():
            if at.layout != layout.get(key):
                print("  set aside (placed on the maps %s had before): %s" % (key, boss))
                continue
            found.setdefault(key, {})[boss] = {"floor": at.floor, "x": at.x, "y": at.y, "at": at.at,
                                               "how": "placed by hand in game"}
    return found


def shared(path, where):
    """Lines other players shared: { key: { boss: spot } }, only what checks out; the rest printed and left out."""
    import dungeon_bosses
    known = {d["key"]: {b["name"] for b in d["bosses"]} for d in dungeon_bosses.read(GAME)}
    found, refused, layout = {}, [], layouts()
    for raw in io.open(path, encoding="utf-8", errors="replace").read().splitlines():
        m = MARKER.search(raw.strip()[:20000])
        if not m:
            continue
        version = m.group(1)
        for entry in m.group(2).split(";"):
            fields = [f.strip() for f in entry.split("~")]
            if not entry.strip():
                continue
            # (a mark on a drawn map says its layout last; on the game's own pictures, nothing)
            said = fields.pop() if len(fields) == 7 and fields[2] == "p" else None
            if fields and fields[0] in layout and (fields[2:3] == ["d"] or said != layout[fields[0]]):
                refused.append("%s  (not on this dungeon's current maps)" % entry.strip()[:80])
                continue
            if said is not None and said != layout.get(fields[0]):
                refused.append(entry.strip()[:80])
                continue
            ok = len(fields) == 6 and fields[0] in known and fields[1] in known[fields[0]] \
                and fields[2] in ("p", "d") and all(NUMBER.match(f) for f in fields[3:])
            if ok:
                a, b, c = (float(f) for f in fields[3:])
                if fields[2] == "p":
                    ok = a == int(a) and 1 <= a <= 20 and 0 <= b <= 1 and 0 <= c <= 1
                else:
                    ok = all(abs(v) <= 20000 for v in (a, b, c))
            if not ok:
                refused.append(entry.strip()[:80])
                continue
            how = "placed by hand" if fields[2] == "p" else "where it died"
            spot = {"how": "%s in game, shared by a player%s (KuroKit v%s)" % (
                how, where and (" in " + where), version)}
            if fields[2] == "p":
                spot.update({"floor": int(a), "x": round(b, 4), "y": round(c, 4)})
            else:
                spot["world"] = [round(a, 1), round(b, 1), round(c, 1)]
            found.setdefault(fields[0], {})[fields[1]] = spot
    for r in refused:
        print("  left out (not a known dungeon and boss, or numbers out of range): %s" % r)
    return found


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    if sys.argv[1] == "--text":
        where = sys.argv[sys.argv.index("--from") + 1] if "--from" in sys.argv else ""
        found = shared(sys.argv[2], where)
    else:
        found = spots(sys.argv[1])
    pins = json.load(open(PINS, encoding="utf-8")) if os.path.exists(PINS) else {}
    added = 0
    for key, bosses in sorted(found.items()):
        for boss, spot in sorted(bosses.items()):
            day = datetime.date.fromtimestamp(spot["at"]).isoformat() if spot.get("at") else None
            known = any(p["boss"] == boss for p in pins.get(key, []))
            place = ("world %s" % spot["world"]) if "world" in spot else (
                "floor %s at %.4f, %.4f" % (spot["floor"], spot["x"], spot["y"]))
            print("%-28s %-30s %s, %s%s%s" % (key, boss, place, spot["how"], (" " + day) if day else "",
                                              "  (in the file)" if known else ""))
            if not known:
                entry = {"boss": boss}
                entry.update({k: spot[k] for k in ("world", "floor", "x", "y") if k in spot})
                entry["source"] = "%s%s" % (spot["how"], (", " + day) if day else "")
                pins.setdefault(key, []).append(entry)
                added += 1
    if "--write" in sys.argv and added:
        io.open(PINS, "w", encoding="utf-8", newline="\n").write(json.dumps(pins, indent=2) + "\n")
        print("%d added to %s; now run tools/make_dungeon_maps.py" % (added, os.path.normpath(PINS)))


if __name__ == "__main__":
    main()
