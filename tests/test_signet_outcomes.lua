-- What became of an auction: sold, expired or cancelled, by the game's word,
-- by a cancel you asked for, and by the mail; never guessed
local T = ...
local W, IMF = T.W, T.IMF
local SG = IMF.Signet
local O, HI = SG.Outcomes, SG.History

local NAMES = { "GetInboxNumItems", "GetInboxHeaderInfo", "GetInboxInvoiceInfo", "UnitName", "AUCTION_SOLD_MAIL_SUBJECT",
    "AUCTION_EXPIRED_MAIL_SUBJECT", "AUCTION_REMOVED_MAIL_SUBJECT" }
local box, who
local KEY = "Testrealm-Alliance"
local function S() return IMF.DB("signet") end
local function Back() return O.All() end
local function Log() return HI.Log() end

local function Test(name, fn)
    T.test("Outcomes: " .. name, function()
        local saved, now = {}, W.now
        for _, k in ipairs(NAMES) do saved[k] = rawget(_G, k) end
        box, who = {}, "Tester"
        local s = S()
        s.auctionsSeen, s.auctionsBack, s.auctionsMail, s.salesLog, s.salesPosted = {}, {}, {}, {}, {}
        _G.AUCTION_SOLD_MAIL_SUBJECT, _G.AUCTION_EXPIRED_MAIL_SUBJECT = "Auction successful: %s", "Auction expired: %s"
        _G.AUCTION_REMOVED_MAIL_SUBJECT = "Auction canceled: %s"
        _G.UnitName = function() return who end
        _G.GetInboxNumItems = function() return #box, #box end
        _G.GetInboxHeaderInfo = function(i)
            local m = box[i]
            return nil, nil, "Alliance Auction House", m.subject, m.money or 0, 0, 30 - (W.now - m.at) / 86400
        end
        _G.GetInboxInvoiceInfo = function(i)
            local b = box[i].bill
            if b then return "seller", b.name, "Bob", b.bid, 0, 0, 0, 0, 0, 0, b.n end
        end
        local ok, err = pcall(fn)
        for _, k in ipairs(NAMES) do rawset(_G, k, saved[k]) end
        W.now = now
        if not ok then error(err, 0) end
    end)
end

local function A(id, name, qty, o)
    local a = { auctionID = id, item = { id = name == "Linen Cloth" and 2589 or 2488, name = name }, quantity = qty or 1,
        unit = 100, status = 0, seconds = 40000 }
    for k, v in pairs(o or {}) do a[k] = v end
    return a
end
local function Hours(n) W.now = W.now + n * 3600 end
local function Sale(name, n, unit, at)
    return { subject = "Auction successful: " .. name, money = 1, at = at or W.now, bill = { name = name, bid = n * unit, n = n } }
end
local function Mail(subject) return { subject = subject, at = W.now } end
local function Open() W.Fire("MAIL_INBOX_UPDATE") end
local function How(i) return Log()[i] and Log()[i].how end

