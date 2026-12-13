"""Checks First Person Hands' painted sources against the grid in docs/art/firstperson/v2/SPEC.md.

    tools/.venv/Scripts/python.exe -I tools/check_firstperson_art.py <folder> [<folder> ...]

Per picture: 1024 square with real transparency; nothing near the left, right and top edges; the arm(s) crossing
the bottom edge where the hand says (right half, left half, one in each); the arm running fairly straight down over
the bottom rows; each glove variant's outline against the leather master's. Prints OK, WARN or FAIL lines and exits
1 if anything FAILed.

Mounts (docs/art/firstperson/v2/MOUNTS.md): mount_<name>.png has no glove variants, its neck crosses the bottom
edge in the middle, nothing is above row 300, and it is solid at the two grips (GRIP: its reins pass under the
fists there), as the reins_bit pictures are, which have no rein beyond their fists (FREE); an "edit of" picture's outline against its base; mount_<name>_coat.png, a greyscale mask that must
lie on its picture.
"""
import os
import sys

import numpy as np
from PIL import Image

SIZE = 1024
SIDE, TOP = 48, 32          # empty margins (pixels)
FAINT = 16                  # alpha from which a pixel counts in a margin
SOLID = 128                 # alpha from which a pixel counts as arm
STRAIGHT = 150              # bottom rows over which the arm should run down
DRIFT = 90                  # how far (pixels) an arm's edge may wander sideways over those rows
MATCH = 0.88                # a glove variant's outline against the master's (intersection over union)
LEFT = {"bow_idle", "cast", "cast_release", "cast_channel", "free_left", "free_fist", "shield", "offhand"}
TWO = {"polearm", "sword2h", "axe2h", "mace2h", "bow_drawn", "gun", "crossbow", "reins", "flight_alliance", "flight_horde",
       "paw_cat", "paw_bear", "reins_bit"}
BARE = ("paw_cat", "paw_bear")  # (no glove variants: <picture>.png; also every mount_*)
GRIP = ((341, 718), (683, 718))  # where the reins enter the fists: the reins_bit pictures and the mounts meet (x, y)
FREE = (360, 300, 664, 705)      # the reins_bit pictures leave this empty: the mount paints the reins (x0, y0, x1, y1)
CEILING = 380               # a mount stays below this row
EDIT = {                    # mount pictures painted as edits of another: their outline should match it
    "mount_horse_swift": "mount_horse", "mount_horse_pinto": "mount_horse", "mount_wolf_swift": "mount_wolf",
    "mount_ram_swift": "mount_ram", "mount_kodo_great": "mount_kodo", "mount_saber_striped": "mount_saber",
    "mount_saber_spotted": "mount_saber", "mount_saber_swift": "mount_saber", "mount_raptor_swift": "mount_raptor",
    "mount_skeletal_warhorse": "mount_skeletal_horse", "mount_battlestrider": "mount_mechanostrider",
}
EDIT_MATCH = 0.8            # an edit adds armour: a looser match than a glove's
GLOVES = ("leather", "cloth", "mail", "plate")


def hand(picture):
    base = picture[:-7] if picture.endswith("_strike") else picture
    return "left" if base in LEFT else "two" if base in TWO else "right"


def runs(row):
    """Runs of solid pixels on a row: [(start, end)]."""
    on = np.concatenate([[False], row, [False]])
    edges = np.flatnonzero(on[1:] != on[:-1])
    return [(a, b - 1) for a, b in zip(edges[::2], edges[1::2]) if b - a >= 24]


def grips(a):
    """Lines for the grips: solid at both points (a 7 px box around each)."""
    out = []
    for name, (x, y) in zip(("left", "right"), GRIP):
        level = "OK" if a[y - 3:y + 4, x - 3:x + 4].min() >= SOLID else "FAIL"
        out.append((level, f"the {name} grip at ({x}, {y})" + (" is covered" if level == "OK" else " is empty")))
    return out


