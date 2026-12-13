"""Makes the separate art addon KuroKit_FirstPerson ready to install, and zips it for a release.

First Person Hands' pictures (about 190 MB, made by tools/make_firstperson.py into KuroKit_FirstPerson/Media) are kept
out of KuroKit and out of the repository: they ship as their own addon, a second download beside KuroKit. KuroKit's
Modules/FirstPerson.lua stays off without it. This writes the addon's TOC (the version and Interface taken from
KuroKit's) and a placeholder Lua file, and with --zip puts the folder in dist/KuroKit_FirstPerson-v<version>.zip.

    tools/.venv/Scripts/python.exe -I tools/pack_firstperson.py          the TOC only (for playing from the repo)
    tools/.venv/Scripts/python.exe -I tools/pack_firstperson.py --zip    and the release zip
"""
import os
import re
import sys
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAME = "KuroKit_FirstPerson"
FOLDER = os.path.join(ROOT, NAME)


def kurokit_toc():
    with open(os.path.join(ROOT, "KuroKit", "KuroKit.toc"), encoding="utf-8") as f:
        text = f.read()
    field = lambda key: re.search(r"^## " + key + r":\s*(.+?)\s*$", text, re.M).group(1)
    return field("Interface"), field("Version")


def main():
    interface, version = kurokit_toc()
    media = os.path.join(FOLDER, "Media")
    pictures = [f for f in os.listdir(media) if f.endswith(".tga")] if os.path.isdir(media) else []
    if not pictures:
        sys.exit(f"no pictures in {media}: run tools/make_firstperson.py first")
    toc = "\r\n".join([
        f"## Interface: {interface}",
        "## Title: KuroKit First Person",
        "## Notes: The pictures for KuroKit's First Person Hands: install beside KuroKit.",
        f"## Version: {version}",
        "## X-License: MIT",
        "## RequiredDeps: KuroKit",
        "## Category: Interface Enhancements",
        "## IconTexture: Interface\\Icons\\INV_Misc_Wrench_01",
        "",
        f"{NAME}.lua",
        "",
    ])
    with open(os.path.join(FOLDER, NAME + ".toc"), "w", encoding="utf-8", newline="") as f:
        f.write(toc)
    with open(os.path.join(FOLDER, NAME + ".lua"), "w", encoding="utf-8", newline="") as f:
        f.write("-- KuroKit First Person: pictures only (Media). KuroKit's Modules/FirstPerson.lua draws them.\r\n")
    print(f"{NAME} {version}: {len(pictures)} pictures, TOC written")

    if "--zip" in sys.argv[1:]:
        os.makedirs(os.path.join(ROOT, "dist"), exist_ok=True)
        out = os.path.join(ROOT, "dist", f"{NAME}-v{version}.zip")
        with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
            for base, _, files in os.walk(FOLDER):
                for file in sorted(files):
                    path = os.path.join(base, file)
                    z.write(path, os.path.relpath(path, ROOT).replace(os.sep, "/"))
        print(f"{out}: {os.path.getsize(out) // 1048576} MB")


if __name__ == "__main__":
    main()
