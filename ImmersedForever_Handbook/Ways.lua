-- The ways in. While the game's professions window or its spellbook is open:
-- a Handbook button in its title bar with L3 on it, a tab at the foot of its
-- right side, and in the professions window R1 past its last tab. The Handbook then stands in for that window,
-- in its place, and B gives it back. At a trainer, L3 opens it beside the
-- trainer's window. From anywhere: the quick menu's Handbook row, the key
-- binding "Open the Handbook", and /imf handbook. L3 acts as it's let go,
-- so L3 + R3 is still the quick menu. The game's own code gives L3 nothing
-- to do in these windows.
--   The game's windows are looked at and hooked, never written to: our tab
-- isn't their child (their pad cursor would walk onto it), and standing in
-- for one only makes it see-through until ours closes. The idea of a tab
-- there, and of R1 past the last one, is What's Training?'s.
local IMF = ImmersedForever
local A = IMF.Handbook
local M = IMF.Module("HandbookWays")
A.Ways = M

local function S() return IMF.DB("handbook") end

-- The game's windows that are open, the last one opened first:
-- { kind, page, line, frame, beside }
local spots = {}
local function Remove(kind)
    for i = #spots, 1, -1 do if spots[i].kind == kind then return table.remove(spots, i) end end
end
local function Add(spot)
    Remove(spot.kind)
    table.insert(spots, 1, spot)
end
function M.At() return spots[1] end

local function Shown(f)
    if type(f) ~= "table" or not f.IsVisible then return false end
    return f:IsVisible() == true
end

