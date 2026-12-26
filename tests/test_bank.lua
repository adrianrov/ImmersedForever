-- Satchel's bank on the pad: where the bank is read from, the rows, moving
local T = ...
local IMF = T.IMF
local S = IMF.Satchel
local B = S.Bank
local W = T.W

local saved = {
    C_Bank = rawget(_G, "C_Bank"), Enum = rawget(_G, "Enum"), ItemInfo = S.ItemInfo, Reason = S.Quest.Reason,
    Free = C_Container.GetContainerNumFreeSlots, Use = C_Container.UseContainerItem,
    Pickup = C_Container.PickupContainerItem,
    Bank = rawget(_G, "BANK_CONTAINER"), BankBags = rawget(_G, "NUM_BANKBAGSLOTS"),
}

local function Link(id, name, q) return ("|cff%s|Hitem:%d|h[%s]|h|r"):format(q or "ffffff", id, name) end
local LINEN, BOAR, SWORD = Link(2589, "Linen Cloth"), Link(723, "Goretusk Liver"), Link(2488, "Gladius")
local INFO = {
    [LINEN] = { name = "Linen Cloth", quality = 1, stack = 20, classID = 7 },
    [BOAR] = { name = "Goretusk Liver", quality = 1, stack = 10, classID = 7 },
    [SWORD] = { name = "Gladius", quality = 1, stack = 1, classID = 2 },
}

local function Setup()
    _G.Enum = { BankType = { Character = 0, Account = 2 }, BagIndex = {} }
    _G.C_Bank = { FetchPurchasedBankTabIDs = function(kind) if kind == 0 then return { 6, 7 } end end }
    S.ItemInfo = function(link) return INFO[link] end
    S.Quest.Reason = function(bag, slot, name) if name == "Goretusk Liver" then return 'Needed for "Goretusk Liver Pie"' end end
    _G.C_Container.GetContainerNumFreeSlots = function(bag) return W.bags[bag] and 5 or 0, 0 end
    W.bags = {
        [0] = { [1] = { hyperlink = LINEN, itemID = 2589, stackCount = 20 },
                [2] = { hyperlink = LINEN, itemID = 2589, stackCount = 7 },
                [3] = { hyperlink = SWORD, itemID = 2488, stackCount = 1 } },
        [6] = { [1] = { hyperlink = BOAR, itemID = 723, stackCount = 4 },
                [2] = { hyperlink = LINEN, itemID = 2589, stackCount = 20 } },
        [7] = {},
    }
    S.Char().banked = {}
    B.SetBankOpen(true)
end

local Restore
-- (each test leaves the game as it found it, passed or not)
local function Test(name, fn)
    T.test(name, function()
        Setup()
        local ok, err = pcall(fn)
        Restore()
        if not ok then error(err, 0) end
    end)
end

function Restore()
    _G.C_Bank, _G.Enum = saved.C_Bank, saved.Enum
    S.ItemInfo, S.Quest.Reason = saved.ItemInfo, saved.Reason
    _G.C_Container.GetContainerNumFreeSlots, _G.C_Container.UseContainerItem = saved.Free, saved.Use
    _G.C_Container.PickupContainerItem = saved.Pickup
    B.Search("")
    B.options, B.armed = nil, nil
    _G.BANK_CONTAINER, _G.NUM_BANKBAGSLOTS = saved.Bank, saved.BankBags
    W.bags = {}
    B.SetBankOpen(false)
    while B.Busy() do B.Step() end
end

