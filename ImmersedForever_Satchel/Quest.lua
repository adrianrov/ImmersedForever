-- Satchel: quest items protected. The game marks only quest-class items
-- and quest starters; the items a quest asks you to collect (cloth, meat,
-- ore...) are ordinary goods. Those are found by matching the item
-- objectives of your quest log by name, and (with QuestieDB installed: the
-- core's game data) the quests you haven't taken yet but can still do, and
-- then:
--   never junk, never sold by Satchel, never a discard pick (Junk.lua);
--   their tooltip says so, in orange: Needed for "Raptor Horns";
--   sold to a merchant anyway: a warning, with where to buy it back.
-- Nothing of the game's is changed: tooltips through the tooltip API, sales
-- seen in the merchant's buyback list.
local IMF = ImmersedForever
local S = IMF.Satchel
local Q = IMF.Module("SatchelQuest")
S.Quest = Q

local ORANGE = { 1, 0.5, 0.1 }

---------------------------------------------------------------------------
-- What the quest log asks for: { [lowercased objective text] = title }
---------------------------------------------------------------------------
local needs
local function Words(v) return type(v) == "string" and not IMF.Secret(v) and v ~= "" and v or nil end

local function Build()
    needs = {}
    local log = C_QuestLog
    if log and log.GetNumQuestLogEntries and log.GetInfo and log.GetQuestObjectives then
        local ok, n = pcall(log.GetNumQuestLogEntries)
        for i = 1, (ok and type(n) == "number") and n or 0 do
            local okI, info = pcall(log.GetInfo, i)
            if okI and type(info) == "table" and not info.isHeader and info.questID then
                local okO, objectives = pcall(log.GetQuestObjectives, info.questID)
                for _, o in ipairs(okO and type(objectives) == "table" and objectives or {}) do
                    local text = Words(o.text)
                    if o.type == "item" and text then needs[text:lower()] = Words(info.title) or "a quest" end
                end
            end
        end
        return
    end
    -- (the older quest log)
    if not (GetNumQuestLogEntries and GetQuestLogTitle and GetNumQuestLeaderBoards and GetQuestLogLeaderBoard) then return end
    local ok, n = pcall(GetNumQuestLogEntries)
    for i = 1, (ok and type(n) == "number") and n or 0 do
        local okT, title, _, _, header = pcall(GetQuestLogTitle, i)
        if okT and Words(title) and not header then
            local okN, count = pcall(GetNumQuestLeaderBoards, i)
            for j = 1, (okN and type(count) == "number") and count or 0 do
                local okL, text, kind = pcall(GetQuestLogLeaderBoard, j, i)
                text = okL and Words(text)
                if text and (kind == nil or kind == "item") then needs[text:lower()] = title end
            end
        end
    end
end

function Q.Needs()
    if not needs then Build() end
    return needs
end

-- The quest an item (by name) is collected for, or nil
function Q.NeededFor(name)
    name = Words(name)
    if not name then return nil end
    local lower = name:lower()
    for text, title in pairs(Q.Needs()) do
        if text:find(lower, 1, true) then return title end
    end
end

local function Done(questID)
    local log = C_QuestLog
    if log and log.IsQuestFlaggedCompleted then
        local ok, v = pcall(log.IsQuestFlaggedCompleted, questID)
        return ok and v == true
    end
    return false
end

-- Why a bag item (or an item, by id) is kept for a quest, or nil; second:
-- the game says so itself
function Q.Reason(bag, slot, name, itemID)
    if bag and not itemID then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        itemID = info and info.itemID
    end
    if bag and C_Container.GetContainerItemQuestInfo then
        local ok, q = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
        if ok and type(q) == "table" then
            if q.questID and not Done(q.questID) then return "Starts a quest", true end
            if q.isQuestItem then return "Quest item", true end
        end
    end
    local title = Q.NeededFor(name)
    if title then return ('Needed for "%s"'):format(title), false end
    -- (a quest not taken yet that asks for it: QuestieDB, when installed)
    if IMF.DB("satchel").questLater and itemID then
        local later = IMF.Game.QuestsNeeding(itemID)
        if later[1] then
            local qname = IMF.Game.QuestName(later[1])
            return ('Needed later for "%s"%s'):format(qname or "a quest", #later > 1 and (" and " .. (#later - 1) .. " more") or ""), false
        end
    end
end

---------------------------------------------------------------------------
-- The tooltip line
---------------------------------------------------------------------------
local function TipSlot(tooltip, itemID)
    local ok, owner = pcall(tooltip.GetOwner, tooltip)
    if ok and owner and owner.GetBagID and owner.GetID then
        local okB, bag = pcall(owner.GetBagID, owner)
        if okB and type(bag) == "number" then
            local slot = owner:GetID()
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID == itemID then return bag, slot end
        end
    end
end

local function OnTooltip(tooltip, data)
    local s = IMF.DB("satchel")
    if not (s.enabled and (s.questTips or s.junkTips)) or IMF.InCombat() then return end
    if tooltip ~= GameTooltip and tooltip ~= _G.ItemRefTooltip then return end
    local itemID = data and data.id
    if type(itemID) ~= "number" or IMF.Secret(itemID) then return end
    local bag, slot = TipSlot(tooltip, itemID)
    local name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
    if s.questTips then
        local why, gameSays = Q.Reason(bag, slot, name, itemID)
        if why and not gameSays then tooltip:AddLine(why, ORANGE[1], ORANGE[2], ORANGE[3], true) end
    end
    if s.junkTips and bag and S.Junk then
        local e = S.Junk.Judge(bag, slot)
        if e and (e.verdict == "junk" or e.verdict == "auction") then
            local r, g, b = 0.65, 0.65, 0.65
            if e.verdict == "auction" then r, g, b = 1, 0.82, 0.2 end
            tooltip:AddLine("Satchel: " .. (e.verdict == "junk" and "junk" or "auction house") .. " - " .. e.why, r, g, b, true)
        end
    end
end

IMF.OnLogin(function()
    local proc = _G.TooltipDataProcessor
    local kind = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
    if proc and proc.AddTooltipPostCall and kind then
        proc.AddTooltipPostCall(kind, function(tooltip, data) pcall(OnTooltip, tooltip, data) end)
    end
end)

---------------------------------------------------------------------------
-- Sold anyway: the merchant's buyback list tells
---------------------------------------------------------------------------
local lastBuyback
local function Latest()
    if not (GetNumBuybackItems and GetBuybackItemLink) then return nil end
    local ok, n = pcall(GetNumBuybackItems)
    if not ok or type(n) ~= "number" or n < 1 then return nil, 0 end
    local okL, link = pcall(GetBuybackItemLink, n)
    return okL and Words(link) or nil, n
end

local function CheckSold()
    local s = IMF.DB("satchel")
    local link, n = Latest()
    local sig = tostring(link) .. "#" .. tostring(n)
    if sig == lastBuyback then return end
    lastBuyback = sig
    if not (s.enabled and s.questWarn and link) then return end
    local it = S.ItemInfo(link)
    local title = it and Q.NeededFor(it.name)
    if not (title or (it and it.classID == 12)) then return end
    local what = title and ('needed for "%s"'):format(title) or "a quest item"
    local chat = ("You sold %s, %s. Buy it back from the merchant's Buyback tab."):format(link, what)
    if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING) end
    IMF.Print(chat)
    S.Notify({ key = "satchelquestsold", sig = sig, tint = ORANGE,
        portrait = function(t) IMF.Card.Icon(t, select(10, C_Item.GetItemInfo(link)) or "Interface\\Icons\\INV_Misc_QuestionMark") end,
        lines = { { lt = "Quest item sold", lr = ORANGE[1], lg = ORANGE[2], lb = ORANGE[3] },
            { lt = (it and it.name or "?") .. ": " .. what, lr = 1, lg = 1, lb = 1 },
            { lt = "Buy it back from the Buyback tab.", lr = 0.75, lg = 0.75, lb = 0.75 } } }, 10)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN",
    "MERCHANT_SHOW", "MERCHANT_UPDATE" }) do
    ev:RegisterEvent(e)
end
ev:SetScript("OnEvent", function(_, event)
    if event == "MERCHANT_SHOW" then
        lastBuyback = nil
        local link, n = Latest()
        lastBuyback = tostring(link) .. "#" .. tostring(n)
    elseif event == "MERCHANT_UPDATE" then
        CheckSold()
    else
        needs = nil
        if S.Junk then S.Junk.Changed() end
    end
end)

function Q.Apply() needs = nil end
