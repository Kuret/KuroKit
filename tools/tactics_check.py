"""What the Dungeon Card's notes (KuroKit/Data/DungeonTactics.lua) lack against Polestar's dungeons as installed:

    python tools/tactics_check.py "<game folder>" [--batches <folder> [--all]]

prints the dungeons without any notes, the bosses without notes (encounters first; rares, optional and event
bosses after), and notes for bosses Polestar no longer has (renamed or gone). With --batches, writes the work for
the tactics writers there: in_<n>.json, a few dungeons each ({ dungeon, name, levels, forever_new, bosses:
[{ npc, object, name, level, role, has_notes }] }), the dungeons with something missing, or every dungeon with
--all (a refresh from the newest guides). The brief they follow is the kurokit-dungeons skill's
references/tactics-brief.md; tools/merge_tactics.py puts their answers in.
"""
import json
import os
import sys

import lupa

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import dungeon_bosses  # noqa: E402

DATA = os.path.join(HERE, "..", "KuroKit", "Data", "DungeonTactics.lua")
PER_BATCH = 90            # bosses a batch, about what one writer covers well


def tactics(path=DATA):
    """{ dungeon key: { boss name: notes } } as the data file has them."""
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    ns = lua.eval("{}")
    lua.execute("return function(src, ns) assert(load(src, 'DungeonTactics'))('KuroKit', ns) end")(
        open(path, encoding="utf-8").read(), ns)
    out = {}
    for key, bosses in (ns.DungeonTactics or {}).items():
        out[key] = {name: notes for name, notes in bosses.items()}
    return out


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    dungeons = dungeon_bosses.read(sys.argv[1])
    have = tactics()
    keys = {d["key"] for d in dungeons}
    work, missing_total = [], 0
    for d in dungeons:
        notes = have.get(d["key"], {})
        names = {b["name"] for b in d["bosses"]}
        missing = [b for b in d["bosses"] if b["name"] not in notes]
        main_missing = [b["name"] for b in missing if not b.get("role")]
        side_missing = [b["name"] for b in missing if b.get("role")]
        gone = sorted(set(notes) - names)
        missing_total += len(missing)
        if not notes:
            print("%-28s NO NOTES (%d bosses)%s" % (d["key"], len(d["bosses"]), "  new" if d["forever"] else ""))
        elif main_missing or gone:
            print("%-28s %d of %d with notes%s%s" % (
                d["key"], len(notes), len(d["bosses"]),
                ("; encounters without: " + ", ".join(main_missing)) if main_missing else "",
                ("; notes for bosses no longer there: " + ", ".join(gone)) if gone else ""))
        if side_missing and "--verbose" in sys.argv:
            print("%-28s   rares/optional without: %s" % ("", ", ".join(side_missing)))
        if "--all" in sys.argv or main_missing or not notes or gone:
            work.append({"dungeon": d["key"], "name": d["name"], "levels": "%s-%s" % (d["minLevel"], d["maxLevel"]),
                         "forever_new": d["forever"],
                         "bosses": [{"npc": b.get("npc"), "object": b.get("object"), "name": b["name"],
                                     "level": b.get("level"), "role": b.get("role"),
                                     "has_notes": b["name"] in notes} for b in d["bosses"]]})
    for key in sorted(set(have) - keys):
        print("%-28s notes for a dungeon Polestar no longer has" % key)
    print("%d dungeons, %d with notes; %d bosses without notes (rares and optional ones included)"
          % (len(dungeons), sum(1 for d in dungeons if have.get(d["key"])), missing_total))
    if "--batches" in sys.argv:
        folder = sys.argv[sys.argv.index("--batches") + 1]
        os.makedirs(folder, exist_ok=True)
        batches, size = [[]], 0
        for entry in work:
            if size and size + len(entry["bosses"]) > PER_BATCH:
                batches.append([])
                size = 0
            batches[-1].append(entry)
            size += len(entry["bosses"])
        for n, batch in enumerate(b for b in batches if b):
            path = os.path.join(folder, "in_%d.json" % (n + 1))
            json.dump(batch, open(path, "w", encoding="utf-8"), indent=1)
            print("written: %s (%s)" % (path, ", ".join(e["dungeon"] for e in batch)))


if __name__ == "__main__":
    main()
