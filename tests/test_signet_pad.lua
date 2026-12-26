-- Signet's one controller layout: the same button, the same meaning on
-- every tab (View the tooltip, the confirm window's own keys, whom
-- Upgrades shops for in its filters)
local T = ...
local SG = T.IMF.Signet
local P = SG.Panel

local function Show(on)
    rawset(P.frame, "IsShown", function() return on end)
    rawset(P.frame, "IsVisible", function() return on end)
end

T.test("View turns the tooltip on and off on every tab", function()
    Show(true)
    for _, tab in ipairs(P.Pages()) do
        P.Go(tab)
        local before = P.TipOn()
        local profile = _G.ImmersedForeverDB.signet.profile
        P.Click("BACK")
        T.eq(P.TipOn(), not before, P.Current().name .. ": the tooltip flips")
        T.eq(_G.ImmersedForeverDB.signet.profile, profile, P.Current().name .. ": whom it shops for stays")
        P.Click("BACK")
    end
    Show(false)
end)

T.test("the confirm window takes its own keys, and A and B still answer", function()
    Show(true)
    local got, ok, cancelled = {}, false, false
    P.Confirm({ name = "Test", ready = true, okText = "Post",
        keys = { left = function() got[#got + 1] = "left" end, groupNext = function() got[#got + 1] = "RT" end },
        onOK = function() ok = true end })
    P.Click("left")
    P.Click("groupNext")
    P.Click("up")
    T.eq(table.concat(got, ","), "left,RT", "its keys, nothing else")
    T.ok(P.Confirming(), "still open")
    P.Click("A")
    T.ok(ok, "A does it")
    P.Confirm({ name = "Test", ready = true, onCancel = function() cancelled = true end })
    P.Click("B")
    T.ok(cancelled and not P.Confirming(), "B backs out")
    Show(false)
end)

T.test("Upgrades: whom it shops for is the first filter", function()
    local f = SG.Upgrades and SG.Upgrades.Filters or nil
    if not f then
        for i = 1, P.TabCount() do
            P.SetTab(i)
            if P.Current().name == "Upgrades" then f = P.Current().Filters end
        end
    end
    T.ok(f, "Upgrades' filters")
    local list = f()
    T.eq(list[1].text, "Shopping for", "first")
end)

T.test("Sell: A is Post, X sets the price, L2 / R2 no longer the duration", function()
    local sell = SG.Sell
    T.ok(not sell.keys.groupPrev and not sell.keys.groupNext, "L2 / R2 left to the panel")
    local legend = sell.Legend()
    local byAction = {}
    for _, h in ipairs(legend) do byAction[h.action] = h.label end
    T.eq(byAction.A, "Post...", "A")
    T.eq(byAction.X, "Set price", "X")
    T.eq(byAction.hold, nil, "no hold")
end)
