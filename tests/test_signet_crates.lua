-- Signet's Crates tab: Waylaid Crates at today's prices, the cheapest
-- Merchant's Favor first; crates and materials you carry counted; Buy all
-- buys the crate and its cheapest bundle one after another
local T = ...
local W, IMF = T.W, T.IMF
local SG = IMF.Signet
local K, P = SG.Crates, SG.Panel
local Prices = IMF.Prices

local HERBS, ORE = 9101, 9102          -- crate ids, as the game would give them
local saved
local function Setup()
    local db = _G.ImmersedForeverDB
    db.priceBook, db.merchantPrices = nil, {}
    saved = { open = SG.Consumables.OpenBuy, isOpen = SG.Market.IsOpen, level = _G.UnitLevel }
    local s = db.signet
    s.crateSort, s.crateCarry, s.crateLevel, s.crateKind, s.crateUnpriced, s.crateIDs = "favor", "free", true, "all", true, {}
    W.bags = {}
    K.Dirty()
end
local function Teardown()
    SG.Consumables.OpenBuy, SG.Market.IsOpen, _G.UnitLevel = saved.open, saved.isOpen, saved.level
    local db = _G.ImmersedForeverDB
    db.priceBook, db.merchantPrices = nil, {}
    db.signet.crateIDs = {}
    W.bags = {}
    K.Dirty()
end
local function Run(fn)
    local ok, err = pcall(fn)
    Teardown()
    if not ok then error(err, 0) end
end
local function Entry(label)
    for _, e in ipairs(K.Entries()) do if e.c.label == label then return e end end
end
local function Plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

