-- Smoke test: loads Lore against a minimal fake WoW API and renders every tab.
-- Run with any Lua 5.1+: lua tools/smoke_test.lua
unpack, time, date = unpack or table.unpack, os.time, os.date
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
local function Obj()
    local o = { _shown = true, _w = 0, _scripts = {} }
    local special = {
        GetStringHeight = function() return 12 end,
        GetStringWidth = function() return 50 end,
        SetWidth = function(self, w) self._w = w end,
        SetSize = function(self, w) self._w = w end,
        GetWidth = function(self) return self._w end,
        SetHeight = function(self, h) self._h = h end,
        SetParent = function(self, parent) self._parent = parent end,
        SetFrameLevel = function(self, level) self._frameLevel = level end,
        GetFrameLevel = function(self) return rawget(self, "_frameLevel") or 1 end,
        SetPoint = function(self, _, relativeTo) self._relativeTo = relativeTo end,
        Show = function(self)  -- like the game, showing a hidden frame runs its OnShow
            local wasShown = self._shown
            self._shown = true
            if not wasShown and self._scripts.OnShow then self._scripts.OnShow(self) end
        end,
        Hide = function(self) self._shown = false end,
        SetShown = function(self, v) self._shown = v and true or false end,
        IsShown = function(self) return self._shown end,
        SetChecked = function(self, v) self._checked = v and true or false end,
        GetChecked = function(self) return self._checked end,
        SetScript = function(self, k, fn) self._scripts[k] = fn end,
        GetScript = function(self, k) return self._scripts[k] end,
        GetHighlightTexture = function() return Obj() end,
        GetCheckedTexture = function() return Obj() end,
        CreateTexture = function() return Obj() end,
        CreateFontString = function() return Obj() end,
        GetPoint = function() return "CENTER", nil, "CENTER", 0, 0 end,
        StartMoving = function() end, StopMovingOrSizing = function() end,
        SetText = function(self, t) assert(t == nil or type(t) == "string" or type(t) == "number", "SetText got " .. type(t)); self._text = t end,
    }
    return setmetatable(o, { __index = function(_, k)
        if special[k] then return special[k] end
        return function() end
    end })
end
function CreateFrame(_, name) local f = Obj(); if name then _G[name] = f end; return f end
UIParent, DEFAULT_CHAT_FRAME, GameTooltip, Minimap = Obj(), Obj(), Obj(), Obj()
Minimap.GetWidth = function() return 140 end
Minimap.GetFrameLevel = function() return 2 end
Minimap.GetCenter = function() return 1000, 800 end
Minimap.GetEffectiveScale = function() return 1 end
GetCursorPosition = function() return 1000, 900 end  -- straight above the minimap's centre
math.atan2 = math.atan2 or math.atan                 -- WoW's Lua 5.1 has atan2
DEFAULT_CHAT_FRAME.AddMessage = function(_, m) print("[chat] " .. m) end
C_Timer = { After = function(_, fn) fn() end }
UnitFactionGroup = function() return "Horde" end
UnitLevel = function() return 9 end
UnitName = function() return "Grukk" end
UnitRace = function() return "Orc", "Orc", 2 end
UnitClass = function() return "Warrior", "WARRIOR", 1 end
UnitSex = function() return 2 end
GetRealZoneText = function() return "Durotar" end
LOG = { 823 }       -- Report to Orgnil: a chapter of the Burning Blade story
local DONE = { [753] = true, [775] = true }  -- finished Rites of the Earthmother before Lore
C_QuestLog = {
    IsQuestFlaggedCompleted = function(id) return DONE[id] or false end,
    GetNumQuestLogEntries = function() return #LOG + 1 end,
    GetInfo = function(i) if i == 1 then return { isHeader = true } end return { questID = LOG[i - 1], isHeader = false } end,
}
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
SlashCmdList, UISpecialFrames, tinsert = {}, {}, table.insert
HOOKS = {}
function hooksecurefunc(a, b, c)  -- records hooks; the test calls them like Blizzard would
    if type(a) == "string" then HOOKS[a] = b else HOOKS[b] = c end
end

