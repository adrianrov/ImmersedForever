-- luacheck settings: lua5.1 tests/run.lua's partner. Run "luacheck ." from
-- the repository's root; CI runs both before a release.
std = "lua51"
max_line_length = false
exclude_files = { "ImmersedForever/Data/Recipes.lua", "ImmersedForever_Handbook/Data/", "dist/" }

ignore = {
    "212",          -- unused arguments (self, event, ... in handlers)
    "42.", "43.",   -- shadowing a local or an upvalue
    "542",          -- an empty if branch (used to say "left out" in words)
    -- Unused locals, values and functions: dead code to tidy one day, not bugs
    "211", "213", "231", "241", "311",
}

-- What the addons write to the global table
globals = {
    "ImmersedForever", "ImmersedForeverDB",
    "SlashCmdList", "SLASH_IMMERSEDFOREVER1", "SLASH_IMMERSEDFOREVER2",
    "BINDING_HEADER_IMMERSEDFOREVER", "BINDING_NAME_IMMERSEDFOREVER_TOGGLESIDEBAR", "BINDING_NAME_IMMERSEDFOREVER_QUICKMENU",
    "BINDING_NAME_IMMERSEDFOREVER_LOOTA", "BINDING_NAME_IMMERSEDFOREVER_LOOTX", "BINDING_NAME_IMMERSEDFOREVER_LOOTY",
    "BINDING_HEADER_IMMERSEDFOREVER_SEXTANT", "BINDING_NAME_IMMERSEDFOREVER_SEXTANT_ZOOMIN",
    "BINDING_NAME_IMMERSEDFOREVER_SEXTANT_ZOOMOUT", "BINDING_NAME_IMMERSEDFOREVER_SEXTANT_TOGGLE",
    "BINDING_NAME_IMMERSEDFOREVER_SEXTANT_RAIL",
    "GetMinimapShape",   -- (Sextant: LibDBIcon and the like ask it the map's shape)
    "BINDING_HEADER_IMMERSEDFOREVER_QUILL", "BINDING_NAME_IMMERSEDFOREVER_QUILL_REPLY",
    "BINDING_NAME_IMMERSEDFOREVER_QUILL_SCROLLUP", "BINDING_NAME_IMMERSEDFOREVER_QUILL_SCROLLDOWN",
    "BINDING_NAME_IMMERSEDFOREVER_QUILL_BOTTOM",
    "BINDING_HEADER_IMMERSEDFOREVER_CREEL", "BINDING_NAME_IMMERSEDFOREVER_CREEL_TOGGLE",
    "ImmersedForeverCreelChar",
    "BINDING_HEADER_IMMERSEDFOREVER_HANDBOOK", "BINDING_NAME_IMMERSEDFOREVER_HANDBOOK_TOGGLE",
}

-- What they read: the game's API and other addons'. A name the game doesn't
-- have is a typo; add one here only once it's checked against the client.
read_globals = {
    "C_SkillInfo", "GetTrainerServiceStepIndex", "GetTrainerServiceCost", "BuyTrainerService", "C_Trainer", "GetRealZoneText", "GetNumTrainerServices", "GetTrainerServiceInfo", "IsTradeskillTrainer", "UiMapPoint", "SetPortraitToTexture",
    table = { fields = { "unpack", "wipe" } },
    "UnitIsPVP", "UnitIsPVPFreeForAll", "UnitPlayerControlled", "GetActionInfo", "C_SpellBook", "C_Secrets", "UnitInVehicle",
    "GetPetActionInfo", "GetPetActionSlotUsable", "GetPetActionCooldown", "SecureHandlerSetFrameRef",
    "GetWeaponEnchantInfo", "IsFishingLoot", "IsMounted", "GetBindingKey",
    "ATTACHMENTS_MAX_RECEIVE", "AbbreviateLargeNumbers", "AuraContainerSortDirection",
    "AuraContainerSortMethod", "C_ActionBar", "C_AddOns", "C_AuctionHouse", "C_CVar",
    "C_Bank", "C_ClassColor", "C_Container", "C_CurrencyInfo", "C_CurveUtil", "C_GamePad",
    "C_IncomingSummon", "C_InputInterfaceStyle", "C_Item", "C_Map", "C_MerchantFrame", "C_Minimap",
    "C_NamePlate", "C_PetInfo", "C_QuestLog", "C_Reputation", "C_SpecializationInfo", "C_Spell", "C_SuperTrack",
    "C_TaxiMap", "C_Texture", "C_Timer", "C_TooltipInfo", "C_TradeSkillUI", "C_UnitAuras",
    "C_XMLUtil", "GetBindingAction", "seterrorhandler", "geterrorhandler", "debugstack", "CanGuildBankRepair", "CanMerchantRepair", "IsReagentBankUnlocked", "ChatFontNormal",
    "ClearOverrideBindings", "ContainerFrameCombinedBags", "CreateColor", "CreateFrame",
    "CreateSettingsButtonInitializer", "CreateSettingsListSectionHeaderInitializer", "CreateVector2D", "CurveConstants", "DEAD",
    "EditModeManagerFrame", "Enum", "EventRegistry", "GameTooltip", "GetActionCooldown",
    "GetActiveTalentGroup", "GetBuildInfo", "GetBuildOption", "GetBuybackItemLink", "GetCVar",
    "GetCoinTextureString", "GetCreatureDifficultyColor", "GetGuildBankMoney",
    "GetGuildBankWithdrawMoney", "GetGuildInfo", "GetInboxHeaderInfo", "GetInboxInvoiceInfo",
    "GetInboxItem", "GetInboxNumItems", "GetInventoryItemDurability", "GetInventoryItemLink",
    "GetInventoryItemTexture", "GetPhysicalScreenSize", "SetCVar", "CreateSettingsButtonInitializer", "GetItemInfo", "GetLocale",
    "GetMerchantItemInfo", "GetMerchantItemLink", "GetMerchantNumItems", "GetMirrorTimerInfo",
    "GetMirrorTimerProgress", "GetMoney", "GetMouseFoci", "GetNetStats", "GetNumBuybackItems",
    "GetNumGroupMembers", "GetNumQuestLeaderBoards", "GetNumQuestLogEntries", "GetNumSkillLines",
    "GetNumTalentTabs", "GetPlayerFacing", "GetProfessionInfo", "GetProfessions",
    "GetQuestDifficultyColor", "GetQuestLogLeaderBoard", "GetQuestLogTitle", "GetQuestUiMapID",
    "GetRaidTargetIndex", "GetReadyCheckStatus", "GetRealZoneText", "GetRealmName",
    "GetRepairAllCost", "GetSkillLineInfo", "GetSpecialization", "GetSpecializationInfo", "GetSpellInfo",
    "GetSubZoneText", "GetTalentTabInfo", "GetTaxiMapID", "GetTime", "GetXPExhaustion",
    "GetZonePVPInfo", "GetZoneText", "HideUIPanel", "INTERRUPTED", "ITEM_MIN_LEVEL", "ITEM_QUALITY_COLORS", "ITEM_SPELL_KNOWN",
    "InCombatLockdown", "InboxFrame", "IsActionInRange", "IsAutoRepeatAction", "IsCurrentAction",
    "IsInGuild", "IsInInstance", "IsInRaid", "IsKeyDown", "IsModifierKeyDown", "IsPlayerSpell",
    "IsResting", "IsUsableAction", "IsXPUserDisabled", "ItemLocation", "MailFrame",
    "MerchantFrame", "MinimalSliderWithSteppersMixin", "NUM_BAG_SLOTS", "NUM_REAGENTBAG_SLOTS", "NUM_TOTAL_EQUIPPED_BAG_SLOTS", "NUM_CONTAINER_FRAMES",
    "NumTaxiNodes", "PLAYER_OFFLINE", "PanelTemplates_DeselectTab", "PanelTemplates_SelectTab",
    "PanelTemplates_TabResize", "PawnGetAllScalesEx", "PawnGetItemData",
    "PawnGetSingleValueFromItem", "PawnIsInitialized", "PawnRegisterThirdPartyBag",
    "PawnShouldItemLinkHaveUpgradeArrow", "PawnUnregisterThirdPartyBag", "PlaySound",
    "RAID_CLASS_COLORS", "RegisterStateDriver", "ReloadUI", "RegisterUnitWatch", "RepairAllItems", "SOUNDKIT",
    "STANDARD_TEXT_FONT", "SetOverrideBindingClick", "SetPortraitTexture",
    "SetRaidTargetIconTexture", "SetUnitCursorTexture", "Settings", "TakeInboxItem",
    "TakeInboxMoney", "TaxiNodeGetType", "GetNumRoutes", "TaxiGetNodeSlot", "C_Traits", "Constants", "TaxiNodeName", "TaxiNodePosition", "UIErrorsFrame",
    "UIParent", "UISpecialFrames", "UnitAffectingCombat", "UnitCanAttack", "UnitCastingInfo",
    "UnitChannelInfo", "UnitClass", "UnitClassBase", "UnitClassification", "UnitCreatureType",
    "UnitDetailedThreatSituation", "UnitExists", "UnitFactionGroup", "UnitFullName", "UnitGUID",
    "UnitGroupRolesAssigned", "UnitHasIncomingResurrection", "UnitHasLootInteraction", "UnitGetTotalAbsorbs",
    "UnitHealth", "UnitHealthMax", "UnitHealthPercent", "UnitInParty", "UnitInRaid", "UnitInRange",
    "UnitIsConnected", "UnitIsDead", "UnitIsDeadOrGhost", "UnitIsFriend", "UnitIsGameObject",
    "UnitIsGhost", "UnitIsGroupAssistant", "UnitIsGroupLeader", "UnitIsInInteractRange",
    "UnitIsInteractable", "UnitIsPlayer", "UnitIsTapDenied", "UnitIsUnit", "UnitLevel", "UnitName",
    "UnitNameplateShowsWidgetsOnly", "UnitOnTaxi", "UnitPhaseReason", "UnitPower", "UnitPowerMax",
    "UnitPowerType", "UnitRace", "UnitSelectionColor", "UnitThreatSituation", "UnitXP",
    "UnitXPMax", "UnregisterUnitWatch", "date", "hooksecurefunc", "issecretvalue", "time",
    "tinsert", "wipe",
    -- (Satchel: making room as you loot)
    "GetNumLootItems", "GetLootSlotLink", "GetLootSlotInfo", "LootSlot", "CursorHasItem", "ClearCursor",
    "LootSlotHasItem", "GetLootSlotType", "CloseLoot", "ConfirmLootSlot", "GetLootRollItemInfo", "GetLootRollTimeLeft",
    "GetLootRollItemLink", "RollOnLoot", "ConfirmLootRoll", "StaticPopup_Hide",
    "DeleteCursorItem",
    -- (Satchel: the mailbox on the pad, checked against the Forever client's Blizzard_MailFrame)
    "C_Mail", "C_AutoComplete", "InputUtil", "HasInboxItem", "GetInboxItemLink", "GetInboxText", "InboxItemCanDelete",
    "DeleteInboxItem", "ReturnInboxItem", "SendMail", "SetSendMailMoney", "SetSendMailCOD", "SetSendMailShowing",
    "GetSendMailPrice", "HasSendMailItem", "ClickSendMailItemButton", "CloseMail", "strtrim",
    -- (Sextant: the game's minimap)
    "Minimap", "GetGameTime", "GetMinimapZoneText", "ToggleWorldMap", "HasNewMail", "GetLatestThreeSenders",
    -- (Quill: the game's chat)
    "ChatFrame_AddMessageEventFilter", "C_ChatInfo", "GetCurrentKeyBoardFocus", "MouseIsOver", "C_GamePad",
    "IsInGroup", "IsInRaid",
    -- (Lens: the party menu)
    "EnumerateFrames", "DoReadyCheck", "SetRaidTarget", "UnitSetRole", "ConvertToRaid",
    "LeaveParty", "C_PartyInfo",
    "IsInGuild", "ClearOverrideBindings", "GetCursorPosition", "IsMouseButtonDown",
    -- (core Shoot.lua: X shoots the wand; the names Improved Forever uses on Forever)
    "GetInventoryItemID", "GetSpellTexture", "IsAutoRepeatSpell", "SecureHandlerWrapScript",
    "SecureHandlerExecute", "GamepadSharedUtility",
    -- (Signet: the pad's pointer hidden while the pad drives it; a hidden tooltip read)
    "SetGamePadCursorControl", "IsGamePadCursorControlEnabled", "WorldFrame",
}

files["tests/"] = { std = "+busted", globals = { "_G" }, allow_defined_top = true, read_globals = {} }
