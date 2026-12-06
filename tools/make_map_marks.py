"""Writes the Terrain Map's marks: KuroKit/Data/MapMarks.lua.

What stands on the map that the land's picture doesn't say: the flight
masters, the ways into the dungeons and raids, and the boats and zeppelins
with their docks. All of it is read from the game's own tables on this
machine (tools/casc.py, tools/wow_db2.py):

  * flight masters: the table of taxi nodes (TaxiNodes). A node a player
    can use has a mount for the Horde, the Alliance or both (wind rider,
    bat, gryphon, hippogryph): that says whose it is. The rest are
    transports' ends, quests' rides and test rows.
  * dungeons and raids: the table of maps (Map) keeps, for an instance,
    where a ghost comes out of it: the spot in the world in front of its
    door. This client's new dungeons have none there: their doors are the
    list NEW_DOORS below, a place on a zone's map each, and the levels a
    dungeon is run at are LEVELS. Both are facts taken from the UnrealWorld
    addon's data (MIT), which credits Leatrix Maps for them.
  * boats and zeppelins: a transport sails a taxi path (TaxiPath,
    TaxiPathNode) round and round: its points in the world, on which
    continent, and where it stops and for how long. Which paths are the
    transports' is the list below.

A transport's clock. The game doesn't say where a transport is, but a
transport keeps the same round for ever, so where it is follows from the
time alone: a place in its round = (the server's time, in milliseconds
since 1970, wrapped at 2^32) modulo the round's length. That needs the
round's length to a few hundredths of a millisecond (the time since the
wrap is some ten thousand rounds), which the tables don't give: a
transport's speed isn't in them. The lengths below are measured ones: the
twelve round-trip times the UnrealWorld addon ships (MIT; it credits them
to Azeroth Tripview's data), and for the two skyships to Zephras Isle its
own measured correction (`phase`, `drift`). Between the stops the ship is
taken to sail at SPEED, gathering and losing speed over RAMP seconds at a
stop, along a curve through the path's points (its first and last point
only bend the curve: the round runs from the second to the last but one,
which lie in one place). That alone gives each round's length to within a
second of the measured one, which says the reading is right; the last of
the difference is taken up in the ramp, so that the stops' times fit the
measured round exactly.

    tools/.venv/Scripts/python.exe -I tools/make_map_marks.py <game folder>

(<game folder>: the one with .build.info in it.)
"""
import io
import math
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import casc      # noqa: E402
import wow_db2   # noqa: E402

OUT = os.path.join(HERE, "..", "KuroKit", "Data", "MapMarks.lua")
NODES, PATHS, PATH_NODES, MAPS, POIS = 1068100, 1067802, 1000437, 1349477, 1000630
CONTINENTS = (0, 1)
# A flight master's mount says whose it is: (Horde's, Alliance's).
HORDE_MOUNTS, ALLIANCE_MOUNTS = {2224, 3574}, {541, 3837}
SKIP_NODES = ("Quest Path", "Transport", "Generic", "zzOLD")
DUNGEON, RAID = 1, 2            # Map's kinds of instance
SKIP_MAPS = ("<unused>",)
SPEED = 30.0                    # yards a second, under way
RAMP = 30.0                     # seconds to gather it from a stop, and to lose it before one
TELEPORT = 1                    # a path node's flag: from here the transport is at the next node at once
STEP = 2.0                      # seconds between two points of a round as written out
STOP = 2                        # a path node's flag: the transport stops here
NAME_REACH = 1300               # yards within which a town names a dock
# The transports: path -> (kind, the round's length in seconds, phase, drift a round).
ROUTES = {
    241: ("ship", 350.82235, 0, 0),
    285: ("zeppelin", 303.4662, 0, 0),
    292: ("ship", 329.31492, 0, 0),
    293: ("ship", 316.10283, 0, 0),
    301: ("zeppelin", 335.2972, 0, 0),
    302: ("zeppelin", 356.2872, 0, 0),
    303: ("ship", 317.0442, 0, 0),
    11167: ("ship", 486.20714, 0, 0),
    11391: ("ship", 271.0363, 0, 0),
    11398: ("zeppelin", 358.8157, 3.154, -0.0015),
    11457: ("zeppelin", 378.6742, -0.438, 0.0033),
    11616: ("ship", 246.63489, 0, 0),
}
# A dock no town is near enough to name: (path, which stop) -> its name.
DOCK_NAMES = {(303, 2): "The Forgotten Coast", (293, 1): "Rut'theran Village", (301, 2): "Undercity",
              (302, 2): "Undercity", (11391, 1): "Steamwheedle Port", (11398, 1): "Dalaran"}
