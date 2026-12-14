"""Runs KuroKit's Graphics module against a pretend game: the loot sparkle setting is switched on at the first
login, put back after a graphics preset switched it off (out of combat), and left alone once the option is off."""
import sys

import lupa

src = open(sys.argv[1], encoding="utf-8").read()
lua = lupa.LuaRuntime(unpack_returned_tuples=True)
env = lua.execute("""
local src = ...
local cvars = { outlineModeShowLootEffectWhenDisabled = "0", ResampleAlwaysSharpen = "0", SoftTargetInteract = "0",
    SoftTargetInteractArc = "0", SoftTargetInteractRange = "5", SoftTargetIconGameObject = "0",
    SoftTargetIconInteract = "1" }
local temp = {}
C_CVar = { SetTempCVar = function(name, value) temp[name] = value end, RemoveTempCVar = function(name) temp[name] = nil end }
local inside = false
function IsInInstance() return inside, inside and "party" or "none" end
function InCombatLockdown() return false end
Enum = { NavigationState = { Invalid = 0, Occluded = 1, InRange = 2, Disabled = 3 } }
local alphas = { [0] = 0, [1] = 0.6, [2] = 1, [3] = 0 }
SuperTrackedFrame = { SetTargetAlphaForState = function(_, state, alpha) alphas[state] = alpha end }
function hooksecurefunc(t, key, after)
    local before = t[key]
    t[key] = function(...) before(...) after(...) end
end
local sets, timers, events, queued, combat = 0, {}, {}, {}, false
function GetCVar(name) if temp[name] ~= nil then return temp[name] end return cvars[name] end
function GetCVarBool(name) return cvars[name] == "1" end
function SetCVar(name, value) cvars[name] = tostring(value) sets = sets + 1 end
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local ns, module = {}, nil
function ns:NewModule(_, spec) module = { db = {}, options = spec.options } return module end
function ns:On(event, fn) events[event] = fn end
function ns:OutOfCombat(fn) if combat then queued[#queued + 1] = fn else fn() end end
assert(load(src, "Graphics"))("KuroKit", ns)
return {
    cvars = cvars, module = module, alphas = alphas,
    sets = function() return sets end,
    markerOff = function() SuperTrackedFrame:SetTargetAlphaForState(0, 0) end,
    later = function() local due = timers timers = {} for _, fn in ipairs(due) do fn() end end,
    fire = function(event) events[event](event, "someSetting", "1") end,
    combat = function(on) combat = on if not on then local q = queued queued = {} for _, fn in ipairs(q) do fn() end end end,
    option = function(name) for _, o in ipairs(module.options) do if o.name == name then return o end end end,
    temp = temp, ns = ns,
    instance = function(on) inside = on end,
    fireEvent = function(event) events[event](event) end,
}
""", src)
NAME = "outlineModeShowLootEffectWhenDisabled"
module = env.module
option = env.option("Loot sparkles")
assert option is not None and option.type == "checkbox"

module.OnEnable(module)
assert env.cvars[NAME] == "1" and module.db.sparkles is True and option.get() is True
print("1 ok: on at the first login")

env.cvars[NAME] = "0"           # (a graphics preset)
env.fire("CVAR_UPDATE")
env.fire("CVAR_UPDATE")
assert env.cvars[NAME] == "0"
env.later()
assert env.cvars[NAME] == "1"
env.later()
print("2 ok: put back a moment after a preset switched it off")

env.combat(True)
env.cvars[NAME] = "0"
env.fire("CVAR_UPDATE")
env.later()
assert env.cvars[NAME] == "0", "written in combat"
env.combat(False)
assert env.cvars[NAME] == "1"
print("3 ok: in combat it waits for the fight to end")

option.set(False)
assert env.cvars[NAME] == "0" and module.db.sparkles is False and option.get() is False
env.cvars[NAME] = "1"           # (the player's own doing, or another addon's)
env.fire("CVAR_UPDATE")
env.later()
assert env.cvars[NAME] == "1", "an option that is off fights for the setting"
before = env.sets()
env.fire("CVAR_UPDATE")
env.later()
assert env.sets() == before
option.set(True)
assert env.cvars[NAME] == "1" and module.db.sparkles is True
print("4 ok: off writes the setting once and then leaves it alone; on again holds it")

# The waypoint in the world: the game has no setting for it here; Blizzard's marker frame is told to draw the
# state the game gives ("none") in full, through the frame's own method. The other states are left as they are.
waypoint = env.option("Waypoint in the world")
assert waypoint is not None and waypoint.get() is True
assert [env.alphas[i] for i in range(4)] == [1, 0.6, 1, 0], [env.alphas[i] for i in range(4)]
assert env.cvars["showInGameNavigation"] is None
waypoint.set(False)
assert env.alphas[0] == 0 and waypoint.get() is False and module.db.waypoint is False
module.OnEnable(module)         # (the next login: off stays off)
env.later()
assert env.alphas[0] == 0
waypoint.set(True)
assert env.alphas[0] == 1
names = [o.name for o in module.options.values()]
assert names.index("World") < names.index("Waypoint in the world") < names.index("Loot sparkles"), names
# (Polestar's "Show the way with the game's marker" going off puts the alpha to 0: ours raises it again, while on)
env.markerOff()
assert env.alphas[0] == 1, env.alphas[0]
waypoint.set(False)
env.markerOff()
assert env.alphas[0] == 0
waypoint.set(True)
print("5 ok: the waypoint in the world: the marker's \"none\" state drawn in full while the option is on, "
      "also after Polestar's own marker setting goes off")

# Interact with what's in front of you: the game's soft targeting lent for the session (temporary settings, never
# the saved ones), given back in a fight and in an instance and while the fishing mode holds it, and when off.
interact = env.option("Interact with what's in front of you")
assert interact is not None and interact.get() is True
assert env.temp["SoftTargetInteract"] == "3" and env.temp["SoftTargetIconGameObject"] == "1"
assert env.cvars["SoftTargetInteract"] == "0", "the saved setting was written"
env.fireEvent("PLAYER_REGEN_DISABLED")
assert env.temp["SoftTargetInteract"] is None
env.fireEvent("PLAYER_REGEN_ENABLED")
assert env.temp["SoftTargetInteract"] == "3"
env.instance(True)
env.fireEvent("ZONE_CHANGED_NEW_AREA")
assert env.temp["SoftTargetInteract"] is None
env.instance(False)
env.fireEvent("PLAYER_ENTERING_WORLD")
assert env.temp["SoftTargetInteract"] == "3"
env.ns.InteractHold(True)
assert env.temp["SoftTargetInteract"] is None
env.ns.InteractHold(False)
assert env.temp["SoftTargetInteract"] == "3"
interact.set(False)
assert env.temp["SoftTargetInteract"] is None and module.db.interact is False
env.fireEvent("PLAYER_REGEN_ENABLED")
assert env.temp["SoftTargetInteract"] is None
interact.set(True)
assert env.temp["SoftTargetInteractRange"] == "10"
print("6 ok: the Interact key's soft targeting: lent for the session, given back in a fight, an instance, while "
      "fishing and when off")
