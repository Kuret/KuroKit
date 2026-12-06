"""Checks what KuroKit takes for granted about code it doesn't own: the game's
interface and the other addons it works with. Run it after a game patch or
after another addon was updated, before trusting KuroKit again.

    tools/.venv/Scripts/python.exe -I tools/check_upstream.py <game folder> [--flavor _forever_] [--accept]

Three kinds of check:

  1. Versions. The game's build (.build.info) and the versions of the addons
     named in tools/upstream.json, against what they were when the checks
     were last accepted (tools/upstream.lock.json).
  2. Names. Everything in KuroKit's Lua that names something it doesn't
     make itself (every global it reads, a hooked function or method, a
     frame template, a C_ function, an event, an Enum member) has to occur
     somewhere in Blizzard's own interface code, as exported by the game
     (its console's ExportInterfaceFiles code; the folder
     BlizzardInterfaceCode next to Interface), or else in the code of the addons the contracts
     name. That export is only as new as the last time it was made: the
     script says when the game's program is newer than it, and then a
     change of Blizzard's can't be seen yet.
  3. Contracts (tools/upstream.json). What a module was written against in
     other people's code. Either exact pieces ("file" and "has": a line of
     Polestar's layout code, a line of Blizzard's bag frame), each of which
     has to be in its file still, word for word; or names ("names": the
     functions and fields KuroKit asks another addon for), each of which
     has to occur somewhere in that addon's folders. A contract that fails
     doesn't mean KuroKit is broken, only that the code it leans on
     changed: read that code again.

Plus the generated data (KuroKit/Data): which game build each was made for.

A name that isn't found is only reported when it was found before: what is
missing when the checks are accepted (--accept; names the search is too
simple for) is kept in the lock and not reported again.

Exit code 1 when something new is missing or a contract fails.
"""
import datetime
import glob
import io
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.join(HERE, "..", "KuroKit")
CONTRACTS = os.path.join(HERE, "upstream.json")
LOCK = os.path.join(HERE, "upstream.lock.json")
EXPORT = ("Start the game with -console, at the login screen open the console (the ` key) and type: "
          "ExportInterfaceFiles code ; then run this again")
WORD = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")

# What in KuroKit's Lua names something of Blizzard's: (kind, pattern, which groups are the names).
USES = [
    ("hooked function", re.compile(r'hooksecurefunc\(\s*"([A-Za-z_]\w*)"'), (1,)),
    ("hooked method", re.compile(r'hooksecurefunc\(\s*[A-Za-z_][\w.:()]*\s*,\s*"([A-Za-z_]\w*)"'), (1,)),
    ("hooked script", re.compile(r':HookScript\(\s*"(On[A-Za-z]+)"'), (1,)),
    ("template", re.compile(r'CreateFrame\([^()\n]*,\s*"([A-Za-z0-9_, ]*Template[A-Za-z0-9_, ]*)"'), (1,)),
    ("API", re.compile(r"\b(C_[A-Z]\w*)\.([A-Za-z_]\w*)"), (1, 2)),
    ("event", re.compile(r'(?:ns:On|RegisterEvent|RegisterUnitEvent)\(\s*"([A-Z][A-Z0-9_]+)"'), (1,)),
    ("enum", re.compile(r"\bEnum\.([A-Za-z]\w*)\.([A-Za-z]\w*)"), (1, 2)),
    ("global", re.compile(r'\b_G\.([A-Za-z_]\w*)|rawget\(\s*_G\s*,\s*"([A-Za-z_]\w*)"'), (1, 2)),
]


def read(path):
    return io.open(path, encoding="utf-8", errors="replace").read()


def day(time):
    return datetime.date.fromtimestamp(time).isoformat()


def build_of(game):
    rows = read(os.path.join(game, ".build.info")).strip().split("\n")
    names = [name.split("!")[0] for name in rows[0].split("|")]
    for row in rows[1:]:
        fields = dict(zip(names, row.split("|")))
        if fields.get("Active") == "1":
            return fields.get("Version")