# The levels a dungeon is run at, by the name the game's table of maps has for it (a raid without: 60).
LEVELS = {
    "Ragefire Chasm": (13, 18), "Wailing Caverns": (17, 24), "Deadmines": (17, 26), "Shadowfang Keep": (22, 30),
    "Stormwind Stockade": (22, 30), "Blackfathom Deeps": (24, 32), "Gnomeregan": (29, 38), "Razorfen Kraul": (29, 38),
    "Scarlet Monastery": (34, 45), "Razorfen Downs": (37, 46), "Uldaman": (41, 51), "Zul'Farrak": (44, 54),
    "Maraudon": (46, 55), "Sunken Temple": (50, 60), "Blackrock Depths": (52, 60), "Blackrock Spire": (52, 60),
    "Dire Maul": (56, 60), "Scholomance": (58, 60), "Stratholme": (58, 60),
}
# This client's new dungeons: (the zone's map, across it, down it, name, levels).
NEW_DOORS = [
    (1455, 0.277, 0.479, "The Hall of Thanes", 13, 18),
    (1458, 0.725, 0.114, "Ruins of Lordaeron", 15, 20),
    (1437, 0.478, 0.562, "Excavation Site: Wetlands", 24, 29),
    (1416, 0.085, 0.593, "City of Dalaran", 28, 33),
    (1434, 0.213, 0.278, "The Drowned City", 35, 40),
    (2548, 0.375, 0.373, "Krol'dok Stronghold", 40, 45),
    (1445, 0.753, 0.141, "Alcaz Prison", 48, 53),
    (1447, 0.386, 0.332, "Blackmaw Hold", 55, 60),
    (1449, 0.481, 0.061, "Shaper's Terrace", 58, 60),
]
ISLE = 2991                     # Zephras Isle's own world: its docks are named for it
ISLE_NAME = "Zephras Isle"


def real(number):
    return struct.unpack("<f", struct.pack("<I", number & 0xFFFFFFFF))[0]


def quoted(text):
    return '"%s"' % str(text).replace("\\", "\\\\").replace('"', '\\"')


