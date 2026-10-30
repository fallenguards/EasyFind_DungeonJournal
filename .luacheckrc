std = "lua51"
max_line_length = false

-- Standard WoW addon patterns, not real issues.
ignore = {
    "431",  -- shadowing upvalue
    "432",  -- shadowing upvalue argument
}

-- Globals this addon sets
globals = {
    "EasyFindDungeonJournalDB",
}

-- The game, EasyFind and DungeonJournal (read-only)
read_globals = {
    "EasyFind", "ForeverDungeonJournal_NS", "ForeverDungeonJournalFrame",
    "C_Item", "C_Map", "C_QuestLog", "C_Timer", "C_EventUtils", "C_AddOns", "IsAddOnLoaded", "IsLoggedIn",
    "CreateFrame", "GetLocale", "GetQuestLink", "GetQuestDifficultyColor", "GetQuestLogIndexByID", "GetQuestLogTitle",
    "IsShiftKeyDown", "IsAltKeyDown", "IsControlKeyDown", "UnitFactionGroup", "UnitClass", "UnitLevel",
    "ChatEdit_GetActiveWindow", "ChatEdit_InsertLink", "ChatFrame_OpenChat",
    "ITEM_QUALITY_COLORS", "DUNGEONS", "RAID_BOSSES", "LOOT", "QUESTS_LABEL", "QUEST_OBJECTIVES", "REWARDS",
    "FACTION_ALLIANCE", "FACTION_HORDE",
}
