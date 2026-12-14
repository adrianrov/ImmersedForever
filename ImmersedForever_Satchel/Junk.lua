-- Satchel: the junk verdict, one answer for selling, the bag marks and the
-- discard picks. In this order:
--   keep     marked "keep" by you; a quest's (Quest.lua: even if marked junk,
--            while the quest needs it); a vendor won't buy it; a tool for a
--            profession you have, or your class's, that nothing you carry
--            replaces (Tools.lua); a reagent for one of your professions, a
--            recipe for one you don't know yet (the core's recipe data); an
--            upgrade; a bag, reagent, ammunition, quiver, quest item or key
--   junk     marked "junk" by you
--   auction  worth clearly more at the auction house than at a vendor:
--            Auctionator's price, less the house's 5% cut, at least
--            "auctionRatio" times the vendor's and "auctionMin" silver more
--            (never for a soulbound item). Never junk, never sold for you.
--   junk     a tool you don't need (replaced, or for a profession you don't
--            have); grey; and (smart junk) white gear, or green gear that's bound,
--            that you can't use (a red line in its tooltip), of a lighter
--            armour than you wear, outgrown (10 levels below you) or cheap
--   vendor   anything else a vendor buys (food, cloth, herbs...)
-- The order of the rules follows Improved Forever's ItemValue.lua
-- (markgravity, MIT); the code is our own.
--
-- Marks from the pad: with the bags open, L2 + L3 (settable) on the item the
-- game's cursor is on flips it between junk and not junk, remembered for the
-- character by item. Watched, not bound: the press stays the game's too.
local IMF = ImmersedForever
local S = IMF.Satchel
local J = IMF.Module("SatchelJunk")
S.Junk = J

local AH_CUT = 0.95
-- (always kept: containers, reagents, projectiles, quivers, quest items, keys)
local KEEP_CLASS = { [1] = true, [5] = true, [6] = true, [11] = true, [12] = true, [13] = true }
local GEAR_CLASS = { [2] = true, [4] = true }

local function Level()
    local l = UnitLevel("player")
    return IMF.Number(l) and l or 1
end

-- A stack worth less than this (copper) is cheap: 1 silver at level 10, 9
-- at 30, 36 at 60 (never under 20 copper)
function J.Cheap() return math.max(20, Level() * Level()) end

---------------------------------------------------------------------------
-- Marks
---------------------------------------------------------------------------
function J.MarkOf(itemID) return itemID and S.Char().marks[itemID] or nil end
function J.SetMark(itemID, mark)
    if itemID then S.Char().marks[itemID] = mark end
    J.Changed()
end
function J.Forget()
    local n = 0
    for _ in pairs(S.Char().marks) do n = n + 1 end
    wipe(S.Char().marks)
    J.Changed()
    IMF.Print(("Forgot %d junk / keep mark%s."):format(n, n == 1 and "" or "s"))
end

