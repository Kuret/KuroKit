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
C_SuperTrack = {
    SetSuperTrackedQuestID = function(id) focus = id writes = writes + 1 end,
    GetSuperTrackedQuestID = function() return focus end,
    IsSuperTrackingAnything = function() return focus ~= 0 or pin end,
}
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
local M, guideShown = { db = { collapsed = false } }, true
local function Guide() return guideShown end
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
    watched = function() local n = 0 for _ in pairs(events) do n = n + 1 end return n end,
    guide = function(id) ns.GuideQuest(id) end,
    standIn = function(on) M.db.collapsed = on end,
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
print("6 ok: where retail's own code is loaded, nothing is watched")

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
