"""Runs KuroKit's Upcoming Spells against a pretend trainer and spellbook: the class trainer's list is kept (learned
spells and a profession trainer's left out), the spellbook's panel reads it out in the world: now and the levels
ahead with their spells and cost, "now" red without the gold, a spell gone once known; the filter that hides the
levels ahead keeps those kept from before; before any visit it says to open a trainer."""
import sys

import lupa

src = open(sys.argv[1], encoding="utf-8").read()
lua = lupa.LuaRuntime(unpack_returned_tuples=True)
env = lua.execute(r"""return function(...)
local src = ...
local texts = {}
local function Region()
    local f = { shown = true, points = {} }
    setmetatable(f, { __index = function(_, k)
        if type(k) == "string" and k:match("^[A-Z]") then return function() end end
    end })
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:IsShown() return self.shown end
    function f:IsVisible() return self.shown end
    function f:SetText(s) self.text = s end
    function f:SetTextColor(r, g, b) self.color = { r, g, b } end
    function f:GetStringHeight() return 12 end
    function f:SetHeight(h) self.height = h end
    function f:HookScript(name, fn) self.hooks = self.hooks or {} self.hooks[name] = fn end
    function f:CreateFontString() local t = Region() texts[#texts + 1] = t return t end
    function f:GetFrameStrata() return "MEDIUM" end
    return f
end
function CreateFrame() return Region() end
PlayerSpellsFrame = Region()
PlayerSpellsFrame.SpellBookFrame = Region()
local services = {
    { "Flash Heal", "available", 46, "Rank 4", 9000, 101 },
    { "Renew", "available", 46, "Rank 7", 8000, 102 },
    { "Power Word: Fortitude", "used", 40, "Rank 4", 0, 103 },
    { "Flash Heal", "unavailable", 48, "Rank 5", 11000, 104 },
    { "Renew", "unavailable", 48, "Rank 8", 10000, 105 },
    { "Mind Blast", "unavailable", 50, "Rank 8", 12000, 106 },
    { "Shadow Protection", "unavailable", 52, "Rank 3", 13000, 107 },
    { "Prayer of Healing", "unavailable", 54, "Rank 3", 14000, 108 },
    { "Smite", "unavailable", 56, "Rank 8", 15000, 109 },
}
local money, unavailableShown, tradeskill, known = 15000, true, false, {}
function GetNumTrainerServices() return #services end
function GetTrainerServiceInfo(i) local s = services[i] return s[1], s[2], nil, s[3], s[4], "" end
function GetTrainerServiceCost(i) return services[i][5], tradeskill end
function GetTrainerServiceTypeFilter(kind) if kind == "unavailable" then return unavailableShown end return true end
function IsTradeskillTrainer() return tradeskill end
C_TooltipInfo = { GetTrainerService = function(i) return { id = services[i][6] } end }
function IsPlayerSpell(id) return known[id] or false end
function UnitLevel() return 46 end
function UnitClass() return "Priest", "PRIEST" end
function GetMoney() return money end
function GetMoneyString(c) return c .. "c" end
function time() return 1000000 end
C_AddOns = { IsAddOnLoaded = function() return true end }
local events = {}
local ns, kept, printed = {}, nil, {}
function ns:NewModule() kept = {} return kept end
function ns.safecall(f, ...) return f(...) end
function ns:On(event, fn) events[event] = fn end
function ns:Print(s) printed[#printed + 1] = s end
assert(load(src, "Trainer"))("KuroKit", ns)
kept.db = {}
kept:OnEnable()
return {
    texts = texts, printed = printed, module = kept,
    fire = function(event) events[event](event) end,
    money = function(m) money = m end,
    filter = function(on) unavailableShown = on end,
    tradeskill = function(on) tradeskill = on end,
    learn = function(id) known[id] = true end,
    drop = function(n) for _ = 1, n do table.remove(services) end end,
    open = function() PlayerSpellsFrame.SpellBookFrame.hooks.OnShow() end,
    shown = function() local out = {} for _, t in ipairs(texts) do if t.shown and t.text then out[#out + 1] = t.text end end return out end,
}
end
""")(src)

env.open()
said = list(env.shown().values())
assert any("Open your class trainer" in s for s in said), said
print("1 ok: before any visit, the spellbook's panel says to open the trainer")

env.fire("TRAINER_UPDATE")
env.open()
said = list(env.shown().values())
assert "At your trainer now" in said and "2 spells   17000c" in said, said
assert "Level 48" in said and "2 spells   21000c" in said, said
assert "Flash Heal (Rank 5), Renew (Rank 8)" in said, said
assert "Level 50" in said and "Level 52" in said and "Level 54" in said and "Level 56" not in said, said
assert "Up to level 56" in said and "6 spells   75000c" in said, said
assert not any("Fortitude" in s for s in said), "a learned spell was listed"
assert any("From your trainer's list, today" in s for s in said), said
now = [t for t in env.texts.values() if t.shown and t.text == "2 spells   17000c"][0]
assert list(now.color.values())[1] < 0.5, "now not red without the gold for it"
print("2 ok: the trainer's list kept; in the spellbook: now and the levels ahead with their spells and cost, red")

env.money(20000)
env.learn(104)
env.fire("PLAYER_MONEY")
said = list(env.shown().values())
now = [t for t in env.texts.values() if t.shown and t.text == "2 spells   17000c"][0]
assert list(now.color.values())[1] == 1
assert "1 spell   10000c" in said and "Renew (Rank 8)" in said, said
print("3 ok: the colour follows your gold; a spell known drops off")

env.filter(False)
env.drop(5)
env.fire("TRAINER_UPDATE")
env.open()
said = list(env.shown().values())
assert "Level 54" in said, "the levels ahead kept from before were lost with the filter off"
env.tradeskill(True)
env.fire("TRAINER_UPDATE")
assert any(s["name"] == "Smite" for s in env.module.db.kept.PRIEST.spells.values()), "a profession trainer's list replaced it"
env.module.OnSlash(env.module)
assert any("Upcoming Spells: kept today" in p for p in env.printed.values()), list(env.printed.values())
print("4 ok: with the filter off the levels ahead kept stay; a profession trainer's list isn't kept")
