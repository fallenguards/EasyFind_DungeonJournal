-- Loads the addon's toc files against a stubbed game, a recording EasyFind.API and a small made-up
-- DungeonJournal, then checks what it registered: the decorator on EasyFind's rows (what it takes,
-- opens, says and lists) and the quest rows it keeps for itself.
-- Usage: lua smoke_test.lua <addon dir> <toc> <addon name> [questie|noapi|oldapi|nojournal|noaddon]
-- questie: the Questie extension is registered (the journal's quests ride its rows, no quest rows here);
-- noapi: no EasyFind; oldapi: EasyFind before API MINOR 4; nojournal: DungeonJournal's namespace without
-- its data; noaddon: DungeonJournal not installed (the extension loads beside it and must say nothing).
-- luacheck: std lua54
-- luacheck: ignore 111 112 113 121 122 212
local dir, tocName, addon, mode = arg[1], arg[2], arg[3], arg[4] or "normal"

local Stub
local stubMeta = {}
stubMeta.__index = function(t, k)
    if k == "GetName" then return function() return nil end end
    if k == "GetWidth" or k == "GetHeight" or k == "GetScale" or k == "GetStringWidth" then
        return function() return 1 end
    end
    if k == "IsShown" or k == "IsVisible" or k == "GetChecked" or k == "IsEventRegistered" then
        return function() return false end
    end
    local v = Stub()
    rawset(t, k, v)
    return v
end
stubMeta.__call = function() return Stub() end
stubMeta.__concat = function(a, b) return tostring(type(a) == "table" and "" or a) .. tostring(type(b) == "table" and "" or b) end
for _, op in ipairs({ "__add", "__sub", "__mul", "__div", "__unm", "__mod", "__pow" }) do stubMeta[op] = function() return 0 end end
stubMeta.__lt = function() return false end
stubMeta.__le = function() return false end
stubMeta.__len = function() return 0 end
function Stub() return setmetatable({}, stubMeta) end

local frames = {}
local function NewFrame(_, name)
    local f = Stub()
    local scripts, events = {}, {}
    rawset(f, "SetScript", function(self, which, fn) scripts[which] = fn end)
    rawset(f, "HookScript", function(self, which, fn) scripts[which] = scripts[which] or fn end)
    rawset(f, "RegisterEvent", function(self, e) events[e] = true end)
    rawset(f, "UnregisterEvent", function(self, e) events[e] = nil end)
    rawset(f, "IsEventRegistered", function(self, e) return events[e] == true end)
    f.scripts, f.events = scripts, events
    frames[#frames + 1] = f
    return f
end

local toc = assert(io.open(dir .. "/" .. tocName)):read("a")
-- Saved variables start empty, as on a first login.
local saved = {}
for list in toc:gmatch("## SavedVariables[%w]*:%s*([^\r\n]+)") do
    for name in list:gmatch("[%w_]+") do saved[name] = true end
end

-- The game's own strings (DUNGEONS and the like) are absent here, so the addon's English fallbacks show.
local env = setmetatable({}, { __index = function(t, k)
    local v = rawget(_G, k)
    if v ~= nil or saved[k] or k:match("^[A-Z][A-Z0-9_]+$") then return v end
    v = Stub()
    rawset(t, k, v)
    return v
end })
_G.CreateFrame = NewFrame
_G.GetLocale = function() return "enUS" end
_G.GetTime = function() return 100 end
_G.InCombatLockdown = function() return false end
_G.IsLoggedIn = function() return false end
_G.UnitLevel = function() return 18 end
_G.UnitClass = function() return "Warrior", "WARRIOR" end
_G.UnitFactionGroup = function() return "Alliance" end
local shift = false
_G.IsShiftKeyDown = function() return shift end
_G.IsAltKeyDown = function() return false end
_G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
_G.C_Timer = { After = function(_, fn) fn() end, NewTicker = function() return Stub() end, NewTimer = function() return Stub() end }
_G.C_EventUtils = { IsEventValid = function() return true end }
_G.C_AddOns = { IsAddOnLoaded = function(name) return not (mode == "noaddon" and name == "ForeverDungeonJournal") end }
-- The quest log: 11 in it and done, 12 in it, 13 turned in, the rest untouched.
_G.C_QuestLog = {
    IsOnQuest = function(id) return id == 11 or id == 12 end,
    IsComplete = function(id) return id == 11 end,
    IsQuestFlaggedCompleted = function(id) return id == 13 end,
}
-- Item 1 is known to the client, the others not yet.
_G.C_Item = {
    GetItemNameByID = function(id) return id == 1 and "Client Blade" or nil end,
    GetItemIconByID = function(id) return 1000 + id end,
    GetItemQualityByID = function() return 3 end,
    GetItemInfo = function(id) return "Client Blade", "|Hitem:" .. id .. "|h[Client Blade]|h" end,
    RequestLoadItemDataByID = function() end,
}
_G.strsplit = function(sep, s) local out = {} for p in s:gmatch("[^" .. sep .. "]+") do out[#out + 1] = p end return table.unpack(out) end
_G.unpack = table.unpack
_G.tinsert, _G.tremove = table.insert, table.remove

local printed = {}
_G.print = function(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[i] = tostring(select(i, ...)) end
    printed[#printed + 1] = table.concat(parts, " ")
end
local function Say(s) io.stdout:write(s, "\n") end

-- EasyFind.API as an extension sees it, every registration kept.
local registered = { extensions = {}, providers = {}, decorators = {} }
local refreshed = {}
if mode ~= "noapi" then
    local API = { VERSION = 1, MINOR = mode == "oldapi" and 3 or 5 }
    function API.RegisterExtension(def) registered.extensions[def.id] = def return true end
    function API.RegisterSearchProvider(def) registered.providers[def.key] = def return true end
    function API.RegisterRowDecorator(def) registered.decorators[def.id] = def return true end
    function API.RefreshSearchProvider(key) refreshed[#refreshed + 1] = key end
    function API.ShowScope(key, text) registered.scope = { key, text } return true end
    function API.IsExtensionRegistered(id) return registered.extensions[id] ~= nil or (mode == "questie" and id == "questie") end
    function API.HasAction() return false end
    function API.CallAction() end
    _G.EasyFind = { API = API }
end

-- A made-up journal with the shape the addon reads: a dungeon with a boss, a trash page, a recipe
-- tab and quests of both factions, two wings sharing a name, an empty dungeon, a preview page.
-- Its window records what the addon opened.
local opened = {}
local journal = { DB = {}, ORDER = { "Test Hollow", "Twin Caves: Left", "Twin Caves: Right", "Preview Pit", "Empty Deep" },
                  BOSS_LEVELS = {}, QUEST_START_MAPS = {} }
journal.DB["Test Hollow"] = {
    level = "10-20", location = "Somewhere", description = "A hollow for tests.", icon = "icon-hollow",
    entrance = { mapID = 5, x = 0.25, y = 0.75 },
    bosses = {
        { name = "Trash Drops", trash = true, loot = { { 2, "Trash Band", "Finger", 2 } } },
        { name = "Hollow Lord", aliases = { "Hollow Lord", "Lord of the Hollow" }, loot = { { 1, "Hollow Blade", "Main Hand, Sword", 3 }, { 2, "Trash Band", "Finger", 2 }, { 4, "Pattern: Hollow Gloves", "Recipe, Tailoring", 3 } } },
        { name = "Recipes & Patterns", recipeTab = true, loot = { { 4, "Pattern: Hollow Gloves", "Recipe, Tailoring", 3 } } },
    },
    quests = {
        { id = 10, name = "First Steps", level = 12, requires = 10, faction = "Both", pickup = "Someone, outside", turnin = "Someone, outside", objective = "Walk in.", rewards = "100 XP" },
        { id = 11, name = "Nearly Done", level = 14, requires = 10, faction = "Alliance", pickup = "A guard", turnin = "A guard" },
        { id = 12, name = "In Progress", level = 14, requires = 10, faction = "Both", pickup = "Inside" },
        { id = 13, name = "Old News", level = 15, requires = 10, faction = "Both", pickup = "Inside" },
        { id = 14, name = "Horde Errand", level = 15, requires = 10, faction = "Horde", pickup = "A grunt" },
        { id = 15, name = "Paladin Rite", level = 16, requires = 10, faction = "Both", classOnly = "PALADIN", pickup = "A priest" },
        { id = 16, name = "Too High", level = 30, requires = 25, faction = "Both", pickup = "A sage" },
    },
}
journal.DB["Twin Caves: Left"] = { level = "20-25", location = "West", entrance = { mapID = 9, x = 0.1, y = 0.1 },
    bosses = { { name = "Left Warden", loot = { { 7, "Left Ring", "Finger", 2 } } } }, quests = {} }
journal.DB["Twin Caves: Right"] = { level = "25-30", location = "East", entrance = { mapID = 9, x = 0.9, y = 0.9 },
    bosses = { { name = "Right Warden", loot = {} } }, quests = {} }
journal.DB["Preview Pit"] = { previewOnly = true, bosses = {}, quests = {} }
journal.DB["Empty Deep"] = { level = "20-30", bosses = {}, quests = {} }
journal.BOSS_LEVELS["Test Hollow"] = { ["Hollow Lord"] = "19" }
journal.QUEST_START_MAPS[10] = { mapID = 7, x = 0.5, y = 0.5, label = "Someone" }
journal.DUNGEON_MAPS = { ["Test Hollow"] = {}, ["Twin Caves: Left"] = {} }
function journal.LocalizeDungeonName(name) return name == "Test Hollow" and "Hollow of Tests" or name end
function journal.GetBossSharedLoot(_, boss) if boss.name == "Hollow Lord" then return { { 3, "Shared Helm", "Head, Leather", 3 } } end end
function journal.OpenBossPage(dungeon, index) opened[#opened + 1] = { "boss", dungeon, index } end
function journal.OpenSearchResult(result) opened[#opened + 1] = { result.kind, result.dungeonName, result.bossIndex or result.questIndex, result.itemID, result.questFaction, result.mode } end
function journal.ToggleJournal() journal.shown = not journal.shown end
function journal.ReopenDungeonMap(dungeon) opened[#opened + 1] = { "map", dungeon } end
if mode == "nojournal" then journal = {} end
_G.ForeverDungeonJournal_NS = journal
_G.ForeverDungeonJournalFrame = { IsShown = function() return journal.shown == true end, Show = function() journal.shown = true end, Hide = function() journal.shown = false end }

local ns = {}
local count = 0
for line in toc:gmatch("[^\r\n]+") do
    if line:match("%.lua") and not line:match("^#") then
        local file = line:match("^(%S+)")
        local path = dir .. "/" .. file:gsub("\\", "/")
        local chunk, err = loadfile(path, "t", env)
        if not chunk then Say("LOAD " .. err) os.exit(1) end
        local ok, runErr = pcall(chunk, addon, ns)
        if not ok then Say("RUN " .. file .. ": " .. tostring(runErr)) os.exit(1) end
        count = count + 1
    end
end
Say("loaded " .. count .. " files (" .. mode .. ")")
-- Login, as the game fires it once every addon is in.
for _, f in ipairs(frames) do
    if f.events.PLAYER_LOGIN and f.scripts.OnEvent then f.scripts.OnEvent(f, "PLAYER_LOGIN") end
end

local failed = false
local function Check(ok, what)
    Say((ok and "PASS " or "FAIL ") .. what)
    if not ok then failed = true end
end

local function Names(rows)
    local out = {}
    for i = 1, #rows do out[i] = rows[i].name end
    table.sort(out)
    return table.concat(out, ", ")
end

local function Find(rows, name)
    for i = 1, #rows do if rows[i].name == name then return rows[i] end end
end

local function Labels(rows)
    local out = {}
    for i = 1, #(rows or {}) do out[i] = tostring(rows[i].label) end
    return table.concat(out, " | ")
end

-- A tooltip that keeps its lines.
local function Tip()
    local tip = { lines = {} }
    function tip:SetText(text) self.lines[#self.lines + 1] = text end
    function tip:AddLine(text) self.lines[#self.lines + 1] = text end
    function tip:AddDoubleLine(a, b) self.lines[#self.lines + 1] = a .. " | " .. b end
    function tip:SetItemByID(id) self.lines[#self.lines + 1] = "item " .. id end
    function tip:Has(text)
        for _, line in ipairs(self.lines) do if tostring(line):find(text, 1, true) then return true end end
        return false
    end
    return tip
end

local ext = registered.extensions.dungeonjournal
local P, D = registered.providers, registered.decorators.dungeonjournal
if mode == "noapi" or mode == "oldapi" or mode == "nojournal" or mode == "noaddon" then
    Check(ext == nil and next(P) == nil and next(registered.decorators) == nil, "nothing registered (" .. mode .. ")")
    if mode == "noaddon" then Check(printed[1] == nil, "no journal addon: nothing said") end
    if mode == "oldapi" then
        Check(printed[1] ~= nil and printed[1]:find("newer EasyFind", 1, true) ~= nil, "says EasyFind needs an update")
    elseif mode == "nojournal" then
        Check(printed[1] ~= nil and printed[1]:find("not available", 1, true) ~= nil, "no journal data: says its search is off")
    end
    os.exit(failed and 1 or 0)
end

Check(ext ~= nil and type(ext.name) == "string" and ext.icon ~= nil, "the extension, with its name and icon")
Check(ext and ext.open and ext.close and ext.isOpen, "the extension opens and closes the journal")
if ext then
    ext.open()
    Check(journal.shown == true and ext.isOpen() == true, "open shows the journal through its own toggle")
    ext.close()
    Check(journal.shown == false, "close hides it")
    local titled
    local kit = setmetatable({}, { __index = function(_, k)
        return function(_, _, hint) if k == "Title" then titled = hint end return Stub() end
    end })
    local ok, err = pcall(ext.settings, Stub(), kit)
    Check(ok, "the settings page builds" .. (ok and "" or (": " .. tostring(err))))
    if mode == "questie" then
        Check(titled ~= nil and titled:find("Questie", 1, true) ~= nil, "with the Questie extension the page says where the quests are")
    end
end

-- The decorator: what it takes of EasyFind's rows.
Check(D ~= nil and type(D.applies) == "function" and type(D.select) == "function" and type(D.hint) == "function"
      and type(D.menu) == "function" and type(D.tooltip) == "function" and D.label == "DungeonJournal", "the row decorator, with its five hooks")
local bossRow = { category = "Boss", name = "Hollow Lord", instanceName = "Hollow of Tests", instanceID = 5 }
local aliasRow = { category = "Boss", name = "Lord of the Hollow" }
local lootRow = { category = "Loot", itemID = 1, lootSourceName = "Hollow Lord" }
local recipeRow = { category = "Loot", itemID = 4 }
local bandRow = { category = "Loot", itemID = 2 }
local entranceRow = { isDungeonEntrance = true, category = "dungeon", name = "Test Hollow", entranceMapID = 5 }
local wingsRow = { isDungeonEntrance = true, category = "dungeon", name = "Twin Caves", entranceMapID = 9 }
local questieRow = { category = "questie", questId = 11 }
Check(D.applies(bossRow) and D.applies(aliasRow) and D.applies(lootRow) and D.applies(recipeRow) and D.applies(entranceRow)
      and D.applies(wingsRow) and D.applies(questieRow), "it takes EasyFind's boss, loot and dungeon rows and Questie's quest rows the journal has")
Check(not D.applies({ category = "Boss", name = "Nobody" }) and not D.applies({ category = "Loot", itemID = 99 })
      and not D.applies({ isDungeonEntrance = true, category = "delve", name = "Test Hollow" })
      and not D.applies({ isDungeonEntrance = true, category = "dungeon", name = "Elsewhere" })
      and not D.applies({ category = "questie", questId = 999 }) and not D.applies({ name = "Hollow Lord" }), "it leaves the rest alone")

-- The gestures: a boss row's click opens the boss, its Alt (the door on the map) and Shift (the loot)
-- left to EasyFind; a loot row's journal gesture opens the item on its boss, a recipe its page.
Check(D.select(bossRow, nil, "click") == true and opened[#opened][1] == "boss" and opened[#opened][2] == "Test Hollow" and opened[#opened][3] == 2, "a boss row's click opens the boss page")
Check(journal.shown == true, "the click showed the journal first")
Check(D.select(bossRow, nil, "alt") == false and registered.scope == nil, "a boss row's Alt is left to EasyFind (its door on the map)")
Check(D.select(bossRow, nil, "ctrl") == false, "a boss row's Ctrl is left to EasyFind")
Check(D.select(aliasRow, nil, "click") == true and opened[#opened][3] == 2, "a boss row under the boss's other name opens the same page")
Check(D.select(lootRow, nil, "alt") == true and opened[#opened][1] == "item" and opened[#opened][6] == "bosses" and opened[#opened][3] == 2 and opened[#opened][4] == 1, "a loot row's journal gesture opens the boss page on the item")
Check(D.select(recipeRow, nil, "alt") == true and opened[#opened][6] == "recipe" and opened[#opened][4] == 4 and opened[#opened][2] == "Test Hollow", "a recipe opens the journal's recipe page")
Check(D.select(entranceRow, nil, "click") == false and D.select(questieRow, nil, "click") == false, "dungeon and quest rows keep their own click")
local bossHint = D.hint(bossRow)
Check(type(bossHint) == "table" and bossHint.click == "DungeonJournal" and bossHint.alt == nil and D.hint(lootRow) == "DungeonJournal" and D.hint(entranceRow) == nil,
      "the hint words: the click on a boss row, the journal gesture on a loot row")

-- The right-click menu: one entry a row, a dungeon's map beside its page, each wing of a shared name.
local menu = D.menu(bossRow)
Check(menu and #menu == 1 and menu[1].label == "Open in DungeonJournal" and menu[1].kind == "action", "boss menu: " .. Labels(menu))
menu[1].onClick()
Check(opened[#opened][1] == "boss" and opened[#opened][3] == 2, "the boss menu entry opens the page")
menu = D.menu(entranceRow)
Check(menu and #menu == 2 and menu[1].label == "Open in DungeonJournal" and menu[2].label == "Dungeon map", "dungeon menu: " .. Labels(menu))
menu[2].onClick()
Check(opened[#opened][1] == "map" and opened[#opened][2] == "Test Hollow" and opened[#opened - 1][1] == "boss", "the map entry opens the dungeon, then its map")
menu = D.menu(wingsRow)
Check(menu and #menu == 3 and menu[1].label == "Open Twin Caves: Left in DungeonJournal" and menu[2].label == "Twin Caves: Left: dungeon map"
      and menu[3].label == "Open Twin Caves: Right in DungeonJournal", "a name shared by wings lists each: " .. Labels(menu))
menu = D.menu(questieRow)
Check(menu and #menu == 1 and menu[1].label == "Open in DungeonJournal", "Questie quest menu: " .. Labels(menu))
menu[1].onClick()
Check(opened[#opened][1] == "quest" and opened[#opened][3] == 2 and opened[#opened][5] == "Alliance", "the quest entry opens the quest page on its faction")
menu = D.menu(lootRow)
Check(menu and #menu == 1, "loot menu: " .. Labels(menu))
Check(D.menu({ category = "Boss", name = "Nobody" }) == nil, "no menu on a row it does not take")

-- Under the tooltip: the boss's level, every boss dropping an item, a dungeon's range and place.
local tip = Tip()
D.tooltip(bossRow, nil, tip)
Check(tip:Has("DungeonJournal") and tip:Has("Level 19, Hollow of Tests"), "boss tooltip lines")
tip = Tip()
D.tooltip(bandRow, nil, tip)
Check(tip:Has("Drops from") and tip:Has("Trash Drops, Hollow of Tests") and tip:Has("Hollow Lord, Hollow of Tests"), "loot tooltip: every source")
tip = Tip()
D.tooltip({ category = "Loot", itemID = 3 }, nil, tip)
Check(tip:Has("Hollow Lord, Hollow of Tests"), "shared loot counts for its boss")
tip = Tip()
D.tooltip(entranceRow, nil, tip)
Check(tip:Has("Level 10-20, Somewhere"), "dungeon tooltip lines")
-- What this character can still do there: not one done, another side's,
-- another class's or one for a higher level.
Check(D.subtext(entranceRow) == "DungeonJournal: quests to do (3)", "a dungeon row counts its quests left: " .. tostring(D.subtext(entranceRow)))
Check(tip:Has("Quests to do") and tip:Has("First Steps") and tip:Has("Nearly Done") and tip:Has("In Progress"), "its tooltip names them")
Check(not tip:Has("Old News") and not tip:Has("Horde Errand") and not tip:Has("Paladin Rite") and not tip:Has("Too High"), "and no other")
Check(D.subtext(wingsRow) == nil and D.subtext(bossRow) == nil, "nothing left, or no dungeon: no count")
tip = Tip()
D.tooltip(wingsRow, nil, tip)
Check(tip:Has("Twin Caves: Left, Level 20-25, West") and tip:Has("Twin Caves: Right, Level 25-30, East"), "wings each get a line")

-- The quests: rows of its own without the Questie extension, none with it.
if mode == "questie" then
    Check(P["dungeonjournal-quests"] == nil and next(P) == nil, "with the Questie extension registered, no quest rows of its own")
    os.exit(failed and 1 or 0)
end
local Q = P["dungeonjournal-quests"]
Check(Q ~= nil and Q.extension == "dungeonjournal" and type(Q.label) == "string", "the quest provider under the extension")
for _, fn in ipairs({ "rows", "select", "tooltip", "place" }) do
    Check(Q ~= nil and type(Q[fn]) == "function", "quests." .. fn)
end
local keys = {}
for k in pairs(P) do keys[#keys + 1] = k end
Check(#keys == 1, "no other providers: " .. table.concat(keys, ", "))

-- My faction and class only by default, the log first, marks by state.
local rows = Q.rows()
Check(Names(rows) == "First Steps, In Progress, Nearly Done, Old News, Too High", "quest rows: " .. Names(rows))
Check(rows[1].inLog and rows[2].inLog and not rows[3].inLog, "quests in the log lead")
Check(Find(rows, "First Steps").level == 12 and Find(rows, "Old News").level == 15, "a quest row carries its level, for a level range typed with a search")
local first, nearly, progress, old, high = Find(rows, "First Steps"), Find(rows, "Nearly Done"), Find(rows, "In Progress"), Find(rows, "Old News"), Find(rows, "Too High")
Check(first.icon == 132049 and not first.iconDimmed and first.searchCommandDesc == "Available: Level 12, Hollow of Tests", "an available quest: " .. first.searchCommandDesc)
Check(nearly.icon == 132048 and nearly.searchCommandDesc:find("Ready to turn in", 1, true) and nearly.searchCommandDesc:find("Alliance only", 1, true), "a quest ready to turn in, faction named")
Check(progress.icon == 365195 and progress.searchCommandDesc:find("In your log", 1, true), "a quest in the log")
Check(old.icon == 136814 and old.searchCommandDesc:find("Turned in", 1, true), "a turned-in quest")
Check(high.icon == 132049 and high.iconDimmed and high.searchCommandDesc:find("Needs level 25", 1, true), "a quest above the level, gray")
local options = Q.options
Check(type(options) == "table" and #options == 3, "three switches on the quests filter row")
options[1].set(true)
rows = Q.rows()
Check(Find(rows, "Old News") == nil and refreshed[#refreshed] == "dungeonjournal-quests", "Hide turned in drops it and refreshes")
options[2].set(true)
options[3].set(true)
rows = Q.rows()
Check(Find(rows, "Horde Errand") ~= nil and Find(rows, "Paladin Rite") ~= nil, "the other faction's and other classes' quests on request")
Check(env.EasyFindDungeonJournalDB.hideDone == true and env.EasyFindDungeonJournalDB.otherFaction == true, "the switches save")
options[1].set(false)
Check(env.EasyFindDungeonJournalDB.hideDone == nil, "a switch turned off saves nothing")
-- Reset to default on its page: the three switches off again.
options[1].set(true)
registered.extensions.dungeonjournal.resetSettings()
Check(not options[1].get() and not options[2].get() and not options[3].get(), "reset: every switch off")
Check(next(env.EasyFindDungeonJournalDB) == nil, "reset: nothing left saved")
Q.select(nearly)
Check(opened[#opened][1] == "quest" and opened[#opened][3] == 2 and opened[#opened][5] == "Alliance", "a quest click opens its page on its faction")
shift = true
local inserted
_G.ChatEdit_GetActiveWindow = function() return { IsShown = function() return true end, Insert = function(_, link) inserted = link end } end
Q.select(first)
Check(inserted == "|cffffff00|Hquest:10:12|h[First Steps]|h|r", "Shift-click links the quest in chat")
shift = false
local place = Q.place(first)
Check(place and place.mapID == 7 and place.name == "First Steps: quest giver", "a quest place is its giver's spot")
Check(Q.place(progress).mapID == 5, "a quest in the log places at the entrance")
tip = Tip()
Check(Q.tooltip(first, tip) and tip:Has("Level 12, needs level 10") and tip:Has("Starts at Someone, outside") and tip:Has("Walk in.") and tip:Has("100 XP"), "quest tooltip")

for i = 1, #frames do
    local f = frames[i]
    if f.scripts.OnEvent then
        for _, e in ipairs({ "QUEST_ACCEPTED", "PLAYER_LEVEL_UP", "QUEST_LOG_UPDATE" }) do
            local ok, err = pcall(f.scripts.OnEvent, f, e)
            if not ok then Check(false, "event " .. e .. ": " .. tostring(err)) end
        end
    end
end
os.exit(failed and 1 or 0)