T.test("Crates: a tab after Crafting", function()
    local names = {}
    for i = 1, P.TabCount() do P.SetTab(i); names[#names + 1] = P.Current().name end
    T.ok(table.concat(names, ","):find("Crafting,Crates", 1, true), "order: " .. table.concat(names, ","))
end)

T.test("Crates: 30 crates, crafted ones give twice the Favor", function()
    T.eq(#K.CRATES, 30, "crates")
    local byLabel = {}
    for _, c in ipairs(K.CRATES) do byLabel[c.label] = c end
    T.eq(byLabel["Apprentice Herbs"].favor, 5, "gathered, apprentice")
    T.eq(byLabel["Artisan Parts"].favor, 40, "crafted, artisan")
    T.eq(byLabel["Expert Ore"].level, 20, "expert from level 20")
end)

T.test("Crates: a crate is known by its name; sealed ones apart", function()
    T.eq(K.Which("Waylaid Crate: Apprentice Herbs").label, "Apprentice Herbs", "exact")
    T.eq(K.Which("Waylaid Crate: Flowering Artisan Herbs").label, "Flowering Artisan Herbs", "not the earthly one")
    T.eq(K.Which("Sealed Apprentice Crate"), "sealed", "sealed")
    T.eq(K.Which("Peacebloom"), nil, "not a crate")
end)

T.test("Crates: what you carry first, the cheapest bundle less what you carry, gold a Favor", function()
    Run(function()
        Setup()
        -- (Peacebloom 20 at 10c = 200; Earthroot 10 at 15c, 6 carried: 4 x 15 = 60)
        Prices.Record(2447, nil, 10, W.now)
        Prices.Record(2449, nil, 15, W.now)
        Prices.Record(2770, nil, 5, W.now)        -- Copper Ore: 20 x 5 = 100
        Prices.Record(ORE, nil, 400, W.now)       -- the ore crate: 400
        _G.ImmersedForeverDB.signet.crateIDs = { ["Apprentice Ore"] = ORE }
        W.bags = { [0] = {
            { itemID = HERBS, stackCount = 1, itemName = "Waylaid Crate: Apprentice Herbs" },
            { itemID = 2449, stackCount = 6 },
            { itemID = 7777, stackCount = 2, itemName = "Sealed Apprentice Crate" },
        } }
        K.Dirty()
        local herbs = Entry("Apprentice Herbs")
        T.eq(herbs.haveCrates, 1, "the crate in your bags")
        T.eq(_G.ImmersedForeverDB.signet.crateIDs["Apprentice Herbs"], HERBS, "its id learned")
        T.eq(herbs.best.b.name, "Earthroot", "the cheapest to finish")
        T.eq(herbs.pay, 60, "4 Earthroot")
        T.eq(herbs.perFavor, 12, "60 for 5 Favor")
        local ore = Entry("Apprentice Ore")
        T.eq(ore.pay, 500, "the crate and 20 Copper Ore")
        T.eq(ore.perFavor, 100, "500 for 5 Favor")
        local rows = K.Rows()
        T.ok(rows[1].kind == "note" and rows[1].text:find("2 sealed crates"), "sealed: hand them in")
        T.ok(rows[1].text:find("Marcy Baker"), "the Alliance's camp")
        T.ok(rows[2].kind == "header" and rows[2].text:find("In your bags"), "yours first")
        T.eq(rows[3].entry.c.label, "Apprentice Herbs", "the herbs crate")
        T.ok(rows[4].kind == "header" and rows[4].text:find("Best Favor"), "then the best buys")
        T.eq(rows[5].entry.c.label, "Apprentice Ore", "the ore crate")
        T.eq(K.BestBuy().c.label, "Apprentice Ore", "best to buy")
    end)
end)

T.test("Crates: only your level's, and what you carry at its price", function()
    Run(function()
        Setup()
        _G.UnitLevel = function() return 15 end
        K.Dirty()
        for _, e in ipairs(K.Entries()) do T.ok(e.c.level <= 15, e.c.label .. " fits level 15") end
        _G.ImmersedForeverDB.signet.crateLevel = false
        T.eq(#K.Entries(), 30, "every crate")
        _G.ImmersedForeverDB.signet.crateKind = "made"
        T.eq(#K.Entries(), 12, "the crafted ones")
        _G.ImmersedForeverDB.signet.crateKind = "all"
        Prices.Record(2449, nil, 15, W.now)
        Prices.Record(HERBS, nil, 300, W.now)
        _G.ImmersedForeverDB.signet.crateIDs = { ["Apprentice Herbs"] = HERBS }
        W.bags = { [0] = { { itemID = HERBS, stackCount = 1, itemName = "Waylaid Crate: Apprentice Herbs" },
            { itemID = 2449, stackCount = 10 } } }
        K.Dirty()
        T.eq(Entry("Apprentice Herbs").pay, 0, "all carried: nothing to pay")
        _G.ImmersedForeverDB.signet.crateCarry = "price"
        T.eq(Entry("Apprentice Herbs").pay, 450, "the crate and 10 Earthroot at their price")
    end)
end)

T.test("Crates: left / right how many, Buy all buys the crate then the bundle", function()
    Run(function()
        Setup()
        Prices.Record(2770, nil, 5, W.now)
        Prices.Record(2771, nil, 7, W.now)
        Prices.Record(ORE, nil, 400, W.now)
        _G.ImmersedForeverDB.signet.crateIDs = { ["Apprentice Ore"] = ORE }
        W.bags = { [0] = { { itemID = 2770, stackCount = 5 } } }
        K.Dirty()
        local function Row(id)
            for _, r in ipairs(K.Rows()) do if r.id == id then return r end end
        end
        local r = Row("cApprentice Ore")
        K.Act(r, "right")
        r = Row("cApprentice Ore")
        T.eq(Plain(r.cols.make), "< 2 >", "fill 2")
        T.eq(r.entry.best.short, 35, "40 Copper Ore, 5 carried")
        K.Act(r, "A")
        T.ok(Row("aApprentice Ore"), "Buy all under it")
        T.ok(Row("bApprentice Ore:2771"), "its bundles under it")
        local got = {}
        SG.Consumables.OpenBuy = function(c) got[#got + 1] = c end
        SG.Market.IsOpen = function() return true end
        K.Act(Row("aApprentice Ore"), "A")
        T.eq(#got, 1, "one purchase at a time")
        T.eq(got[1].itemID, ORE, "the crates first")
        -- (crates stack: bought as a commodity here, both at once)
        got[1].onBought()
        for _, fn in ipairs(W.timers) do pcall(fn) end
        W.timers = {}
        T.eq(#got, 2, "then the ore")
        T.eq(got[2].itemID, 2770, "Copper Ore")
        T.eq(got[2].qty, 35, "what's missing")
        got[2].onBought()
        for _, fn in ipairs(W.timers) do pcall(fn) end
        W.timers = {}
        T.eq(K.Chain(), nil, "done")
        K.Dirty()
        T.eq(Entry("Apprentice Ore").best.short, 0, "what's in the mail counts")
    end)
end)

T.test("Crates: the auction house's answer teaches the crates' ids", function()
    Run(function()
        Setup()
        local AH = _G.C_AuctionHouse
        local old = rawget(AH, "GetItemKeyInfo")
        rawset(AH, "GetItemKeyInfo", function(key)
            return { itemName = key.itemID == ORE and "Waylaid Crate: Apprentice Ore" or "Linen Cloth" }
        end)
        local n = K.ReadCrates({ { key = { itemID = ORE }, price = 300 }, { key = { itemID = 2589 }, price = 5 } })
        rawset(AH, "GetItemKeyInfo", old)
        T.eq(n, 1, "one crate")
        T.eq(_G.ImmersedForeverDB.signet.crateIDs["Apprentice Ore"], ORE, "learned")
    end)
end)
