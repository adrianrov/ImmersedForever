-- The loot and roll card: the game's loot window and its group loot rolls as
-- one pad card beside the sidebar, in its look (a dark band, a gold rule).
-- * The loot window: what's in it, one row each. D-pad picks, A takes the
--   pick, X takes everything, Y leaves the rest (closes it), B closes.
-- * Group rolls: each item up for a roll, with its time left. D-pad picks,
--   A Need, X Greed, Y Pass; B gives the rolls back to the game's own frames
--   (until the next roll, or "Roll on loot" in the quick menu).
-- Something that binds when picked up asks for the same button again first.
-- With Satchel on, each item shows Satchel's upgrade arrow and its worth
-- (the auction price where Satchel knows one, else what a vendor pays).
-- The pad's buttons are lent to the card only out of a fight (the game won't
-- let an addon take them in one): then the card stays, the game's own loot
-- window and roll frames come back, and the key bindings under Options >
-- Key Bindings > AddOns (Need / take, Greed / take all, Pass / leave) work.
local IMF = ImmersedForever
local Secret = IMF.Secret

local LC = IMF.Module("LootCard")

IMF.RegisterDefaults({
    loot = {
        enabled = true, window = true, rolls = true, hideGame = true, satchel = true, rows = 6,
        -- (where: dock beside the sidebar; moved in Edit layout, at x, y)
        dock = true, x = -400, y = -200, scale = 1.0,
    },
})

local GOLD, GREY, GREEN, RED = { 1, 0.82, 0 }, { 0.7, 0.7, 0.7 }, { 0.3, 0.9, 0.3 }, { 1, 0.35, 0.25 }
local W, ROW_H, PAD, HEAD, FOOT = 330, 34, 10, 30, 26
local NEED, GREED, PASS = 1, 2, 0
local MONEY_SLOT = 2   -- (GetLootSlotType: LOOT_SLOT_MONEY)

local function Words(v) return type(v) == "string" and not Secret(v) and v ~= "" and v or nil end
local function Num(v) return type(v) == "number" and not Secret(v) and v or nil end
local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local r = { pcall(fn, ...) }
    if not r[1] then return nil end
    return unpack(r, 2)