---------------------------------------------------------------------------
-- Prices
---------------------------------------------------------------------------
-- (the core's prices source: Auctionator when installed, its Sources page)
function J.AuctionEach(link)
    if IMF.DB("satchel").prices == "vendor" then return nil end
    local p = IMF.Use("prices")
    return p and p.Auction(link) or nil
end

---------------------------------------------------------------------------
-- The verdict
---------------------------------------------------------------------------
local cache = {}   -- "bag:slot:link" -> entry
function J.Changed()
    wipe(cache)
    S.Dirty()
    if S.Discard and S.Discard.Check then C_Timer.After(0, function() S.Discard.Check(false) end) end
end

local function Verdict(e, it, info, ignoreMarks)
    local s = IMF.DB("satchel")
    local mark = not ignoreMarks and e.mark or nil
    if mark == "keep" then return "keep", "kept by you" end
    local why = S.Quest.Reason(e.bag, e.slot, it.name, e.itemID)
    if why then return "keep", why end
    if info.hasNoValue or e.each <= 0 then return "keep", "a vendor won't buy it" end
    if mark == "junk" then return "junk", "marked by you" end
    -- (a tool: kept for your professions unless something you carry replaces it)
    local tool, toolWhy = S.Tools.Verdict(e.bag, e.slot, e.itemID, e.link)
    if tool == "keep" then return "keep", toolWhy end
    -- (your professions: their reagents, and recipes for them you don't know yet)
    if s.keepReagents and e.itemID then
        local Game = IMF.Game
        local line = Game.ReagentFor(e.itemID)
        if line then return "keep", "a reagent for your " .. (Game.SkillName(line) or "profession") end
        local teachLine, yours, spell = Game.Teaches(e.itemID)
        if teachLine and yours then
            local known = spell and IsPlayerSpell and IsPlayerSpell(spell)
            if not known then return "keep", "a recipe for your " .. (Game.SkillName(teachLine) or "profession") end
        end
    end
    if not tool and S.Upgrades.IsUpgrade(e.bag, e.slot, e.link) then return "keep", "an upgrade" end
    -- (by its kind only: kept from a vendor, still fine to post at the auction house)
    if KEEP_CLASS[it.classID] then return "keep", "kept by its kind", "kind" end
    if e.ahEach and not info.isBound then
        local ah, vendor = e.ahEach * e.count * AH_CUT, e.value
        if ah >= vendor * (s.auctionRatio or 2) and ah - vendor >= (s.auctionMin or 20) * 100 then
            return "auction", ("worth %s at the auction house, %s at a vendor"):format(S.Money(math.floor(ah)), S.Money(vendor))
        end
    end
    if tool then return "junk", toolWhy end
    if it.quality == 0 then return "junk", "grey" end
    if s.smartJunk and GEAR_CLASS[it.classID] and S.Upgrades.SLOTS[it.equipLoc or ""]
        and (it.quality == 1 or (it.quality == 2 and info.isBound)) then
        local main = S.Upgrades.MainArmor()
        if it.classID == 4 and S.Upgrades.ARMOR_SLOTS[it.equipLoc] and main and type(it.subclassID) == "number"
            and it.subclassID >= 1 and it.subclassID < main then
            return "junk", "lighter armour than you wear"
        end
        if S.Upgrades.RedLine(e.bag, e.slot, e.link) then return "junk", "you can't use it" end
        if it.quality == 1 and IMF.Number(it.minLevel) and it.minLevel > 0 and it.minLevel + 10 <= Level() then
            return "junk", "outgrown"
        end
        if it.quality == 1 and e.value < J.Cheap() then return "junk", "cheap white gear" end
    end
    return "vendor", "a vendor buys it"
end

-- The entry for a bag slot: { bag, slot, link, itemID, name, quality,
-- count, icon, each, value (vendor, the stack), ahEach, verdict, why, mark,
-- auto (the verdict without your mark) }; nil: empty or still loading.
-- Tooltips wait for the fight to end: nil in combat.
function J.Judge(bag, slot)
    local info = C_Container.GetContainerItemInfo(bag, slot)
    local link = info and info.hyperlink
    if not link or IMF.InCombat() then return nil end
    local key = bag .. ":" .. slot .. ":" .. link
    local e = cache[key]
    if e then return e end
    local it = S.ItemInfo(link)
    if not it then return nil end
    e = { bag = bag, slot = slot, link = link, itemID = info.itemID, name = it.name, quality = it.quality or 1,
        count = info.stackCount or 1, icon = info.iconFileID, locked = info.isLocked }
    e.each = IMF.Number(it.sell) and it.sell or 0
    e.value = e.each * e.count
    e.ahEach = J.AuctionEach(link)
    e.mark = J.MarkOf(e.itemID)
    e.verdict, e.why, e.keptBy = Verdict(e, it, info)
    e.auto = e.mark and (Verdict(e, it, info, true)) or e.verdict
    cache[key] = e
    return e
end

-- Every bag entry that passes filter(e)
function J.Bags(filter)
    local out = {}
    for _, bag in ipairs(IMF.BagIDs()) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local e = J.Judge(bag, slot)
            if e and (not filter or filter(e)) then out[#out + 1] = e end
        end
    end
    return out
end

---------------------------------------------------------------------------
-- The marks in the bags: the junk coin, the gold coin
---------------------------------------------------------------------------
S.Painter("junk", function(b, bag, slot, info, o, on)
    local s = IMF.DB("satchel")
    local e = on and info and J.Judge(bag, slot)
    o.coin:SetShown(e and s.junkIcons and e.verdict == "junk" or false)
    o.ah:SetShown(e and s.auctionIcons and e.verdict == "auction" or false)
end)

---------------------------------------------------------------------------
-- Flipping a mark from the pad
---------------------------------------------------------------------------
-- The bag slot the game's cursor is on (read only): bag, slot
function J.FocusedSlot()
    local bag, slot
    pcall(function()
        local nav = _G.SmartNavigation
        local button = nav and nav.GetCurrentButton and nav:GetCurrentButton()
        for _, f in ipairs({ button, button and button:GetParent() }) do
            if f and f.GetBagID and f.GetID then
                local b, sl = f:GetBagID(), f:GetID()
                if type(b) == "number" and C_Container.GetContainerItemInfo(b, sl) then
                    bag, slot = b, sl
                    return
                end
            end
        end
    end)
    return bag, slot
end

function J.Toggle(bag, slot)
    local e = J.Judge(bag, slot)
    if not e then return end
    local name = e.link or e.name or "item"
    if e.verdict == "keep" and e.mark ~= "keep" and S.Quest.Reason(bag, slot, e.name) then
        IMF.Print(name .. ": " .. e.why .. ". Never junk while it is.")
        return
    end
    local wantJunk = e.verdict ~= "junk"
    local autoJunk = e.auto == "junk"
    J.SetMark(e.itemID, (wantJunk ~= autoJunk) and (wantJunk and "junk" or "keep") or nil)
    local now = J.Judge(bag, slot)
    if not now then return end
    if now.verdict == "junk" then
        IMF.Print(name .. " is junk" .. (now.mark == "junk" and " (marked by you)" or "") .. ".")
    else
        IMF.Print(name .. " is no longer junk" .. (now.mark == "keep" and " (kept by you)" or "") .. ".")
    end
end

-- "held+pressed" or one button
local function Parts(spec)
    if type(spec) ~= "string" or spec == "none" then return nil end
    local held, pressed = spec:match("^(.-)%+(.+)$")
    if held then return held, pressed end
    return nil, spec
end
J.Parts = Parts

function J.KeyText(size)
    local held, pressed = Parts(IMF.DB("satchel").markKey)
    if not pressed then return nil end
    local G = IMF.Glyphs
    return held and (G.Markup(held, size) .. " + " .. G.Markup(pressed, size)) or G.Markup(pressed, size)
end

-- Improved Forever's Junk marks with a press of its own (the same by default)
local function OtherMarks(spec)
    local other = _G.ImprovedForever
    local junk = type(other) == "table" and other.Junk
    if not (junk and junk.MarkKey and junk.Settings) then return false end
    local ok, key = pcall(junk.MarkKey)
    local ok2, st = pcall(junk.Settings)
    return ok and ok2 and key == spec and type(st) == "table" and st.mark ~= false
end

local watcher = CreateFrame("Frame")
local wasDown = false
watcher:SetScript("OnUpdate", function()
    local s = IMF.DB("satchel")
    if not (s.enabled and IsKeyDown) or IMF.InCombat() then wasDown = false return end
    local held, pressed = Parts(s.markKey)
    if not pressed then wasDown = false return end
    local down = IsKeyDown(pressed) and (not held or IsKeyDown(held))
    if down and not wasDown and S.BagsOpen() and not OtherMarks(s.markKey) then
        local bag, slot = J.FocusedSlot()
        if bag then J.Toggle(bag, slot) end
    end
    wasDown = down
end)

-- /imf satchel why: the item under the game's cursor (else the mouse's)
function J.Why()
    local bag, slot = J.FocusedSlot()
    if not bag then
        local focus = GetMouseFoci and GetMouseFoci()
        focus = type(focus) == "table" and focus[1] or nil
        if focus and focus.GetBagID then
            local ok, b = pcall(focus.GetBagID, focus)
            if ok and type(b) == "number" then bag, slot = b, focus:GetID() end
        end
    end
    local e = bag and J.Judge(bag, slot)
    if not e then return IMF.Print("Put the cursor on a bag item, then /imf satchel why.") end
    IMF.Print(("%s: %s - %s%s"):format(e.link, e.verdict, e.why, e.mark and (" [your mark: " .. e.mark .. "]") or ""))
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LEVEL_UP", "PLAYER_EQUIPMENT_CHANGED", "CHARACTER_POINTS_CHANGED" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function() J.Changed() end)

function J.Apply() wipe(cache) end

-- Satchel answers the core's "verdict" service (Signet's Sell tab...)
IMF.Provide("verdict", "satchel", {
    name = "Satchel (smart junk, quests, professions)", order = 10,
    Available = function() return IMF.DB("satchel").enabled end,
    Judge = function(bag, slot) return J.Judge(bag, slot) end,
    Bags = function(filter) return J.Bags(filter) end,
})
