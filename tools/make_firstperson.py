"""Makes First Person Hands' pictures (KuroKit_FirstPerson/Media/*.tga: the separate art addon) from the painted sources.

Sources: docs/art/firstperson/v2/<group>/<picture>_<glove>.png (1024 square, with alpha; local only, see
docs/art/firstperson/SPEC.md). Each becomes a 1024 x 1024 RLE-compressed TGA of the same name (full size: the
pictures are drawn up to about a screen high, and at 512 their edges stepped).

A painted arm that leaves its picture through a side edge ends there in a straight cut, which shows once the
hands stand away from the screen's sides (on a wide screen). So a picture whose arm touches its outer side (the
right edge for the right hand, the left for the left, either for both hands) is moved down in its texture until
that cut is below the bottom: the same for all four gloves of a picture, so changing gloves doesn't move it.
(The module lowers every picture a little more, so the hands can move up without the arm's end showing.)
Also makes glow.tga (the casting hand's light), swoosh.tga (a swing's trail), spark.tga (the sparks
around a cast's light) and wisp.tga (Shadowform's smoke), all white (tinted in the game), and for every picture a
<picture>_halo.tga: its outline blurred into a soft rim of light (from the leather one; for buffs such as a
shield, a seal or a weapon imbue, tinted in the game), and a <picture>_shade.tga: a wider, softer one (Shadowform's
dark aura). Pictures in BARE have no glove variants: <picture>.png.

Mounts (docs/art/firstperson/v2/MOUNTS.md): mount_<name>.png becomes mount_<name>.tga as it is (never moved: it
meets the reins_bit pictures at their bit rings, which aren't moved either), without a halo; its coat mask
mount_<name>_coat.png becomes mount_<name>_coat.tga, the coat alone in grey (its median brightness COAT), which the
game tints to each mount's colour (Data/FirstPersonMounts.lua, tools/make_firstperson_mounts.py) and lays over the
painting.

    tools/.venv/Scripts/python.exe -I tools/make_firstperson.py [source folder [picture]]

Says which pictures the module asks for that have no source yet, and which sources have no transparency.
"""
import math
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = os.path.join(ROOT, "docs", "art", "firstperson", "v2")
OUT = os.path.join(ROOT, "KuroKit_FirstPerson", "Media")
SIZE = 1024
GLOVES = ("cloth", "leather", "mail", "plate")
PICTURES = (
    "sword1h", "axe1h", "mace1h", "dagger", "fist", "unarmed", "wand",
    "staff", "polearm", "sword2h", "axe2h", "mace2h", "fishingpole",
    "bow_idle", "bow_drawn", "gun", "crossbow", "thrown",
    "cast", "shield", "offhand", "food", "drink", "hearthstone", "bridle", "reins", "reins_bit", "flight_alliance",
    "flight_horde",
    "cast_release", "cast_channel", "free_left", "free_fist",
    "sword1h_strike", "axe1h_strike", "mace1h_strike", "dagger_strike", "fist_strike", "unarmed_strike",
    "staff_strike", "polearm_strike", "sword2h_strike", "axe2h_strike", "mace2h_strike",
)
# (as LAYER in Modules/FirstPerson.lua; the rest are right-hand pictures; a strike frame goes with its weapon)
BARE = ("paw_cat", "paw_bear")
# The mounts (mount_<name>; as in tools/make_firstperson_mounts.py), and which have no coat mask (not tinted).
MOUNTS = ("horse", "horse_swift", "horse_pinto", "wolf", "wolf_swift", "ram", "ram_swift", "kodo", "kodo_great", "bear",
          "saber", "saber_striped", "saber_spotted", "saber_swift", "raptor", "raptor_swift", "stag",
          "skeletal_horse", "skeletal_warhorse", "charger", "felsteed", "dreadsteed",
          "mechanostrider", "battlestrider", "qiraji", "turtle", "galestrider")
UNTINTED = {"horse_pinto", "stag", "charger", "felsteed", "dreadsteed"}
LEFT = {"bow_idle", "cast", "cast_release", "cast_channel", "shield", "offhand", "free_left", "free_fist"}
TWO = {"polearm", "sword2h", "axe2h", "mace2h", "bow_drawn", "gun", "crossbow", "reins", "reins_bit", "flight_alliance",
       "flight_horde",
       "paw_cat", "paw_bear"}
