-- Satchel: at a merchant, repair (from the guild bank when it pays) and sell
-- the junk, then say what it came to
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

-- Poor-quality items worth something: { {bag, slot, value} }, total value
local function Junk()
    local list, total = {}, 0
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.quality == 0 and not info.hasNoValue and not info.isLocked and info.hyperlink then
                local it = S.ItemInfo(info.hyperlink)
                local value = (it and IMF.Number(it.sell) and it.sell or 0) * (info.stackCount or 1)
                if value > 0 then
                    list[#list + 1] = { bag = bag, slot = slot, value = value }
                    total = total + value
                end
            end
        end
    end
    return list, total
end
M.Junk = Junk

local selling
local function SellSlowly(list)
    -- (the game's own button isn't there: a few items a moment, as the
    -- server takes them)
    selling = list
    local i = 0
    local function Step()
        if not selling or not (MerchantFrame and MerchantFrame:IsShown()) then selling = nil return end
        for _ = 1, 10 do
            i = i + 1
            local it = selling[i]
            if not it then selling = nil return end
            pcall(C_Container.UseContainerItem, it.bag, it.slot)
        end
        C_Timer.After(0.2, Step)
    end
    Step()
end

local function SellJunk()
    local list, total = Junk()
    if #list == 0 then return end
    local mf = C_MerchantFrame
    local enabled = true
    if mf and mf.IsSellAllJunkEnabled then
        local ok, v = pcall(mf.IsSellAllJunkEnabled)
        enabled = not ok or v ~= false
    end
    if mf and mf.SellAllJunkItems and enabled and pcall(mf.SellAllJunkItems) then
        -- done by the game
    else
        SellSlowly(list)
    end
    Say(("Sold %d junk item%s for %s."):format(#list, #list == 1 and "" or "s", S.Money(total)))
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("MERCHANT_SHOW")
ev:RegisterEvent("MERCHANT_CLOSED")
ev:SetScript("OnEvent", function(_, event)
    if event == "MERCHANT_CLOSED" then selling = nil return end
    local s = IMF.DB("satchel")
    if not s.enabled then return end
    if s.repair then pcall(Repair) end
    if s.sellJunk then pcall(SellJunk) end
end)

function M.Apply() end
