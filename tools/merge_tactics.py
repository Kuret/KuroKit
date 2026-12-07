"""Puts the tactics writers' answers into KuroKit/Data/DungeonTactics.lua, and checks the whole file:

    python tools/merge_tactics.py "<game folder>" <folder> [--write]

<folder> holds out_*.lua files, each a run of dungeon blocks as the brief asks for:
    -- <Name> (<levels>)
    D["<dungeon key>"] = {
        ["<boss name>"] = { "line", "line", tank = "...", heal = "...", dps = "..." },
    }
A dungeon's block replaces the one the file has (a writer rewrites a dungeon whole, keeping what still holds);
a new dungeon's is added, in Polestar's order. Then the result is checked: it loads as Lua, every dungeon key and
boss name is Polestar's (tools/dungeon_bosses.py), plain ASCII, lines of at most 120 characters, one to three
general lines and short role notes. Without --write it only reports; with it, the file is written when nothing
fatal was found (an unknown dungeon or boss, a line too long, Lua that doesn't load).
"""
import glob
import io
import os
import re
import sys

import lupa

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import dungeon_bosses  # noqa: E402

DATA = os.path.join(HERE, "..", "KuroKit", "Data", "DungeonTactics.lua")
LF = "\n"
BLOCK = re.compile(r'((?:^--[^\n]*\n)*)^D\["([^"]+)"\] = \{\n.*?^\}\n', re.M | re.S)


def blocks(text):
    """{ key: block text (with its comment lines) }, in order, and the text before the first."""
    found = {}
    first = None
    for m in BLOCK.finditer(text):
        first = m.start() if first is None else first
        found[m.group(2)] = m.group(0).rstrip() + LF
    head = text[:first] if first is not None else text
    return found, head


def check(text, dungeons):
    """[(fatal, message)]"""
    problems = []
    for n, line in enumerate(text.split(LF), 1):
        if len(line) > 120:
            problems.append((True, "line %d: %d characters" % (n, len(line))))
        if any(ord(c) > 126 for c in line):
            problems.append((True, "line %d: not plain ASCII: %s" % (n, line.strip()[:60])))
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    ns = lua.eval("{}")
    try:
        lua.execute("return function(src, ns) assert(load(src, 'DungeonTactics'))('KuroKit', ns) end")(text, ns)
    except Exception as error:  # noqa: BLE001 (lupa raises its own error kinds)
        return problems + [(True, "doesn't load: %s" % error)]
    by_key = {d["key"]: d for d in dungeons}
    count = 0
    for key, bosses in ns.DungeonTactics.items():
        if key not in by_key:
            problems.append((True, "unknown dungeon %s" % key))
            continue
        names = {b["name"] for b in by_key[key]["bosses"]}
        for boss, notes in bosses.items():
            count += 1
            if boss not in names:
                problems.append((True, "%s: unknown boss %r" % (key, boss)))
            general = [notes[i] for i in range(1, 10) if notes[i] is not None]
            if not 1 <= len(general) <= 3:
                problems.append((False, "%s/%s: %d general lines" % (key, boss, len(general))))
            for said in general:
                if len(said) > 110:
                    problems.append((False, "%s/%s: a long line (%d)" % (key, boss, len(said))))
            for role in ("tank", "heal", "dps"):
                if notes[role] is not None and len(notes[role]) > 100:
                    problems.append((False, "%s/%s: a long %s note (%d)" % (key, boss, role, len(notes[role]))))
            for field in notes.keys():
                if not (isinstance(field, int) or field in ("tank", "heal", "dps")):
                    problems.append((True, "%s/%s: unknown field %s" % (key, boss, field)))
    print("%d bosses with notes in %d dungeons" % (count, len(list(ns.DungeonTactics.keys()))))
    return problems


def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    dungeons = dungeon_bosses.read(sys.argv[1])
    text = io.open(DATA, encoding="utf-8").read().replace("\r\n", LF)
    have, head = blocks(text)
    new = {}
    for path in sorted(glob.glob(os.path.join(sys.argv[2], "out_*.lua"))):
        got, _ = blocks(io.open(path, encoding="utf-8").read().replace("\r\n", LF) + LF)
        print("%s: %s" % (os.path.basename(path), ", ".join(got) or "no dungeon blocks"))
        new.update(got)
    have.update(new)
    order = [d["key"] for d in dungeons]
    keys = sorted(have, key=lambda k: order.index(k) if k in order else len(order))
    result = head.rstrip() + LF + LF + (LF).join(have[k] for k in keys)
    problems = check(result, dungeons)
    for fatal, message in problems:
        print("  %s %s" % ("!" if fatal else "-", message))
    if "--write" in sys.argv:
        if any(fatal for fatal, _ in problems):
            raise SystemExit("not written: fix the ! problems first")
        io.open(DATA, "w", encoding="utf-8", newline=LF).write(result)
        print("written: %s (%d dungeons replaced or added)" % (os.path.normpath(DATA), len(new)))


if __name__ == "__main__":
    main()
