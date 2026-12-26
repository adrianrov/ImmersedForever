-- Signet's action bar (its order, its pairs) and the scan button's words
local T = ...
local IMF = T.IMF
local SG = IMF.Signet
local P = SG.Panel

local function Line(hints)
    local out = {}
    for _, e in ipairs(P.BarEntries(hints)) do
        out[#out + 1] = e[1].action .. (e[2] and ("+" .. e[2].action) or "")
    end
    return table.concat(out, " ")
end

T.test("face buttons, then triggers, then sticks, View, and the D-pad last", function()
    local H = P.Hint
    T.eq(Line({ H({ "PADDLEFT" }, "Amount", "left"), H({ "PADDRIGHT" }, "Amount", "right"), H({ "PADRSTICK" }, "Search", "R3"),
        H({ "PADBACK" }, "Tooltip", "BACK"), H({ "PADLTRIGGER" }, "Kind", "groupPrev"), H({ "PAD4" }, "Budget", "Y"),
        H({ "PADRTRIGGER" }, "Kind", "groupNext"), H({ "PADLSTICK" }, "Filters", "L3"), H({ "PAD3" }, "Sort", "X"),
        H({ "PAD1" }, "Buy...", "A"), H({ "PAD2" }, "Back", "B") }),
        "A B X Y groupPrev+groupNext L3 R3 BACK left+right", "the order")
end)

T.test("one side alone is a button of its own; an unknown key goes last", function()
    local H = P.Hint
    T.eq(Line({ H({}, "Other", "other"), H({ "PADDRIGHT" }, "Open", "right"), H({ "PAD1" }, "Search", "A") }), "A right other")
    T.eq(#P.BarEntries({}), 0, "none")
end)

T.test("every tab's bar: all its actions, each once", function()
    for _, tab in ipairs(P.Pages()) do
        local hints = tab.Legend and tab.Legend()
        if type(hints) == "table" then
            local n = 0
            for _, e in ipairs(P.BarEntries(hints)) do n = n + #e end
            T.eq(n, #hints, tab.name)
        end
    end
end)

T.test("the scan button says when it can go again, the line beside it how old the last one is", function()
    local M, s = SG.Market, IMF.DB("signet")
    local wait, full, last, count = M.FullScanWait, M.full, s.lastFullScan, IMF.Prices.Count
    IMF.Prices.Count = function() return 0, nil end
    M.full, s.lastFullScan = nil, T.W.now - 60
    M.FullScanWait = function() return 14 * 60 - 5 end
    local label, age = P.ScanWords()
    T.eq(label, "Scan again in 14 min")
    T.eq(age, "Last scan 1 min ago")
    M.FullScanWait = function() return 0 end
    T.eq((P.ScanWords()), "Scan auction house")
    M.full = { state = "reading", done = 45, total = 100 }
    label, age = P.ScanWords()
    T.eq(label .. "|" .. age, "Reading prices 45%|")
    M.FullScanWait, M.full, s.lastFullScan, IMF.Prices.Count = wait, full, last, count
end)