def toc_version(addons, folder):
    for toc in sorted(glob.glob(os.path.join(addons, folder, "*.toc"))):
        found = re.search(r"^## Version: *(\S+)", read(toc), re.M)
        if found:
            return found.group(1)
    return None if not os.path.isdir(os.path.join(addons, folder)) else "(no version)"


def kurokit_uses():
    """{ name: (kind, 'file:line') } for everything KuroKit's Lua names of Blizzard's."""
    uses = {}
    for path in sorted(glob.glob(os.path.join(ADDON, "**", "*.lua"), recursive=True)):
        rel = os.path.relpath(path, ADDON).replace("\\", "/")
        if rel.startswith("Data/"):
            continue
        for number, line in enumerate(read(path).split("\n"), 1):
            if line.lstrip().startswith("--"):
                continue
            for kind, pattern, groups in USES:
                for found in pattern.finditer(line):
                    for group in groups:
                        for name in re.split(r"[,\s]+", found.group(group) or ""):
                            if name:
                                uses.setdefault(name, (kind, "%s:%d" % (rel, number)))
    for name, where in global_reads().items():
        uses.setdefault(name, ("global", where))
    return {name: use for name, use in uses.items() if not name.startswith("KuroKit")}


def global_reads():
    """{ name: 'file:line' } for every global KuroKit's compiled Lua reads (the way tools/check.py finds them)."""
    sys.path.insert(0, HERE)
    import check
    from lupa import lua51
    dump = lua51.LuaRuntime(encoding=None).eval(
        "function(src, name) local f = loadstring(src, name) return f and string.dump(f) end")
    reads = {}
    for path in sorted(glob.glob(os.path.join(ADDON, "**", "*.lua"), recursive=True)):
        rel = os.path.relpath(path, ADDON).replace(os.sep, "/")
        if rel.startswith("Data/"):
            continue
        dumped = dump(io.open(path, "rb").read(), ("@" + rel).encode())
        if not dumped:
            continue  # (a file that doesn't compile is tools/check.py's to report)
        for op, name, line in check.Lua51Dump(bytes(dumped)).globals():
            if op == check.GETGLOBAL and name and not check.ALLOWED_WRITES.match(name):
                reads.setdefault(name, "%s:%d" % (rel, line))
    return reads


def folders_of(contract):
    """The addon folders a contract is about (none for Blizzard's code)."""
    where = contract["in"]
    return [] if where == "blizzard" else where.split(":", 1)[1].split(",")


