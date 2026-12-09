-- Satchel: at a merchant, repair (from the guild bank when it pays) and sell
-- the junk, then say what it came to. The seller's pacing and checks follow
-- BetterBags' Seller and Improved Forever's Junk (both MIT); the code is ours.
local IMF = ImmersedForever
local S = IMF.Satchel
local M = IMF.Module("SatchelMerchant")
S.Merchant = M

local function Say(msg)
    if IMF.DB("satchel").report then IMF.Print(msg) end
end

local function Repair()
    if not (CanMerchantRepair and CanMerchantRepair()) then return end
    local ok, cost, can = pcall(GetRepairAllCost)
    if not ok or not can or not IMF.Number(cost) or cost <= 0 then return end
    local s = IMF.DB("satchel")
    if s.guildRepair and IsInGuild and IsInGuild() and CanGuildBankRepair and CanGuildBankRepair() then
        local okw, limit = pcall(GetGuildBankWithdrawMoney)
        local okm, funds = pcall(GetGuildBankMoney)
        if okw and okm and IMF.Number(limit) and IMF.Number(funds)
            and (limit == -1 or limit >= cost) and funds >= cost then
            if pcall(RepairAllItems, true) then
                Say("Repaired for " .. S.Money(cost) .. " from the guild bank.")
                return
            end
        end
    end
    if GetMoney() >= cost then
        if pcall(RepairAllItems) then Say("Repaired for " .. S.Money(cost) .. ".") end
    else
        Say("Not enough money to repair (" .. S.Money(cost) .. ").")
    end
end