SOLID = 128   # alpha from which a pixel counts as arm
FIXED = {"reins_bit"}   # never moved: they meet the mount pictures
COAT = 0.8    # the grey coat's median brightness (as in tools/make_firstperson_mounts.py)
CONTRAST = 1.35  # the grey coat's light and shade, stretched by this power


def square(img):
    w, h = img.size
    if w == h:
        return img
    side = max(w, h)
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(img, ((side - w) // 2, side - h))
    return canvas


def cut(alpha, picture):
    """How far up (pixels from the bottom) the arm touches the picture's outer side edge(s)."""
    n = alpha.shape[0]
    picture = picture[:-7] if picture.endswith("_strike") else picture
    cols = [0] if picture in LEFT else [n - 1] if picture not in TWO else [0, n - 1]
    rows = [np.nonzero(alpha[:, c] >= SOLID)[0] for c in cols]
    return max((n - r.min() if len(r) else 0) for r in rows)


def load(path):
    img = Image.open(path).convert("RGBA")
    lo, _ = img.getchannel("A").getextrema()
    rgba = np.array(square(img))
    rgba[rgba[:, :, 3] == 0] = 0
    return rgba, lo > 0


def bleed(rgba):
    """Gives the see-through pixels next to the picture the colour of its edge instead of black, so the game's
    filtering doesn't draw a dark rim around the hand when it scales the picture."""
    a = rgba[:, :, 3:].astype(float) / 255
    rgb = rgba[:, :, :3].astype(float)
    def blur(x):
        k = np.exp(-np.arange(-6, 7) ** 2 / 18.0)
        for axis in (0, 1):
            x = sum(w * np.roll(x, d, axis) for d, w in zip(range(-6, 7), k / k.sum()))
        return x
    weight = blur(a)
    fill = blur(rgb * a) / np.maximum(weight, 1e-6)
    clear = (rgba[:, :, 3] == 0)
    out = rgba.copy()
    out[:, :, :3][clear] = np.where(weight[clear] > 1e-3, fill[clear], 0).clip(0, 255).astype(np.uint8)
    return out


def save(rgba, drop, name):
    n = rgba.shape[0]
    moved = np.zeros_like(rgba)
    moved[drop:] = rgba[:n - drop]
    out = bleed(np.array(Image.fromarray(moved, "RGBA").resize((SIZE, SIZE), Image.LANCZOS)))
    Image.fromarray(out, "RGBA").save(os.path.join(OUT, name + ".tga"), compression="tga_rle")
    return out


def halo(rgba, picture):
    """A soft rim of light around the picture's outline (a little light inside it too), white."""
    n = 256
    a = np.asarray(Image.fromarray(rgba[:, :, 3]).resize((n, n), Image.LANCZOS)).astype(float) / 255
    k = np.exp(-np.arange(-8, 9) ** 2 / 32.0)
    k /= k.sum()
    soft = np.pad(a, 8, mode="edge")  # (edge: the arm goes on below the bottom)
    for axis in (0, 1):
        soft = sum(w * np.roll(soft, d, axis) for d, w in zip(range(-8, 9), k))
    soft = soft[8:-8, 8:-8]
    rim = np.clip(soft * 1.6 - a * 1.2, 0, 1) + a * 0.15  # (mostly outside the outline, a little light inside)
    img = np.zeros((n, n, 4), np.uint8)
    img[..., :3] = 255
    img[..., 3] = (rim * 255).astype(np.uint8)
    Image.fromarray(img, "RGBA").save(os.path.join(OUT, picture + "_halo.tga"), compression="tga_rle")


def shade(rgba, picture):
    """A wide soft aura about the picture's outline (Shadowform's darkness, tinted in the game), white."""
    n, r = 128, 7
    a = np.asarray(Image.fromarray(rgba[:, :, 3]).resize((n, n), Image.LANCZOS)).astype(float) / 255
    k = np.exp(-np.arange(-r, r + 1) ** 2 / (2 * (r / 2.2) ** 2))
    k /= k.sum()
    soft = np.pad(a, r, mode="edge")
    for axis in (0, 1):
        soft = sum(w * np.roll(soft, d, axis) for d, w in zip(range(-r, r + 1), k))
    soft = np.clip(soft[r:-r, r:-r] * 2.2, 0, 1)
    img = np.zeros((n, n, 4), np.uint8)
    img[..., :3] = 255
    img[..., 3] = (soft * 255).astype(np.uint8)
    Image.fromarray(img, "RGBA").save(os.path.join(OUT, picture + "_shade.tga"), compression="tga_rle")


def coat(rgba, mask_path, name):
    """The coat alone in grey, its median brightness COAT, over the painting's outline (see the top)."""
    m = np.asarray(Image.open(mask_path).convert("L").resize((SIZE, SIZE), Image.LANCZOS)).astype(float) / 255
    rgb = rgba[:, :, :3].astype(float) / 255
    lum = rgb @ np.array([0.299, 0.587, 0.114])
    alpha = rgba[:, :, 3].astype(float) / 255
    # (along the beast's outline the mask reaches over its soft edge, so the painting's own colour doesn't show
    # there as a rim around the tinted coat)
    def spread(x, op, r=4):
        out = x.copy()
        for dy in range(-r, r + 1):
            for dx in range(-r, r + 1):
                out = op(out, np.roll(np.roll(x, dy, 0), dx, 1))
        return out
    inside = spread((alpha >= 0.98).astype(float), np.minimum)
    m = np.where((alpha > 0) & (inside < 1), spread(m, np.maximum), m)
    a = alpha * m
    middle = np.median(lum[a >= 0.5]) if (a >= 0.5).any() else 0.5
    # (a little more contrast than the painting's: a single colour flattens it)
    grey = np.clip((lum / max(middle, 0.05)) ** CONTRAST * COAT, 0, 1)
    out = np.zeros_like(rgba)
    out[:, :, :3] = (grey[:, :, None] * 255).astype(np.uint8)
    out[:, :, 3] = (a * 255).astype(np.uint8)
    out[out[:, :, 3] == 0] = 0
    Image.fromarray(bleed(out), "RGBA").save(os.path.join(OUT, name + ".tga"), compression="tga_rle")


def glow():
    n = 128
    img = Image.new("RGBA", (n, n))
    pixels = img.load()
    for y in range(n):
        for x in range(n):
            d = math.hypot(x - (n - 1) / 2, y - (n - 1) / 2) / (n / 2)
            a = max(0.0, 1 - d) ** 2
            pixels[x, y] = (255, 255, 255, round(255 * a))
    img.save(os.path.join(OUT, "glow.tga"), compression="tga_rle")


def swoosh():
    """A swing's trail of light, for a right-hand swing: an arc about the wrist (low on the right) from straight
    up over to the left, brightest at its leading end, soft at its edges (tinted and turned in the game)."""
    n = 512   # (soft all over: no need for more)
    y, x = np.mgrid[0:n, 0:n].astype(float)
    px, py = 0.7 * n, 0.85 * n
    r = np.hypot(x - px, y - py) / n
    ang = np.degrees(np.arctan2(py - y, x - px)) % 360 # 90 straight up, 180 to the left
    band = np.clip(1 - np.abs(r - 0.56) / 0.09, 0, 1) ** 1.5
    along = np.clip((ang - 80) / 110, 0, 1)            # 0 at the start of the swing, 1 at its end
    tip = np.clip((185 - ang) / 30, 0, 1)                # (the leading end tapers off)
    fade = np.where((ang > 80) & (ang < 185), along ** 1.6 * tip, 0)
    a = (band * fade * 255).clip(0, 255).astype(np.uint8)
    img = np.zeros((n, n, 4), np.uint8)
    img[..., :3] = 255
    img[..., 3] = a
    img[a == 0] = 0
    Image.fromarray(img, "RGBA").save(os.path.join(OUT, "swoosh.tga"), compression="tga_rle")


def spark():
    """A small spark: a bright point with a soft cross."""
    n = 32
    y, x = np.mgrid[0:n, 0:n].astype(float)
    dx, dy = np.abs(x - (n - 1) / 2) / (n / 2), np.abs(y - (n - 1) / 2) / (n / 2)
    dot = np.clip(1 - np.hypot(dx, dy) * 2.2, 0, 1)
    cross = np.clip(1 - dx * 8, 0, 1) * np.clip(1 - dy, 0, 1) + np.clip(1 - dy * 8, 0, 1) * np.clip(1 - dx, 0, 1)
    a = (np.clip(dot + 0.6 * cross, 0, 1) * 255).astype(np.uint8)
    img = np.zeros((n, n, 4), np.uint8)
    img[..., :3] = 255
    img[..., 3] = a
    Image.fromarray(img, "RGBA").save(os.path.join(OUT, "spark.tga"), compression="tga_rle")


def wisp():
    """A puff of smoke: soft, ragged at its edge (Shadowform's, tinted in the game)."""
    n = 64
    y, x = np.mgrid[0:n, 0:n].astype(float)
    cx = cy = (n - 1) / 2
    ang = np.arctan2(y - cy, x - cx)
    r = np.hypot(x - cx, y - cy) / (n / 2)
    edge = 0.72 + 0.12 * np.sin(ang * 3 + 0.7) + 0.08 * np.sin(ang * 5 + 2.1) + 0.05 * np.sin(ang * 9)
    swirl = 0.8 + 0.2 * np.sin(x * 0.31 + np.sin(y * 0.23) * 2) * np.sin(y * 0.27 + np.sin(x * 0.19) * 2)
    a = np.clip(1 - r / edge, 0, 1) ** 1.6 * swirl
    img = np.zeros((n, n, 4), np.uint8)
    img[..., :3] = 255
    img[..., 3] = (a.clip(0, 1) * 255).astype(np.uint8)
    Image.fromarray(img, "RGBA").save(os.path.join(OUT, "wisp.tga"), compression="tga_rle")


def main():
    source = sys.argv[1] if len(sys.argv) > 1 else SOURCE
    only = sys.argv[2] if len(sys.argv) > 2 else None
    os.makedirs(OUT, exist_ok=True)
    files, mounts = {}, []
    for group in sorted(os.listdir(source)):
        folder = os.path.join(source, group)
        if not os.path.isdir(folder):
            continue
        for file in sorted(os.listdir(folder)):
            name, ext = os.path.splitext(file)
            if name.startswith("mount_"):
                if ext.lower() == ".png" and not name.endswith("_coat") and (not only or name == only):
                    mounts.append((name, os.path.join(folder, file)))
                continue
            picture = name if name in BARE else name.rsplit("_", 1)[0]
            if ext.lower() == ".png" and (not only or picture == only):
                files.setdefault(picture, []).append((name, os.path.join(folder, file)))
    made, opaque, moved = set(), [], []
    for picture, variants in sorted(files.items()):
        loaded = [(name, *load(path)) for name, path in variants]
        drop = max(cut(rgba[:, :, 3], picture) for _, rgba, _ in loaded)
        if drop and picture in FIXED:
            print(f"{picture}: an arm touches a side, but it isn't moved (it meets the mounts)")
            drop = 0
        if drop:
            moved.append(f"{picture} {100 * drop // loaded[0][1].shape[0]}%")
        rim = None
        for name, rgba, solid in loaded:
            out = save(rgba, drop, name)
            if rim is None or name.endswith("_leather"):
                rim = out
            made.add(name)
            if solid:
                opaque.append(name)
        halo(rim, picture)
        shade(rim, picture)
    for name, path in mounts:
        rgba, solid = load(path)
        save(rgba, 0, name)
        made.add(name)
        if solid:
            opaque.append(name)
        mask = path[:-4] + "_coat.png"
        if os.path.exists(mask):
            coat(rgba, mask, name + "_coat")
            made.add(name + "_coat")
    glow()
    swoosh()
    spark()
    wisp()
    print(f"made {len(made)} pictures (each with a halo), glow, swoosh, spark and wisp in {os.path.relpath(OUT, ROOT)}")
    if moved:
        print("moved down (an arm touched a side):", ", ".join(moved))
    if opaque:
        print("no transparency (needs a cut-out):", ", ".join(opaque))
    missing = [f"{p}_{g}" for p in PICTURES for g in GLOVES if f"{p}_{g}" not in made] + [p for p in BARE if p not in made]
    missing += [f"mount_{m}" + suffix for m in MOUNTS for suffix in ("", "_coat")
                if f"mount_{m}" + suffix not in made and not (suffix and m in UNTINTED)]
    if missing and not only:
        print(f"{len(missing)} still missing:", ", ".join(missing))


if __name__ == "__main__":
    main()