def words_of(folder):
    """Every identifier in the Lua and XML under a folder, and the newest file's time."""
    words, newest = set(), 0
    for root, _, files in os.walk(folder):
        for name in files:
            if name.endswith((".lua", ".xml")):
                path = os.path.join(root, name)
                newest = max(newest, os.path.getmtime(path))
                words.update(WORD.findall(read(path)))
    return words, newest


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    flavor = "_forever_"
    if "--flavor" in sys.argv:
        flavor = sys.argv[sys.argv.index("--flavor") + 1]
        args.remove(flavor)
    if len(args) != 1:
        raise SystemExit(__doc__)
    game = args[0]
    addons = os.path.join(game, flavor, "Interface", "AddOns")
    export = os.path.join(game, flavor, "BlizzardInterfaceCode", "Interface", "AddOns")
    spec = json.loads(read(CONTRACTS))
    lock = json.loads(read(LOCK)) if os.path.exists(LOCK) else {}
    problems = 0
    fresh = False
    cache = {}

    def addon_words(folder):
        if folder not in cache:
            cache[folder] = words_of(os.path.join(addons, folder))[0]
        return cache[folder]

    # 1. Versions.
    build = build_of(game)
    versions = {name: toc_version(addons, name) for name in spec["addons"]}
    print("Versions")
    was = lock.get("build")
    print("  game build %s%s" % (build, "" if was in (None, build) else "   (was %s when last accepted)" % was))
    for name in spec["addons"]:
        now, before = versions[name], lock.get("addons", {}).get(name)
        note = "" if before in (None, now) or "addons" not in lock else "   (was %s when last accepted)" % before
        print("  %-22s %s%s" % (name, now or "not installed", note))

    # 2. Names of Blizzard's.
    print("\nBlizzard's names used by KuroKit")
    if not os.path.isdir(export):
        print("  no export of the interface code at %s" % export)
        print("  " + EXPORT)
        problems += 1
        missing = set()
    else:
        words, newest = words_of(export)
        programs = glob.glob(os.path.join(game, flavor, "Wow*.exe"))
        patched = max([os.path.getmtime(program) for program in programs] or [0])
        fresh = newest >= patched
        if not fresh:
            print("  ! the export (%s) is older than the game's program (%s): what Blizzard changed since"
                  % (day(newest), day(patched)))
            print("    can't be seen. " + EXPORT)
            problems += 1
        uses = kurokit_uses()
        missing = {name for name in uses if name not in words}
        if missing:  # (not Blizzard's: another addon's, then)
            for folder in sorted({f for c in spec["contracts"] for f in folders_of(c)}):
                missing -= addon_words(folder)
        known = set(lock.get("unfound", []))
        new = sorted(missing - known)
        print("  %d names; %d not in the export, %d of those new" % (len(uses), len(missing), len(new)))
        for name in new:
            kind, where = uses[name]
            print("  ! %-16s %-44s first used at %s" % (kind, name, where))
        problems += len(new)
        back = sorted(known - missing)
        if back:
            print("  (found now, missing when last accepted: %s)" % ", ".join(back))

    # 3. Contracts.
    print("\nContracts")
    failed = 0
    total = 0
    for contract in spec["contracts"]:
        where, folders = contract["in"], folders_of(contract)
        if folders and not os.path.isdir(os.path.join(addons, folders[0])):
            continue  # (an addon that isn't installed has nothing to hold a module to)
        total += len(contract.get("has", [])) + len(contract.get("names", []))
        if "names" in contract:
            there = set().union(*(addon_words(folder) for folder in folders))
            gone = [name for name in contract["names"] if name not in there]
            if gone:
                failed += len(gone)
                print("  ! %s asks %s for: %s" % (contract["for"], " / ".join(folders), ", ".join(gone)))
                print("      nowhere in its code any more%s"
                      % (" (%s)" % contract["why"] if contract.get("why") else ""))
            continue
        base = export if where == "blizzard" else os.path.join(addons, folders[0])
        path = os.path.join(base, contract["file"])
        text = read(path) if os.path.exists(path) else None
        for piece in contract["has"]:
            if text is None or piece not in text:
                failed += 1
                print("  ! %s leans on %s/%s:" % (contract["for"], where, contract["file"]))
                print("      %s" % ("the file is gone" if text is None else "no longer there: " + piece))
                if contract.get("why"):
                    print("      (%s)" % contract["why"])
    print("  %d pieces of other people's code checked, %d changed" % (total, failed))
    problems += failed

    # The generated data.
    print("\nGenerated data")
    for name, how in spec["data"].items():
        path = os.path.join(ADDON, "Data", name)
        head = read(path)[:3000] if os.path.exists(path) else ""
        made = re.search(r"(?:build|game version)[\s-]+([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+)", head)
        made = made.group(1) if made else "unknown"
        print("  %-20s made from the tables of build %s%s"
              % (name, made, "" if made == build else "   (game is %s)" % build))
        if made != build:
            print("      again with: %s" % how)

    if "--accept" in sys.argv:
        lock = {"build": build, "export_build": build if fresh else lock.get("export_build"),
                "addons": versions, "unfound": sorted(missing)}
        io.open(LOCK, "w", encoding="utf-8", newline="\n").write(json.dumps(lock, indent=2, sort_keys=True) + "\n")
        print("\naccepted: tools/upstream.lock.json written")
    print("\n%s" % ("nothing new is missing" if problems == 0 else "%d thing(s) to look at" % problems))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
