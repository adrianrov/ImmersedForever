-- Signet's Auctions tab, with a pretend auction house: your auctions, the
-- undercut check, a cancel through the confirm window, what came back, and
-- relisting it
local T = ...
local W, IMF = T.W, T.IMF
local SG = IMF.Signet
local A, P = SG.Auctions, SG.Panel

local AH = C_AuctionHouse
local mineList, commodity, listings, cancels = {}, {}, {}, {}
local LINEN = { itemID = 2589, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
local HARNESS = { itemID = 6125, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
local HARNESS_LINK = "|cff1eff00|Hitem:6125|h[Brawler's Harness]|h|r"
local items = {
    [2589] = { "Linen Cloth", 1, 0, 20, 132889 },
    [6125] = { "Brawler's Harness", 2, 10, 1, 132760 },
}

local function Setup()
    rawset(AH, "IsThrottledMessageSystemReady", function() return true end)
    rawset(AH, "QueryOwnedAuctions", function() end)
    rawset(AH, "GetNumOwnedAuctions", function() return #mineList end)
    rawset(AH, "GetOwnedAuctionInfo", function(i) return mineList[i] end)
    rawset(AH, "SendSearchQuery", function() end)
    rawset(AH, "GetItemKeyInfo", function(key)
        local i = items[key.itemID]
        return i and { itemName = i[1], quality = i[2], iconFileID = i[5], isCommodity = i[4] > 1 }
    end)
    rawset(AH, "GetNumItemSearchResults", function() return #listings end)
    rawset(AH, "GetItemSearchResultInfo", function(_, i) return listings[i] end)
    rawset(AH, "GetNumCommoditySearchResults", function() return #commodity end)
    rawset(AH, "GetCommoditySearchResultInfo", function(_, i) return commodity[i] end)
    rawset(AH, "CanCancelAuction", function() return true end)
    rawset(AH, "GetCancelCost", function() return 0 end)
    rawset(AH, "CancelAuction", function(id) cancels[#cancels + 1] = id end)
    rawset(C_Item, "GetItemInfo", function(id)
        if type(id) == "string" then id = tonumber(id:match("item:(%d+)")) end
        local i = items[id]
        if not i then return nil end
        return i[1], "|cffffffff|Hitem:" .. id .. "|h[" .. i[1] .. "]|h|r", i[2], 10, i[3], "", "", i[4], "", i[5]
    end)
    _G.GetMoney = function() return 50 * 10000 end
    local s = _G.ImmersedForeverDB.signet
    s.auctionsSeen, s.auctionsBack, s.auctionsMail, s.auctionsCheck = {}, {}, {}, true
    W.Fire("AUCTION_HOUSE_SHOW")
    W.timers = {}
    SG.Market.Clear()
    rawset(P.frame, "IsShown", function() return true end)
    rawset(P.frame, "IsVisible", function() return true end)
    for i = 1, P.TabCount() do
        P.SetTab(i)
        if P.Current() == A then break end
    end
    W.timers = {}
    SG.Market.Clear()
end

local function Teardown()
    rawset(P.frame, "IsShown", function() return false end)
    rawset(P.frame, "IsVisible", function() return false end)
    W.bags = {}
    SG.Market.Clear()
    W.timers = {}
end

local function Flush()
    local list = W.timers
    W.timers = {}
    for _, fn in ipairs(list) do pcall(fn) end
end

local banners = {}
local banner = P.Banner
P.Banner = function(kind, text, ...)
    banners[#banners + 1] = text
    return banner(kind, text, ...)
end
local function Said(word)
    for i = #banners, math.max(1, #banners - 2), -1 do
        if banners[i]:find(word, 1, true) then return true end
    end
    return false
end

local function FocusOn(test)
    for i, r in ipairs(P.state.rows) do
        if test(r) then P.Focus(i, true) return r end
    end
end

-- (the owned list comes in, then each item's market; the clock's waiting
-- timers run only once each answer is in, or the 12 seconds' "no answer"
-- would end the search first)
local function Answer()
    W.Fire("OWNED_AUCTIONS_UPDATED")
    W.Fire("COMMODITY_SEARCH_RESULTS_UPDATED", 2589)
    Flush()
    W.Fire("ITEM_SEARCH_RESULTS_UPDATED", HARNESS)
    Flush()
    P.Render()
end

local function Headers()
    local out = {}
    for _, r in ipairs(P.state.rows) do
        if r.kind == "header" then out[#out + 1] = r.text:gsub("%s+|c.*$", "") end
    end
    return table.concat(out, ",")
end

T.test("Auctions: a tab after Sell", function()
    local names = {}
    for i = 1, P.TabCount() do P.SetTab(i); names[#names + 1] = P.Current().name end
    local s = table.concat(names, ",")
    T.ok(s:find("Sell,Auctions", 1, true), "order: " .. s)
end)

T.test("Auctions: the undercut ones first, with a banner", function()
    Setup()
    banners = {}
    mineList = {
        { auctionID = 1, itemKey = LINEN, status = 0, quantity = 20, buyoutAmount = 50, timeLeft = 3, timeLeftSeconds = 40000 },
        { auctionID = 2, itemKey = HARNESS, itemLink = HARNESS_LINK, status = 0, quantity = 1, buyoutAmount = 25000,
            timeLeft = 2, timeLeftSeconds = 9000 },
        { auctionID = 3, itemKey = HARNESS, itemLink = HARNESS_LINK, status = 1, quantity = 1, buyoutAmount = 24000 },
    }
    -- (linen: someone at 45 each; the harness: only ours and a dearer one)
    commodity = { { auctionID = 90, unitPrice = 45, quantity = 10 }, { auctionID = 91, unitPrice = 50, quantity = 20, containsOwnerItem = true } }
    listings = { { auctionID = 2, buyoutAmount = 25000, quantity = 1, containsOwnerItem = true },
        { auctionID = 92, buyoutAmount = 30000, quantity = 1 } }
    A.Look(true)
    Answer()
    T.eq(Headers(), "Undercut,Listed,Sold", "groups")
    local first = FocusOn(function(r) return r.auction end)
    T.eq(first.auction.auctionID, 1, "the undercut linen first")
    T.ok(first.sub and first.sub:find("less", 1, true), "says by how much: " .. tostring(first.sub))
    T.ok(Said("1 of your 2 auctions is undercut"), "the banner: " .. tostring(banners[#banners]))
    local harness = FocusOn(function(r) return r.auction and r.auction.auctionID == 2 end)
    T.eq(harness.cols.lowest, SG.Money(30000), "the lowest other")
    T.eq(A.Undercut(harness.auction), false, "the harness is the cheapest")
    Teardown()
end)

T.test("Auctions: a blank name from the item key falls back to the link", function()
    Setup()
    local keyInfo = AH.GetItemKeyInfo
    rawset(AH, "GetItemKeyInfo", function() return { itemName = "", quality = 2, iconFileID = 0, isCommodity = false } end)
    mineList = {
        { auctionID = 2, itemKey = HARNESS, itemLink = HARNESS_LINK, status = 0, quantity = 1, buyoutAmount = 25000,
            timeLeft = 2, timeLeftSeconds = 9000 },
    }
    A.Look(true)
    Answer()
    local row = FocusOn(function(r) return r.auction end)
    T.eq(row.auction.item.name, "Brawler's Harness", "the name")
    T.ok(row.text:find("Brawler's Harness", 1, true), "the row: " .. tostring(row.text))
    T.eq(row.icon, 132760, "the icon")
    rawset(AH, "GetItemKeyInfo", keyInfo)
    Teardown()
end)

T.test("Auctions: A cancels through the confirm window; it comes back", function()
    Setup()
    cancels = {}
    mineList = {
        { auctionID = 1, itemKey = LINEN, status = 0, quantity = 20, buyoutAmount = 50, timeLeft = 3, timeLeftSeconds = 40000 },
    }
    commodity = { { auctionID = 90, unitPrice = 45, quantity = 10 } }
    A.Look(true)
    Answer()
    FocusOn(function(r) return r.auction end)
    P.Act("A")
    T.ok(P.Confirming(), "the confirm window opens")
    T.eq(#cancels, 0, "nothing cancelled yet")
    P.Click("A")
    T.eq(cancels[1], 1, "cancelled that auction")
    W.Fire("AUCTION_CANCELED", 1)
    T.ok(Said("Cancelled Linen Cloth"), "the cancelled banner")
    -- (looked up again: it's gone from the list, and came back)
    mineList = {}
    Flush()
    A.Look(true)
    W.Fire("OWNED_AUCTIONS_UPDATED")
    Flush()
    P.Render()
    T.eq(Headers(), "Came back", "groups")
    local row = FocusOn(function(r) return r.back end)
    T.eq(row.back.why, "cancelled", "why")
    T.ok(row.sub:find("mailbox", 1, true), "in the mailbox: " .. row.sub)
    -- (not in the bags: A says where it is)
    banners = {}
    P.Act("A")
    T.ok(Said("mailbox"), "take it from the mailbox first")
    -- (in the bags: A opens Sell's Post window for it)
    W.bags[0] = { [1] = { itemID = 2589, stackCount = 20, hyperlink = "|cffffffff|Hitem:2589|h[Linen Cloth]|h|r" } }
    local asked
    local post = SG.Sell.PostFromBags
    SG.Sell.PostFromBags = function(id) asked = id return true end
    P.Render()
    row = FocusOn(function(r) return r.back end)
    T.ok(row.sub:find("bags", 1, true), "in the bags: " .. row.sub)
    P.Act("A")
    SG.Sell.PostFromBags = post
    T.eq(asked, 2589, "relisted through Sell")
    Teardown()
end)

T.test("Auctions: gone after its time ran out isn't expired until someone says so", function()
    Setup()
    mineList = {
        { auctionID = 5, itemKey = HARNESS, itemLink = HARNESS_LINK, status = 0, quantity = 1, buyoutAmount = 25000,
            timeLeft = 0, timeLeftSeconds = 600 },
        { auctionID = 6, itemKey = HARNESS, itemLink = HARNESS_LINK, status = 1, quantity = 1, buyoutAmount = 25000 },
        { auctionID = 7, itemKey = HARNESS, itemLink = HARNESS_LINK, status = 0, quantity = 1, buyoutAmount = 25000,
            timeLeft = 3, timeLeftSeconds = 80000 },
    }
    _G.ImmersedForeverDB.signet.auctionsCheck = false
    A.Look(true)
    W.Fire("OWNED_AUCTIONS_UPDATED")
    Flush()
    -- (an hour later all three are gone: 5 ran out, 6 sold, 7 was bought)
    W.now = W.now + 3600
    mineList = {}
    A.Look(false)
    W.Fire("OWNED_AUCTIONS_UPDATED")
    Flush()
    local back = _G.ImmersedForeverDB.signet.auctionsBack["Testrealm-Alliance"]
    T.eq(#back, 2, "5 and 7; 6 sold")
    T.eq(back[1].why, "ended", "not known")
    T.eq(back[2].why, "ended", "nor the other")
    T.eq(back[1].name, "Brawler's Harness", "which")
    P.Render()
    T.eq(Headers(), "Ended", "in a group of their own")
    -- (kept a week)
    W.now = W.now + 8 * 86400
    A.Look(false)
    W.Fire("OWNED_AUCTIONS_UPDATED")
    Flush()
    T.eq(#_G.ImmersedForeverDB.signet.auctionsBack["Testrealm-Alliance"], 0, "forgotten after a week")
    _G.ImmersedForeverDB.signet.auctionsCheck = true
    Teardown()
end)

T.test("Auctions: no answer isn't an empty list", function()
    Setup()
    _G.ImmersedForeverDB.signet.auctionsCheck = false
    mineList = { { auctionID = 5, itemKey = HARNESS, itemLink = HARNESS_LINK, status = 0, quantity = 1, buyoutAmount = 25000,
        timeLeft = 0, timeLeftSeconds = 600 } }
    A.Look(true)
    W.Fire("OWNED_AUCTIONS_UPDATED")
    Flush()
    W.now = W.now + 3600
    A.Look(false)
    Flush()
    T.eq(#SG.Outcomes.All(), 0, "nothing gone")
    P.Render()
    T.eq(Headers(), "Listed", "the list as it was")
    _G.ImmersedForeverDB.signet.auctionsCheck = true
    Teardown()
end)

T.test("Auctions: the legend follows the layout", function()
    Setup()
    mineList = { { auctionID = 1, itemKey = LINEN, status = 0, quantity = 20, buyoutAmount = 50, timeLeft = 3 } }
    commodity = {}
    A.Look(true)
    Answer()
    FocusOn(function(r) return r.auction end)
    local by = {}
    for _, h in ipairs(A.Legend()) do by[h.action] = h.label end
    T.eq(by.A, "Cancel...", "A")
    T.eq(by.L3, "Filters", "L3")
    T.eq(by.R3, "Look again", "R3")
    T.eq(by.BACK, "Tooltip", "View")
    T.eq(by.B, "Back", "B")
    Teardown()
end)

T.test("Auctions: one still listed after its time ran out has ended; old sales go", function()
    Setup()
    _G.ImmersedForeverDB.signet.auctionsCheck = false
    mineList = {
        -- (Forever still listing one whose time is up)
        { auctionID = 11, itemKey = HARNESS, itemLink = HARNESS_LINK, status = 0, quantity = 1, buyoutAmount = 25000,
            timeLeft = 0, timeLeftSeconds = 0 },
        { auctionID = 12, itemKey = HARNESS, itemLink = HARNESS_LINK, status = 1, quantity = 1, buyoutAmount = 25000 },
        { auctionID = 13, itemKey = HARNESS, itemLink = HARNESS_LINK, status = 0, quantity = 1, buyoutAmount = 25000,
            timeLeft = 3, timeLeftSeconds = 80000 },
    }
    A.Look(true)
    W.Fire("OWNED_AUCTIONS_UPDATED")
    Flush()
    P.Render()
    T.eq(Headers(), "Listed,Sold,Ended", "the one run out ended")
    local back = _G.ImmersedForeverDB.signet.auctionsBack["Testrealm-Alliance"]
    T.eq(#back, 1, "once")
    -- (four hours on, the same list: the sale's gone, nothing comes back twice)
    W.now = W.now + 4 * 3600
    A.Look(true)
    W.Fire("OWNED_AUCTIONS_UPDATED")
    Flush()
    P.Render()
    T.eq(Headers(), "Listed,Ended", "the old sale's off the list")
    T.eq(#back, 1, "still once")
    -- (a band's end long past: expired too, even with no seconds)
    W.now = W.now + 2 * 86400
    mineList[3].timeLeftSeconds = nil
    A.Look(true)
    W.Fire("OWNED_AUCTIONS_UPDATED")
    Flush()
    P.Render()
    T.eq(Headers(), "Ended", "all ended")
    _G.ImmersedForeverDB.signet.auctionsCheck = true
    Teardown()
end)

T.test("Auctions: Came back clears itself, and X drops one", function()
    Setup()
    local s = _G.ImmersedForeverDB.signet
    s.auctionsBack["Testrealm-Alliance"] = {
        { id = 2589, name = "Linen Cloth", qty = 20, why = "expired", at = W.now },
        { id = 6125, name = "Brawler's Harness", link = HARNESS_LINK, qty = 1, why = "expired", at = W.now },
    }
    local back = s.auctionsBack["Testrealm-Alliance"]
    -- (the linen reaches the bags, then leaves them: off the list)
    W.bags[0] = { [1] = { itemID = 2589, stackCount = 20 } }
    A.Forget()
    T.eq(#back, 2, "both while in the bags")
    W.bags[0] = {}
    A.Forget()
    T.eq(#back, 1, "the linen's gone")
    -- (X on the harness)
    mineList = {}
    A.Look(true)
    W.Fire("OWNED_AUCTIONS_UPDATED")
    Flush()
    P.Render()
    FocusOn(function(r) return r.back end)
    P.Act("X")
    T.eq(#back, 0, "dropped by hand")
    -- (older than the days kept)
    back[1] = { id = 6125, name = "Brawler's Harness", qty = 1, why = "expired", at = W.now - 4 * 86400 }
    A.Forget()
    T.eq(#back, 0, "three days by default")
    Teardown()
end)
