"""Runs the quest tracker's "Focus by itself" block against a pretend game: a quest you accept or start tracking
takes the focus when nothing has it; one that is turned in, abandoned or untracked gives it up and the nearest
tracked quest takes it; the nearest also takes it at login; nothing is written in combat; and where retail's
own code is loaded the block stays out of it. Also the one-time clean-up of the guide's pin from KuroKit 0.16 and
older (the guide's waypoint is Polestar's own now)."""
import re
import sys

import lupa

src = open(sys.argv[1], encoding="utf-8").read()
block = re.search(r"local function TakeFocus\(id\).*?\nlocal function WatchFocus\(\).*?\nend\n", src, re.S).group(0)
guide = re.search(r"local function ForgetGuidePin\(\).*?\nend\n", src, re.S).group(0)
HARNESS = """
local retail = ...
local focus, pin, combat, queued, events, timers, writes = 0, false, false, {}, {}, {}, 0
local log = { [11] = 1, [12] = 2, [13] = 3 }
local watched, far = { 11, 12, 13 }, { [11] = 400, [12] = 100, [13] = 50 }
local userPin, pinTracked = nil, false
C_SuperTrack = {
    SetSuperTrackedQuestID = function(id) focus = id writes = writes + 1 if id ~= 0 then pinTracked = false end end,
    GetSuperTrackedQuestID = function() return focus end,
    IsSuperTrackingAnything = function() return focus ~= 0 or pin or pinTracked end,
    IsSuperTrackingUserWaypoint = function() return pinTracked end,
    SetSuperTrackedUserWaypoint = function(on) pinTracked = on and userPin ~= nil if on then focus = 0 end end,
}
C_Map = {
    SetUserWaypoint = function(p) userPin = p end,
    GetUserWaypoint = function() return userPin end,
    ClearUserWaypoint = function() userPin = nil pinTracked = false end,
    CanSetUserWaypointOnMap = function(map) return map ~= 947 end,
}
UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { uiMapID = map, position = { x = x, y = y } } end }
function InCombatLockdown() return combat end
C_QuestLog = {
    GetLogIndexForQuestID = function(id) return log[id] end,
    IsQuestTask = function(id) return id == 13 end,
    GetNumQuestWatches = function() return #watched end,
    GetQuestIDForQuestWatchIndex = function(i) return watched[i] end,
    GetDistanceSqToQuest = function(id) return far[id] or 0, true end,
}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
if retail then QuestSuperTracking_Initialize = function() end end
local ns = {}
function ns:On(event, fn) events[event] = fn end
function ns:OutOfCombat(fn) if combat then queued[#queued + 1] = fn else fn() end end
function ns.safecall(fn, ...) return fn(...) end
local M = { db = { collapsed = false } }
local settings = { ["nav.arrowToFollower"] = true }
Polestar = { Get = function(path) return settings[path] end, Set = function(path, v) settings[path] = v end }
GUIDE
BLOCK
WatchFocus()
return {
    fire = function(event, ...) if events[event] then events[event](event, ...) end end,
    focus = function() return focus end,
    set = function(id) focus = id end,
    writes = function() return writes end,
    pin = function(on) pin = on end,
    gone = function(id)
        log[id] = nil
        for i, q in ipairs(watched) do if q == id then table.remove(watched, i) break end end
    end,
    later = function() local due = timers timers = {} for _, fn in ipairs(due) do fn() end end,
    combat = function(on) combat = on if not on then local q = queued queued = {} for _, fn in ipairs(q) do fn() end end end,
    watched = function() local n = 0 for e in pairs(events) do n = n + 1 end return n end,
    arrowSetting = function() return Polestar.Get("nav.arrowToFollower") end,
    userPin = function() return userPin end,
    placePin = function(map, x, y) userPin = { uiMapID = map, position = { x = x, y = y } } pinTracked = true focus = 0 end,
    -- (left from KuroKit 0.16: our pin as kept, and Polestar's arrow setting lent)
    kept = function(map, x, y, lent) M.db.guidePin = { map, x, y } M.db.arrowLent = lent end,
    forget = function() ForgetGuidePin() return M.db.guidePin == nil and M.db.arrowLent == nil end,
}
""".replace("BLOCK", block).replace("GUIDE", guide)


def game(retail=False):
    return lupa.LuaRuntime(unpack_returned_tuples=True).execute(HARNESS, retail)


env = game()
assert env.focus() == 0
env.later()
assert env.focus() == 12, env.focus()      # (the nearest: 13 is nearer, but a task)
print("1 ok: with nothing focused at login, the nearest tracked quest takes the focus")

env.fire("QUEST_ACCEPTED", 11)
assert env.focus() == 12, "an accepted quest took the focus from another"
env.fire("QUEST_TURNED_IN", 11, 100, 0)
env.later()
assert env.focus() == 12
print("2 ok: a quest you accept, or one handed in, leaves another quest's focus alone")

env.fire("QUEST_TURNED_IN", 12, 100, 0)
assert env.focus() == 0
env.later()                                 # (12 is still listed for a moment: passed over)
assert env.focus() == 11, env.focus()
env.gone(12)
env.fire("QUEST_WATCH_LIST_CHANGED", 11, False)
env.gone(11)
env.later()
assert env.focus() == 0                     # (only the task is left)
env.fire("QUEST_WATCH_LIST_CHANGED", None, None)      # (the game sends it without a quest too)
print("3 ok: the focused quest handed in or untracked: the nearest other one takes the focus, if there is one")

env = game()
env.pin(True)                   # (a map pin or another addon's waypoint has the focus)
env.later()
env.fire("QUEST_ACCEPTED", 11)
assert env.focus() == 0
env.pin(False)
env.fire("QUEST_ACCEPTED", 13)  # (a task, as retail's bonus objectives: not focused by itself)
assert env.focus() == 0
env.fire("QUEST_ACCEPTED", 11)
assert env.focus() == 11
env.set(0)                      # ("Stop Focusing", by hand)
env.later()
assert env.focus() == 0, "a focus stopped by hand was taken up again"
print("4 ok: not while something else is followed, not for a task, and not after Stop Focusing")

env = game()
env.combat(True)
env.later()
before = env.writes()
env.fire("QUEST_ACCEPTED", 11)
assert env.focus() == 0 and env.writes() == before
env.gone(11)                    # (and handed in before the fight ended)
env.combat(False)
assert env.focus() == 12, env.focus()
print("5 ok: in combat it waits, and a quest gone by then is passed over")

retail = game(retail=True)
retail.later()
assert retail.watched() == 0 and retail.focus() == 0
print("6 ok: where retail's own code is loaded, no quest event is watched for the focus")

# Left from KuroKit 0.16: our guide pin is taken away once (Polestar never puts its own over a pin it didn't set),
# and Polestar's "Let a following addon show the way" put back; a pin of the player's elsewhere stays.
env = game()
env.placePin(1455, 0.5588, 0.4787)
env.kept(1455, 0.5588, 0.4787, True)
assert env.forget() and env.userPin() is None and env.arrowSetting() is False, (env.userPin(), env.arrowSetting())
env = game()
env.placePin(1455, 0.2, 0.2)                     # (the player's own pin, set since)
env.kept(1455, 0.5588, 0.4787, None)
assert env.forget() and env.userPin() is not None and env.arrowSetting() is True
print("7 ok: the guide's old pin from KuroKit 0.16 goes once and Polestar's arrow setting is put back; "
      "a pin of the player's stays")
