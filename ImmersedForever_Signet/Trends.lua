-- What an item is doing on the market, for Sell and Crafting: is it selling,
-- only listed, or not trading at all, with a tag to say so and the reason in
-- words. A good price nobody pays is no recommendation, so both put what
-- sells first.
-- It rests on what sold between full scans (IMF.Prices.Sold: worked out, the
-- game doesn't tell), the price from day to day (IMF.Prices.Trend) and your
-- own sales (History.lua).
--   Trends.Of(id, price) -> { rank, tag, color, sign, why }
--       rank  3 selling, 2 for sale (or not known yet), 1 not trading
--       sign  which of IMF.TAGS goes with the tag (the panel draws both as a
--             coloured capsule, like Top pick)
--       price what it's priced at here: selling for far less than that
--             doesn't count as selling at it
--   Trends.Hint() -> while there's nothing to go by yet, how to get it
-- The tags:
--   Trending    selling, and its price is up 15% or more on last week's
--   Sells fast  in a day, at least half of what's for sale goes
--   Falling     its price is down 15% or more
--   Selling     seen selling this week, or you sold one in the last two
--   Slow        yours keep coming back
--   Quiet       nobody has listed it for days
local IMF = ImmersedForever
local SG = IMF.Signet
local T = {}
SG.Trends = T

local DAY = 86400
local OWN = 14 * DAY         -- your own sale counts this long
local SCAN = 3 * DAY         -- a scan older than this says nothing of today
local GAP = 2 * DAY          -- not seen this long before the scan: not trading
local MOVE = 0.15
local AT_PRICE = 0.7         -- sold under this much of the price: not at it
local FAST = 0.5             -- of what's for sale, in a day
local FAST_MIN = 3           -- (one gone of one listed isn't a pace)
local WATCH_MIN = 6 * 3600   -- a pace from less watching than this: spread over it
local KEEP = 60              -- seconds an answer is kept

local ORANGE = { 1, 0.65, 0.2 }
local GREEN = { 0.4, 1, 0.5 }
local PALE = { 0.7, 0.95, 0.75 }
local RED = { 1, 0.45, 0.4 }
local LILAC = { 0.8, 0.65, 0.95 }
local BLUE = { 0.5, 0.7, 1 }

local SIGNS = { Trending = 1, ["Sells fast"] = 2, Falling = 3, Selling = 4, Slow = 5, Quiet = 6 }

local kept, keptAt, keptScan = {}, 0, nil
function T.Dirty() kept = {} end

local function Days(sec)
    local n = math.max(1, math.floor(sec / DAY + 0.5))
    return n .. (n == 1 and " day" or " days")
end

local function Work(id, price)
    local sold, at, watched = IMF.Prices.Sold(id, 7)
    -- (the ones you took down yourself look bought from one scan to the next)
    if sold > 0 and SG.History then sold = math.max(0, sold - SG.History.Cancelled(id, 7 * DAY)) end
    local listed, scan = IMF.Prices.Listed(id)
    if scan and time() - scan > SCAN then listed, scan = nil, nil end
    local own = SG.History and SG.History.Stats(id)
    local mine = own and own.soldAt and time() - own.soldAt <= OWN
    local cheap = sold > 0 and IMF.Number(price) and at < price * AT_PRICE
    if (sold > 0 and not cheap) or mine then
        local t = { rank = 3, tag = "Selling", color = PALE }
        local move = IMF.Prices.Trend(id)
        local pace = sold * DAY / math.max(watched, WATCH_MIN)
        if move and move >= 1 + MOVE then t.tag, t.color = "Trending", ORANGE
        elseif not cheap and sold >= FAST_MIN and pace >= (listed or math.huge) * FAST then t.tag, t.color = "Sells fast", GREEN
        elseif move and move <= 1 - MOVE then t.tag, t.color = "Falling", RED end
        if sold > 0 and not cheap then
            t.why = ("About %d sold in the %s Signet watched, at %s"):format(sold,
                SG.History.Took(watched):gsub("^about ", ""), SG.Money(at))
        else
            t.why = time() - own.soldAt < DAY and "You sold it today" or ("You sold it %s ago"):format(Days(time() - own.soldAt))
        end
        if move and math.abs(move - 1) >= MOVE then
            t.why = ("%s, price %s %d%%"):format(t.why, move > 1 and "up" or "down", math.floor(math.abs(move - 1) * 100 + 0.5))
        end
        return t
    end
    if cheap then
        return { rank = 2, tag = "Falling", color = RED, why = ("It sells, but for about %s"):format(SG.Money(at)) }
    end
    local _, seen = IMF.Prices.Get(id)
    if listed == 0 and (not seen or scan - seen > GAP) then
        return { rank = 1, tag = "Quiet", color = BLUE,
            why = seen and ("Nobody has listed it for %s"):format(Days(time() - seen)) or "Nobody lists it" }
    end
    local t = { rank = 2 }
    if own and own.back >= 2 and own.sold == 0 then
        t.tag, t.color, t.why = "Slow", LILAC, ("Yours came back unsold %d times"):format(own.back)
    elseif listed and listed > 0 and watched > 0 then
        t.why = ("%d for sale, none seen selling this week"):format(listed)
    end
    return t
end

function T.Of(id, price)
    if not id then return { rank = 2 } end
    local _, scan = IMF.Prices.Count()
    if scan ~= keptScan or GetTime() - keptAt > KEEP then kept, keptAt, keptScan = {}, GetTime(), scan end
    local k = id .. ":" .. (IMF.Number(price) and math.floor(price) or "")
    if not kept[k] then
        kept[k] = Work(id, price)
        kept[k].sign = SIGNS[kept[k].tag or ""]
    end
    return kept[k]
end

function T.Hint()
    local _, _, watched = IMF.Prices.Sold(0, 7)
    if watched == 0 then return "a second scan shows what sells" end
end

-- (the old first choices of order, "most profit" and "soonest paid off",
-- give way to "what's selling" once; picked again, they stay)
IMF.RegisterDefaults({ signet = { sellingFirst = false } })
IMF.OnLogin(function()
    local s = IMF.DB("signet")
    if s.sellingFirst then return end
    s.sellingFirst = true
    if s.craftSort == "profit" then s.craftSort = "selling" end
    if s.recipeSort == "soon" then s.recipeSort = "selling" end
end)