Test("AUCTION_CANCELED for one nobody cancelled isn't a cancel", function()
    O.Compare({ A(1, "Gladius") })
    W.Fire("AUCTION_CANCELED", 1)
    O.Compare({})
    T.eq(Back()[1].why, "ended", "not cancelled")
    T.eq(#Log(), 0, "nothing in the history")
end)

Test("sold while away: the mail says so, once", function()
    O.Compare({ A(1, "Gladius") })
    Hours(20)
    O.Compare({})
    T.eq(Back()[1].why, "ended", "its time ran out: that says nothing")
    box = { Sale("Gladius", 1, 90) }
    Open()
    T.eq(#Back(), 0, "off the list")
    T.eq(#Log(), 1, "one sale")
    T.eq(How(1), "sold", "sold")
    T.eq(Log()[1].unit, 90, "for what it went")
    Hours(0.1)
    Open()
    T.eq(#Log(), 1, "read again: not twice")
end)

Test("the mail read before the list is looked at", function()
    O.Compare({ A(1, "Gladius") })
    Hours(20)
    box = { Sale("Gladius", 1, 90) }
    Open()
    box = {}
    O.Compare({})
    T.eq(#Back(), 0, "nothing came back")
    T.eq(#Log(), 1, "one sale")
end)

Test("expired and cancelled by mail", function()
    O.Compare({ A(1, "Gladius"), A(2, "Linen Cloth", 20) })
    Hours(20)
    O.Compare({})
    box = { Mail("Auction expired: Linen Cloth (20)"), Mail("Auction canceled: Gladius") }
    Open()
    local by = {}
    for _, b in ipairs(Back()) do by[b.name] = b.why end
    T.eq(by["Linen Cloth"], "expired", "the linen")
    T.eq(by["Gladius"], "cancelled", "the sword")
    T.eq(#Log(), 2, "both in the history")
end)

Test("a cancel you asked for, and its mail counts for no other", function()
    O.Compare({ A(1, "Gladius"), A(2, "Gladius") })
    O.CancelAsked(1)
    W.Fire("AUCTION_CANCELED", 1)
    O.Compare({ A(2, "Gladius") })
    T.eq(Back()[1].why, "cancelled", "cancelled")
    box = { Mail("Auction canceled: Gladius") }
    Open()
    Hours(1)
    O.Compare({})
    T.eq(Back()[2].why, "ended", "the other waits for its own")
end)

Test("the game's word, by number; its gold later is the same sale", function()
    O.Compare({ A(1, "Gladius"), A(2, "Gladius") })
    W.Fire("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 4, "Gladius", 2)
    box = { Sale("Gladius", 1, 90) }
    Open()
    O.Compare({ A(1, "Gladius") })
    T.eq(#Log(), 1, "one sale")
    T.eq(#Back(), 0, "nothing back")
    Hours(1)
    O.Compare({})
    T.eq(Back()[1].why, "ended", "the first isn't sold for it")
end)

Test("of two alike, the word goes to the one that's gone", function()
    O.Compare({ A(1, "Gladius"), A(2, "Gladius") })
    Hours(2)
    box = { Sale("Gladius", 1, 90) }
    Open()
    O.Compare({ A(1, "Gladius") })
    T.eq(#Back(), 0, "2 sold, whichever the mail was first put to")
    O.CancelAsked(1)
    O.Compare({})
    T.eq(Back()[1].why, "cancelled", "and 1 is its own")
    -- (the other way round)
    O.Clear()
    O.Compare({ A(3, "Gladius"), A(4, "Gladius") })
    box[2] = Sale("Gladius", 1, 90)
    Open()
    O.Compare({ A(4, "Gladius") })
    T.eq(#Back(), 0, "3 sold")
end)

Test("a stack sold to several buyers", function()
    O.Compare({ A(1, "Linen Cloth", 20) })
    Hours(3)
    O.Compare({})
    box = { Sale("Linen Cloth", 5, 100) }
    Open()
    T.eq(Back()[1].why, "ended", "five of twenty")
    box[2] = Sale("Linen Cloth", 15, 100)
    Open()
    T.eq(#Back(), 0, "all twenty")
    T.eq(#Log(), 2, "two sales")
end)

Test("a sale without its bill yet, then with it", function()
    O.Compare({ A(1, "Gladius") })
    Hours(3)
    O.Compare({})
    box = { Mail("Auction successful: Gladius") }
    Open()
    T.eq(#Back(), 0, "sold")
    box[1].bill = { name = "Gladius", bid = 90, n = 1 }
    Open()
    T.eq(#Log(), 1, "one sale")
    T.eq(Log()[1].unit, 90, "now with its price")
end)

Test("another character's auctions aren't gone from this one's list", function()
    O.Compare({ A(1, "Gladius") })
    who = "Ana"
    O.Compare({})
    T.eq(#Back(), 0, "Tester's is still up")
    who = "Tester"
    O.Compare({})
    T.eq(Back()[1].why, "ended", "now it's gone")
    who = "Ana"
    T.eq(O.Count(), 0, "not on Ana's list")
    box = { Sale("Gladius", 1, 90) }
    Open()
    who = "Tester"
    T.eq(O.Count(), 1, "nor does Ana's mail settle it")
end)

Test("half a list, or back on it: not gone", function()
    O.Compare({ A(1, "Gladius"), A(2, "Gladius") })
    O.Compare({ A(1, "Gladius") }, true)
    T.eq(#Back(), 0, "not the whole list")
    O.Compare({})
    T.eq(#Back(), 2, "gone")
    O.Compare({ A(1, "Gladius"), A(2, "Gladius") })
    T.eq(#Back(), 0, "there after all")
end)

Test("still listed past its time, then its mail", function()
    O.Compare({ A(1, "Gladius", 1, { seconds = 0 }) })
    T.eq(Back()[1].why, "ended", "over")
    box = { Sale("Gladius", 1, 90) }
    Open()
    O.Compare({ A(1, "Gladius", 1, { seconds = 0 }) })
    O.Compare({})
    T.eq(#Back(), 0, "sold, and stays so")
    T.eq(#Log(), 1, "once")
end)

Test("what older versions guessed is taken back once", function()
    local s = S()
    s.outcomesFixed = nil
    s.auctionsBack[KEY] = { { id = 2488, name = "Gladius", qty = 1, unit = 100, why = "cancelled", at = W.now } }
    s.salesLog[KEY] = { { id = 2488, name = "Gladius", qty = 1, unit = 100, how = "expired", at = W.now },
        { id = 2589, name = "Linen Cloth", qty = 5, unit = 100, how = "sold", at = W.now } }
    O.Fix()
    T.eq(HI.Stats(2488), nil, "no longer counted")
    T.eq(#HI.Items(), 1, "the sale stays")
    box = { Sale("Gladius", 1, 90) }
    Open()
    T.eq(#Back(), 0, "its mail settles it")
    T.eq(HI.Stats(2488).sold, 1, "sold")
    HI.Back({ id = 2488, name = "Gladius" }, "expired")
    O.Fix()
    T.eq(HI.Stats(2488).back, 1, "only once")
end)
