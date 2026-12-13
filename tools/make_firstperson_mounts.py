"""Makes KuroKit/Data/FirstPersonMounts.lua: which First Person mount picture each mount gets, and the colour its
coat is tinted (Modules/FirstPerson.lua).

    tools/.venv/Scripts/python.exe -I tools/make_firstperson_mounts.py "<game folder>" [--refresh] [--sheet <png>]

The mounts and their looks come from this client's own tables on wago.tools (Mount, MountXDisplay,
CreatureDisplayInfo, CreatureModelData: cached in tools/.cache/wago/wowf/<build>/), the colours from the mounts'
own skins in the game's files (read with tools/casc.py). The picture is chosen by the mount's 3D model (MODELS:
one model, one kind of beast) and, where the model's skins differ in pattern, by the mount's name (PATTERNS).

The colour: the skins of one model are painted on the same layout, and only the coat changes between them (the
saddle, the eyes and the harness stay); so the pixels that differ most between a model's skins are its coat, and a
mount's colour is the median of those pixels in its skin. A model with a single skin gets no colour (the painting's
own) unless COLOURS names one. --sheet writes a picture of every skin next to its colour, to check them by eye.

Only the pictures already made (Media/FirstPerson/mount_<picture>.tga, and the reins_bit pictures; the tint only
with a mount_<picture>_coat.tga) are written: the rest ride with the plain reins until they are painted. So run
this again after tools/make_firstperson.py has made new ones.
"""
import io
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import casc                # noqa: E402
import make_dungeon_maps   # noqa: E402  (its wago.tools tables, cached)

OUT = os.path.join(os.path.dirname(HERE), "KuroKit", "Data", "FirstPersonMounts.lua")
MEDIA = os.path.join(os.path.dirname(HERE), "KuroKit_FirstPerson", "Media")
TABLES = ["Mount", "MountXDisplay", "CreatureDisplayInfo", "CreatureModelData"]
# The model (CreatureModelData's FileDataID) -> the picture (Media/FirstPerson/mount_<picture>).
MODELS = {
    123418: "wolf", 123410: "wolf_swift",
    124052: "saber", 124038: "saber_swift",
    124711: "kodo", 7935081: "kodo", 124696: "kodo_great",
    125614: "horse", 125620: "horse_swift",
    125680: "raptor", 125649: "raptor_swift",
    126304: "skeletal_horse", 126306: "skeletal_horse", 125009: "skeletal_warhorse",
    124872: "mechanostrider", 124880: "battlestrider",
    125546: "ram", 125522: "ram_swift",
    125687: "qiraji",
    126407: "charger", 126403: "charger", 7958137: "charger", 7780798: "charger",
    125227: "felsteed", 125223: "dreadsteed",
    126065: "stag",
    125715: "turtle", 8394518: "turtle",
    7704362: "bear", 7704360: "bear",
    7704354: "galestrider", 7704356: "galestrider",
}
# Skins of one model with another pattern: (picture, a word in the mount's name) -> picture.
PATTERNS = {("saber", "Striped"): "saber_striped", ("saber", "Tiger"): "saber_striped",
            ("saber", "Spotted"): "saber_spotted", ("horse", "Pinto"): "horse_pinto"}
# Painted in their own colours: never tinted.
UNTINTED = {"horse_pinto", "charger", "felsteed", "dreadsteed", "stag"}
# Colours set by hand, by mount ID (r, g, b from 0 to 1): a single skin, or a coat the skins don't show.
COLOURS = {3085: (0.62, 0.76, 1.0)}   # Spectral Bear: a pale ghostly blue
COAT = 0.8   # the median brightness of the grey coat in the game (tools/make_firstperson.py makes it so)
SKIN = 128   # the skins are compared at this size


def skin(game, display):
    for i in range(4):
        fid = int(display["TextureVariationFileDataID_%d" % i] or 0)
        if fid:
            data = game.read(fid)
            if data:
                img = Image.open(io.BytesIO(data))
                img.load()
                return img.convert("RGBA")
    return None


