-- /imf check: a self-check. Each component lists what of the game it
-- relies on (a frame by name, an API, a method of a frame, an event, a
-- setting); the check looks for each and says one line per thing missing,
-- so a game patch that renames or drops one shows up plainly instead of a
-- piece quietly doing nothing. With it:
--   * the pieces that stopped after an error this session (IMF.Guard)
--   * the Lua errors from our files the game raised (caught here as they
--     happen, kept in the report log: the game hides them unless
--     "scriptErrors" is on, so a piece that broke left no trace)
--   * a component whose version isn't the core's (a half-done update)
-- Run by /imf check, the settings (General: Check), and in /imf report.
-- After the game updates (its build changes) it runs once by itself at
-- login, and says so in the chat only when something's missing.
local IMF = ImmersedForever

local C = {}
IMF.Check = C

---------------------------------------------------------------------------
-- What each part relies on. An entry: { what, why, opt = true (nice to
-- have: told as a note, not a problem), any = { names } (one of them is
-- enough), lod = "Blizzard_X" (only looked for once that's loaded),
-- when = function (only looked for when it answers true) }.
-- what is one of:
--   "C_Spell.GetSpellName"        a value or function, by its path
--   "UIErrorsFrame:AddMessage"    a method of a frame (or table)
--   "event:UNIT_AURA"             an event the game knows
--   "cvar:chatStyle"              a console setting the game knows
---------------------------------------------------------------------------
C.needs = {}

-- (part: "core" or a component's addon folder; title: as it's said)
function IMF.Needs(part, title, list)
    C.needs[#C.needs + 1] = { part = part, title = title, list = list }
end

IMF.Needs("ImmersedForever", "Core", {
    { "GetBuildInfo", "the game's version" },
    { "C_GamePad.GetActiveDeviceID", "which controller is in use (glyphs)" },
    { "C_GamePad.IsEnabled", "knowing you play on the controller" },
    { "C_CVar.GetCVar", "reading the game's settings (Deck page)" },
    { "C_CVar.SetCVar", "the Deck page's settings" },
    { "SetOverrideBindingClick", "the pad's buttons in our windows" },
    { "ClearOverrideBindings", "giving the pad's buttons back" },
    { "RegisterStateDriver", "X shoots the wand (Controller page)" },
    { "GetInventoryItemID", "X shoots the wand: the ranged slot" },
    { "C_GamePad.ButtonBindingToIndex", "X shoots the wand: L2 / R2 + X", opt = true },
    { "C_Container.GetContainerItemInfo", "reading your bags" },
    { "C_Item.GetItemInfo", "item names and levels" },
    { "C_TooltipInfo.GetBagItem", "reading an item's tooltip (gear scores)" },
    { "C_Timer.After", "timing" },
    { "EditModeManagerFrame", "the layout editor opening with the game's Edit Mode", opt = true },
    { "cvar:GamePadEnable", "the Deck page" },
    { "event:ADDON_ACTION_BLOCKED", "/imf report noting blocked actions" },
})

local function CDM() return C.CooldownManagerOn() end
IMF.Needs("ImmersedForever_Lens", "Lens", {
    { "C_Spell.GetSpellCooldownDuration", "spell tracker: cooldown sweeps in a fight" },
    { "C_Spell.GetSpellChargeDuration", "spell tracker: charges" },
    { "C_Spell.GetSpellName", "spell names (tracker, alerts)" },
    { "C_UnitAuras.GetAuraDataByIndex", "buffs and debuffs (frames, notices, upkeep)" },
    { "C_UnitAuras.GetAuraDuration", "aura sweeps in a fight" },
    { "IsPlayerSpell", "buff reminders: the spells you know", any = { "IsPlayerSpell", "C_SpellBook.IsSpellKnown" } },
    { "GetActionInfo", "buff reminders: the button a spell is on", opt = true },
    { "C_Item.GetWeaponEnchantInfo", "buff reminders: poisons and weapon spells", any = { "C_Item.GetWeaponEnchantInfo", "GetWeaponEnchantInfo" }, opt = true },
    { "AuraContainerSortMethod", "buff reminders in a fight", opt = true },
    { "C_ActionBar.GetActionCooldownDuration", "gamepad bar cooldowns" },
    { "C_QuestLog.GetNumQuestWatches", "sidebar quests" },
    { "C_QuestLog.GetQuestIDForQuestWatchIndex", "sidebar quests" },
    { "C_QuestLog.GetQuestObjectives", "sidebar: objectives, ordering by progress" },
    { "C_QuestLog.GetHeaderIndexForQuest", "sidebar: ordering by zone", opt = true },
    { "C_QuestLog.GetDistanceSqToQuest", "sidebar: nearest first", opt = true },
    { "C_SuperTrack.GetSuperTrackedQuestID", "quest arrow and compass" },
    { "C_Map.GetBestMapForUnit", "quest arrow, compass" },
    { "C_Map.GetPlayerMapPosition", "quest arrow, compass" },
    { "C_NamePlate.GetNamePlates", "nameplates" },
    { "C_NamePlate.GetNamePlateForUnit", "nameplates, your party tags" },
    { "UnitGetTotalAbsorbs", "nameplates: damage shields" },
    { "SetUnitCursorTexture", "the interact prompt's icon" },
    { "UnitIsInInteractRange", "the interact prompt" },
    { "UnitIsInteractable", "the interact prompt" },
    { "cvar:nameplateShowFriendlyNpcs", "nameplates on friendly NPCs" },
    { "cvar:nameplateShowAll", "nameplates outside a fight" },
    { "cvar:nameplateShowFriendlyPlayers", "your party tags: friendly nameplates" },
    { "C_TooltipInfo.GetUnit", "nameplate titles, quest icons (target frame)" },
    { "UnitHasLootInteraction", "target frame: the loot icon" },
    { "UnitIsTapDenied", "target frame: the taken icon" },
    { "C_QuestLog.UnitIsRelatedToActiveQuest", "target frame: the quest icon in a fight", opt = true },
    { "UIErrorsFrame:AddMessage", "banners: the error and info line" },
    { "PlayerFrame", "player frame: hiding the game's" },
    { "TargetFrame", "target frame: hiding the game's" },
    { "NamePlateDriverFrame", "nameplates" },
    { "ZoneTextFrame", "banners: zone names in place of the game's" },
    { "PlayerCastingBarFrame", "cast bar: hiding the game's", any = { "PlayerCastingBarFrame", "CastingBarFrame" } },
    { "ObjectiveTrackerFrame", "sidebar: hiding the game's quest tracker",
        any = { "ObjectiveTrackerFrame", "QuestWatchFrame" } },
    { "MirrorTimerContainer", "timer bars: hiding the game's", any = { "MirrorTimerContainer", "MirrorTimer1" } },
    { "EssentialCooldownViewer:GetItemFrames", "spell tracker: reading the Cooldown Manager", when = CDM },
    { "UtilityCooldownViewer", "spell tracker: Utility cooldowns", when = CDM },
    { "BuffIconCooldownViewer", "spell tracker: tracked buffs", when = CDM },
    { "BuffBarCooldownViewer", "spell tracker: tracked bars", when = CDM },
    { "GamepadMainActionBarFrame", "gamepad bar: hiding the game's", opt = true },
    { "GetPetActionInfo", "gamepad bar: your pet's commands and abilities" },
    { "SecureHandlerSetFrameRef", "gamepad bar: your pet's L1 + L2 button" },
    { "GamepadPetActionFlyout", "gamepad bar: your pet's commands (L1 + L2)", opt = true },
    { "GamepadPetSpellFlyout", "gamepad bar: your pet's abilities (R1 + R2)", opt = true },
    { "event:PET_BAR_UPDATE", "gamepad bar: your pet's commands and abilities" },
    { "event:UNIT_AURA", "auras" },
    { "event:PLAYER_LEVEL_UP", "banners: level up" },
    { "event:QUEST_ACCEPTED", "banners: quest accepted" },
    { "event:QUEST_TURNED_IN", "banners: quest turned in" },
    { "event:CHAT_MSG_SKILL", "banners: skill ups" },
    { "event:UPDATE_INVENTORY_DURABILITY", "banners: gear needs repair" },
    { "event:MIRROR_TIMER_START", "timer bars" },
    { "TakeTaxiNode", "flight bar: where you're flying" },
    { "UnitOnTaxi", "flight bar: taking off and landing" },
    { "C_TaxiMap.GetAllTaxiNodes", "flight bar: how long a route is" },
    { "TaxiGetNodeSlot", "flight bar: flights with stops" },
    { "TaxiRequestEarlyLanding", "flight bar: not learning a flight cut short", opt = true },
    { "C_Traits.GetNodeInfo", "flight bar: the Frequent Flier perk", opt = true },
    { "event:UNIT_SPELLCAST_SUCCEEDED", "spell tracker alerts" },
    { "GetLootSlotInfo", "loot card: the loot window" },
    { "LootSlot", "loot card: taking an item" },
    { "GetLootRollItemInfo", "loot card: group rolls" },
    { "RollOnLoot", "loot card: Need, Greed, Pass" },
    { "GetLootRollTimeLeft", "loot card: a roll's time left", opt = true },
    { "LootFrame", "loot card: hiding the game's loot window", opt = true },
    { "GroupLootContainer", "loot card: hiding the game's roll frames", opt = true,
        any = { "GroupLootContainer", "GroupLootFrame1" } },
    { "event:START_LOOT_ROLL", "loot card: group rolls" },
    { "event:LOOT_OPENED", "loot card: the loot window" },
    { "cvar:cooldownViewerEnabled", "spell tracker: the Cooldown Manager", opt = true },
})

IMF.Needs("ImmersedForever_Quill", "Quill", {
    { "ChatFrame1:AddMessage", "the chat window itself" },
    { "ChatFrame1:ScrollUp", "scrolling the chat" },
    { "ChatFrame1EditBox", "the typing line" },
    { "ChatFrame1Tab", "the chat's tabs" },
    { "GeneralDockManager", "the chat's tabs" },
    { "ChatFrame1ResizeButton", "the game's own resize corner (ours replaces it)", opt = true },
    { "FCF_SetWindowAlpha", "the chat's background" },
    { "FCF_SetChatWindowFontSize", "the chat's text size" },
    { "FCF_SavePositionAndDimensions", "keeping the chat where you put it" },
    { "ChatFrame_AddMessageEventFilter", "short channel names" },
    { "ChatFrame_OpenChat", "quick reply: Type my own" },
    { "ChatTypeInfo", "channel colours" },
    { "SendChatMessage", "quick reply: sending", any = { "C_ChatInfo.SendChatMessage", "SendChatMessage" } },
    { "SetChatColorNameByClass", "class-coloured names", opt = true },
    { "DoEmote", "thanks for buffs (/thank)", opt = true },
    { "C_GamePad.SetVibration", "alerts: the pad's buzz", opt = true },
    { "event:CHAT_MSG_WHISPER", "alerts: whispers" },
    { "event:UPDATE_CHAT_WINDOWS", "the chat window set up again" },
    { "cvar:chatStyle", "the chat's style (the typing line)" },
    { "cvar:showTimestamps", "timestamps" },
})

IMF.Needs("ImmersedForever_Creel", "Creel", {
    { "EquipItemByName", "putting your pole in your hands", any = { "C_Item.EquipItemByName", "EquipItemByName" } },
    { "GetInventoryItemLink", "remembering what you held" },
    { "UnitChannelInfo", "the cast's time on the strip" },
    { "GetLootSlotInfo", "what you caught" },
    { "IsFishingLoot", "telling a catch from other loot", opt = true },
    { "GetWeaponEnchantInfo", "the lure's time" },
    { "C_NamePlate.GetNamePlateForUnit", "the marker over the bobber" },
    { "RegisterStateDriver", "the buttons while fishing" },
    { "SetOverrideBindingClick", "the buttons while fishing" },
    { "ERR_FISH_ESCAPED", "\"got away\" on the strip", opt = true },
    { "event:UNIT_SPELLCAST_CHANNEL_START", "seeing you cast Fishing" },
    { "event:LOOT_READY", "what you caught" },
    { "cvar:autoLootDefault", "auto loot while fishing" },
    { "cvar:Sound_SFXVolume", "the louder splash", opt = true },
})

IMF.Needs("ImmersedForever_Handbook", "Handbook", {
    { "GetProfessions", "your professions and their skill", any = { "GetProfessions", "C_SkillInfo.GetSkillLineInfoByID" } },
    { "C_SpellBook.IsSpellKnown", "the spells and recipes you know", any = { "C_SpellBook.IsSpellKnown", "IsPlayerSpell" } },
    { "C_Spell.GetSpellName", "names of spells and recipes" },
    { "C_Item.GetItemCount", "what you have for a recipe" },
    { "C_Map.SetUserWaypoint", "show the way: the map pin" },
    { "C_SuperTrack.SetSuperTrackedUserWaypoint", "show the way: following the pin" },
    { "GetNumTrainerServices", "remembering your class trainer" },
    { "C_QuestLog.IsOnQuest", "quests that teach a spell: where you are" },
    { "C_QuestLog.IsQuestFlaggedCompleted", "quests that teach a spell: what's done" },
    { "C_QuestLog.GetTitleForQuestID", "quests that teach a spell: their names" },
    { "C_SuperTrack.SetSuperTrackedQuestID", "quests that teach a spell: following one" },
    { "SetOverrideBindingClick", "the buttons while it's open" },
    { "event:TRADE_SKILL_SHOW", "its tab in the professions window" },
    { "C_Reputation.GetFactionDataByID", "recipes that ask for a standing", opt = true },
    { "event:TRAINER_SHOW", "L3 at a trainer" },
    { "IsResting", "the arrow to the trainer in town", opt = true },
    { "BuyTrainerService", "learning everything at a trainer at once", opt = true },
    { "C_SpellBook.IsSpellInSpellBook", "what your pet or demon knows", opt = true },
})

IMF.Needs("ImmersedForever_Sextant", "Sextant", {
    { "Minimap:SetZoom", "the minimap itself" },
    { "Minimap:SetMaskTexture", "the round or square map" },
    { "MinimapCluster", "moving the game's minimap" },
    { "C_Minimap.GetNumTrackingTypes", "the tracking list", any = { "C_Minimap.GetNumTrackingTypes", "GetNumTrackingTypes" } },
    { "C_Map.GetBestMapForUnit", "coordinates" },
    { "C_Map.GetPlayerMapPosition", "coordinates" },
    { "GameTimeFrame", "the calendar button", opt = true },
    { "TimeManagerClockButton", "the game's clock (ours replaces it)", opt = true },
    { "AddonCompartmentFrame", "the add-ons tray", opt = true },
    { "event:ZONE_CHANGED_NEW_AREA", "the zone band" },
})

IMF.Needs("ImmersedForever_Satchel", "Satchel", {
    { "C_Container.GetContainerNumSlots", "reading your bags" },
    { "C_Container.GetContainerNumFreeSlots", "free slots" },
    { "C_Container.UseContainerItem", "selling and using items" },
    { "C_Container.SortBags", "clean up", opt = true },
    { "ContainerFrame1", "bag window markers", any = { "ContainerFrame1", "ContainerFrameCombinedBags" } },
    { "event:MERCHANT_SHOW", "selling junk at a merchant" },
    { "event:MAIL_SHOW", "the mailbox helper" },
    { "GetInboxHeaderInfo", "the mailbox on the pad: your mail" },
    { "TakeInboxItem", "the mailbox on the pad: taking what's in it" },
    { "SendMail", "the mailbox on the pad: sending" },
    { "ClickSendMailItemButton", "the mailbox on the pad: attaching" },
    { "C_Container.SplitContainerItem", "the mailbox on the pad: sending part of a stack" },
    { "event:MAIL_SEND_SUCCESS", "the mailbox on the pad: knowing a mail went" },
    { "C_AutoComplete.GetAutoCompleteResults", "the mailbox on the pad: names to pick from", opt = true },
    { "event:SECURE_TRANSFER_CONFIRM_SEND_MAIL", "the mailbox on the pad: stepping aside for the game's question", opt = true },
    { "event:UI_ERROR_MESSAGE", "a merchant that won't buy; make room when loot won't fit" },
    { "ERR_INV_FULL", "make room: knowing the bags are full" },
    { "DeleteCursorItem", "make room: destroying the pick" },
    { "C_Container.PickupContainerItem", "make room: destroying the pick" },
    { "LootSlot", "make room: taking the loot after" },
    { "GetLootSlotLink", "make room: what's waiting in the loot" },
    { "event:LOOT_OPENED", "make room: the loot window" },
    { "event:BANKFRAME_OPENED", "the bank on the pad: knowing the bank opened",
        any = { "event:BANKFRAME_OPENED", "event:PLAYER_INTERACTION_MANAGER_FRAME_SHOW" } },
    { "C_Bank.FetchPurchasedBankTabIDs", "the bank on the pad: the bank's tabs (else the old bank bags)", opt = true },
})

IMF.Needs("ImmersedForever_Signet", "Signet", {
    { "C_AuctionHouse.SendBrowseQuery", "searching the auction house" },
    { "C_AuctionHouse.PostItem", "posting" },
    { "C_AuctionHouse.PostCommodity", "posting stacks" },
    { "C_AuctionHouse.GetAvailablePostCount", "posting several of what doesn't stack (bags, gear)", opt = true },
    { "event:AUCTION_MULTISELL_UPDATE", "counting them as they go up", opt = true },
    { "C_AuctionHouse.PlaceBid", "buying and bidding" },
    { "C_AuctionHouse.StartCommoditiesPurchase", "buying stacks" },
    { "C_AuctionHouse.MakeItemKey", "looking an item up" },
    { "C_AuctionHouse.CalculateItemDeposit", "the deposit" },
    { "AuctionHouseFrame", "the game's auction window (ours sits over it)", lod = "Blizzard_AuctionHouseUI" },
    { "event:AUCTION_HOUSE_SHOW", "opening with the auction house" },
    { "event:OWNED_AUCTIONS_UPDATED", "Auctions tab" },
    { "event:COMMODITY_SEARCH_RESULTS_UPDATED", "prices of stacks" },
    { "event:ITEM_SEARCH_RESULTS_UPDATED", "prices of items" },
    { "C_Item.GetItemSubClassInfo", "Buy's kinds of bag (Herb Bag...)" },
    { "C_TooltipInfo.GetItemByID", "a bag's slots in Buy's results, what a consumable does (else a hidden tooltip is read)", opt = true },
    { "SetGamePadCursorControl", "putting the pad's pointer away while the pad drives Signet", opt = true },
    { "IsGamePadCursorControlEnabled", "whether the pad's pointer is out", opt = true },
    { "C_TradeSkillUI.GetAllRecipeIDs", "Crafting tab: the recipes you know (from the profession window)", opt = true },
    { "C_TradeSkillUI.GetRecipeInfo", "Crafting tab: which recipes you've learned", opt = true },
    { "event:TRADE_SKILL_SHOW", "Crafting tab: reading your recipes as the profession window opens", opt = true },
})

---------------------------------------------------------------------------
-- Looking: each kind of thing
---------------------------------------------------------------------------
-- (a field read safely: frames can refuse an index)
local function Field(obj, key)
    local t = type(obj)
    if t ~= "table" and t ~= "userdata" then return nil end
    local ok, v = pcall(function() return obj[key] end)
    if ok then return v end
end

-- A value by its dotted path, from root (the game's globals)
function C.Resolve(path, root)
    local v = root or _G
    for key in tostring(path):gmatch("[^%.]+") do
        v = Field(v, key)
        if v == nil then return nil end
    end
    return v
end

local scratch
-- (the Cooldown Manager's frames only matter while it's on)
function C.CooldownManagerOn()
    local get = (C_CVar and C_CVar.GetCVar) or _G.GetCVar
    local ok, v = pcall(get, "cooldownViewerEnabled")
    return not (ok and v == "0")
end

local function KnowsEvent(name)
    scratch = scratch or CreateFrame("Frame")
    -- (an event the game doesn't know raises an error as it's registered)
    local ok = pcall(scratch.RegisterEvent, scratch, name)
    if ok then pcall(scratch.UnregisterEvent, scratch, name) end
    return ok
end

local function KnowsCVar(name)
    local get = (C_CVar and C_CVar.GetCVar) or _G.GetCVar
    if type(get) ~= "function" then return false end
    local ok, v = pcall(get, name)
    return ok and v ~= nil
end

-- Is it there? (root: for tests)
function C.Has(what, root)
    local kind, rest = what:match("^(%a+):(.+)$")
    if kind == "event" then return KnowsEvent(rest) end
    if kind == "cvar" then return KnowsCVar(rest) end
    local obj, method = what:match("^([%w_%.]+):([%w_]+)$")
    if obj then return type(Field(C.Resolve(obj, root), method)) == "function" end
    return C.Resolve(what, root) ~= nil
end

local function Loaded(addon)
    local fn = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
    if type(fn) ~= "function" then return addon == IMF.name end
    local ok, on = pcall(fn, addon)
    return ok and on and true or false
end

---------------------------------------------------------------------------
-- The check: { problems = { lines }, notes = { lines }, looked = n }
-- (root, loaded: for tests)
---------------------------------------------------------------------------
function C.Run(root, loaded)
    loaded = loaded or Loaded
    local out = { problems = {}, notes = {}, looked = 0 }
    for _, set in ipairs(C.needs) do
        if set.part == IMF.name or loaded(set.part) then
            for _, n in ipairs(set.list) do
                local skip = (n.lod and not loaded(n.lod)) or (n.when and not n.when())
                if not skip then
                    out.looked = out.looked + 1
                    local there = false
                    for _, w in ipairs(n.any or { n[1] }) do
                        if C.Has(w, root) then there = true break end
                    end
                    if not there then
                        local name = n.any and table.concat(n.any, " / ") or n[1]
                        local line = ("%s: %s isn't in this game version (%s)"):format(set.title, name, n[2])
                        table.insert(n.opt and out.notes or out.problems, line)
                    end
                end
            end
        end
    end
    -- the pieces that stopped this session
    local stopped = {}
    for label, err in pairs(IMF.stopped or {}) do stopped[#stopped + 1] = ("%s stopped after an error: %s"):format(label, err) end
    table.sort(stopped)
    for _, line in ipairs(stopped) do out.problems[#out.problems + 1] = line end
    -- the Lua errors caught this session
    if C.errors > 0 then
        out.problems[#out.problems + 1] = ("%d Lua error%s from Immersed Forever this session (the newest in /imf report)")
            :format(C.errors, C.errors == 1 and "" or "s")
    end
    -- a half-done update
    for _, c in ipairs(IMF.components or {}) do
        if c.version and c.version ~= "?" and c.version ~= IMF.version then
            out.problems[#out.problems + 1] = ("%s is %s but the core is %s: update all of Immersed Forever together")
                :format(c.title, tostring(c.version), tostring(IMF.version))
        end
    end
    return out
end

-- The lines to show
function C.Lines(r)
    local lines = {}
    if #r.problems == 0 then
        lines[1] = ("All %d things Immersed Forever looks for are there."):format(r.looked)
    else
        lines[1] = ("%d problem%s (of %d things looked for):"):format(#r.problems, #r.problems == 1 and "" or "s", r.looked)
        for _, p in ipairs(r.problems) do lines[#lines + 1] = "  " .. p end
    end
    if #r.notes > 0 then
        lines[#lines + 1] = "Not there, but nothing needs them:"
        for _, p in ipairs(r.notes) do lines[#lines + 1] = "  " .. p end
    end
    local se = KnowsCVar("scriptErrors") and C_CVar and C_CVar.GetCVar and C_CVar.GetCVar("scriptErrors")
    if se == "0" then
        lines[#lines + 1] = "The game hides Lua errors (scriptErrors is off): ours are still noted in /imf report."
    end
    return lines
end

-- /imf check: the lines in the report's window, and a line in the chat
function C.Show()
    local r = C.Run()
    local lines = C.Lines(r)
    IMF.Print(#r.problems == 0 and lines[1] or (lines[1]:gsub(":$", "") .. " - details in the window."))
    if IMF.ShowText then
        IMF.ShowText("Immersed Forever: self-check", table.concat(lines, "\n")
            .. "\n\nWhen something's wrong, /imf report has all of this and more to share.")
    else
        for i = 2, #lines do IMF.Print(lines[i]) end
    end
    return r
end

---------------------------------------------------------------------------
-- Our Lua errors: noted in the report log as the game raises them (it
-- hides them by default). The handler in place before ours still gets
-- every error (BugSack and the like keep working).
---------------------------------------------------------------------------
C.errors = 0
local OURS = "ImmersedForever"

-- (where it came from: the first lines of the stack that are ours)
local function Stack()
    if type(debugstack) ~= "function" then return nil end
    local ok, s = pcall(debugstack, 3, 6, 0)
    if not ok or type(s) ~= "string" then return nil end
    local keep = {}
    for line in s:gmatch("[^\n]+") do
        if line:find(OURS, 1, true) and not line:find("Check.lua", 1, true) then
            keep[#keep + 1] = line:gsub("^.-(ImmersedForever)", "%1"):gsub("%s+$", "")
            if #keep == 2 then break end
        end
    end
    return #keep > 0 and table.concat(keep, " < ") or nil
end

function C.OnError(msg)
    local text = type(msg) == "string" and msg or tostring(msg)
    local where = Stack()
    if not (text:find(OURS, 1, true) or where) then return false end
    C.errors = C.errors + 1
    if IMF.LogError then
        IMF.LogError("Lua", text:gsub("^.-(ImmersedForever)", "%1") .. (where and (" [" .. where .. "]") or ""))
    end
    return true
end

local hooked = false
function C.HookErrors()
    if hooked or type(seterrorhandler) ~= "function" or type(geterrorhandler) ~= "function" then return end
    local ok, before = pcall(geterrorhandler)
    if not ok then return end
    hooked = true
    local busy = false
    pcall(seterrorhandler, function(msg, ...)
        -- (an error while noting one isn't noted again)
        if not busy then
            busy = true
            pcall(C.OnError, msg)
            busy = false
        end
        if type(before) == "function" then return before(msg, ...) end
    end)
end
-- (at once, so an error while the components load is caught too)
C.HookErrors()

---------------------------------------------------------------------------
-- After a game update: once, by itself, quietly unless something's missing
---------------------------------------------------------------------------
function C.AfterPatch()
    local db = _G.ImmersedForeverDB
    if not (db and GetBuildInfo) then return end
    local ok, version, build = pcall(GetBuildInfo)
    if not ok then return end
    local now = tostring(version) .. " " .. tostring(build)
    db.check = db.check or {}
    local first = db.check.build == nil
    if db.check.build == now then return end
    db.check.build = now
    local r = C.Run()
    -- (a new install: nothing to compare with, but a problem is still said)
    local missing = 0
    for _, p in ipairs(r.problems) do if p:find("isn't in this game version", 1, true) then missing = missing + 1 end end
    if missing > 0 then
        IMF.Print(("%s: %d thing%s Immersed Forever relies on %s missing. /imf check for which.")
            :format(first and "Self-check" or "The game has updated", missing, missing == 1 and "" or "s",
                missing == 1 and "is" or "are"))
    end
end

IMF.OnLogin(function()
    C_Timer.After(6, function() pcall(C.AfterPatch) end)
end)

IMF.Command({ "check", "selfcheck" }, function() C.Show() end,
    "/imf check - is everything Immersed Forever relies on still in the game? One line per problem")

-- (in /imf report too)
if IMF.ReportPart then
    IMF.ReportPart("Self-check", function(say)
        for _, line in ipairs(C.Lines(C.Run())) do say(line) end
    end)
end
