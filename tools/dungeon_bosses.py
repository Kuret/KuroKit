"""Polestar's dungeons and their bosses, read from the installed Polestar_Codex (its Dungeons*.lua pages), the
same data the Dungeon Card shows in game (Polestar.Dungeons.Get / Bosses):

    python tools/dungeon_bosses.py "<game folder>" [out.json]

prints a line per dungeon (key, name, levels, how many bosses; "new" for this client's own) and, given a file
name, writes them all as JSON: [{ key, name, kind, forever, minLevel, maxLevel, map, zoneName, bosses: [{ order,
name, npc, object, level, role, encounter, loot }] }]. Imported by tools/make_dungeon_maps.py and
tools/tactics_check.py. Nothing is downloaded.
"""
import glob
import json
import os
import sys

import lupa

FLAVOR = "_forever_"


def _plain(value):
    """A Lua value as Python: tables with keys 1..n are lists, other tables dicts."""
    if lupa.lua_type(value) != "table":
        return value
    keys = list(value.keys())
    if keys and all(isinstance(k, int) for k in keys) and sorted(keys) == list(range(1, len(keys) + 1)):
        return [_plain(value[k]) for k in range(1, len(keys) + 1)]
    if not keys:
        return []
    return {k: _plain(v) for k, v in value.items()}


def read(game):
    """The dungeons, sorted by level then name."""
    folder = os.path.join(game, FLAVOR, "Interface", "AddOns", "Polestar_Codex")
    files = sorted(glob.glob(os.path.join(folder, "Dungeons*.lua")))
    if not files:
        raise SystemExit("no Polestar_Codex dungeon pages in %s" % folder)
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    run = lua.execute(r"""
        local summaries, sources = {}, {}
        Polestar = { Dungeons = { Register = function(group, a, b)
            if group == "dungeon" then
                for k, v in pairs(a or {}) do summaries[k] = v end
                for k, v in pairs(b or {}) do sources[k] = v end
            end
        end } }
        return function(src, name)
            assert(load(src, name))()
            local out = {}
            for key, s in pairs(summaries) do
                local fn = sources[key] and load(sources[key], key, "t", {})
                local ok, page = false, nil
                if fn then ok, page = pcall(fn) end
                out[key] = { summary = s, bosses = ok and type(page) == "table" and page.bosses or {} }
            end
            return out
        end
    """)
    found = {}
    for path in files:
        got = run(open(path, encoding="utf-8").read(), os.path.basename(path))
        for key, entry in got.items():
            s, bosses = _plain(entry["summary"]), _plain(entry["bosses"])
            found[key] = {
                "key": key, "name": s.get("name") or key, "kind": s.get("kind") or "dungeon",
                "forever": bool(s.get("forever")), "minLevel": s.get("minLevel"), "maxLevel": s.get("maxLevel"),
                "map": s.get("map"), "zoneName": s.get("zoneName"),
                "bosses": [{k: b.get(k) for k in ("order", "name", "npc", "object", "level", "role", "encounter",
                                                  "loot")} for b in (bosses or [])],
            }
    return sorted(found.values(), key=lambda d: (d["minLevel"] or 99, d["name"]))


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    dungeons = read(sys.argv[1])
    for d in dungeons:
        print("%-28s %-30s %s-%s %2d bosses%s" % (d["key"], d["name"], d["minLevel"], d["maxLevel"], len(d["bosses"]),
                                                 "  new" if d["forever"] else ""))
    if len(sys.argv) > 2:
        json.dump(dungeons, open(sys.argv[2], "w", encoding="utf-8"), indent=1)
        print("written:", sys.argv[2])


if __name__ == "__main__":
    main()