def check_mount(path, picture):
    img = Image.open(path)
    if img.size != (SIZE, SIZE):
        return [("FAIL", f"size {img.size}, not 1024 x 1024")]
    a = np.array(img.convert("RGBA"))[:, :, 3]
    out = []
    if a.min() > 0:
        return [("FAIL", "no transparency")]
    for name, area in (("left", a[:, :SIDE]), ("right", a[:, -SIDE:]), ("top", a[:CEILING])):
        if (area >= FAINT).any():
            ys, xs = np.nonzero(area >= FAINT)
            out.append(("FAIL", f"something within the {name} margin ({len(ys)} px, rows {ys.min()}-{ys.max()})"))
    bottom = runs(a[-1] >= SOLID)
    if not bottom:
        out.append(("FAIL", "no neck crosses the bottom edge"))
    else:
        mid = (bottom[0][0] + bottom[-1][1]) / 2
        desc = ", ".join(f"x {s}-{e}" for s, e in bottom)
        level = "OK" if 400 <= mid <= 624 else "FAIL"
        out.append((level, f"the neck crosses the bottom edge at {desc}" + ("" if level == "OK" else " (not the middle)")))
    head = np.nonzero(a[CEILING:520] >= SOLID)
    if len(head[1]):
        cx, top = head[1].mean(), CEILING + head[0].min()
        out.append(("OK" if abs(cx - 512) <= 40 else "WARN", f"the head is centred on x {cx:.0f}, its top at row {top}"
                    + ("" if top <= 480 else " (lower than 480: the head may read small)")))
    return out + grips(a)


def check_coat(path, picture_path):
    m = Image.open(path)
    if m.size != (SIZE, SIZE):
        return [("FAIL", f"size {m.size}, not 1024 x 1024")]
    if m.mode not in ("L", "LA", "1"):
        rgb = np.array(m.convert("RGB")).astype(int)
        if np.abs(rgb[:, :, 0] - rgb[:, :, 1]).max() > 8 or np.abs(rgb[:, :, 1] - rgb[:, :, 2]).max() > 8:
            return [("FAIL", "not greyscale (white = coat, black = the rest)")]
    mask = np.array(m.convert("L")) >= 128
    if not os.path.exists(picture_path):
        return [("FAIL", f"no picture {os.path.basename(picture_path)} for this mask")]
    a = np.array(Image.open(picture_path).convert("RGBA"))[:, :, 3]
    off = (mask & (a < FAINT)).sum() / max(1, mask.sum())
    cover = mask.sum() / max(1, (a >= SOLID).sum())
    out = [("OK" if off <= 0.005 else "FAIL", f"{off:.1%} of the mask is off the picture"),
           ("OK" if 0.15 <= cover <= 0.95 else "WARN", f"the coat is {cover:.0%} of the picture")]
    return out


