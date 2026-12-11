-- Signet's best mix: the most gain the budget buys, one item a slot
local T = ...
local BestMix = T.IMF.Signet.Upgrades.BestMix

local function Item(name, price, points) return { name = name, price = price, points = points } end
local function Names(picks)
    local out = {}
    for _, c in ipairs(picks) do out[#out + 1] = c.name end
    table.sort(out)
    return table.concat(out, ",")
end

T.test("no budget: the first of every slot", function()
    local groups = {
        [1] = { within = { Item("helm", 500, 10), Item("cap", 100, 5) } },
        [5] = { within = { Item("chest", 300, 8) } },
    }
    local picks, total = BestMix(groups, nil)
    T.eq(Names(picks), "chest,helm", "picks"); T.eq(total, 800, "total")
end)

T.test("a budget trades one big buy for two smaller ones", function()
    local groups = {
        [1] = { within = { Item("helm", 1000, 10), Item("cap", 400, 6) } },
        [5] = { within = { Item("chest", 600, 7) } },
    }
    local picks, total = BestMix(groups, 1000)
    T.eq(Names(picks), "cap,chest", "picks"); T.eq(total, 1000, "total")
end)

T.test("never over the budget, one item a slot", function()
    local groups = {
        [1] = { within = { Item("a", 700, 9), Item("b", 300, 4) } },
        [5] = { within = { Item("c", 700, 9), Item("d", 300, 4) } },
        [7] = { within = { Item("e", 200, 1) } },
    }
    local picks, total = BestMix(groups, 1000)
    T.ok(total <= 1000, "within the budget, got " .. total)
    local points = 0
    for _, c in ipairs(picks) do points = points + c.points end
    T.eq(points, 13, "points")   -- a + d (or c + b)
end)

T.test("nothing affordable: nothing picked", function()
    local picks, total = BestMix({ [1] = { within = { Item("helm", 5000, 10) } } }, 1000)
    T.eq(#picks, 0, "picks"); T.eq(total, 0, "total")
end)

T.test("empty slots are skipped", function()
    local picks = BestMix({ [1] = { within = {} }, [5] = { within = { Item("chest", 100, 3) } } }, 1000)
    T.eq(Names(picks), "chest", "picks")
end)