-- The map library needs the real game; a fake records which pins Lore places.
PINS = {}
HBD_PINS_WORLDMAP_SHOW_CURRENT, HBD_PINS_WORLDMAP_SHOW_PARENT = -1, 1
local fakePins = {
    AddWorldMapIconMap = function(_, ref, icon, map, x, y) PINS[#PINS + 1] = { kind = "world", map = map, x = x, y = y, info = icon.info } end,
    AddMinimapIconMap = function(_, ref, icon, map, x, y) PINS[#PINS + 1] = { kind = "minimap", map = map, x = x, y = y } end,
    RemoveAllWorldMapIcons = function() PINS = {} end,
    RemoveAllMinimapIcons = function() end,
}
LibStub = function() return fakePins end
WorldMapFrame = Obj()
WorldMapFrame.SetMapID = function(_, id) WorldMapFrame._map = id end

local root = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/../src/"
local function LoadAddon()
    local addon = {}
    for line in io.lines(root .. "Lore.toc") do
        if line:match("%.lua$") and not line:match("^Libs") then
            assert(loadfile(root .. line:gsub("\\", "/")))("Lore", addon)
        end
    end
    return addon
end
local ns = LoadAddon()

ns:ADDON_LOADED("Lore")
ns:PLAYER_LOGIN()
assert(ns.faction == "Horde" and ns.Theme.accentName == "Red", "a Horde character gets the Horde book")
print(("stories: %d total, %d for an orc warrior"):format(#ns.stories, #ns.myStories))

-- The selected story quest puts a badge alongside the quest details buttons.
do
    local header, compendium = Obj(), Obj()
    header.GetFrameLevel = function() return 2 end
    header.BackButton = false
    local details = { BackFrame = header, questID = 823, IsVisible = function() return true end }
    local onHide
    details.HookScript = function(_, script, callback)
        assert(script == "OnHide")
        onHide = callback
    end
    local played = 0
    PlaySound = function(id, channel)
        assert(id == ns.Theme.horn and channel == "Master")
        played = played + 1
    end
    QuestMapFrame = { DetailsFrame = details }
    QuestMapFrame_ShowQuestDetails = function() end
    VoiceOver = { QuestsTab = { mapButton = compendium } }
    local originalCreateFrame = CreateFrame
    local badgeFrame, anchor
    CreateFrame = function(kind, name, parent)
        local frame = originalCreateFrame(kind, name, parent)
        if parent == header then
            badgeFrame = frame
            frame.SetPoint = function(_, _, relative) anchor = relative end
        end
        return frame
    end
    ns.UI.badgeEvents:GetScript("OnEvent")(nil, "ADDON_LOADED")
    CreateFrame = originalCreateFrame
    assert(badgeFrame and badgeFrame:IsShown() and anchor == compendium, "story quest badge goes beside the Compendium")
    assert(played == 0, "initial badge refresh does not play the horn")
    HOOKS.QuestMapFrame_ShowQuestDetails()
    HOOKS.QuestMapFrame_ShowQuestDetails()
    assert(played == 1, "opening a story quest sounds the horn once across redraws")
    onHide()
    HOOKS.QuestMapFrame_ShowQuestDetails()
    assert(played == 2, "reopening the same quest sounds the horn again")
    details.questID = 999999
    HOOKS.QuestMapFrame_ShowQuestDetails()
    assert(not badgeFrame:IsShown() and played == 2, "ordinary quests clear the badge and stay silent")
    ns.db.settings.horn = false
    details.questID = 823
    compendium:Hide()
    HOOKS.QuestMapFrame_ShowQuestDetails()
    assert(badgeFrame:IsShown() and anchor == header, "badge works without visible Spoken buttons")
    assert(played == 2, "the War horn setting also controls map quest details")
    ns.db.settings.horn = true
    ns.db.settings.badges = false
    ns.UI.MarkQuestDetails()
    assert(not badgeFrame:IsShown(), "Story badges also controls the details icon")
    ns.db.settings.badges = true
    PlaySound = nil
    QuestMapFrame, QuestMapFrame_ShowQuestDetails, VoiceOver = nil, nil, nil
end

-- Multiple active tales remain visible, and chapter turn-ins survive addon reloads.
do
    local savedLog, savedDone, savedEntry = LOG, DONE[775], ns.db.journal.q752
    DONE[775], ns.db.journal.q752 = nil, nil
    LOG = { 823, 757 }
    local current = ns:GetCurrentStories()
    assert(#current == 2, "both Ak'Zeloth and Rites are current")
    ns.UI.ShowTab("current")
    local function HasText(text)
        for _, fs in ipairs(ns.UI.textPool.used) do
            if fs._text == text then return true end
        end
        return false
    end
    assert(HasText("2 tales underway"), "active tale count is visible above chapters")
    assert(HasText("Ak'Zeloth") and HasText("Rites of the Earthmother"), "both tales are named in the switcher")
    ns.UI.rowPool.used[2]:GetScript("OnClick")()
    assert(HasText(current[2].story.quests[current[2].progress.activeIndex].name), "switching shows the other tale's chapter")
    assert(ns.db.currentStoryID == current[2].story.id, "the selected tale is saved per character")
    ns.UI.Toggle()
    ns.UI.Toggle()
    assert(HasText(current[2].story.quests[current[2].progress.activeIndex].name), "reopening keeps the selected tale")
    local slash = SlashCmdList.LORE
    local savedFrame, savedScroll, savedMinimap = LoreFrame, LoreScrollFrame, LoreMinimapButton
    local restored = LoadAddon()
    restored:ADDON_LOADED("Lore")
    restored:PLAYER_LOGIN()
    restored.UI.ShowTab("current")
    local restoredChapter = false
    for _, fs in ipairs(restored.UI.textPool.used) do
        if fs._text == current[2].story.quests[current[2].progress.activeIndex].name then
            restoredChapter = true
        end
    end
    assert(restoredChapter, "a fresh addon instance restores the selected tale's chapter")
    restored.UI.frame:Hide()
    LoreFrame, LoreScrollFrame, LoreMinimapButton = savedFrame, savedScroll, savedMinimap
    _G.Lore, SlashCmdList.LORE = ns, slash
    LOG = { current[1].story.quests[current[1].progress.activeIndex].ids[1] }
    local savedOpening = DONE[753]
    DONE[753] = nil  -- Rites must have no completed chapters to stop being current.
    ns.UI.Refresh()
    assert(HasText(current[1].story.name), "selection falls back when the selected tale leaves the log")
    assert(ns.db.currentStoryID == current[1].story.id, "the fallback selection replaces the unavailable tale")
    DONE[753] = savedOpening
    LOG = { 823, 757 }
    ns.UI.Refresh()
    ns.UI.frame:Hide()
    ns:RefreshPins()
    assert(#PINS == 0, "multiple active tales do not expose future chapter pins")
    ns:QUEST_TURNED_IN(823)
    assert(ns.db.completedQuests[823], "Report to Orgnil is saved per character")
    assert(not ns:GetJournalEntry("q823"), "one chapter does not finish Ak'Zeloth")
    local slash = SlashCmdList.LORE
    local reloaded = LoadAddon()
    reloaded:ADDON_LOADED("Lore")
    assert(reloaded:IsQuestDone(823), "saved turn-ins survive a fresh addon instance")
    _G.Lore = ns
    SlashCmdList.LORE = slash
    ns.db.completedQuests[823] = nil
    LOG, DONE[775], ns.db.journal.q752 = savedLog, savedDone, savedEntry
end

-- A completed opening keeps the Prodigal Lich current between quests and reloads.
do
    local savedLog = LOG
    local lich = ns.questToStory[358]
    local savedDone, savedCompletion = DONE[358], ns.db.completedQuests[358]
    LOG = { 823 }
    DONE[358] = true
    local current = ns:GetCurrentStories()
    assert(#current == 2, "Ak'Zeloth and the partially completed Lich are current")
    local progress = ns:GetStoryProgress(lich)
    assert(not progress.activeIndex and progress.nextIndex == 2, "chapter II is next without an active quest")
    ns.db.currentStoryID = ns.questToStory[823].id
    ns.UI.ShowTab("current")
    local function CountMissingQuestLabels()
        local count = 0
        for _, fs in ipairs(ns.UI.textPool.used) do
            if fs._text == "No quest in your log" then count = count + 1 end
        end
        return count
    end
    assert(CountMissingQuestLabels() == 1, "the switcher flags only the tale without a quest in the log")
    local lichRow
    for i, item in ipairs(current) do
        if item.story == lich then lichRow = i end
    end
    local row = ns.UI.rowPool.used[lichRow]
    local pickup = "Pick up from Magistrate Sevren"
    local pickupVisible
    for _, fs in ipairs(ns.UI.textPool.used) do
        if fs._relativeTo == row and (fs._text or ""):find(pickup, 1, true) then pickupVisible = true end
    end
    assert(pickupVisible, "the switcher names the next quest giver before the tale is selected")
    local switcherMap
    for _, button in ipairs(ns.UI.buttonPool.used) do
        if button._text == "Map pickup" and button._relativeTo == row then switcherMap = button end
    end
    local showOnMap, mappedIndex = ns.ShowOnMap
    ns.ShowOnMap = function(_, story, index)
        assert(story == lich, "the switcher map button targets its own tale")
        mappedIndex = index
        return "marked"
    end
    assert(switcherMap, "a tale with a known pickup has its own map button")
    assert(switcherMap._parent == row and switcherMap:GetFrameLevel() > row:GetFrameLevel(),
        "the map button receives clicks above the tale row")
    switcherMap:GetScript("OnClick")()
    ns.ShowOnMap = showOnMap
    assert(mappedIndex == 2, "the switcher map button targets the next chapter")
    assert(not ns.UI.frame:IsShown(), "the map button clears the book out of the way")
    ns.UI.frame:Show()
    ns.UI.rowPool.used[lichRow]:GetScript("OnClick")()
    local chapterVisible = false
    for _, fs in ipairs(ns.UI.textPool.used) do
        if fs._text == "The Prodigal Lich" then chapterVisible = true end
    end
    assert(chapterVisible, "the next chapter is expanded between quests")
    assert(CountMissingQuestLabels() == 2, "the selected tale also shows the status above its chapters")
    LOG = {}
    ns.UI.Refresh()
    assert(CountMissingQuestLabels() == 1, "the status stays visible with only one current tale")
    pickupVisible = false
    for _, fs in ipairs(ns.UI.textPool.used) do
        if (fs._text or ""):find(pickup, 1, true) then pickupVisible = true end
    end
    assert(pickupVisible, "the next chapter names the pickup location even without a switcher")
    local mapButton = ns.UI.buttonPool.used[1]
    assert(mapButton._text == "Show pickup on map", "the next chapter has a pickup map button")
    local showOnMap, mappedIndex = ns.ShowOnMap
    ns.ShowOnMap = function(_, story, index)
        assert(story == lich, "the map button targets the selected tale")
        mappedIndex = index
    end
    mapButton:GetScript("OnClick")()
    ns.ShowOnMap = showOnMap
    assert(mappedIndex == 2, "the map button targets the next chapter")
    LOG = { lich.quests[2].ids[1] }
    ns:QUEST_LOG_UPDATE()
    assert(CountMissingQuestLabels() == 0, "accepting the next chapter clears the status")
    LOG = { 823 }
    DONE[358] = nil
    ns:QUEST_TURNED_IN(358)
    local slash = SlashCmdList.LORE
    local reloaded = LoadAddon()
    reloaded:ADDON_LOADED("Lore")
    reloaded:LoadStories("Horde")
    reloaded:BuildMyStories()
    assert(#reloaded:GetCurrentStories() == 2, "started tales remain current after reloading saved turn-ins")
    _G.Lore, SlashCmdList.LORE = ns, slash
    DONE[358], ns.db.completedQuests[358] = savedDone, savedCompletion
    LOG = savedLog
    ns.UI.Refresh()
    ns.UI.frame:Hide()
end

-- Suggestions use current zone and level, including visits to another starting zone.
do
    local oldLevel, oldZone, oldStories = UnitLevel, GetRealZoneText, ns.myStories
    local savedDone, savedEntry = DONE[775], ns.db.journal.q752
    DONE[775], ns.db.journal.q752 = nil, nil
    local level, zone = 1, "Durotar"
    UnitLevel = function() return level end
    GetRealZoneText = function() return zone end
    ns.myStories = { ns.storiesById.q823, ns.storiesById.q752 }
    assert(#ns:SuggestStories(6) == 1 and ns:SuggestStories(6)[1].id == "q823", "a fresh Orc gets the local prologue")
    local opening = ns:SuggestStories(6)[1].quests[1]
    assert(opening.ids[1] == 4641 and opening.giver == "Kaltunk", "the opening points to Kaltunk")
    ns.myStories = { ns.storiesById.q752 }
    assert(ns:GetSuggestionGuidance():find("Durotar", 1, true), "empty suggestions explain where to adventure")
    ns.myStories = { ns.storiesById.q823, ns.storiesById.q752 }
    level = 4
    assert(ns:SuggestStories(6)[1].id == "q823" and #ns:SuggestStories(6) == 1, "local tale appears as levels permit")
    assert(#ns:SuggestStories(6, "q823") == 0, "excluded tales stay excluded")
    zone, level = "Mulgore", 1
    assert(ns:SuggestStories(6)[1].id == "q752", "visiting Mulgore offers its local tale regardless of race")
    zone, level = "Durotar", 10
    assert(#ns:SuggestStories(6) == 2 and ns:SuggestStories(6)[1].id == "q823", "later suggestions expand but prefer the current zone")
    DONE[775], ns.db.journal.q752 = savedDone, savedEntry
    UnitLevel, GetRealZoneText, ns.myStories = oldLevel, oldZone, oldStories
end

-- Build checks: required side quests are chapters, and eligibility covers every chapter.
for _, s in ipairs(ns.stories) do
    for _, q in ipairs(s.quests) do
        for _, id in ipairs(q.ids) do
            if id == 5742 then  -- Redemption needs Demon Dogs, Blood Tinged Skies, Carrion Grubbage
                for _, pre in ipairs({ 5542, 5543, 5544 }) do
                    assert(ns.questToStory[pre] == s, "In Dreams keeps Redemption's required quests")
                end
            end
        end
    end
    if s.id == "q1506" then
        assert(s.races and #s.races == 1 and s.races[1] == 2, "Creature of the Void is Orc-only")
    end
end
-- Forever inserts two required chapters before Rane offers Ivar the Foul.
do
    local story = assert(ns.storiesById.q428)
    local expected = { 428, 429, 430, 91920, 91921, 425 }
    assert(#story.quests == #expected, "Wild Hearts includes both Forever chapters")
    for i, id in ipairs(expected) do
        assert(story.quests[i].ids[1] == id and ns.questToStory[id] == story,
            "Wild Hearts preserves Forever quest order and tale identity")
    end
    local saved = {}
    for _, id in ipairs(expected) do saved[id], DONE[id] = DONE[id], nil end
    for i, id in ipairs(expected) do
        assert(ns:GetStoryProgress(story).nextIndex == i, "Wild Hearts advances through every required chapter")
        DONE[id] = true
    end
    assert(ns:GetStoryProgress(story).done == #expected, "Wild Hearts completes after Ivar")
    for _, id in ipairs(expected) do DONE[id] = saved[id] end
end
-- Journal entries are keyed by story ID and each quest maps to one story, so both are unique.
do
    for storyID, expected in pairs({
        q356 = {356, 99156, 92422},
        q447 = {447, 450, 451, 95216},
    }) do
        local story = assert(ns.storiesById[storyID])
        assert(story.kind == "dungeon" and story.maxLevel == 22, "Forever dungeon tale classification")
        assert(#story.quests == #expected, "Forever dungeon tale has every prerequisite")
        local saved = {}
        for _, id in ipairs(expected) do saved[id], DONE[id] = DONE[id], nil end
        for i, id in ipairs(expected) do
            local chapter = story.quests[i]
            assert(chapter.ids[1] == id and #chapter.ids == 1 and ns.questToStory[id] == story,
                "Forever chapters keep their order and distinct identities")
            assert(chapter.summary and chapter.summary ~= "" and chapter.giverMap and chapter.enderMap,
                "Forever chapters have narrative and map locations")
            assert(ns:GetStoryProgress(story).nextIndex == i, "Forever dungeon tale advances through prerequisites")
            DONE[id] = true
        end
        assert(ns:GetStoryProgress(story).done == #expected, "Dungeon finale completes the tale")
        for _, id in ipairs(expected) do DONE[id] = saved[id] end
    end
end
local seenStory, seenQuest = {}, {}
for _, s in ipairs(ns.stories) do
    assert(not seenStory[s.id], "duplicate story ID " .. s.id)
    seenStory[s.id] = true
    for _, q in ipairs(s.quests) do
        for _, id in ipairs(q.ids) do
            assert(not seenQuest[id], "quest " .. id .. " is in two stories")
            seenQuest[id] = true
        end
    end
end
-- IDs stay as they were before required quests were added (In Dreams kept q5543).
assert(ns.storiesById.q5543 and ns.storiesById.q5543.name == "In Dreams", "In Dreams keeps its ID")
assert(ns.storiesById.q3518 and ns.storiesById.q3561, "both Jediga payments keep their own IDs")
-- A required quest outside the story filters (3982 is a repeatable escort) still gets a chapter.
assert(ns.questToStory[3982] == ns.storiesById.q4001, "the Royal Rescue keeps its required escort")

local function Count() local n = 0 for _, p in ipairs(ns.UI.pools) do n = n + #p.used end return n end

SlashCmdList.LORE("")
assert(LoreFrame:IsShown(), "frame should be shown")
local story, progress = ns:GetCurrentStory()
print("current story:", story and story.name, progress and progress.activeIndex)
for _, key in ipairs({ "current", "browse", "journal", "settings" }) do
    ns.UI.SelectTab(key)
    print(("%-8s regions=%d height=%d"):format(key, Count(), rawget(ns.UI.content, "_h") or 0))
end
for _, e in ipairs(ns:GetJournalEntries()) do print("journal:", e.story.name, e.entry.preLore and "pre-Lore" or e.entry.completedAt) end
print("format:", ns:FormatQuestText("Hello $N the $C, $R.$B$BYou are a $gman:woman;."))
print("roman:", ns.UI.Roman(4), ns.UI.Roman(9), ns.UI.Roman(14), ns.UI.Roman(27), ns.UI.Roman(49))
ns.UI.SelectTab("journal"); SlashCmdList.LORE(""); SlashCmdList.LORE("")
assert(ns.UI.activeTab == "current", "should reopen on current")
LOG = {}
ns.UI.Refresh()
print("empty quest log renders:", Count(), "regions")
-- Pins: with an empty log there's no current tale, so suggestions get world-map pins.
ns:RefreshPins()
print("suggestion pins:", #PINS)
for _, p in ipairs(PINS) do assert(p.x > 0 and p.x <= 1 and p.y > 0 and p.y <= 1, "pin coords must be 0-1") end

-- Dark Storms (806) in the log, its first step done: the game marks Dark Storms itself, so
-- Lore must not pin the future chapter (Margoz) on either map.
LOG, DONE[823] = { 806 }, true
ns:RefreshPins()
for _, p in ipairs(PINS) do print("pin:", p.kind, p.map, p.x, p.y, p.info and (p.info.title .. " / " .. p.info.action)) end
assert(#PINS == 0, "Dark Storms in the log suppresses automatic future chapter pins")
LOG, DONE[806] = {}, true
ns:RefreshPins()
assert(#PINS > 0, "recommendation pins return when no tale is active")
LOG, DONE[806] = { 806 }, nil
ns:RefreshPins()
assert(#PINS == 0, "resuming a tale clears recommendation pins")

-- Show on the map: only adds a pin where the map has none. Dark Storms is in the log (the
-- game marks it); a future chapter is pinned only when explicitly requested.
local tale = ns:GetCurrentStory()
assert(ns:ShowOnMap(tale, 7) == "game" and #PINS == 0, "a chapter in the log gets no Lore pin")
assert(ns:ShowOnMap(tale, 8) == "marked" and #PINS == 2, "explicitly requesting a future chapter adds its pin")
assert(ns:ShowOnMap(tale, #tale.quests) == "marked" and #PINS == 2, "any other chapter gets a pin")
print("marked map:", WorldMapFrame._map, "pins now", #PINS)
local chapter = tale.quests[8]
local panned = false
OpenMapAPI = {
    major = 1,
    IsStitched = function() return true end,
    WorldFromMap = function(map, x, y)
        assert(map == chapter.giverMap and x == chapter.giverX / 100 and y == chapter.giverY / 100)
        return 0.25, 0.75
    end,
    ShowWorld = function(u, v)
        assert(u == 0.25 and v == 0.75)
        panned = true
        return true
    end,
}
WorldMapFrame._map = false
assert(ns:ShowOnMap(tale, 8) == "marked" and #PINS == 2)
assert(panned and not WorldMapFrame._map, "a stitched map pans to the chapter")
OpenMapAPI.WorldFromMap = function() return nil end
ns:ShowOnMap(tale, 8)
assert(WorldMapFrame._map == chapter.giverMap, "unmapped locations use Blizzard map navigation")
OpenMapAPI = nil
local swarm, swarmChapter = ns:GetChapter(1148)
local swarmQuest = swarm.quests[swarmChapter]
local pickupMap = swarmQuest.giverMap
WorldMapFrame._map = false
assert(ns:ShowOnMap(swarm, swarmChapter) == nil and not WorldMapFrame._map,
    "a level-locked quest does not open the pickup map")
local savedUnitLevel = UnitLevel
UnitLevel = function() return swarmQuest.pickupPrerequisite.requiredLevel end
assert(ns:QuestPickupBlocker(swarmQuest):find("Moktar Krin", 1, true),
    "the item-started quest names the enabling quest giver")
assert(ns:ShowOnMap(swarm, swarmChapter) == "marked" and WorldMapFrame._map == 1441
    and PINS[1].info.title == "The Swarm Grows"
    and PINS[1].x == swarmQuest.pickupPrerequisite.giverX / 100,
    "the pickup map points to Moktar Krin until The Swarm Grows is active or complete")
ns.marked = nil
WorldMapFrame._map = false
local savedLog = LOG
LOG = { 806, 1147 }
assert(not ns:QuestPickupBlocker(swarmQuest), "accepting The Swarm Grows unlocks the pickup")
LOG = savedLog
DONE[1147] = true
swarmQuest.giverMap = nil
assert(ns:ShowOnMap(swarm, swarmChapter) == nil and not WorldMapFrame._map,
    "a chapter with an unknown pickup does not send the player to its turn-in")
swarmQuest.giverMap = pickupMap
assert(ns:ShowOnMap(swarm, swarmChapter) == "marked", "an item-started chapter can pin its pickup")
assert(WorldMapFrame._map == 1441 and PINS[1].x == swarm.quests[swarmChapter].giverX / 100
    and PINS[1].info.action:find("Rustmaul Dig Site", 1, true),
    "Parts of the Swarm pins its drop site in Thousand Needles")
DONE[1147] = nil
UnitLevel = savedUnitLevel
-- A manual chapter pin must disappear as the player advances, including when the
-- completion flag arrives without an intervening refresh while it was in the log.
local scarlet = ns.storiesById.q381
ns:ShowOnMap(scarlet, 2)
LOG = { 383 } -- Vital Intelligence
ns.db.completedQuests[380] = true
ns:RefreshPins()
assert(ns.marked == nil and #PINS == 0, "completed Night Web's Hollow clears both map pins")
ns.db.completedQuests[380] = nil
ns:ShowOnMap(scarlet, 2)
LOG = { 380 }
ns:QUEST_LOG_UPDATE()
assert(ns.marked == nil and #PINS == 0, "accepting a marked chapter clears its selection")
LOG = { 383 }
ns:RefreshPins()
assert(#PINS == 0, "an old manual pin cannot return after leaving the quest log")
LOG = { 806 }
SlashCmdList.LORE("pins")
assert(#PINS == 0, "pins off should clear them")
SlashCmdList.LORE("pins")
-- Minimap button: created at login, left-click toggles the book, drag moves it, /lore minimap hides it.
local button = LoreMinimapButton
assert(button, "minimap button should exist after login")
local wasShown = LoreFrame:IsShown()
button._scripts.OnClick(button, "LeftButton")
assert(LoreFrame:IsShown() ~= wasShown, "left-click toggles the book")
button._scripts.OnDragStart(button)
button._scripts.OnUpdate(button)
button._scripts.OnDragStop(button)
print("minimap angle after drag:", ns.db.settings.minimapAngle)
assert(math.abs(ns.db.settings.minimapAngle - 90) < 0.01, "dragging above the centre puts it at 90 degrees")
SlashCmdList.LORE("minimap")
assert(not button:IsShown(), "/lore minimap hides it")
SlashCmdList.LORE("minimap")
assert(button:IsShown(), "and shows it again")

-- Quest badges: a gossip list with a story quest (Dark Storms), a filler quest, and a plain
-- gossip option; only the story quest gets a badge.
local function QuestButton(data) local b = Obj(); b.GetElementData = function() return data end; return b end
local gossipButtons = {
    QuestButton({ availableQuestButton = true, info = { questID = 806, title = "Dark Storms" } }),
    QuestButton({ availableQuestButton = true, info = { questID = 999999, title = "Thinning the Boars" } }),
    QuestButton({ info = { name = "I'd like to train." } }),
}
GossipFrame = Obj()
GossipFrame.GreetingPanel = { ScrollBox = { ForEachFrame = function(_, fn) for _, b in ipairs(gossipButtons) do fn(b) end end } }
local onEvent = ns.UI.badgeEvents._scripts.OnEvent
onEvent(nil, "GOSSIP_SHOW")
assert(ns.UI.MarkGossip() == 1, "only the story quest in a gossip list gets a badge")
GossipFrame:Show()
SlashCmdList.LORE("badges")  -- off: a badge already drawn in an open list goes too
assert(not ns.UI.BadgeOn(gossipButtons[1]):IsShown(), "turning badges off clears an open gossip list")
SlashCmdList.LORE("badges")
assert(ns.UI.BadgeOn(gossipButtons[1]):IsShown(), "turning badges on marks it again")

-- Quest greeting without quest IDs: the title only counts when this NPC gives that chapter.
local darkStorms = tale.quests[7]
UnitName = function(unit) if unit == "npc" then return darkStorms.giver end return "Grukk" end
local greet = Obj(); greet.isActive = 0; greet.GetID = function() return 1 end; greet.GetText = function() return darkStorms.name end
QuestFrameGreetingPanel = Obj()
QuestFrameGreetingPanel.titleButtonPool = { EnumerateActive = function() local done; return function() if not done then done = true return greet end end end }
assert(ns.UI.MarkGreeting() == 1, "title match from the right NPC is badged")
UnitName = function(unit) if unit == "npc" then return "Some Peon" end return "Grukk" end
assert(ns.UI.MarkGreeting() == 0, "same title from another NPC is not")

-- The tag beside the quest window names the tale and chapter.
QuestFrame = Obj()
GetQuestID = function() return 806 end
local played = {}
PlaySound = function(id) played[#played + 1] = id end
onEvent(nil, "QUEST_DETAIL")
assert(played[1] == 8212, "a story quest's offer sounds the Horde horn")
print("quest tag:", LoreQuestTag.story._text, "/", LoreQuestTag.chapter._text)
assert(LoreQuestTag:IsShown() and LoreQuestTag.chapter._text == "Chapter VII of " .. ns.UI.Roman(#tale.quests))
GetQuestID = function() return 999999 end
onEvent(nil, "QUEST_DETAIL")
assert(not LoreQuestTag:IsShown(), "no tag on filler quests")
assert(#played == 1, "no horn on filler quests")
GetQuestID = function() return 806 end
SlashCmdList.LORE("horn")
onEvent(nil, "QUEST_DETAIL")
assert(#played == 1 and not ns.db.settings.horn, "/lore horn silences it")
SlashCmdList.LORE("horn")
SlashCmdList.LORE("debug")  -- the diagnostic must not error

-- Chronicle: clicking a tale opens its page; "Show me where..." marks the map; back returns.
if not LoreFrame:IsShown() then SlashCmdList.LORE("") end
ns.UI.SelectTab("browse")
local clicked
for _, label in ipairs(ns.UI.textPool.used) do
    if label._text == tale.name then
        clicked = label._relativeTo
        break
    end
end
assert(clicked and clicked._scripts.OnClick, "the Chronicle lists the tale as a clickable row")
clicked._scripts.OnClick(clicked)
local preview = ns.storiesById[ns.UI.preview]
assert(ns.UI.activeTab == "browse" and preview == tale, "clicking a Chronicle row opens the tale's page")
print("preview:", preview.name, Count(), "regions")
ns.UI.ShowStory(tale)  -- unfinished, with a chapter in the log
local where
for _, b in ipairs(ns.UI.buttonPool.used) do
    if (b._text or ""):match("^Show me where") then where = b end
end
assert(where, "an unfinished tale has a Show me where button")
WorldMapFrame._map = nil
where._scripts.OnClick(where)
assert(WorldMapFrame._map, "Show me where opens the map")
local back = ns.UI.rowPool.used[1]
back._scripts.OnClick(back)
assert(ns.UI.preview == nil, "back returns to the list")
-- A chapter that needs another tale's quest says so until that quest is done.
local needs
for _, s in ipairs(ns.stories) do
    for i, q in ipairs(s.quests) do
        if q.after then needs = needs or { story = s, index = i, quest = q } end
    end
end
assert(needs, "the data has chapters that wait on another tale")
local other, otherIndex = ns:GetChapter(needs.quest.after[1])
assert(other and other ~= needs.story, "the prerequisite belongs to another kept tale")
local function NeedsLine()
    for _, fs in ipairs(ns.UI.textPool.used) do
        if (fs._text or ""):match("^Needs ") then return fs._text end
    end
end
ns.marked = nil
ns.UI.ShowStory(needs.story)
ns.UI.ChapterList(ns.UI.NewLayout(300), needs.story, ns:GetStoryProgress(needs.story), needs.index)
print("prerequisite:", NeedsLine())
assert(NeedsLine() and NeedsLine():find(other.name, 1, true), "names the other tale")
DONE[needs.quest.after[1]] = true
ns.UI.Refresh()
ns.UI.ChapterList(ns.UI.NewLayout(300), needs.story, ns:GetStoryProgress(needs.story), needs.index)
assert(not NeedsLine(), "no line once the prerequisite is done")
DONE[needs.quest.after[1]] = nil
-- From the journal (a finished tale: no map button) and the bookmarks reset the page.
ns.UI.SelectTab("journal")
ns.UI.ShowStory(ns.storiesById[ns:GetJournalEntries()[1].story.id])
for _, b in ipairs(ns.UI.buttonPool.used) do
    assert(not (b._text or ""):match("^Show me where"), "finished tales have no map button")
end
ns.UI.SelectTab("browse")
assert(ns.UI.preview == nil, "the bookmark opens the list, not the last page")

-- Story messages: accepting a chapter, turning one in, a new tale, the end of a tale, and off.
local said
local addMessage = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) said = m; addMessage(self, m) end
local function Said(fn) said = nil; fn(); return said and said:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
-- Minimum acceptance levels differ from quest difficulty levels, including mid-tale gates.
do
    local oldLevel = UnitLevel
    local story = ns.storiesById.q356
    local chapter = story.quests[3]
    local first, second, saved = DONE[356], DONE[99156], ns.db.completedQuests[99156]
    UnitLevel = function() return 14 end
    DONE[356], DONE[99156] = true, nil
    assert(chapter.level == 22 and chapter.requiredLevel == 15, "Acceptance level is distinct from difficulty")
    assert(ns:IsQuestLevelLocked(chapter), "Rath'mael is locked at 14")
    local message = Said(function() ns:QUEST_TURNED_IN(99156) end)
    assert(message:find("requires level 15", 1, true), "Turn-in message explains the next chapter's level gate")
    ns.UI.ShowStory(story)
    local found = false
    for _, fs in ipairs(ns.UI.textPool.used) do
        if fs._text == "Requires level 15 to accept this quest." then found = true end
    end
    assert(found, "Expanded next chapter displays the level gate")
    UnitLevel = function() return 15 end
    assert(not ns:IsQuestLevelLocked(chapter), "Rath'mael unlocks exactly at 15")
    assert(not ns:IsQuestLevelLocked({}), "Missing metadata does not invent a level gate")
    for _, faction in pairs(ns.storyData) do
        for _, tale in ipairs(faction) do
            for _, quest in ipairs(tale.quests) do
                assert(type(quest.requiredLevel) == "number", "Every faction's chapter has an acceptance level")
            end
        end
    end
    UnitLevel = oldLevel
    DONE[356], DONE[99156], ns.db.completedQuests[99156] = first, second, saved
    ns.UI.preview = nil
end
assert(Said(function() ns:QUEST_TURNED_IN(806) end):find("Ak'Zeloth, chapter VII of XII done. Next: Margoz, from Orgnil Soulscar.", 1, true))
LOG, DONE[806] = { 828 }, true
assert(Said(function() ns:QUEST_ACCEPTED(828) end):find("Ak'Zeloth, chapter VIII of XII: Margoz.", 1, true))
local fresh
for _, s in ipairs(ns.myStories) do
    if ns:GetStoryProgress(s).done == 0 and not ns:IsStoryComplete(s) then fresh = s; break end
end
assert(Said(function() ns:QUEST_ACCEPTED(0, fresh.quests[1].ids[1]) end):find("A new tale begins: " .. fresh.name, 1, true),
    "classic-style (index, questID) arguments work too")
local last = tale.quests[#tale.quests].ids[1]
assert(Said(function() ns:QUEST_TURNED_IN(last) end):find("Tale complete: Ak'Zeloth", 1, true))
assert(ns:GetJournalEntry(tale.id).completedAt, "the finished tale is in the journal")
assert(Said(function() ns:QUEST_TURNED_IN(999999) end) == nil, "filler quests say nothing")
SlashCmdList.LORE("messages")
assert(Said(function() ns:QUEST_ACCEPTED(fresh.quests[1].ids[1]) end) == nil, "/lore messages turns them off")
SlashCmdList.LORE("messages")

-- Completion flags may arrive after the fixed login delay. A later log update
-- must reconcile the journal, without changing dated completions from this session.
local delayed = fresh.quests[#fresh.quests].ids[1]
DONE[delayed] = true
assert(not ns:GetJournalEntry(fresh.id), "late flags have not yet been reconciled")
ns:QUEST_LOG_UPDATE()
assert(ns:GetJournalEntry(fresh.id).preLore, "late completion flags populate the journal")
assert(ns:GetJournalEntry(tale.id).completedAt, "session completion keeps its date")
DONE[delayed] = nil

-- Model the real timer: level and quest events coalesce, and UnitLevel changes
-- after PLAYER_LEVEL_UP rather than being read from its event handler.
local after, playerLevel, refreshPins = C_Timer.After, UnitLevel, ns.RefreshPins
local pending, observedLevel, refreshes = {}, nil, 0
C_Timer.After = function(delay, fn)
    pending[#pending + 1] = fn
end
ns.RefreshPins = function(self)
    refreshes = refreshes + 1
    observedLevel = self:PlayerLevel()
end
ns:PLAYER_LEVEL_UP(10)
ns:QUEST_LOG_UPDATE()
assert(#pending == 1 and refreshes == 0, "event bursts schedule one deferred refresh")
UnitLevel = function() return 10 end
pending[1]()
assert(refreshes == 1 and observedLevel == 10, "level-up refresh reads the updated player level")
C_Timer.After, UnitLevel, ns.RefreshPins = after, playerLevel, refreshPins

-- Settings: /lore settings opens the tab; each option is a checkbox that matches its setting
-- and its slash command; every command is listed; unknown input prints the same list.
LoreFrame:Hide()
SlashCmdList.LORE("settings")
assert(LoreFrame:IsShown() and ns.UI.activeTab == "settings", "/lore settings opens the Settings tab")
assert(#ns.UI.checkPool.used == #ns.options, "one checkbox per option")
local pinsBox = ns.UI.checkPool.used[1]
assert(pinsBox:GetChecked() == ns.db.settings.pins)
pinsBox:SetChecked(false); pinsBox._scripts.OnClick(pinsBox)
assert(ns.db.settings.pins == false and #PINS == 0, "unticking Map pins turns them off")
assert(ns.UI.checkPool.used[1]:GetChecked() == false, "the page redraws with the new state")
SlashCmdList.LORE("pins")
assert(ns.db.settings.pins and ns.UI.checkPool.used[1]:GetChecked(), "the slash command updates the open page")
local minimapBox = ns.UI.checkPool.used[2]
minimapBox:SetChecked(false); minimapBox._scripts.OnClick(minimapBox)
assert(not LoreMinimapButton:IsShown(), "unticking Minimap button hides it")
SlashCmdList.LORE("minimap")
assert(LoreMinimapButton:IsShown())
local helpLines = 0
DEFAULT_CHAT_FRAME.AddMessage = function(_, m) if m:find("/lore") then helpLines = helpLines + 1 end end
SlashCmdList.LORE("help")
assert(helpLines == #ns.commands and #ns.commands == 9, "help lists every command")
DEFAULT_CHAT_FRAME.AddMessage = addMessage

-- Quest log: Retail-style frames. A story title (Margoz, 828), a filler title, an objective
-- line (carries .questID, but isn't a button), a header, and a quest icon (an ID, no text).
-- Story quest titles get the tale tooltip and leave room for the row controls.
local function Row(kind, fields)
    local r = Obj()
    r.GetObjectType = function() return kind end
    for k, v in pairs(fields) do r[k] = v end
    return r
end
local logRows = {
    Row("Button", { questID = 828, Text = Obj() }),
    Row("Button", { questID = 999999, Text = Obj() }),
    Row("Frame", { questID = 828, Text = Obj() }),
    Row("Button", { Text = Obj() }),
    Row("Button", { questID = 828 }),
}
QuestScrollFrame = { Contents = Obj() }
QuestScrollFrame.Contents.GetChildren = function() return unpack(logRows) end
QuestLogQuests_Update = function() end
ns.UI.badgeEvents._scripts.OnEvent(nil, "ADDON_LOADED", "Blizzard_UIPanels_Game")
assert(HOOKS.QuestLogQuests_Update, "Lore hooks the quest log's redraw")
assert(HOOKS.QuestLogQuests_Update() == 1, "one story title in the quest log")
for _, row in ipairs(logRows) do assert(not ns.UI.BadgeOn(row), "quest log rows stay clear of badges") end
logRows[1].questID, logRows[2].questID = 999999, 828
assert(HOOKS.QuestLogQuests_Update() == 1)
-- The Story badges option turns it off, and back on.
SlashCmdList.LORE("badges")
assert(not ns.db.settings.badges and ns.UI.MarkQuestLog() == 0, "/lore badges turns them off")
SlashCmdList.LORE("badges")
assert(ns.UI.MarkQuestLog() == 1, "and back on")
SlashCmdList.LORE("debug")

-- Alliance: a human paladin gets the Alliance tales, acts and blue book.
LoreCharDB, LoreFrame, LoreMinimapButton, LOG = nil, nil, nil, {}
UnitFactionGroup = function() return "Alliance" end
UnitRace = function() return "Human", "Human", 1 end
UnitClass = function() return "Paladin", "PALADIN", 2 end
GetRealZoneText = function() return "Elwynn Forest" end
ns = LoadAddon()
ns:ADDON_LOADED("Lore")
ns:PLAYER_LOGIN()
print(("alliance stories: %d total, %d for a human paladin"):format(#ns.stories, #ns.myStories))
assert(ns.faction == "Alliance" and ns.stories == ns.storyData.Alliance)
assert(ns.storiesById.q373 and ns.storiesById.q373.name == "The Unsent Letter", "the Defias plot is an Alliance tale")
assert(not ns.storiesById.q752, "no Horde tales (Rites of the Earthmother)")
assert(ns.acts[1].name == "Act I - Light and Valor", "Act I is the Alliance's")
assert(ns.Theme.colors.accent == ns.Theme.factions.Alliance.colors.accent, "the accent is Alliance blue")
assert(ns.Theme.textures.crest:find("Alliance"), "the crest is the Alliance's")
local tome
for _, s in ipairs(ns.myStories) do
    if s.name == "The Tome of Divinity" then tome = s end
    local paladin = not s.classes
    for _, c in ipairs(s.classes or {}) do paladin = paladin or c == 2 end
    assert(paladin, s.name .. " is open to paladins")
end
assert(tome, "a paladin gets their class tale")
-- Class quests list trainers of both factions; Alliance mages go to Bink in Ironforge.
assert(ns.questToStory[1947].quests[1].giver == "Bink", "class quests start at the faction's own trainer")
SlashCmdList.LORE("")
for _, key in ipairs({ "current", "browse", "journal", "settings" }) do
    ns.UI.SelectTab(key)
    print(("%-8s regions=%d"):format(key, Count()))
end
ns.UI.SelectTab("browse")
local title, key
for _, fs in ipairs(ns.UI.textPool.used) do
    if fs._text == "The Chronicle of the Alliance" then title = true end
    if (fs._text or ""):match("^Blue tales fit your level") then key = true end
end
assert(title and key, "the Chronicle names the Alliance and its blue tales")

-- A character of neither faction is told Lore doesn't support them, and nothing loads.
LoreCharDB, LoreFrame, LoreMinimapButton = nil, nil, nil
UnitFactionGroup = function() return nil end
ns = LoadAddon()
ns:ADDON_LOADED("Lore")
ns:PLAYER_LOGIN()
assert(ns.faction == nil and #ns.stories == 0 and not LoreMinimapButton, "nothing loads without a faction")
SlashCmdList.LORE("")
assert(not LoreFrame, "the book doesn't open")
print("SMOKE OK")

-- The prologue preserves its order, and warlocks get their own giver and objective.
do
    local horde = LoadAddon()
    horde:LoadStories("Horde")
    local story = horde.storiesById.q823
    for index, id in ipairs({4641, 788, 792, 794, 805, 823}) do
        assert(story.quests[index].ids[1] == id, "Orc prologue chapter order")
    end
    assert(not horde.questToStory[789], "Sting of the Scorpid is outside the tale")
    local oldClass = UnitClass
    UnitClass = function() return "Warlock", "WARLOCK", 9 end
    local warlock = LoadAddon()
    warlock:LoadStories("Horde")
    local chapter = warlock.storiesById.q823.quests[3]
    assert(chapter.giver == "Ruzan" and chapter.objective:find("Heads", 1, true), "warlock familiars route uses Ruzan")
    assert(warlock.questToStory[1499].id == "q823", "warlock report continues the same tale")
    UnitClass = oldClass
    _G.Lore = ns
end