def check(path, picture):
    if picture.startswith("mount_"):
        return check_mount(path, picture)
    out = []
    img = Image.open(path)
    if img.size != (SIZE, SIZE):
        return [("FAIL", f"size {img.size}, not 1024 x 1024")]
    a = np.array(img.convert("RGBA"))[:, :, 3]
    if a.min() > 0:
        return [("FAIL", "no transparency")]
    if a[:8, :8].max() or a[:8, -8:].max():
        out.append(("FAIL", "the top corners aren't transparent (a background?)"))
    for name, area in (("left", a[:, :SIDE]), ("right", a[:, -SIDE:]), ("top", a[:TOP])):
        if (area >= FAINT).any():
            ys, xs = np.nonzero(area >= FAINT)
            out.append(("FAIL", f"something within the {name} margin ({len(ys)} px, rows {ys.min()}-{ys.max()})"))
    bottom = runs(a[-1] >= SOLID)
    side = hand(picture)
    strike = picture.endswith("_strike")
    if not bottom:
        out.append(("FAIL", "no arm crosses the bottom edge"))
    else:
        mids = [(s + e) / 2 for s, e in bottom]
        desc = ", ".join(f"x {s}-{e}" for s, e in bottom)
        if side == "right" and not any(m > (400 if strike else 512) for m in mids):
            out.append(("FAIL", f"the right arm should cross the bottom edge in the right half ({desc})"))
        elif side == "left" and not any(m < (624 if strike else 512) for m in mids):
            out.append(("FAIL", f"the left arm should cross the bottom edge in the left half ({desc})"))
        elif side == "two" and not (any(m < 512 for m in mids) and any(m > 512 for m in mids)
                                    or any(s < 480 and e > 544 for s, e in bottom)):
            out.append(("FAIL", f"both arms should cross the bottom edge, one in each half ({desc})"))
        else:
            out.append(("OK", f"arm(s) cross the bottom edge at {desc}"))
        # straight down: the outer edges of the solid area over the bottom rows
        lefts, rights = [], []
        for y in range(SIZE - STRAIGHT, SIZE):
            xs = np.flatnonzero(a[y] >= SOLID)
            if len(xs):
                lefts.append(xs.min())
                rights.append(xs.max())
        if lefts:
            wander = max(max(lefts) - min(lefts), max(rights) - min(rights))
            level = "OK" if wander <= DRIFT else "WARN"
            out.append((level, f"the arm's edges wander {wander} px sideways over the bottom {STRAIGHT} rows"
                        + ("" if level == "OK" else f" (more than {DRIFT}: it runs off sideways, not down)")))
    if picture == "reins_bit":
        out += grips(a)
        x0, y0, x1, y1 = FREE
        n = int((a[y0:y1, x0:x1] >= FAINT).sum())
        out.append(("OK" if n == 0 else "FAIL", "nothing between and above the fists" if n == 0 else
                    f"{n} px between and above the fists (x {x0}-{x1}, y {y0}-{y1}): the reins go in the mount picture"))
    return out


def main():
    bad = False
    for folder in sys.argv[1:]:
        files = sorted(f for f in os.listdir(folder) if f.lower().endswith(".png"))
        masks = {}
        for f in files:
            name = f[:-4]
            if name.startswith("mount_") and name.endswith("_coat"):
                for level, text in check_coat(os.path.join(folder, f), os.path.join(folder, name[:-5] + ".png")):
                    bad = bad or level == "FAIL"
                    print(f"{level} {f}: {text}")
                continue
            picture, glove = (name, "leather") if name in BARE or name.startswith("mount_") else name.rsplit("_", 1)
            if glove not in GLOVES:
                print(f"WARN {f}: the name doesn't end in a glove ({', '.join(GLOVES)})")
                continue
            for level, text in check(os.path.join(folder, f), picture):
                bad = bad or level == "FAIL"
                print(f"{level} {f}: {text}")
            try:
                masks[(picture, glove)] = np.array(Image.open(os.path.join(folder, f)).convert("RGBA"))[:, :, 3] >= SOLID
            except Exception:
                pass
        for (picture, glove), mask in sorted(masks.items()):
            master = masks.get((picture, "leather"))
            if glove == "leather" or master is None or master.shape != mask.shape:
                continue
            iou = (mask & master).sum() / max(1, (mask | master).sum())
            level = "OK" if iou >= MATCH else "FAIL"
            bad = bad or level == "FAIL"
            print(f"{level} {picture}_{glove}.png: outline matches the leather master {iou:.0%}"
                  + ("" if level == "OK" else f" (under {MATCH:.0%}: the pose or framing changed)"))
        for (picture, _), mask in sorted(masks.items()):
            base = masks.get((EDIT.get(picture), "leather"))
            if base is None or base.shape != mask.shape:
                continue
            iou = (mask & base).sum() / max(1, (mask | base).sum())
            level = "OK" if iou >= EDIT_MATCH else "WARN"
            print(f"{level} {picture}.png: outline matches {EDIT[picture]}.png {iou:.0%}"
                  + ("" if level == "OK" else f" (under {EDIT_MATCH:.0%}: painted as an edit of it?)"))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