def spline(points, closed_before, closed_after):
    """A Catmull-Rom curve through points of one stretch, as [(x, y)] with SUB steps a span."""
    sub = 12
    out = []
    count = len(points)
    for i in range(count - 1):
        p0 = points[i - 1] if i > 0 else closed_before or points[i]
        p1, p2 = points[i], points[i + 1]
        p3 = points[i + 2] if i + 2 < count else closed_after or points[i + 1]
        for step in range(sub):
            t = step / sub
            t2, t3 = t * t, t * t * t
            out.append(tuple(
                0.5 * ((2 * p1[k]) + (-p0[k] + p2[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t2
                       + (-p0[k] + 3 * p1[k] - 3 * p2[k] + p3[k]) * t3) for k in (0, 1)))
    out.append((points[-1][0], points[-1][1]))
    return out


def leg_clock(length, ramp):
    """How long a leg of `length` yards takes from a stop to a stop, and where the ship is after t seconds:
    gathering speed for `ramp` seconds, at SPEED, losing it for `ramp` seconds (less of each on a short leg)."""
    if ramp <= 0:
        return length / SPEED, lambda t: min(length, SPEED * t)
    rate = SPEED / ramp
    if length >= SPEED * ramp:
        total = length / SPEED + ramp

        def at(t):
            if t <= ramp:
                return 0.5 * rate * t * t
            if t >= total - ramp:
                left = total - t
                return length - 0.5 * rate * left * left
            return 0.5 * SPEED * ramp + SPEED * (t - ramp)
        return total, at
    half = math.sqrt(length / rate)

    def short(t):
        if t <= half:
            return 0.5 * rate * t * t
        left = 2 * half - t
        return length - 0.5 * rate * max(0.0, left) ** 2
    return 2 * half, short


def round_of(nodes, period):
    """A transport's round from its path's nodes [(continent, x, y, z, flags, delay)]: its stops with when it
    comes and goes, and where it is every STEP seconds."""
    # (the first and the last node only bend the curve)
    before, after = (nodes[0][1], nodes[0][2]), (nodes[-1][1], nodes[-1][2])
    nodes = nodes[1:-1]
    count = len(nodes)
    # The way round as stretches the transport sails, each a curve of its own. A node that says so sends
    # the transport on to the next at once; so does a change of continent, and there the last node before
    # it and the first after it only bend their curves, as the path's first and last do.
    stretches = []      # (the nodes sailed, the point bending the curve's start, the point bending its end)
    sailed, bend = [0], before
    for i in range(1, count):
        if nodes[i - 1][4] & TELEPORT and sailed:
            stretches.append((sailed, bend, None))
            sailed, bend = [i], None
        elif sailed and nodes[i][0] != nodes[sailed[-1]][0]:
            last = sailed.pop()
            stretches.append((sailed, bend, (nodes[last][1], nodes[last][2])))
            # (node i itself is the next stretch's bend; that stretch starts at the node after it)
            sailed, bend = [], (nodes[i][1], nodes[i][2])
        else:
            sailed.append(i)
    stretches.append((sailed, bend, after))
    points = []         # (continent, x, y, the node it is or None, yards since the way's start)
    yards = 0.0
    for stretch, lead, trail in stretches:
        if not stretch:
            continue
        curve = spline([(nodes[k][1], nodes[k][2]) for k in stretch], lead, trail)
        per = (len(curve) - 1) // max(1, len(stretch) - 1) if len(stretch) > 1 else 1
        for j, (x, y) in enumerate(curve):
            if j > 0:
                yards += math.dist(curve[j - 1], (x, y))
            node = None
            if len(stretch) == 1:
                node = stretch[0]
            elif j % per == 0:
                node = stretch[j // per]
            points.append((nodes[stretch[0]][0], x, y, node, yards))
    total = yards
    stops = [(p[4], nodes[p[3]]) for p in points if p[3] is not None and nodes[p[3]][4] & STOP]
    # (a stop at the path's first and last node is one stop, its wait in two halves)
    waits = sum(node[5] for _, node in stops)
    legs = []
    for i, (at, _) in enumerate(stops):
        after = stops[(i + 1) % len(stops)][0]
        legs.append((after - at) % total if len(stops) > 1 or True else total)
    legs = [leg if leg > 1e-6 or len(stops) == 1 else 0.0 for leg in legs]
    if len(stops) == 1:
        legs = [total]

    # The ramp that makes the round as long as it is measured to be.
    def length_with(ramp):
        return waits + sum(leg_clock(leg, ramp)[0] for leg in legs)
    plain = length_with(RAMP)
    low, high = 0.0, 120.0
    for _ in range(60):
        mid = (low + high) / 2
        if length_with(mid) < period:
            low = mid
        else:
            high = mid
    ramp = (low + high) / 2
    # The clock: the path's first node is time 0. From the last stop before it (round the end).
    last_at, _ = stops[-1]
    lead = (total - last_at) % total if len(stops) > 1 else 0.0     # yards from the last stop to the start
    first_leg, first_clock = leg_clock(legs[-1], ramp)
    # (seconds into that leg at the path's start: where its clock has covered `lead` yards)
    low, high = 0.0, first_leg
    for _ in range(60):
        mid = (low + high) / 2
        if first_clock(mid) < lead:
            low = mid
        else:
            high = mid
    into = (low + high) / 2 if lead > 1e-6 else (first_leg if legs[-1] > 1e-6 else 0.0)
    times = []          # for each stop: (arrive, depart) in seconds of the round
    clock = first_leg - into
    for i, (at, node) in enumerate(stops):
        times.append((clock % period, (clock + node[5]) % period))
        clock += node[5] + leg_clock(legs[i], ramp)[0]

    def place(yard):
        yard %= total
        low, high = 0, len(points) - 1
        while high - low > 1:
            mid = (low + high) // 2
            if points[mid][4] <= yard:
                low = mid
            else:
                high = mid
        a, b = points[low], points[high]
        if a[0] != b[0] or b[4] - a[4] < 1e-9:
            return a[0], a[1], a[2]
        f = (yard - a[4]) / (b[4] - a[4])
        return a[0], a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f

    def where(t):
        t %= period
        for i, (arrive, depart) in enumerate(times):
            at, node = stops[i]
            wait = node[5]
            since = (t - arrive) % period
            if since < wait:
                return place(at)
            leg_time, leg_at = leg_clock(legs[i], ramp)
            under_way = since - wait
            if under_way < leg_time:
                return place(at + leg_at(under_way))
        return place(stops[0][0])
    track = [where(i * STEP) for i in range(int(math.ceil(period / STEP)))]
    return {"ramp": ramp, "total": total, "legs": legs, "plain": plain, "track": track,
            "stops": [(node, times[i]) for i, (_, node) in enumerate(stops)]}


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    game = casc.Game(sys.argv[1])
    nodes = wow_db2.rows(game.read(NODES, gaps=True), texts=(0,))
    path_nodes = wow_db2.rows(game.read(PATH_NODES, gaps=True))
    maps = wow_db2.rows(game.read(MAPS, gaps=True), texts=(0, 1))
    pois = wow_db2.rows(game.read(POIS, gaps=True), texts=(0,))

    flights, towns = [], []
    for _, row in sorted(nodes.items()):
        name, continent = str(row[0]), row[5]
        horde, alliance = row[14][0] in HORDE_MOUNTS, row[14][1] in ALLIANCE_MOUNTS
        if name.startswith(SKIP_NODES) or continent not in CONTINENTS or not (horde or alliance):
            continue
        side = "N" if horde and alliance else "H" if horde else "A"
        flights.append((continent, real(row[1][0]), real(row[1][1]), name, side))
        towns.append((continent, real(row[1][0]), real(row[1][1]), name.split(",")[0]))
    for _, row in sorted(pois.items()):
        if row[13] in CONTINENTS and str(row[0]):
            towns.append((row[13], real(row[3][0]), real(row[3][1]), str(row[0])))

    doors = []
    for _, row in sorted(maps.items()):
        x, y, kind, where = real(row[6][0]), real(row[6][1]), row[8], row[17]
        name = str(row[1])
        if (x or y) and kind in (DUNGEON, RAID) and where in CONTINENTS and not name.startswith(SKIP_MAPS):
            low, high = LEVELS.get(name, (60, 60) if kind == RAID else (0, 0))
            doors.append((where, x, y, name, kind == RAID, low, high))
    # (two instances behind one door: one mark, both names)
    merged = []
    for door in doors:
        for other in merged:
            if other[0] == door[0] and math.dist(other[1:3], door[1:3]) < 30 and other[4] == door[4]:
                other[3] = other[3] + " / " + door[3]
                other[5], other[6] = min(other[5], door[5]), max(other[6], door[6])
                break
        else:
            merged.append(list(door))
    doors = merged

    by_path = {}
    for _, row in path_nodes.items():
        by_path.setdefault(row[2], []).append(row)
    routes = []
    for path, (kind, period, phase, drift) in sorted(ROUTES.items()):
        its = sorted(by_path[path], key=lambda r: r[3])
        way = [(r[4], real(r[0][0]), real(r[0][1]), real(r[0][2]), r[5], r[6]) for r in its]
        made = round_of(way, period)
        stops = []
        for number, (node, (arrive, depart)) in enumerate(made["stops"], 1):
            name = DOCK_NAMES.get((path, number))
            if not name and node[0] == ISLE:
                name = ISLE_NAME
            if not name:
                near = sorted((math.dist((t[1], t[2]), (node[1], node[2])), t[3]) for t in towns if t[0] == node[0])
                name = near[0][1] if near and near[0][0] <= NAME_REACH else "?"
            stops.append((node[0], node[1], node[2], arrive, depart, name))
        # (a stop the path has twice, at its start and its end: one dock)
        docks = []
        for stop in stops:
            same = [d for d in docks if d[0] == stop[0] and math.dist(d[1:3], stop[1:3]) < 5]
            if same:
                same[0][3] = stop[3]        # (it comes in at the later one and leaves from the first)
            else:
                docks.append(list(stop))
        print("path %5d %-8s round %9.4f s (%+6.2f s by the tables alone), %6.0f yd, ramp %5.2f s: %s" % (
            path, kind, period, made["plain"] - period, made["total"], made["ramp"],
            "; ".join("%s in %.1f out %.1f" % (d[5], d[3], d[4]) for d in docks)))
        routes.append((path, kind, period, phase, drift, docks, made["track"]))

    lines = [
        "-- The Terrain Map's marks, made by tools/make_map_marks.py from the game's own tables (game version",
        "-- %s): run that again, don't edit this. Places are a continent and its yards (x north, y west)."
        % game.version,
        "--   ns.MapMarks.flights: the flight masters: { continent, x, y, name, whose (\"A\", \"H\", \"N\": both) }",
        "--   ns.MapMarks.doors: the ways into dungeons and raids: { continent, x, y, name, whether a raid, the",
        "--     levels it is run at: from, to (0: not known) }",
        "--   ns.MapMarks.newDoors: this client's new dungeons, each by a place on a zone's map: { the map, across",
        "--     it, down it (0..1), name, from level, to level }. These and the levels: facts from the UnrealWorld",
        "--     addon's data (MIT), which credits Leatrix Maps.",
        "--   ns.MapMarks.routes: the boats and zeppelins: kind, period (its round in seconds), phase and drift (a",
        "--     measured correction to its clock: seconds, and seconds more each round), stops ({ continent, x, y,",
        "--     when it comes in, when it leaves (seconds of the round), name }), step (seconds between two points",
        "--     of the round) and the round itself: where it is at each step, as cont[i], x[i], y[i].",
        "--     The rounds' lengths: measured, from the UnrealWorld addon (MIT), which credits Azeroth Tripview.",
        "local _, ns = ...",
        "ns.MapMarks = {",
        "    flights = {",
    ]
    for cont, x, y, name, side in flights:
        lines.append("        { %d, %.1f, %.1f, %s, \"%s\" }," % (cont, x, y, quoted(name), side))
    lines += ["    },", "    doors = {"]
    for cont, x, y, name, raid, low, high in doors:
        lines.append("        { %d, %.1f, %.1f, %s, %s, %d, %d }," % (
            cont, x, y, quoted(name), "true" if raid else "false", low, high))
    lines += ["    },", "    newDoors = {"]
    for zone, x, y, name, low, high in NEW_DOORS:
        lines.append("        { %d, %.3f, %.3f, %s, %d, %d }," % (zone, x, y, quoted(name), low, high))
    lines += ["    },", "    routes = {"]

    def packed(numbers, form):
        out, row = [], "               "
        for number in numbers:
            piece = " " + (form % number) + ","
            if len(row) + len(piece) > 118:
                out.append(row)
                row = "               "
            row += piece
        out.append(row)
        return out
    for path, kind, period, phase, drift, docks, track in routes:
        lines.append("        { path = %d, kind = \"%s\", period = %.5f, phase = %s, drift = %s, step = %s," % (
            path, kind, period, repr(phase), repr(drift), repr(STEP)))
        lines.append("            stops = {")
        for cont, x, y, arrive, depart, name in docks:
            lines.append("                { %d, %.1f, %.1f, %.2f, %.2f, %s }," % (
                cont, x, y, arrive, depart, quoted(name)))
        lines.append("            },")
        for key, index, form in (("cont", 0, "%d"), ("x", 1, "%.0f"), ("y", 2, "%.0f")):
            lines.append("            %s = {" % key)
            lines += packed([point[index] for point in track], form)
            lines.append("            },")
        lines.append("        },")
    lines += ["    },", "}", ""]
    io.open(OUT, "w", encoding="utf-8", newline="\n").write("\n".join(lines))
    print("%d flight masters, %d doors and %d new ones, %d routes -> %s" % (
        len(flights), len(doors), len(NEW_DOORS), len(routes), os.path.normpath(OUT)))
    print("doors without levels:", [door[3] for door in doors if not door[5]])


main()