---------------------------------------------------------------------------
-- Selling the junk (Junk.lua's verdict): never a quest's item, never one
-- worth more at the auction house, never from a bag you keep out of Sell
-- All Junk. The game's Sell All Junk for the greys when it would sell only
-- what Satchel calls junk; the rest one item at a time, at the server's
-- pace (your latency, at least 0.2 s), each checked before it goes, tried
-- again when the server is busy, stopped when the merchant won't buy.
-- Buyback-safe (on by default): at most 12 a visit, so all of it can be
-- bought back.
---------------------------------------------------------------------------
local BUYBACK = 12

-- A bag you keep out of Sell All Junk (its menu)
local function Excluded(bag)
    local ok, out = pcall(function()
        if bag == 0 then
            return C_Container.GetBackpackSellJunkDisabled and C_Container.GetBackpackSellJunkDisabled()
        end
        local flag = Enum and Enum.BagSlotFlags and Enum.BagSlotFlags.ExcludeJunkSell
        return flag and C_Container.GetBagSlotFlag and C_Container.GetBagSlotFlag(bag, flag)
    end)
    return ok and out and true or false
end

-- What Satchel would sell; and whether the game's Sell All Junk is safe to
-- use (every grey it would sell is junk to us too)
local function ToSell()
    local list, greysSafe = {}, true
    for _, e in ipairs(S.Junk.Bags()) do
        if e.quality == 0 and e.verdict ~= "junk" then greysSafe = false end
        if e.verdict == "junk" and e.value > 0 and not e.locked and not Excluded(e.bag) then list[#list + 1] = e end
    end
    return list, greysSafe
end
M.ToSell = ToSell

local run   -- { list, i, sold, worth, busy, sent }
local function Interval()
    local ok, _, _, home, world = pcall(GetNetStats)
    local ms = ok and math.max(tonumber(home) or 0, tonumber(world) or 0) or 0
    return math.max(0.2, ms / 1000)
end

local function Finish(why)
    if not run then return end
    local r = run
    run = nil
    local msg
    if r.sold > 0 then
        msg = ("Sold %d junk item%s for %s."):format(r.sold, r.sold == 1 and "" or "s", S.Money(r.worth))
    end
    if r.left and r.left > 0 then
        msg = (msg and (msg .. " ") or "") .. ("%d left for the next visit (buyback holds %d)."):format(r.left, BUYBACK)
    end
    if why then msg = (msg and (msg .. " ") or "") .. why end
    if msg then Say(msg) end
end

local function Step()
    if not run then return end
    if not (MerchantFrame and MerchantFrame:IsShown()) then return Finish() end
    -- (the last one sent: still there, unlocked, a while after: not sold)
    local e = run.list[run.i]
    if not e then return Finish() end
    local info = C_Container.GetContainerItemInfo(e.bag, e.slot)
    if run.sent then
        -- (locked: the sale still on its way; wait for it, a while)
        if info and info.hyperlink == e.link and info.isLocked and (run.wait or 0) < 10 then
            run.wait = (run.wait or 0) + 1
            C_Timer.After(Interval(), Step)
            return
        end
        run.sent, run.wait = false, 0
        if not info or info.hyperlink ~= e.link then
            run.sold, run.worth = run.sold + 1, run.worth + e.value
            run.i = run.i + 1
        elseif run.busy and run.busy > 0 then
            run.busy = run.busy - 1   -- (the server said busy: once more)
        else
            run.i = run.i + 1
        end
        C_Timer.After(Interval(), Step)
        return
    end
    -- (still what it was picked for, and still junk)
    local now = info and info.hyperlink == e.link and not info.isLocked and S.Junk.Judge(e.bag, e.slot)
    if now and now.verdict == "junk" then
        if run.triesFor ~= run.i then run.triesFor, run.busy = run.i, 3 end
        pcall(C_Container.UseContainerItem, e.bag, e.slot)
        run.sent = true
    else
        run.i = run.i + 1
    end
    C_Timer.After(Interval(), Step)
end

local function SellJunk()
    if run or IMF.InCombat() then return end
    local s = IMF.DB("satchel")
    local list, greysSafe = ToSell()
    if #list == 0 then return end
    local mf = C_MerchantFrame
    local greysByGame = 0
    local enabled = mf and mf.SellAllJunkItems and greysSafe
    if enabled and mf.IsSellAllJunkEnabled then
        local ok, v = pcall(mf.IsSellAllJunkEnabled)
        enabled = not ok or v ~= false
    end
    local rest, worth = {}, 0
    if enabled and pcall(mf.SellAllJunkItems) then
        for _, e in ipairs(list) do
            if e.quality == 0 then greysByGame, worth = greysByGame + 1, worth + e.value
            else rest[#rest + 1] = e end
        end
    else
        rest = list
    end
    local left = 0
    if s.buybackSafe then
        local room = math.max(0, BUYBACK - greysByGame)
        while #rest > room do
            table.remove(rest)
            left = left + 1
        end
    end
    run = { list = rest, i = 1, sold = greysByGame, worth = worth, left = left }
    Step()
end
M.SellJunk = SellJunk

-- The server's answers while selling
local errors = CreateFrame("Frame")
errors:RegisterEvent("UI_ERROR_MESSAGE")
errors:SetScript("OnEvent", function(_, _, _, msg)
    if not run or type(msg) ~= "string" or IMF.Secret(msg) then return end
    if msg == _G.ERR_OBJECT_IS_BUSY then
        -- (tried again: the next check sees it still there)
        return
    end
    if msg == _G.ERR_VENDOR_DOESNT_BUY or msg == _G.ERR_VENDOR_HATES_YOU or msg == _G.ERR_VENDOR_TOO_FAR then
        Finish("The merchant stopped buying.")
    elseif msg == _G.ERR_VENDOR_NOT_INTERESTED and run.list[run.i] then
        run.busy = 0
    end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("MERCHANT_SHOW")
ev:RegisterEvent("MERCHANT_CLOSED")
ev:SetScript("OnEvent", function(_, event)
    if event == "MERCHANT_CLOSED" then Finish() return end
    local s = IMF.DB("satchel")
    if not s.enabled then return end
    if s.repair then pcall(Repair) end
    if s.sellJunk then
        local ok, err = pcall(SellJunk)
        if not ok then IMF.Print("Satchel: selling stopped: " .. tostring(err)) end
    end
end)

function M.Apply() end
