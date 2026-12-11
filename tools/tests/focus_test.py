"""Runs the quest tracker's "Focus by itself" block against a pretend game: a quest you accept or start tracking
takes the focus when nothing has it; one that is turned in, abandoned or untracked gives it up and the nearest
tracked quest takes it; the nearest also takes it at login; nothing is written in combat; and where retail's
own code is loaded the block stays out of it."""
import re
import sys

import lupa

src = open(sys.argv[1], encoding="utf-8").read()
block = re.search(r"local function TakeFocus\(id\).*?\nlocal function WatchFocus\(\).*?\nend\n", src, re.S).group(0)
guide = re.search(r"local guideQuest, guideApplied\n.*?\nfunction ns\.GuideQuest\(id\).*?\nend\n", src, re.S).group(0)
HARNESS = """
local retail = ...
local focus, pin, combat, queued, events, timers, writes = 0, false, false, {}, {}, {}, 0
local log = { [11] = 1, [12] = 2, [13] = 3 }
local watched, far = { 11, 12, 13 }, { [11] = 400, [12] = 100, [13] = 50 }
local userPin, pinTracked, follower, target, pinOpts = nil, false, nil, nil, nil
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
local tickers = {}
date = function() return "12:00:00" end
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end,
    NewTicker = function(_, fn) tickers[#tickers + 1] = fn return { Cancel = function() end } end }
if retail then QuestSuperTracking_Initialize = function() end end
local ns = {}
function ns:On(event, fn) events[event] = fn end
function ns:OutOfCombat(fn) if combat then queued[#queued + 1] = fn else fn() end end
function ns.safecall(fn, ...) return fn(...) end
local M, guideShown = { db = { collapsed = false } }, true
local function Guide() return guideShown end
GUIDE
BLOCK
WatchFocus()
WatchGuide()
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
    -- (the quest events watched for the focus; the game's pin event is the guide's waypoint's, watched anyway)
    watched = function() local n = 0 for e in pairs(events) do if e ~= "USER_WAYPOINT_UPDATED" then n = n + 1 end end
        return n end,
    guide = function(id) ns.GuideQuest(id) end,
    -- Polestar's navigation API: its target, and telling its follower that it changed
    nav = function()
        local settings = { ["nav.arrowToFollower"] = false }
        Polestar = { Nav = { API = { minor = 1,
            Target = function() return target end,
            Follow = function(owner, fn, opts) follower, pinOpts = fn, opts return true end,
            Unfollow = function() follower = nil pinOpts = nil return true end } },
            Get = function(path) return settings[path] end, Set = function(path, v) settings[path] = v end }
    end,
    target = function(t) target = t if follower then follower() end end,
    -- (the target changed without the follower being told; then the ticker's round)
    quietTarget = function(t) target = t end,
    tick = function() for _, fn in ipairs(tickers) do fn() end end,
    following = function() return follower ~= nil, pinOpts and pinOpts.pin end,
    shows = function() return pinOpts and pinOpts.shows or false end,
    arrowSetting = function() return Polestar.Get("nav.arrowToFollower") end,
    userPin = function() return userPin end,
    pinTracked = function() return pinTracked end,
    clearPin = function() userPin = nil pinTracked = false end,
    placePin = function(map, x, y) userPin = { uiMapID = map, position = { x = x, y = y } } pinTracked = true focus = 0 end,
    standIn = function(on) M.db.collapsed = on end,
    -- (our pin as kept over a /reload)
    kept = function(map, x, y) M.db.guidePin = { map, x, y } end,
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

# Polestar's guide stands in for the tracker: the guide's quest has the focus.
env = game()
env.later()
assert env.focus() == 12
env.guide(11)                   # (the tracker is shown: the guide's quest is only remembered)
assert env.focus() == 12
env.standIn(True)
env.guide(11)
assert env.focus() == 11, env.focus()
env.set(12)                     # (focused by hand: left until the guide moves on)
env.guide(11)
assert env.focus() == 12
env.guide(99)                   # (a goal to accept a quest that isn't in the log yet)
assert env.focus() == 12
env.guide(11)
assert env.focus() == 11
env.set(0)
env.pin(True)                   # (a map pin of your own)
env.guide(12)
assert env.focus() == 0
env.pin(False)
env.guide(None)
env.guide(12)
assert env.focus() == 12
env.fire("QUEST_TURNED_IN", 12, 100, 0)
env.guide(11)                   # (the guide moved on while the hand-in is settling)
env.later()
assert env.focus() == 11
print("7 ok: while the guide stands in, its quest has the focus: once for each quest it comes to, not over a pin")

# With Polestar's navigation: the target's quest where it is in the log, else a pin where the arrow leads (the
# leg's end while a route is followed); a pin taken away stays away until the target moves on; a quest or a pin
# of your own is left alone; out of the guide, our pin goes and the following ends.
lua = lupa.LuaRuntime(unpack_returned_tuples=True)
env = lua.execute(HARNESS, False)
env.nav()
env.later()
env.standIn(True)
env.target(lua.table(map=1429, x=0.4, y=0.6, quest=11))
env.guide(11)
assert env.focus() == 11 and env.following() == (True, True), (env.focus(), env.following())
# (a quest to take, not in the log yet: a pin at the giver, followed)
env.target(lua.table(map=1429, x=0.42, y=0.65, quest=99))
pin = env.userPin()
assert pin is not None and pin.uiMapID == 1429 and abs(pin.position.x - 0.42) < 1e-9 and env.pinTracked()
assert env.focus() == 0
# (things to buy: no quest at all; on a route, the pin at the flight master, the leg's end)
env.target(lua.table(map=1429, x=0.7, y=0.2, next=lua.table(map=1429, x=0.31, y=0.5)))
assert abs(env.userPin().position.x - 0.31) < 1e-9 and env.pinTracked()
env.target(lua.table(map=1429, x=0.7, y=0.2))
assert abs(env.userPin().position.x - 0.7) < 1e-9
# (the pin taken away by hand: it stays away while the target is the same, and comes back for the next)
env.clearPin()
env.target(lua.table(map=1429, x=0.7, y=0.2))
assert env.userPin() is None
env.target(lua.table(map=1429, x=0.1, y=0.1))
assert env.userPin() is not None and abs(env.userPin().position.x - 0.1) < 1e-9
# (the quest step again: its quest focused, our pin gone)
env.target(lua.table(map=1429, x=0.5, y=0.5, quest=12))
assert env.focus() == 12 and env.userPin() is None
# (a quest you focused yourself: left while the guide's step is the same, the route planned again)
env.set(11)
env.target(lua.table(map=1429, x=0.5, y=0.5, quest=12))
assert env.focus() == 11 and env.userPin() is None
# (the guide moves on: the next step's pin; out of the guide: our pin goes, the following ends)
env.target(lua.table(map=1429, x=0.25, y=0.35))
assert env.userPin() is not None
env.standIn(False)
env.guide(12)
assert env.userPin() is None and env.following()[0] is False
print("8 ok: with Polestar's navigation, every step has the waypoint: the quest in the log, else a pin where the "
      "arrow leads; a pin taken away, or a quest focused by hand, stays so for that step")

# Polestar's arrow steps aside while the waypoint shows the way: Polestar's own setting for it on while the guide
# stands in (and put back after), and `shows` while the guide's quest is focused or our pin is followed.
env = lua.execute(HARNESS, False)
env.nav()
env.later()
env.standIn(True)
env.target(lua.table(map=1429, x=0.4, y=0.6, quest=11))
env.guide(11)
assert env.arrowSetting() is True and env.shows() is True, (env.arrowSetting(), env.shows())
env.target(lua.table(map=1429, x=0.42, y=0.65))
assert env.userPin() is not None and env.shows() is True
env.clearPin()                  # (the pin taken away: no waypoint for this step, the arrow back)
env.target(lua.table(map=1429, x=0.42, y=0.65))
assert env.shows() is False
env.target(lua.table(map=947, x=0.5, y=0.5))      # (a map the game puts no pin on: the arrow)
assert env.userPin() is None and env.shows() is False
env.target(lua.table(map=1429, x=0.3, y=0.3))
assert env.shows() is True
env.standIn(False)
env.guide(12)
assert env.arrowSetting() is False and env.following()[0] is False
print("9 ok: Polestar's arrow steps aside while the waypoint shows the way, and is back where it can't")

# A pin is the player's only where it was seen being set (the game's pin event for a pin that isn't ours); one of
# unknown origin, left from before (ours from before a /reload, the game keeping it), is the guide's to move.
env = lua.execute(HARNESS, False)
env.nav()
env.later()
env.standIn(True)
env.placePin(1432, 0.47, 0.81)                    # (left from before: no event seen for it)
env.guide(11)
env.target(lua.table(map=1418, x=0.62, y=0.54))
assert env.userPin().uiMapID == 1418 and abs(env.userPin().position.x - 0.62) < 1e-9, "a stale pin kept the guide off"
env.placePin(1418, 0.2, 0.2)                      # (the player sets one: the game tells)
env.fire("USER_WAYPOINT_UPDATED")
env.target(lua.table(map=1418, x=0.8, y=0.8))
assert abs(env.userPin().position.x - 0.2) < 1e-9, "the player's pin was moved"
print("10 ok: a pin left from before is the guide's to move; one the player is seen setting stays")

# A quest in the log on a route with a boat ahead: the pin at the dock first, the quest once on the last leg.
env = lua.execute(HARNESS, False)
env.nav()
env.later()
env.standIn(True)
env.guide(11)
env.target(lua.table(map=1445, x=0.6, y=0.5, quest=11, next=lua.table(map=1437, x=0.05, y=0.6)))
assert env.userPin() is not None and env.userPin().uiMapID == 1437 and env.focus() == 0, (env.focus(), env.userPin())
env.target(lua.table(map=1445, x=0.6, y=0.5, quest=11))
assert env.focus() == 11 and env.userPin() is None, (env.focus(), env.userPin())
print("11 ok: a quest in the log across the sea: the pin at the dock first, the quest's own marker on the last leg")

# The guide's target moves on and Polestar doesn't say so (or the target is gone): the ticker's round moves the pin,
# and with no target at all our pin goes rather than staying on the old step.
env = lua.execute(HARNESS, False)
env.nav()
env.later()
env.standIn(True)
env.guide(11)
env.target(lua.table(map=1455, x=0.5588, y=0.4787))          # (the flight master)
assert env.userPin().uiMapID == 1455 and abs(env.userPin().position.x - 0.5588) < 1e-9, env.userPin()
env.quietTarget(lua.table(map=1455, x=0.181, y=0.514))       # (the innkeeper, untold)
env.tick()
assert abs(env.userPin().position.x - 0.181) < 1e-9, "the pin stayed on the step before"
env.target(None)
assert env.userPin() is None, "a pin was left for a target that is gone"
env.target(lua.table(map=1455, x=0.3, y=0.3))
assert abs(env.userPin().position.x - 0.3) < 1e-9, "no pin for the next target after one was gone"
print("12 ok: a target moved on untold is caught by the ticker; no target, no pin of ours")

# After a /reload where the game picks the focus itself (retail's code loaded): our pin from before, on the step
# before, and Polestar tells nothing until it is followed. The first pass at login and the ticker still run.
env = lua.execute(HARNESS, True)
env.nav()
env.standIn(True)
env.kept(1455, 0.5588, 0.4787)                              # (the flight master, kept from before)
env.placePin(1455, 0.5588, 0.4787)
env.quietTarget(lua.table(map=1455, x=0.184, y=0.5148))     # (the innkeeper, the step now)
env.later()
assert abs(env.userPin().position.x - 0.184) < 1e-9, "the pin stayed on the step before after a /reload"
assert env.following()[0], "Polestar isn't followed after the first pass"
env.quietTarget(lua.table(map=1455, x=0.3, y=0.3))
env.tick()
assert abs(env.userPin().position.x - 0.3) < 1e-9, "the ticker doesn't run where retail's code is loaded"
print("13 ok: after a /reload with retail's focus code loaded, the first pass moves our old pin and the ticker runs")
