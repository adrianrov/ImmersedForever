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