def main():
    args = sys.argv[1:]
    sheet = args[args.index("--sheet") + 1] if "--sheet" in args else None
    folder = next(a for a in args if not a.startswith("--") and a != sheet)
    t, build = make_dungeon_maps.tables("--refresh" in args, product=make_dungeon_maps.FOREVER, names=TABLES)
    game = casc.Game(folder, product=make_dungeon_maps.FOREVER)
    mounts = {r["ID"]: r for r in t["Mount"]}
    displays = {r["ID"]: r for r in t["CreatureDisplayInfo"]}
    models = {r["ID"]: int(r["FileDataID"] or 0) for r in t["CreatureModelData"]}
    # each mount's first look
    rows = {}
    for r in t["MountXDisplay"]:
        m, d = mounts.get(r["MountID"]), displays.get(r["CreatureDisplayInfoID"])
        if m and d and int(m["ID"]) not in rows:
            model = models.get(d["ModelID"])
            if model in MODELS:
                picture = MODELS[model]
                for (base, word), other in PATTERNS.items():
                    if picture == base and word in m["Name_lang"]:
                        picture = other
                rows[int(m["ID"])] = {"name": m["Name_lang"], "model": model, "picture": picture,
                                      "skin": skin(game, d)}
    # the coat: what differs between a model's skins
    by_model = {}
    for row in rows.values():
        if row["skin"] is not None:
            by_model.setdefault(row["model"], []).append(row)
    for model, group in by_model.items():
        if len(group) < 2:
            continue
        stack = np.stack([np.asarray(r["skin"].resize((SKIN, SKIN), Image.BILINEAR), dtype=float) / 255
                          for r in group])
        spread = stack[:, :, :, :3].std(axis=0).sum(axis=2)
        coat = spread >= np.percentile(spread, 75)
        for r, pixels in zip(group, stack):
            r["colour"] = tuple(float(np.median(pixels[:, :, c][coat])) for c in range(3))
    def made(name):
        return os.path.exists(os.path.join(MEDIA, name + ".tga"))
    reins = all(made("reins_bit_" + g) for g in ("cloth", "leather", "mail", "plate"))
    lines, waiting = [], set()
    for mid in sorted(rows):
        row = rows[mid]
        row["tint"] = None
        if not (reins and made("mount_" + row["picture"])):
            waiting.add(row["picture"])
            continue
        colour = COLOURS.get(mid, row.get("colour"))
        if row["picture"] in UNTINTED or not made("mount_%s_coat" % row["picture"]):
            colour = None
        tint = colour and tuple(min(1.0, c / COAT) for c in colour)
        row["tint"] = tint
        name = row["name"].replace("Summon ", "")
        if tint:
            lines.append('    [%d] = { "%s", %.2f, %.2f, %.2f }, -- %s' % ((mid, row["picture"]) + tint + (name,)))
        else:
            lines.append('    [%d] = { "%s" }, -- %s' % (mid, row["picture"], name))
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("-- First Person's mounts: the picture each mount gets (Media/FirstPerson/mount_<picture>) and the tint of its\n"
                "-- coat (none: the painting's own colours). Made by tools/make_firstperson_mounts.py from this client's\n"
                "-- mount tables and the mounts' skins in its files; do not edit by hand. For game version %s.\n" % build)
        f.write("--   ns.FirstPersonMounts[mount ID] = { picture, r, g, b }\n")
        f.write("local _, ns = ...\nns.FirstPersonMounts = {\n" + "\n".join(lines) + "\n}\n")
    print("%d mounts in %s (%d tinted)" % (len(lines), os.path.relpath(OUT), sum(1 for r in rows.values() if r["tint"])))
    if waiting:
        print("not painted yet (plain reins):", ", ".join(sorted(waiting)))
    if sheet:
        T = 96
        order = sorted(rows.values(), key=lambda r: (r["picture"], r["name"]))
        cols = 6
        img = Image.new("RGB", (cols * (T * 2 + 8), ((len(order) + cols - 1) // cols) * (T + 26)), (32, 32, 32))
        draw = ImageDraw.Draw(img)
        for i, r in enumerate(order):
            x, y = (i % cols) * (T * 2 + 8), (i // cols) * (T + 26)
            if r["skin"] is not None:
                img.paste(r["skin"].convert("RGB").resize((T, T)), (x, y))
            if r["tint"]:
                c = tuple(int(255 * min(1, v * COAT)) for v in r["tint"])
                draw.rectangle((x + T + 2, y, x + 2 * T, y + T), fill=c)
            draw.text((x, y + T + 2), r["picture"], fill=(200, 200, 120))
            draw.text((x, y + T + 13), r["name"][:30], fill=(230, 230, 230))
        img.save(sheet)


if __name__ == "__main__":
    main()
