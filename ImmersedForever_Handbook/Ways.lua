-- The ways in: the quick menu's Handbook row, L3 while the game's professions
-- window or a trainer's is open (straight to that profession, or your class),
-- the key binding "Open the Handbook", and /imf handbook. L3 acts as it's let
-- go, so L3 + R3 is still the quick menu. The game's own code gives L3
-- nothing to do in either window.
local IMF = ImmersedForever
local A = IMF.Handbook
local M = IMF.Module("HandbookWays")
A.Ways = M

local at = nil           -- { page, line } while one of those windows is open
local opener = CreateFrame("Button", "ImmersedForeverHandbookOpen", UIParent)
opener:SetSize(1, 1)
opener:RegisterForClicks("AnyUp")

local hint = CreateFrame("Frame", nil, UIParent)
hint:SetSize(120, 22)
hint:SetFrameStrata("HIGH")
hint:Hide()
hint.bg = hint:CreateTexture(nil, "BACKGROUND")
hint.bg:SetAllPoints()
hint.bg:SetTexture(IMF.WHITE)
hint.bg:SetVertexColor(0.04, 0.035, 0.03, 0.85)
hint.text = IMF.Text(hint, IMF.FONT_PLAIN, 13)
hint.text:SetPoint("CENTER")

-- (a small word over the window's top right corner: L3 Handbook)
local function Hint(on)
    local over = on and IMF.DB("handbook").hint and IMF.OnController() and (at.page == "professions" and _G.ProfessionsFrame or _G.ClassTrainerFrame)
    if over and at.trainer then over = _G.ClassTrainerFrame end
    if type(over) ~= "table" or not (over.IsShown and over:IsShown()) then hint:Hide() return end
    hint.text:SetText(IMF.Glyphs.Markup("PADLSTICK", 13) .. " Handbook")
    hint:SetWidth((hint.text:GetStringWidth() or 100) + 16)
    hint:ClearAllPoints()
    hint:SetPoint("BOTTOMRIGHT", over, "TOPRIGHT", -4, 2)
    hint:Show()
end

function M.Apply()
    if InCombatLockdown() then return end
    ClearOverrideBindings(opener)
    local on = at and A.On() and not A.IsOpen()
    if on then SetOverrideBindingClick(opener, true, "PADLSTICK", opener:GetName()) end
    Hint(on)
    if not A.On() and A.IsOpen() then A.Close() end
end

opener:SetScript("OnClick", function()
    if not at or (IMF.Quick and IMF.Quick.IsOpen()) then return end
    A.Open(at.page, at.line)
end)

-- (the profession whose window is open)
local function OpenLine()
    local ui = C_TradeSkillUI
    local info = ui and A.Call(ui.GetBaseProfessionInfo)
    local line = type(info) == "table" and info.professionID
    return A.Ranks[line] and line or nil
end

function M.At() return at end
function M.OnProfession(open)
    if open and IMF.DB("handbook").professions then at = { page = "professions", line = OpenLine() }
    elseif at and not at.trainer then at = nil end
    M.Apply()
end
function M.OnTrainer(open)
    if open then
        local page, line = A.Way.Visit()
        if page and IMF.DB("handbook").trainers then at = { page = page, line = line, trainer = true } end
    elseif at and at.trainer then at = nil end
    M.Apply()
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "TRAINER_SHOW", "TRAINER_CLOSED",
    "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
    -- (a moment later for the windows: after the game's own is up)
    if event == "TRADE_SKILL_SHOW" or (event == "TRADE_SKILL_DATA_SOURCE_CHANGED" and at and not at.trainer) then
        C_Timer.After(0.1, function() M.OnProfession(true) end)
    elseif event == "TRADE_SKILL_CLOSE" then M.OnProfession(false)
    elseif event == "TRAINER_SHOW" then C_Timer.After(0.1, function() M.OnTrainer(true) end)
    elseif event == "TRAINER_CLOSED" then M.OnTrainer(false)
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- (just before the fight locks the buttons: L3 given back)
        ClearOverrideBindings(opener)
        hint:Hide()
    elseif event == "PLAYER_REGEN_ENABLED" then M.Apply() end
end)

IMF.QuickAction({ key = "handbook", order = 30, label = "Handbook", close = true,
    shown = function() return A.On() end,
    run = function() C_Timer.After(0, function() A.Open() end) end })

local PAGES = { now = "now", class = "class", spells = "class", professions = "professions", profession = "professions", prof = "professions" }
IMF.Command({ "handbook", "guide" }, function(rest)
    local word = type(rest) == "string" and rest:match("%a+")
    word = word and word:lower()
    if word == "probe" then return A.Probe() end
    if word == "stop" then return A.Way.Stop() end
    A.Toggle(word and PAGES[word])
end, "/imf handbook [now | class | professions | stop | probe] - the Handbook: what to train and make next (stop: takes its map pin off)")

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
        say(("Handbook: %s (%d) %d / %d, %d of %d recipes known, next: %s"):format(p.name, p.line, p.rank, p.max, known, all,
            st and ("%s x%d to %d"):format(A.SpellName(st.spell), st.n, st.to) or "none"))
    end
    local t = A.Way.ClassTrainer()
    local map = C_Map or {}
    say(("Handbook: class trainer: %s; map pins: %s; Signet: %s; QuestieDB: %s"):format(t and A.Way.Text(t) or "none known",
        type(map.SetUserWaypoint) == "function" and "yes" or "no", IMF.Signet and "yes" or "no", IMF.Game.HasQuestie() and "yes" or "no"))
end
if IMF.ReportPart then IMF.ReportPart("Handbook", function(say) A.Probe(say) end) end

BINDING_HEADER_IMMERSEDFOREVER_HANDBOOK = "Immersed Forever: Handbook"
BINDING_NAME_IMMERSEDFOREVER_HANDBOOK_TOGGLE = "Open the Handbook"