-- (a frame's measure, or what to take for it)
local function Of(f, method, default)
    local v = A.Call(f[method], f)
    return IMF.Number(v) and v or default
end

---------------------------------------------------------------------------
-- The tab on the game's window
---------------------------------------------------------------------------
local TABS = {}          -- (kind -> our tab)
local function OnScreen(book)
    -- (our tab hangs off the window's right side: is there room for it?)
    local right = Of(book, "GetRight", 0) * Of(book, "GetEffectiveScale", 1)
    local screen = Of(UIParent, "GetWidth", 0) * Of(UIParent, "GetEffectiveScale", 1)
    return right + IMF.SIDE_TAB_WIDTH * Of(book, "GetEffectiveScale", 1) <= screen + 1
end
local function PlaceTab(spot)
    local t, book = TABS[spot.kind], spot.frame
    if not t then
        t = IMF.SideTab("ImmersedForeverHandbookDoor" .. spot.kind, UIParent)
        t.key = IMF.Text(t, IMF.FONT_PLAIN, 14)
        t.key:SetPoint("TOPRIGHT", 2, 4)
        t:SetScript("OnClick", function() M.OpenAt() end)
        t:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Handbook", 1, 1, 1)
            GameTooltip:AddLine("What to train and learn, and what to make next.", nil, nil, nil, true)
            GameTooltip:Show()
        end)
        t:SetScript("OnLeave", function() GameTooltip:Hide() end)
        TABS[spot.kind] = t
    end
    local r, g, b = IMF.Color(IMF.DB("menu").accent, "gold")
    t:Set(A.ICON, false, r, g, b)
    -- (over the whole window: the spellbook's own pieces sit up to 5,500
    -- levels above it, and hid the tab when it had to go inside)
    t:SetFrameStrata("HIGH")
    t:SetFrameLevel(40)
    t:SetScale(Of(book, "GetEffectiveScale", 1) / Of(UIParent, "GetEffectiveScale", 1))
    t:ClearAllPoints()
    -- (What's Training? has its tab in this corner unless it's been moved,
    -- drawn over everything and shown a moment after the window: ours over it)
    local other = spot.kind == "professions" and _G.WT_ProfessionTabPosition ~= "top" and _G.WT_ProfessionTabPosition ~= "bottom"
        and _G.WhatsTrainingCraftingTab
    if Shown(other) then t:SetPoint("BOTTOMLEFT", other, "TOPLEFT", 0, 2)
    elseif OnScreen(book) then t:SetPoint("BOTTOMLEFT", book, "BOTTOMRIGHT", 0, 10)
    else t:SetPoint("BOTTOMRIGHT", book, "BOTTOMRIGHT", -4, 40) end
    t.key:SetText(S().hint and IMF.OnController() and IMF.Glyphs.Markup("PADLSTICK", 14) or "")
    t:Show()
end
local function DrawTabs()
    for kind, t in pairs(TABS) do
        local open
        for _, spot in ipairs(spots) do if spot.kind == kind then open = true end end
        if not open or not A.On() or A.IsOpen() then t:Hide() end
    end
    if not A.On() or A.IsOpen() then return end
    for _, spot in ipairs(spots) do if not spot.beside then PlaceTab(spot) end end
end

---------------------------------------------------------------------------
-- Standing in for the game's window
---------------------------------------------------------------------------
local faded = {}
local function Fade(f)
    if type(f) == "table" and f.SetAlpha and pcall(f.SetAlpha, f, 0) then faded[#faded + 1] = f end
end
-- (as wide and tall as the window it stands in for, within reason: the
-- wide spellbook would leave the rows' words far apart)
local NARROW, BROAD, LOW, TALL = 560, 960, 480, 760
local function Clamp(v, a, b) return math.max(a, math.min(b, v or a)) end
-- Puts the Handbook's frame where the open window is; false when none is
function M.Dock(frame, w, h)
    M.Undock()
    local spot = M.At()
    local book = spot and spot.frame
    if type(book) ~= "table" or not book.GetWidth then return false end
    if spot.beside then
        local ui = Of(UIParent, "GetEffectiveScale", 1)
        local right = Of(book, "GetRight", 0) * Of(book, "GetEffectiveScale", 1) / ui
        local room = Of(UIParent, "GetWidth", 0) - right - IMF.SIDE_TAB_WIDTH - 12
        frame:SetSize(Clamp(room, NARROW, w), h)
        frame:SetPoint("TOPLEFT", book, "TOPRIGHT", 8, 0)
        return true
    end
    frame:SetScale(Of(book, "GetEffectiveScale", 1))
    frame:SetSize(Clamp(Of(book, "GetWidth", 0), NARROW, BROAD), Clamp(Of(book, "GetHeight", 0), LOW, TALL))
    frame:SetPoint("TOP", book, "TOP", 0, 0)
    A.dock = book
    Fade(book)
    -- (see-through still takes clicks: an empty frame over it takes them)
    if not M.cover then
        M.cover = CreateFrame("Frame", nil, frame)
        M.cover:EnableMouse(true)
    end
    M.cover:SetFrameLevel(math.max(0, Of(frame, "GetFrameLevel", 1) - 1))
    M.cover:ClearAllPoints()
    M.cover:SetAllPoints(book)
    M.cover:Show()
    -- (the game's own pad cursor stays on the button it was on, over us)
    local nav = _G.SmartNavigation
    Fade(type(nav) == "table" and rawget(nav, "Pointer") or nil)
    return true
end
function M.Undock()
    A.dock = nil
    if M.cover then M.cover:Hide() end
    for i = #faded, 1, -1 do
        pcall(faded[i].SetAlpha, faded[i], 1)
        faded[i] = nil
    end
end

---------------------------------------------------------------------------
-- L3
---------------------------------------------------------------------------
local opener = CreateFrame("Button", "ImmersedForeverHandbookOpen", UIParent)
opener:SetSize(1, 1)
opener:RegisterForClicks("AnyUp")

-- The button in words: the book, L3 and "Handbook". In the title bar of the
-- professions window and the spellbook, left of the bar's own buttons; over
-- a trainer's window, whose bar is too short for it.
local plate = CreateFrame("Button", "ImmersedForeverHandbookButton", UIParent)
M.plate = plate
plate:SetSize(120, 20)
plate:SetFrameStrata("HIGH")
plate:SetFrameLevel(50)
plate:SetClampedToScreen(true)
plate:RegisterForClicks("AnyUp")
plate:Hide()
plate.edge = plate:CreateTexture(nil, "BACKGROUND", nil, 0)
plate.edge:SetAllPoints()
plate.edge:SetTexture(IMF.WHITE)
plate.bg = plate:CreateTexture(nil, "BACKGROUND", nil, 1)
plate.bg:SetPoint("TOPLEFT", 1, -1)
plate.bg:SetPoint("BOTTOMRIGHT", -1, 1)
plate.bg:SetTexture(IMF.WHITE)
plate.bg:SetVertexColor(0.04, 0.035, 0.03, 1)
plate.icon = plate:CreateTexture(nil, "ARTWORK")
plate.icon:SetSize(16, 16)
plate.icon:SetPoint("LEFT", 3, 0)
plate.icon:SetTexture(A.ICON)
if plate.icon.SetTexCoord then plate.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
plate.text = IMF.Text(plate, IMF.FONT_PLAIN, 14)
plate.text:SetPoint("LEFT", 24, 0)

local BAR = { "CloseButton", "MaximizeMinimizeButton", "MaximizeMinimize" }   -- (what the title bar has of its own)
local function Hint(on)
    local spot = on and M.At()
    if not (spot and S().hint and Shown(spot.frame)) then plate:Hide() return end
    local book = spot.frame
    local r, g, b = IMF.Color(IMF.DB("menu").accent, "gold")
    plate.edge:SetVertexColor(r, g, b, 0.8)
    plate.text:SetText((IMF.OnController() and IMF.Glyphs.Markup("PADLSTICK", 14) .. " " or "") .. "Handbook")
    plate:SetWidth((plate.text:GetStringWidth() or 90) + 32)
    plate:SetScale(Of(book, "GetEffectiveScale", 1) / Of(UIParent, "GetEffectiveScale", 1))
    plate:ClearAllPoints()
    if spot.beside then plate:SetPoint("BOTTOMRIGHT", book, "TOPRIGHT", -4, 2)
    else
        local right = Of(book, "GetRight", 0)
        local x = right - 6
        for _, key in ipairs(BAR) do
            local f = rawget(book, key)
            if Shown(f) then x = math.min(x, Of(f, "GetLeft", x) - 2) end
        end
        plate:SetPoint("RIGHT", book, "TOPRIGHT", x - right, -11)
    end
    plate:Show()
end

local watch = CreateFrame("Frame")
watch:Hide()
function M.Apply()
    DrawTabs()
    watch:SetShown(M.At() ~= nil and A.On() and not A.IsOpen())
    local on = M.At() and A.On() and not A.IsOpen()
    Hint(on and not InCombatLockdown())
    if InCombatLockdown() then return end
    ClearOverrideBindings(opener)
    if on then SetOverrideBindingClick(opener, true, "PADLSTICK", opener:GetName()) end
    if not A.On() and A.IsOpen() then A.Close() end
end

function M.OpenAt()
    local spot = M.At()
    if not spot or (IMF.Quick and IMF.Quick.IsOpen()) then return end
    A.Open(spot.page, spot.line, spot.view)
end
opener:SetScript("OnClick", M.OpenAt)
plate:SetScript("OnClick", M.OpenAt)

-- (the windows are fitted to the screen, widened and joined by What's
-- Training?'s tab after they open: ours are put in place again as they are)
function M.Follow()
    if not M.At() then return end
    DrawTabs()
    Hint(A.On() and not A.IsOpen() and not InCombatLockdown())
end

---------------------------------------------------------------------------
-- R1 past the professions window's last tab. Its tabs are only looked at;
-- it opens as the button is let go, so the press isn't ours as well.
---------------------------------------------------------------------------
local was, armed = false, false
function M.PastLast(down)
    local spot = M.At()
    local tabs = spot and spot.kind == "professions" and rawget(spot.frame, "TabIndicators")
    local list = type(tabs) == "table" and tabs.visibleTabs
    local now = type(list) == "table" and #list > 0 and Shown(tabs) and tabs.currentIndex == #list
        and not Shown(_G.WhatsTrainingCraftingTab) or false
    if down and not was then armed = now and M.last == true
    elseif not down and was and armed then
        armed = false
        M.last, was = false, false
        M.OpenAt()
        return true
    end
    M.last, was = now, down
    return false
end
local since = 0
watch:SetScript("OnUpdate", function(_, elapsed)
    since = since + (elapsed or 0)
    if since > 0.25 then
        since = 0
        M.Follow()
    end
    M.PastLast(IsKeyDown and IsKeyDown("PADRSHOULDER") == true or false)
end)

---------------------------------------------------------------------------
-- The game's windows opening and closing
---------------------------------------------------------------------------
-- (the profession whose window is open)
local function OpenLine()
    local ui = C_TradeSkillUI
    local info = ui and A.Call(ui.GetBaseProfessionInfo)
    local line = type(info) == "table" and info.professionID
    return A.Ranks[line] and line or nil
end
local function Gone(frame)
    if A.dock and A.dock == frame then A.Close() end
end
function M.OnProfession(open)
    if open and S().professions then
        Add({ kind = "professions", page = "professions", line = OpenLine(), frame = _G.ProfessionsFrame })
    else Remove("professions") end
    if not open then Gone(_G.ProfessionsFrame) end
    M.Apply()
end
function M.OnSpellbook(open)
    local frame = _G.PlayerSpellsFrame
    if open and S().spellbook then Add({ kind = "spellbook", page = "class", frame = frame })
    else Remove("spellbook") end
    if not open then Gone(frame) end
    M.Apply()
end
function M.OnTrainer(open)
    Remove("trainer")
    if open then
        local page, line, view = A.Way.Visit()
        if page and S().trainers then
            Add({ kind = "trainer", page = page, line = line, view = page == "professions" and "recipes" or view,
                frame = _G.ClassTrainerFrame, beside = true })
        end
    end
    M.Apply()
end

local function Hook(frame, fn)
    if type(frame) ~= "table" or not frame.HookScript then return end
    -- (a moment later: after the game's own setup)
    frame:HookScript("OnShow", function() C_Timer.After(0, function() if Shown(frame) then fn(true) end end) end)
    frame:HookScript("OnHide", function() fn(false) end)
    if Shown(frame) then fn(true) end
end
-- (and by the game's own word for it, which What's Training? goes by: both
-- say the same thing, so either will do)
local function Told(event, frame, fn)
    if type(EventRegistry) ~= "table" or not EventRegistry.RegisterCallback then return end
    pcall(EventRegistry.RegisterCallback, EventRegistry, event, function()
        C_Timer.After(0, function() if Shown(frame()) and not A.dock then fn(true) end end)
    end, M)
end
Told("ProfessionsFrame.Show", function() return _G.ProfessionsFrame end, function(on) M.OnProfession(on) end)
Told("PlayerSpellsFrame.SpellBookFrame.Show", function()
    local f = _G.PlayerSpellsFrame
    return type(f) == "table" and f.SpellBookFrame
end, function(on) M.OnSpellbook(on) end)

local HOOKS = {
    Blizzard_Professions = function() Hook(_G.ProfessionsFrame, M.OnProfession) end,
    Blizzard_PlayerSpells = function()
        local f = _G.PlayerSpellsFrame
        Hook(type(f) == "table" and f.SpellBookFrame, M.OnSpellbook)
    end,
}
local function HookLoaded(name)
    local fn = HOOKS[name]
    if fn then
        HOOKS[name] = nil
        fn()
    end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "ADDON_LOADED", "TRADE_SKILL_SHOW", "TRADE_SKILL_DATA_SOURCE_CHANGED", "TRAINER_SHOW", "TRAINER_CLOSED",
    "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then HookLoaded(name)
    elseif event == "PLAYER_LOGIN" then
        for _, addon in ipairs({ "Blizzard_Professions", "Blizzard_PlayerSpells" }) do
            if C_AddOns and C_AddOns.IsAddOnLoaded(addon) == true then HookLoaded(addon) end
        end
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" then
        -- (another profession picked in the window that's already open)
        C_Timer.After(0.1, function() if Shown(_G.ProfessionsFrame) then M.OnProfession(true) end end)
    elseif event == "TRAINER_SHOW" then C_Timer.After(0.1, function() M.OnTrainer(true) end)
    elseif event == "TRAINER_CLOSED" then M.OnTrainer(false)
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- (just before the fight locks the buttons: L3 given back)
        ClearOverrideBindings(opener)
        plate:Hide()
    elseif event == "PLAYER_REGEN_ENABLED" then M.Apply() end
end)

IMF.QuickAction({ key = "handbook", order = 30, label = "Handbook", close = true,
    shown = function() return A.On() end,
    run = function() C_Timer.After(0, function() if M.At() then M.OpenAt() else A.Open() end end) end })

local PAGES = { now = "now", class = "class", spells = "class", professions = "professions", profession = "professions", prof = "professions" }
IMF.Command({ "handbook", "guide" }, function(rest)
    local word = type(rest) == "string" and rest:match("%a+")
    word = word and word:lower()
    if word == "recipes" then return A.Open("professions", nil, "recipes") end
    if word == "weapons" then return A.Open("class", nil, "weapons") end
    if word == "probe" then return A.Probe() end
    if word == "stop" then return A.Quest.Stop() end
    A.Toggle(word and PAGES[word])
end, "/imf handbook [now | class | weapons | professions | recipes | stop | probe] - the Handbook: what to train and make next (stop: takes its map pin off)")

-- What the game answered, for a bug report
function A.Probe(say)
    say = say or IMF.Print
    local cls = A.ClassSpells()
    say(("Handbook: level %d, side %s; %d spells ready, %d waiting, %d levels to come"):format(A.Level(), tostring(A.Side()),
        #cls.ready, #cls.waiting, #cls.later))
    for _, p in ipairs(A.Professions()) do
        local known, all = 0, 0
        for spell in pairs(A.Recipes[p.line] or {}) do
            all = all + 1
            if A.Knows(spell) then known = known + 1 end
        end
        local st = not A.GATHER[p.line] and A.Route.Next(p.line)
        local l = A.Route.Learnable(p.line)
        say(("Handbook: %s to learn: %d at a trainer, %d from merchants, %d soon, %d waiting, %d later, %d other"):format(p.name,
            #l.ready, #l.sold, #l.soon, #l.missing, #l.later, #l.other))
        say(("Handbook: %s (%d) %d / %d, %d of %d recipes known, next: %s"):format(p.name, p.line, p.rank, p.max, known, all,
            st and ("%s x%d to %d"):format(A.SpellName(st.spell), st.n, st.to) or "none"))
    end
    local t = A.Way.ClassTrainer()
    local map = C_Map or {}
    for _, name in ipairs({ "ProfessionsFrame", "PlayerSpellsFrame", "ClassTrainerFrame" }) do
        local f = _G[name]
        if type(f) == "table" and f.GetWidth and f:IsShown() then
            say(("Handbook: %s %.0f x %.0f, scale %.2f, right %.0f of %.0f"):format(name, f:GetWidth(), f:GetHeight(), f:GetEffectiveScale(),
                f:GetRight() or 0, UIParent:GetWidth() or 0))
        end
    end
    for kind, tab in pairs(TABS) do
        say(("Handbook: tab %s: %s at %.0f, %.0f, %s %d"):format(kind, tab:IsVisible() and "shown" or "hidden", Of(tab, "GetLeft", 0),
            Of(tab, "GetBottom", 0), tostring(tab:GetFrameStrata()), Of(tab, "GetFrameLevel", 0)))
    end
    say(("Handbook: title bar button %s at %.0f, %.0f; What's Training? tab %s"):format(M.plate:IsVisible() and "shown" or "hidden",
        Of(M.plate, "GetLeft", 0), Of(M.plate, "GetBottom", 0), Shown(_G.WhatsTrainingCraftingTab) and "shown" or "not there"))
    say(("Handbook: class trainer: %s; map pins: %s; Signet: %s; QuestieDB: %s"):format(t and A.Way.Text(t) or "none known",
        type(map.SetUserWaypoint) == "function" and "yes" or "no", IMF.Signet and "yes" or "no", IMF.Game.HasQuestie() and "yes" or "no"))
end
if IMF.ReportPart then IMF.ReportPart("Handbook", function(say) A.Probe(say) end) end

BINDING_HEADER_IMMERSEDFOREVER_HANDBOOK = "Immersed Forever: Handbook"
BINDING_NAME_IMMERSEDFOREVER_HANDBOOK_TOGGLE = "Open the Handbook"
