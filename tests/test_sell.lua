-- Signet's Sell: what counts as worth selling here
local T = ...
local Sell = T.IMF.Signet.Sell

T.test("gear that usually sells for 5x a vendor's price is worth selling", function()
    -- Bard's Gloves of the Monkey: a vendor pays 2s 29c, usually 12s 31c, deposit 11c
    local worth, more = Sell.Worth(1231, 229, 11, 100)
    T.ok(worth, "worth selling")
    T.eq(math.floor(more), 929, "copper more than a vendor")
end)

T.test("a price that only matches a vendor's isn't", function()
    T.eq((Sell.Worth(260, 229, 11, 100)), false, "after the cut and the deposit it's a loss")
end)

T.test("the least gain is a setting", function()
    T.eq((Sell.Worth(1231, 229, 11, 1000)), false, "under 10 silver more")
    T.eq((Sell.Worth(400, 229, 11, 1)), true, "anything more")
end)

T.test("no price, not worth it", function()
    T.eq((Sell.Worth(nil, 229, 11, 100)), false, "nil")
    T.eq((Sell.Worth(0, 229, 11, 100)), false, "zero")
end)

T.test("Sell's settings default to 1 silver", function()
    T.eq(_G.ImmersedForeverDB.signet.sellMinGain, 100, "sellMinGain")
end)

T.test("a stack's gain counts, not one's (Small Furry Paw x6)", function()
    -- a vendor pays 92c each; it usually goes for 1s 40c: 41c better each, 2s for six
    local paw = { link = "item:5878", each = 92, ahEach = 140, count = 6, total = 6, verdict = "keep", keptBy = "kind" }
    T.ok(Sell.WorthHere(paw), "six are worth selling here")
    paw.total, paw.count = 1, 1
    T.eq(Sell.WorthHere(paw), false, "one alone is under 1 silver more")
end)

T.test("kept only by its kind still sells here; kept for a reason doesn't", function()
    local it = { link = "item:1", each = 100, ahEach = 1000, count = 1, total = 1, verdict = "keep", keptBy = "kind" }
    T.ok(Sell.WorthHere(it), "by its kind")
    it.keptBy = nil
    T.eq(Sell.WorthHere(it), false, "a quest's, a profession's or yours")
end)