end
local function Glyph(key, size) return IMF.Glyphs and IMF.Glyphs.Markup(key, size or 16) or key end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------
LC.row = 1
LC.lootOpen = false
LC.rolls = {}          -- { id, ends, total, done } in the order they came
LC.dismissed = false   -- (B on the rolls: the game's frames until a new one)
LC.armed = nil         -- { kind = "slot"/"roll", id, how } waiting for its second press
local confirm = {}     -- (a bind confirmation we asked for: "slot:3" / "roll:12:1" -> true)

-- Satchel's word on an item: an upgrade? and its worth (copper, for all of
-- them). Kept per item while the card is up (asked again for a new loot or roll).
local said = {}
function LC.Forget() wipe(said) end
function LC.Satchel(link, count)
    local S = IMF.Satchel
    if not (link and S and IMF.DB("loot").satchel) then return nil end
    if S.On and not S.On() then return nil end
    local key = link .. "#" .. tostring(count)
    if said[key] then return said[key] end
    local up = S.Upgrades and S.Upgrades.IsUpgrade and Call(S.Upgrades.IsUpgrade, nil, nil, link) == true
    count = count or 1
    local each, ah = nil, false
    if S.Junk and S.Junk.AuctionEach then
        each = Num(Call(S.Junk.AuctionEach, link))
        ah = each ~= nil and each > 0
    end
    if not ah then
        local info = IMF.ItemInfo(link)
        each = info and Num(info.sell)
    end
    local value = each and each > 0 and each * count or nil
    local out = { upgrade = up, value = value, ah = ah }
    -- (an upgrade can't be judged in a fight, or while the item loads: asked again)
    if up or not IMF.InCombat() then said[key] = out end
    return out
end

-- What's in the loot window: { slot, link, name, icon, count, quality, money, locked }
function LC.LootItems()
    local out = {}
    if not LC.lootOpen then return out end
    for i = 1, Num(Call(GetNumLootItems)) or 0 do
        local icon, name, count, _, quality, locked = Call(GetLootSlotInfo, i)
        name = Words(name)
        local has = Call(LootSlotHasItem, i)
        if name and has ~= false then
            local money = Num(Call(GetLootSlotType, i)) == MONEY_SLOT
            out[#out + 1] = { kind = "slot", id = i, slot = i, link = Words(Call(GetLootSlotLink, i)),
                name = name, icon = icon, count = Num(count) or 1, quality = Num(quality) or 1,
                money = money, locked = locked == true }
        end
    end
    return out
end

-- The rolls still open: { id, link, name, icon, count, quality, bop, canNeed, canGreed, left, total }
function LC.RollItems()
    local out = {}
    local now = GetTime()
    for _, r in ipairs(LC.rolls) do
        if not r.done then
            local icon, name, count, quality, bop, canNeed, canGreed = Call(GetLootRollItemInfo, r.id)
            name = Words(name)
            if name then
                local ms = Num(Call(GetLootRollTimeLeft, r.id))
                local left = ms and ms / 1000 or math.max(0, r.ends - now)
                out[#out + 1] = { kind = "roll", id = r.id, link = Words(Call(GetLootRollItemLink, r.id)),
                    name = name, icon = icon, count = Num(count) or 1, quality = Num(quality) or 1,
                    bop = bop == true, canNeed = canNeed ~= false, canGreed = canGreed ~= false,
                    left = left, total = r.total }
            end
        end
    end
    return out
end

-- What the card is showing: "loot" (the loot window first), "roll" or nil
function LC.Mode()
    local s = IMF.DB("loot")
    if not s.enabled then return nil end
    if s.window and LC.lootOpen and #LC.LootItems() > 0 then return "loot" end
    if s.rolls and not LC.dismissed and #LC.RollItems() > 0 then return "roll" end
    return nil
end

function LC.Items()
    local mode = LC.Mode()
    if mode == "loot" then return LC.LootItems(), mode end
    if mode == "roll" then return LC.RollItems(), mode end
    return {}, nil
end

---------------------------------------------------------------------------
-- Acting
---------------------------------------------------------------------------
local function Sound(kit, fallback)
    if PlaySound then pcall(PlaySound, SOUNDKIT and SOUNDKIT[kit] or fallback) end
end

function LC.Take(slot)
    confirm["slot:" .. slot] = true
    Call(LootSlot, slot)
end

function LC.TakeAll()
    for _, it in ipairs(LC.LootItems()) do
        if not it.locked then LC.Take(it.slot) end
    end
end

function LC.Leave()
    Call(CloseLoot)
end

-- how: NEED, GREED or PASS. Something that binds asks again first.
function LC.Roll(it, how)
    if not it then return end
    if how == NEED and not it.canNeed then return end
    if how == GREED and not it.canGreed then return end
    local a = LC.armed
    if how ~= PASS and it.bop and not (a and a.kind == "roll" and a.id == it.id and a.how == how) then
        LC.armed = { kind = "roll", id = it.id, how = how }
        Sound("IG_MAINMENU_OPTION_CHECKBOX_ON", 856)
        return
    end
    LC.armed = nil
    confirm["roll:" .. it.id .. ":" .. how] = true
    Call(RollOnLoot, it.id, how)
    for _, r in ipairs(LC.rolls) do
        if r.id == it.id then r.done = true end
    end
end

-- A take that binds: the game asked; a second A confirms it
function LC.ConfirmSlot(slot)
    Call(ConfirmLootSlot, slot)
    if StaticPopup_Hide then pcall(StaticPopup_Hide, "LOOT_BIND") end
    LC.armed = nil
end

function LC.Press(name)
    local items, mode = LC.Items()
    if not mode then return end
    LC.row = math.max(1, math.min(LC.row, #items))
    local it = items[LC.row]
    if name == "UP" or name == "DOWN" then
        if name == "UP" then LC.row = LC.row <= 1 and #items or LC.row - 1
        else LC.row = LC.row >= #items and 1 or LC.row + 1 end
        LC.armed = nil
    elseif mode == "loot" then
        local a = LC.armed
        if name == "A" and it then
            if a and a.kind == "slot" and a.id == it.slot then LC.ConfirmSlot(it.slot)
            else LC.armed = nil LC.Take(it.slot) end
        elseif name == "X" then
            LC.armed = nil
            LC.TakeAll()
        elseif name == "Y" or name == "B" then
            LC.armed = nil
            LC.Leave()
        end
    else
        if name == "A" then LC.Roll(it, NEED)
        elseif name == "X" then LC.Roll(it, GREED)
        elseif name == "Y" then LC.Roll(it, PASS)
        elseif name == "B" then
            LC.dismissed = true
            LC.armed = nil
        end
    end
    LC.Refresh()
end

---------------------------------------------------------------------------
-- The card: a fixed anchor (what Edit layout moves) and the panel under it
---------------------------------------------------------------------------
local anchor = CreateFrame("Frame", "ImmersedForeverLootCard", UIParent)
anchor:SetSize(W, HEAD)
anchor:EnableMouse(false)
IMF.Movable(anchor, "loot", "Loot and rolls")
LC.anchor = anchor

local panel = CreateFrame("Frame", nil, anchor)
panel:SetWidth(W)
panel:SetFrameStrata("MEDIUM")
panel:EnableMouse(false)
panel:Hide()
LC.panel = panel

-- (the band: dark, fading to nothing at its left and right edges)
local function Band()
    local a = 0.6
    local mid = panel:CreateTexture(nil, "BACKGROUND")
    mid:SetTexture(IMF.WHITE)
    mid:SetVertexColor(0, 0, 0, a)
    mid:SetPoint("TOPLEFT", 30, 0)
    mid:SetPoint("BOTTOMRIGHT", -30, 0)
    for _, side in ipairs({ "LEFT", "RIGHT" }) do
        local t = panel:CreateTexture(nil, "BACKGROUND")
        t:SetTexture(IMF.WHITE)
        t:SetWidth(40)
        t:SetPoint("TOP" .. side, side == "LEFT" and -10 or 10, 0)
        t:SetPoint("BOTTOM" .. side, side == "LEFT" and -10 or 10, 0)
        local clear, dark = CreateColor and CreateColor(0, 0, 0, 0), CreateColor and CreateColor(0, 0, 0, a)
        local ok = clear and pcall(t.SetGradient, t, "HORIZONTAL", side == "LEFT" and clear or dark,
            side == "LEFT" and dark or clear)
        if not ok then t:SetVertexColor(0, 0, 0, a * 0.5) end
    end
end
Band()

local title = IMF.Text(panel, IMF.FONT, 18)
title:SetPoint("TOPLEFT", PAD, -6)
title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
local rule = panel:CreateTexture(nil, "ARTWORK")
rule:SetTexture(IMF.WHITE)
rule:SetHeight(1)
rule:SetPoint("TOPLEFT", PAD, -HEAD + 2)
rule:SetPoint("TOPRIGHT", -PAD, -HEAD + 2)
rule:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.7)
local legend = IMF.Text(panel, IMF.FONT_PLAIN, 13)
legend:SetPoint("BOTTOMLEFT", PAD, 6)
local more = IMF.Text(panel, IMF.FONT_PLAIN, 11)
more:SetPoint("BOTTOMRIGHT", -PAD, 8)
more:SetTextColor(GREY[1], GREY[2], GREY[3])

local rows = {}
local function Row(i)
    if rows[i] then return rows[i] end
    local r = CreateFrame("Frame", nil, panel)
    r:SetSize(W - 2 * PAD, ROW_H)
    r:SetPoint("TOPLEFT", PAD, -HEAD - (i - 1) * ROW_H)
    r.pick = r:CreateTexture(nil, "BACKGROUND", nil, 1)
    r.pick:SetAllPoints()
    r.pick:SetTexture(IMF.WHITE)
    r.edge = r:CreateTexture(nil, "ARTWORK")
    r.edge:SetTexture(IMF.WHITE)
    r.edge:SetSize(26, 26)
    r.edge:SetPoint("LEFT", 4, 0)
    r.icon = r:CreateTexture(nil, "ARTWORK", nil, 2)
    r.icon:SetSize(24, 24)
    r.icon:SetPoint("CENTER", r.edge, "CENTER")
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.arrow = r:CreateTexture(nil, "OVERLAY")
    if not pcall(r.arrow.SetAtlas, r.arrow, "bags-greenarrow") then r.arrow:SetColorTexture(GREEN[1], GREEN[2], GREEN[3]) end
    r.arrow:SetSize(14, 14)
    r.arrow:SetPoint("TOPLEFT", r.edge, "TOPLEFT", -3, 3)
    r.name = IMF.Text(r, IMF.FONT_PLAIN, 14)
    r.name:SetPoint("TOPLEFT", r.edge, "TOPRIGHT", 8, 1)
    r.name:SetPoint("RIGHT", r, "RIGHT", -92, 0)
    r.name:SetJustifyH("LEFT")
    r.sub = IMF.Text(r, IMF.FONT_PLAIN, 11)
    r.sub:SetPoint("BOTTOMLEFT", r.edge, "BOTTOMRIGHT", 8, -1)
    r.sub:SetPoint("RIGHT", r, "RIGHT", -92, 0)
    r.sub:SetJustifyH("LEFT")
    r.value = IMF.Text(r, IMF.FONT_PLAIN, 12)
    r.value:SetPoint("RIGHT", -6, 0)
    -- (a roll's time left: a thin gold line along the row's foot)
    r.time = r:CreateTexture(nil, "ARTWORK")
    r.time:SetTexture(IMF.WHITE)
    r.time:SetHeight(2)
    r.time:SetPoint("BOTTOMLEFT", r.edge, "BOTTOMRIGHT", 8, -4)
    rows[i] = r
    return r
end

local function QualityColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if type(c) == "table" and Num(c.r) then return c.r, c.g, c.b end
    return 1, 1, 1
end

local function Clock(sec)
    sec = math.max(0, math.floor(sec + 0.5))
    if sec >= 60 then return ("%d:%02d"):format(sec / 60, sec % 60) end
    return sec .. " sec"
end

-- The words under an item's name
local function Sub(it, mode)
    local a = LC.armed
    if mode == "loot" and a and a.kind == "slot" and a.id == it.slot then
        return ("Binds when picked up: %s again to take it"):format(Glyph("PAD1", 12)), RED
    end
    if mode == "roll" then
        if a and a.kind == "roll" and a.id == it.id then
            local key = a.how == NEED and "PAD1" or "PAD3"
            return ("Binds when picked up: %s again to %s"):format(Glyph(key, 12), a.how == NEED and "Need" or "Greed"), RED
        end
        local words = Clock(it.left or 0)
        if not it.canNeed then words = words .. " \194\183 can't Need" end
        if it.bop then words = words .. " \194\183 binds when picked up" end
        return words, GREY
    end
    if it.money then return "Money", GREY end
    if it.locked then return "Not yours to take yet", GREY end
    return nil, GREY
end

local function Legend(mode, fight)
    if fight then return "In a fight: your key bindings, or the game's buttons" end
    if mode == "loot" then
        return ("%s Take   %s Take all   %s Leave"):format(Glyph("PAD1", 16), Glyph("PAD3", 16), Glyph("PAD4", 16))
    end
    return ("%s Need   %s Greed   %s Pass   %s Later"):format(Glyph("PAD1", 16), Glyph("PAD3", 16),
        Glyph("PAD4", 16), Glyph("PAD2", 16))
end

LC.shown = false
function LC.Render()
    local items, mode = LC.Items()
    local s = IMF.DB("loot")
    if not mode then
        LC.shown = false
        panel:Hide()
        return
    end
    LC.shown = true
    panel:Show()
    LC.row = math.max(1, math.min(LC.row, #items))
    local max = math.max(1, s.rows or 6)
    local first = math.max(1, math.min(LC.row - max + 1, #items - max + 1))
    if LC.row < first then first = LC.row end
    local shown = math.min(max, #items)
    title:SetText(mode == "loot" and "Loot" or (#items > 1 and ("Rolls (%d)"):format(#items) or "Roll"))
    local fight = IMF.InCombat()
    for i = 1, math.max(shown, #rows) do
        local r = i <= shown and Row(i) or rows[i]
        local it = i <= shown and items[first + i - 1]
        if r then
            r:SetShown(it and true or false)
            if it then
                local picked = first + i - 1 == LC.row
                local qr, qg, qb = QualityColor(it.quality)
                r.pick:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], picked and 0.22 or 0)
                r.edge:SetVertexColor(qr, qg, qb, 0.9)
                r.icon:SetTexture(it.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
                r.name:SetText(it.name .. ((it.count or 1) > 1 and (" x" .. it.count) or ""))
                r.name:SetTextColor(qr, qg, qb)
                local sub, c = Sub(it, mode)
                r.sub:SetText(sub or "")
                r.sub:SetTextColor(c[1], c[2], c[3])
                local sat = not it.money and LC.Satchel(it.link, it.count)
                r.arrow:SetShown(sat and sat.upgrade or false)
                if sat and sat.value then
                    r.value:SetText(IMF.Money(sat.value))
                    if sat.ah then r.value:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) else r.value:SetTextColor(1, 1, 1) end
                else
                    r.value:SetText("")
                end
                if mode == "roll" and it.total and it.total > 0 then
                    local f = math.max(0, math.min(1, (it.left or 0) / it.total))
                    r.time:SetWidth(math.max(1, (W - 2 * PAD - 130) * f))
                    r.time:SetVertexColor(f < 0.25 and RED[1] or GOLD[1], f < 0.25 and RED[2] or GOLD[2],
                        f < 0.25 and RED[3] or GOLD[3], 0.8)
                    r.time:Show()
                else
                    r.time:Hide()
                end
            end
        end
    end
    more:SetText(#items > shown and ("%d of %d"):format(LC.row, #items) or "")
    legend:SetText(Legend(mode, fight))
    panel:SetHeight(HEAD + shown * ROW_H + FOOT)
end

---------------------------------------------------------------------------
-- The pad's buttons (out of a fight only) and the game's own frames
---------------------------------------------------------------------------
local NAV = {
    PADDUP = "UP", PADDDOWN = "DOWN", PAD1 = "A", PAD2 = "B", PAD3 = "X", PAD4 = "Y",
}
local keyOwner = CreateFrame("Frame", "ImmersedForeverLootKeys", UIParent)
for key, name in pairs(NAV) do
    local b = CreateFrame("Button", "ImmersedForeverLootKey" .. key, keyOwner)
    b:SetScript("OnClick", function() LC.Press(name) end)
end
LC.bound = false
local function Keys(want)
    if want == LC.bound then return end
    if InCombatLockdown() then return end
    if want then
        for key in pairs(NAV) do SetOverrideBindingClick(keyOwner, true, key, "ImmersedForeverLootKey" .. key) end
    else
        ClearOverrideBindings(keyOwner)
    end
    LC.bound = want
end
LC.Keys = Keys

-- (hidden by fading, never by Hide: the game's loot window closes the loot
-- when it hides)
local faded = {}
local function Fade(frame, hide)
    if type(frame) ~= "table" or type(frame.SetAlpha) ~= "function" then return end
    if hide then
        if not faded[frame] then faded[frame] = true pcall(frame.SetAlpha, frame, 0) end
    elseif faded[frame] then
        faded[frame] = nil
        pcall(frame.SetAlpha, frame, 1)
    end
end
local function RollFrames(fn)
    fn(_G.GroupLootContainer)
    for i = 1, 4 do fn(_G["GroupLootFrame" .. i]) end
end
local function GameFrames(mode, ours)
    local s = IMF.DB("loot")
    local hide = ours and s.hideGame
    Fade(_G.LootFrame, hide and mode == "loot")
    local rollsHidden = hide and s.rolls and not LC.dismissed and #LC.RollItems() > 0
    RollFrames(function(f) Fade(f, rollsHidden) end)
end

-- Everything after a change: the card, the buttons, the game's frames
function LC.Refresh()
    LC.Render()
    local _, mode = LC.Items()
    local ours = mode ~= nil and not IMF.InCombat() and not IMF.unlocked
    Keys(ours)
    GameFrames(mode, ours)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local function AddRoll(id, ms)
    id = Num(id)
    if not id then return end
    for _, r in ipairs(LC.rolls) do if r.id == id then return end end
    local total = (Num(ms) or 60000) / 1000
    LC.rolls[#LC.rolls + 1] = { id = id, ends = GetTime() + total, total = total }
    LC.dismissed = false
end
local function DropRoll(id)
    for i = #LC.rolls, 1, -1 do
        if LC.rolls[i].id == id then table.remove(LC.rolls, i) end
    end
    if LC.armed and LC.armed.kind == "roll" and LC.armed.id == id then LC.armed = nil end
end

local guard = IMF.Guard("The loot card")
local ev = CreateFrame("Frame")
for _, e in ipairs({ "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_SLOT_CHANGED", "LOOT_CLOSED", "LOOT_BIND_CONFIRM",
    "START_LOOT_ROLL", "CANCEL_LOOT_ROLL", "CANCEL_ALL_LOOT_ROLLS", "CONFIRM_LOOT_ROLL",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GET_ITEM_INFO_RECEIVED" }) do
    ev:RegisterEvent(e)
end
function LC.OnEvent(event, a1, a2)
    if event == "LOOT_OPENED" then
        LC.lootOpen, LC.row, LC.armed = true, 1, nil
        wipe(confirm)
        LC.Forget()
        -- (auto loot: the items go by themselves; show what's left after)
        if a1 == true or a1 == 1 then C_Timer.After(0.3, function() guard(LC.Refresh) end) return end
    elseif event == "LOOT_CLOSED" then
        LC.lootOpen = false
        if LC.armed and LC.armed.kind == "slot" then LC.armed = nil end
    elseif event == "LOOT_SLOT_CLEARED" then
        if LC.armed and LC.armed.kind == "slot" and LC.armed.id == a1 then LC.armed = nil end
    elseif event == "LOOT_BIND_CONFIRM" then
        local slot = Num(a1)
        -- (a take of ours: A again confirms it, the row says so)
        if slot and confirm["slot:" .. slot] then
            confirm["slot:" .. slot] = nil
            LC.armed = { kind = "slot", id = slot }
            for i, it in ipairs(LC.LootItems()) do if it.slot == slot then LC.row = i end end
        end
    elseif event == "START_LOOT_ROLL" then
        AddRoll(a1, a2)
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if not LC.shown then return end
        LC.Forget()
    elseif event == "CANCEL_LOOT_ROLL" then
        DropRoll(Num(a1))
    elseif event == "CANCEL_ALL_LOOT_ROLLS" then
        wipe(LC.rolls)
        LC.armed = nil
    elseif event == "CONFIRM_LOOT_ROLL" then
        local id, how = Num(a1), Num(a2)
        -- (a roll of ours on something that binds: we already asked twice)
        if id and how and confirm["roll:" .. id .. ":" .. how] then
            confirm["roll:" .. id .. ":" .. how] = nil
            Call(ConfirmLootRoll, id, how)
            if StaticPopup_Hide then pcall(StaticPopup_Hide, "CONFIRM_LOOT_ROLL") end
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- (just before the fight locks the buttons: give them back now)
        Keys(false)
        GameFrames(nil, false)
        LC.Render()
        return
    end
    LC.Refresh()
end
ev:SetScript("OnEvent", function(_, event, ...) guard(LC.OnEvent, event, ...) end)

-- (each half second while rolls are up: their clocks; a roll whose time is
-- gone is dropped even if the game never said so)
local since = 0
local function Tick(elapsed)
    since = since + elapsed
    if since < 0.5 then return end
    since = 0
    local now = GetTime()
    local changed = false
    for i = #LC.rolls, 1, -1 do
        if now > LC.rolls[i].ends + 2 then
            table.remove(LC.rolls, i)
            changed = true
        end
    end
    if changed then LC.Refresh() elseif LC.shown and LC.Mode() == "roll" then LC.Render() end
end
anchor:SetScript("OnUpdate", function(_, elapsed) guard(Tick, elapsed) end)

---------------------------------------------------------------------------
-- The quick menu, the key bindings, the place
---------------------------------------------------------------------------
IMF.QuickAction({ key = "lootrolls", order = 58, label = "Roll on loot", close = true,
    shown = function() return IMF.DB("loot").enabled and LC.dismissed and #LC.RollItems() > 0 end,
    run = function() LC.dismissed = false LC.Refresh() end })

-- (Options > Key Bindings > AddOns: work in a fight too, where the pad isn't ours)
function LC.Binding(which)
    local _, mode = LC.Items()
    if not mode then
        if which == "A" and LC.dismissed and #LC.RollItems() > 0 then LC.dismissed = false LC.Refresh() end
        return
    end
    LC.Press(which)
end

BINDING_NAME_IMMERSEDFOREVER_LOOTA = "Loot card: Need / take"
BINDING_NAME_IMMERSEDFOREVER_LOOTX = "Loot card: Greed / take all"
BINDING_NAME_IMMERSEDFOREVER_LOOTY = "Loot card: Pass / leave"

-- The panel grows up from the anchor (or down, beside a sidebar growing down)
local function Grow(up)
    panel:ClearAllPoints()
    if up then panel:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT")
    else panel:SetPoint("TOPLEFT", anchor, "TOPLEFT") end
end

-- Docked: beside the sidebar's cards, level with its start, on the side away
-- from the screen's edge (clear of its widest card)
local function Dock()
    local sb = _G.ImmersedForeverSidebar
    local side = IMF.DB("sidebar")
    if type(sb) ~= "table" or not side.enabled then return false end
    local scale = math.max(0.3, math.min(3, IMF.DB("loot").scale or 1))
    local right = side.align ~= "left"
    local up = side.grow ~= "down"
    local v = up and "BOTTOM" or "TOP"
    local away = ((side.maxWidth or 360) + 60) * (side.scale or 1) / scale
    anchor:SetScale(scale)
    anchor:ClearAllPoints()
    if right then anchor:SetPoint(v .. "RIGHT", sb, v .. "RIGHT", -away, 0)
    else anchor:SetPoint(v .. "LEFT", sb, v .. "LEFT", away, 0) end
    Grow(up)
    return true
end

function LC.Apply()
    local s = IMF.DB("loot")
    if not (s.dock and Dock()) then
        IMF.Place(anchor, "loot")
        Grow(true)
    end
    anchor:SetShown(s.enabled and true or false)
    if not s.enabled then
        LC.shown = false
        panel:Hide()
        Keys(false)
        GameFrames(nil, false)
        return
    end
    LC.Refresh()
end
