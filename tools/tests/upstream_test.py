"""check_upstream.py does report what breaks: a contract piece that is gone, a name another addon lost, a name
of Blizzard's that was found before and isn't now, a changed version. Run against the real install with a doctored
contracts file and lock (both copies in a temp folder; the real ones aren't touched)."""
import contextlib
import io
import json
import os
import sys
import tempfile

tools, game = sys.argv[1:3]
sys.path.insert(0, tools)
import check_upstream as cu

spec = json.loads(cu.read(cu.CONTRACTS))
lock = json.loads(cu.read(cu.LOCK))
spec["contracts"][0]["names"].append("NoSuchFunctionOfSpoken")
for contract in spec["contracts"]:
    if contract.get("file") == "Theme/SkinApi.lua":
        contract["has"].append("function Theme.NoSuchThing(id)")
gone = lock["unfound"].pop()          # (as if this name had been found when last accepted)
lock["build"] = "1.60.0.1"
lock["addons"]["Polestar"] = "0.4.4.1"

folder = tempfile.mkdtemp()
cu.CONTRACTS = os.path.join(folder, "upstream.json")
cu.LOCK = os.path.join(folder, "upstream.lock.json")
io.open(cu.CONTRACTS, "w", encoding="utf-8").write(json.dumps(spec))
io.open(cu.LOCK, "w", encoding="utf-8").write(json.dumps(lock))

sys.argv = ["check_upstream.py", game]
out = io.StringIO()
with contextlib.redirect_stdout(out):
    code = cu.main()
said = out.getvalue()
assert code == 1, code
assert "NoSuchFunctionOfSpoken" in said and "asks Spoken / Spoken_Quests for" in said, said
assert "no longer there: function Theme.NoSuchThing(id)" in said, said
assert gone in said and "1 of those new" in said, said
assert "(was 1.60.0.1 when last accepted)" in said and "(was 0.4.4.1 when last accepted)" in said, said
assert "thing(s) to look at" in said, said
print("ok: a lost name, a changed piece, a name gone since the baseline and changed versions are all reported")
