-- Several of what doesn't stack (bags) in one post: how many, the price
-- each, and the auction house's news as they go up one after another
local T = ...
local W, IMF = T.W, T.IMF
local SG = IMF.Signet
local Sell, P = SG.Sell, SG.Panel
local AH = C_AuctionHouse

-- (item:id:enchant:gems:suffix:serial:level:spec:mask:context:bonuses:modifiers:...:maker)
local function BagLink(maker) return "|cffffffff|Hitem:5762::::::::30:::::::::" .. maker .. ":|h[Red Linen Bag]|h|r" end

local posts, banners, posted, takes = {}, {}, {}, nil
local saved = {}
local function Set(t, k, v) saved[#saved + 1] = { t, k, rawget(t, k) } rawset(t, k, v) end
local function Setup(n)
    posts, banners, posted, takes = {}, {}, {}, nil
    Set(AH, "GetItemCommodityStatus", function() return 1 end)
    Set(AH, "IsSellItemValid", function() return true end)
    Set(AH, "GetAvailablePostCount", function() return takes or n end)
    Set(AH, "CalculateItemDeposit", function(_, _, qty) return 10 * qty end)
    Set(AH, "PostItem", function(_, d, qty, bid, buyout) posts[#posts + 1] = { d = d, qty = qty, bid = bid, buyout = buyout } return false end)
    Set(C_Item, "GetItemInfo", function() return "Red Linen Bag", "", 1, 10, 0, "", "", 1, "INVTYPE_BAG", 1, 100, 1, 0 end)
    Set(P, "Banner", function(_, text) banners[#banners + 1] = text end)
    Set(SG.History, "Posted", function(_, unit, qty) posted[#posted + 1] = { unit = unit, qty = qty } end)
    for i, k in ipairs({ "ONE", "TWO", "THREE" }) do Set(_G, "AUCTION_DURATION_" .. k, ({ "2 Hours", "8 Hours", "24 Hours" })[i]) end
    W.bags[0] = {}
    for i = 1, n do
        W.bags[0][i] = { itemID = 5762, stackCount = 1, quality = 1, iconFileID = 1, hyperlink = BagLink(i % 2 == 0 and "Player-1-A" or "Player-1-B") }
    end
    Sell.Shown()
    W.timers = {}
end
local function Teardown()
    P.CloseConfirm(false)
    for i = #saved, 1, -1 do rawset(saved[i][1], saved[i][2], saved[i][3]) end
    saved, W.bags, W.timers = {}, {}, {}
    Sell.Shown()
end
local function Last() return banners[#banners] or "" end

-- The Post window open on the bags, at 5 silver each
local function Open()
    for _, r in ipairs(Sell.Rows()) do
        if r.item and r.item.id == 5762 then
            Sell.DrawPane(r)
            T.ok(Sell.PostFromBags(5762, BagLink("Player-1-C")), "found by its link, whoever made it")
            return P.Confirming(), r.item
        end
    end
    error("the bags aren't on the list")
end
-- (posts once a price is known: the lookup's answer is none listed)
local function Priced()
    local ask = SG.Market.Ask
    Set(SG.Market, "Ask", function(_, done) done({ { buyout = 500, quantity = 1 } }) end)
    local o, it = Open()
    SG.Market.Ask = ask
    return o, it
end

T.test("bags by different makers are one line; other stats aren't", function()
    T.eq(Sell.ItemMark(BagLink("Player-1-A")), Sell.ItemMark(BagLink("Player-1-B")), "two makers")
    T.eq(Sell.ItemMark("item:1::::::5:77:30"), Sell.ItemMark("item:1::::::5:78:31"), "serial number and level")
    T.ok(Sell.ItemMark("item:1::::::5") ~= Sell.ItemMark("item:1::::::6"), "suffix")
    T.ok(Sell.ItemMark("item:1:9") ~= Sell.ItemMark("item:1"), "enchant")
    T.ok(Sell.ItemMark("item:1::::::-5:77") ~= Sell.ItemMark("item:1::::::-5:78"), "a suffix worked out from the serial")
    T.ok(Sell.ItemMark("item:1::::::::30::::2:11:12") ~= Sell.ItemMark("item:1::::::::30::::2:11:13"), "bonuses")
    T.ok(Sell.ItemMark("item:1::::::::30:::::1:29:32") ~= Sell.ItemMark("item:1::::::::30:::::1:29:36"), "modifiers")
end)

T.test("four bags go up in one post, at the price of one each", function()
    Setup(4)
    local o, it = Priced()
    T.eq(it.total, 4, "one line of four")
    o.onOK()
    T.eq(#posts, 1, "posts")
    T.eq(posts[1].qty, 4, "quantity")
    T.eq(posts[1].buyout, 495, "price each, not the total")
    for i = 1, 3 do
        W.Fire("AUCTION_HOUSE_AUCTION_CREATED", i)
        W.Fire("AUCTION_MULTISELL_UPDATE", i, 4)
        T.ok(Last():find(i .. " of 4", 1, true), "counted once: " .. Last())
    end
    o.onOK()
    T.eq(#posts, 1, "no second post while they go up")
    W.Fire("AUCTION_MULTISELL_UPDATE", 4, 4)
    T.ok(Last():find("Posted 4 x", 1, true), Last())
    T.eq(posted[1].qty, 4, "in the history")
    T.eq(#posted, 1, "once")
    Teardown()
end)

T.test("left / right picks one at a time, up to what the auction house takes", function()
    Setup(4)
    takes = 3
    local o = Priced()
    T.ok(tostring(o.lines[1][2]):find("3 of 4", 1, true), "the most at once: " .. tostring(o.lines[1][2]))
    o.keys.right()
    o.keys.left()
    P.Confirming().onOK()
    T.eq(posts[1].qty, 2, "one fewer than three")
    W.Fire("AUCTION_HOUSE_AUCTION_CREATED", 1)
    W.Fire("AUCTION_HOUSE_AUCTION_CREATED", 2)
    T.ok(Last():find("Posted 2 x", 1, true), "done by the created events alone: " .. Last())
    Teardown()
end)

T.test("a post that stops partway says how many made it", function()
    Setup(4)
    Priced().onOK()
    W.Fire("AUCTION_MULTISELL_UPDATE", 2, 4)
    W.Fire("AUCTION_MULTISELL_FAILURE")
    T.ok(Last():find("2 of 4", 1, true), Last())
    T.eq(posted[1].qty, 2, "only those in the history")
    Teardown()
end)

T.test("a post nobody answers doesn't block the next", function()
    Setup(2)
    local o = Priced()
    W.timers = {}
    o.onOK()
    for _, fn in ipairs(W.timers) do fn() end
    T.ok(Last():find("No answer", 1, true), Last())
    T.eq(#posted, 0, "nothing in the history")
    o.onOK()
    T.eq(#posts, 2, "posts again")
    W.Fire("AUCTION_HOUSE_POST_ERROR")
    Teardown()
end)
