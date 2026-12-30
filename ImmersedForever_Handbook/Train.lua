-- Everything the open trainer would teach you now, in one go: a row at the
-- top of the Handbook's page beside their window. A asks, A again pays.
-- What you've hidden is left out, and learning a new profession (which
-- takes one of your two places) is always yours to pick in their window.
local IMF = ImmersedForever
local A = IMF.Handbook
local T = {}
A.Train = T
T.asked = nil     -- (what the first A asked about: anything else since, and it asks again)

-- { list = { indexes }, cost, skipped, key }, or nil with no trainer open
function T.Offer()
    local n = A.Call(GetNumTrainerServices)
    local at = A.Ways and A.Ways.At()
    if not (at and at.kind == "trainer" and IMF.Number(n) and BuyTrainerService) or IMF.InCombat() then return nil end
    local hidden, names = A.Char().hidden, {}
    for spell in pairs(hidden) do names[A.SpellName(spell)] = true end
    names["..."] = nil
    local step = A.Call(GetTrainerServiceStepIndex)
    local out, key = { list = {}, cost = 0, skipped = 0 }, {}
    for i = 1, n do
        local name, state = A.Call(GetTrainerServiceInfo, i)
        if A.Words(name) and state == "available" and i ~= step then
            local cost, profession = A.Call(GetTrainerServiceCost, i)
            local tip = C_TooltipInfo and A.Call(C_TooltipInfo.GetTrainerService, i)
            local spell = type(tip) == "table" and IMF.Number(tip.id) and tip.id or nil
            local skip
            if spell then skip = hidden[spell] else skip = names[name] end
            if skip then out.skipped = out.skipped + 1
            elseif IMF.Number(cost) and profession ~= true and profession ~= 1 then
                out.list[#out.list + 1], out.cost = i, out.cost + cost
                key[#key + 1] = i .. ":" .. (spell or name) .. ":" .. cost
            end
        end
    end
    out.key = table.concat(key, ",")
    return out
end

-- The row, on the page that trainer's window goes with
function T.Row(page, view)
    local at = A.Ways and A.Ways.At()
    if not (at and at.kind == "trainer" and at.page == page and (at.view or view) == view) then return nil end
    local offer = T.Offer()
    if not offer or #offer.list == 0 then return nil end
    local purse = A.Call(GetMoney) or 0
    return { kind = "row", key = "train", train = true, icon = A.ICON,
        title = #offer.list == 1 and "Learn the one thing they teach you now" or ("Learn all %d they teach you now"):format(#offer.list),
        sub = offer.skipped > 0 and ("leaves out %d you've hidden"):format(offer.skipped) or "from the trainer you're at",
        right = IMF.Money(offer.cost), color = offer.cost > purse and A.Pages.ORANGE or A.Pages.GREEN }
end

-- A on it: the words to say
function T.Press()
    local offer = T.Offer()
    if not offer or #offer.list == 0 then T.asked = nil return "Nothing to learn here right now." end
    local purse = A.Call(GetMoney) or 0
    if offer.cost > purse then
        T.asked = nil
        return ("That's %s more than you have."):format(IMF.Money(offer.cost - purse))
    end
    if T.asked ~= offer.key then
        T.asked = offer.key
        return ("%s again to pay %s for %d."):format(IMF.Glyphs.Markup("PAD1", 13), IMF.Money(offer.cost), #offer.list)
    end
    T.asked = nil
    -- (from the last: what's learned can leave the list at once)
    for k = #offer.list, 1, -1 do A.Call(BuyTrainerService, offer.list[k]) end
    return ("Learning %d for %s."):format(#offer.list, IMF.Money(offer.cost))
end

local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "TRAINER_UPDATE")
local soon = false
ev:SetScript("OnEvent", function()
    if soon or not A.IsOpen() then return end
    soon = true
    C_Timer.After(0.3, function()
        soon = false
        A.Redraw()
    end)
end)