Test("the bank: the game's tabs when it has them, else the old bank bags", function()
    local ids, how = B.BagIDs()
    T.eq(how, "tabs", "read from the tabs")
    T.eq(#ids, 2, "both tabs")
    T.eq(ids[1], 6, "first tab")
    _G.C_Bank = nil
    _G.BANK_CONTAINER, _G.NUM_BANKBAGSLOTS = -1, 7
    W.bags = { [-1] = {}, [5] = {}, [9] = {} }
    ids, how = B.BagIDs()
    T.eq(how, "bags", "the old bank")
    T.eq(table.concat(ids, ","), "-1,5,9", "main slots and the bank bags that exist")
end)

Test("rows: one per item, stacks together, quest needs first, then the usual", function()
    B.SetUsual(2488, true)
    local bags = B.Items(1)
    T.eq(#bags, 2, "linen's two stacks are one row")
    T.eq(bags[1].name, "Gladius", "usually banked first in the bags")
    T.eq(bags[1].group, "usual", "its group")
    T.eq(bags[2].count, 27, "linen counted together")
    T.eq(#bags[2].stacks, 2, "with both stacks")
    local bank = B.Items(2)
    T.eq(bank[1].name, "Goretusk Liver", "what a quest needs comes first")
    T.eq(bank[1].group, "quest", "quest group")
    local rows = B.Rows(2)
    T.eq(rows[1].kind, "header", "a header over each group")
    T.eq(rows[1].text, "For your quests", "its words")
end)

Test("A banks every stack, one a step, and remembers it as usual", function()
    local used = {}
    _G.C_Container.UseContainerItem = function(bag, slot, _, kind)
        used[#used + 1] = { bag = bag, slot = slot, kind = kind }
        W.bags[bag][slot] = nil
    end
    T.ok(B.Open(), "opens at the bank")
    B.side = 1
    -- (the focus on linen: the second item row in the bags)
    for i, r in ipairs(B.rows[1]) do if r.kind == "item" and r.it.name == "Linen Cloth" then B.focus[1] = i end end
    B.Press("A")
    T.ok(B.Busy(), "queued")
    T.eq(#used, 0, "nothing moved at once")
    B.Step()
    T.eq(#used, 1, "one stack a step")
    T.eq(used[1].kind, 0, "into the character's bank")
    B.Step()
    T.eq(#used, 2, "the second stack")
    B.Step()
    T.ok(not B.Busy(), "done")
    T.ok(B.IsUsual(2589), "remembered as usually banked")
    T.ok(B.message and B.message:find("Linen Cloth"), "says what moved")
end)

Test("Y banks the usual; on the bank it takes what quests need", function()
    local used = {}
    _G.C_Container.UseContainerItem = function(bag, slot, _, kind) used[#used + 1] = { bag = bag, kind = kind } end
    B.SetUsual(2589, true)
    B.Open()
    B.side = 1
    B.Press("Y")
    while B.Busy() do B.Step() end
    T.eq(#used, 2, "both linen stacks banked, the sword left")
    used = {}
    B.side = 2
    B.Press("Y")
    while B.Busy() do B.Step() end
    T.eq(#used, 1, "the liver taken")
    T.eq(used[1].bag, 6, "from the bank")
    T.eq(used[1].kind, nil, "no bank type to take out")
end)

Test("a stack that moved is skipped; a full bank stops", function()
    local used = 0
    _G.C_Container.UseContainerItem = function() used = used + 1 end
    B.Open()
    local linen
    for _, it in ipairs(B.Items(1)) do if it.name == "Linen Cloth" then linen = it end end
    W.bags[0][1] = nil
    B.Move(linen, true)
    while B.Busy() do B.Step() end
    T.eq(used, 1, "only the stack still there")
    _G.C_Container.GetContainerNumFreeSlots = function() return 0, 0 end
    B.Move(linen, true)
    B.Step()   -- (the stack that's gone: dropped)
    B.Step()
    T.eq(used, 1, "nothing moved into a full bank")
    T.ok(not B.Busy(), "stopped")
    T.eq(B.message, "The bank is full.", "and says so")
end)

Test("L3's options mark an item usual; the bank closing stops a move", function()
    B.Open()
    B.side = 1
    for i, r in ipairs(B.rows[1]) do if r.kind == "item" and r.it.name == "Gladius" then B.focus[1] = i end end
    B.Press("L3")
    T.ok(B.options, "the options open")
    local at
    for i, l in ipairs(B.OptionLines()) do if l.key == "usual" then at = i end end
    T.ok(at, "a line for the focused item")
    B.options = at
    B.Press("A")
    T.ok(B.IsUsual(2488), "marked")
    T.eq(B.options, nil, "the options close")
    local used = 0
    _G.C_Container.UseContainerItem = function() used = used + 1 end
    B.Move(B.Items(1)[1], true)
    W.Fire("BANKFRAME_CLOSED")
    B.Step()
    T.eq(used, 0, "nothing moved after the bank closed")
    T.ok(not B.Busy(), "the queue emptied")
end)

Test("A on a group folds it; search and order", function()
    B.Open()
    B.side = 1
    B.focus[1] = 1
    T.eq(B.rows[1][1].kind, "header", "a header first")
    local before = #B.rows[1]
    B.Press("A")
    T.ok(#B.rows[1] < before, "folded: its items hidden")
    T.eq(B.rows[1][1].folded, true, "and it says so")
    B.Press("A")
    T.eq(#B.rows[1], before, "unfolded again")
    B.Search("glad")
    T.eq(#B.rows[1], 2, "a header and the one match")
    T.eq(B.rows[1][2].it.name, "Gladius", "the match")
    B.Press("B")
    T.eq(B.search, "", "B clears the search first")
    _G.ImmersedForeverDB.satchel.bankOrder = "count"
    B.Refresh()
    T.eq(B.rows[1][1].kind, "item", "no headers out of group order")
    T.eq(B.rows[1][1].it.name, "Linen Cloth", "most first")
    _G.ImmersedForeverDB.satchel.bankOrder = "group"
end)

Test("bank bag slots: a bag, an empty one to fill, the next to buy (A twice)", function()
    local bought, placed = 0, {}
    local cursor = false
    _G.C_Bank.FetchMaxNumBankTabs = function() return 9 end
    _G.C_Bank.FetchPurchasedBankTabData = function() return { {}, {}, {} } end
    _G.C_Bank.FetchNextPurchasableBankTabData = function() return { tabCost = 1000, canAfford = true } end
    _G.C_Bank.PurchaseBankTab = function() bought = bought + 1 end
    _G.Enum.BagIndex = { Characterbanktab = -2, CharacterBankTab_1 = 6 }
    local BAG = Link(4245, "Small Silk Pack", "1eff00")
    INFO[BAG] = { name = "Small Silk Pack", quality = 2, stack = 1, classID = 1, subclassID = 0 }
    W.bags[-2] = { [2] = { hyperlink = BAG, itemID = 4245 } }
    W.bags[0][5] = { hyperlink = BAG, itemID = 4245, stackCount = 1 }
    _G.CursorHasItem = function() return cursor end
    _G.ClearCursor = function() cursor = false end
    _G.C_Container.PickupContainerItem = function(bag, slot)
        if cursor then placed[#placed + 1] = { bag = bag, slot = slot }; cursor = false else cursor = true end
    end
    local slots = B.BagSlots()
    T.eq(#slots, 3, "two bought slots and the next to buy")
    T.eq(slots[1].state, "bag", "slot 2 holds a bag")
    T.eq(slots[1].name, "Small Silk Pack", "its name")
    T.eq(slots[2].state, "empty", "slot 3 is empty")
    T.eq(slots[3].state, "buy", "slot 4 can be bought")
    T.eq(B.maxBags, 8, "eight bag slots at most")
    B.Open()
    B.side = 2
    T.eq(B.rows[2][1].key, "bags", "the bank bags first")
    B.focus[2] = 3
    B.Press("A")
    T.eq(placed[1].bag, -2, "the spare bag put in a bank bag slot")
    T.eq(placed[1].slot, 3, "the empty one")
    B.focus[2] = 4
    B.Press("A")
    T.eq(bought, 0, "the first A only asks")
    B.Press("A")
    T.eq(bought, 1, "the second buys it")
    INFO[BAG] = nil
    _G.CursorHasItem, _G.ClearCursor = nil, nil
end)

Test("the probe says what it found, the warband bank too", function()
    _G.C_Bank.CanViewBank = function(kind) return kind == 2 end
    local lines = {}
    local savedPrint = IMF.Print
    IMF.Print = function(msg) lines[#lines + 1] = msg end
    local ok, err = pcall(B.Probe)
    IMF.Print = savedPrint
    T.ok(ok, tostring(err))
    local all = table.concat(lines, "\n")
    T.ok(all:find("bank tabs", 1, true), "how the bank is read")
    T.ok(all:find("warband bank: type 2, can view true", 1, true), "the warband bank's state")
end)
