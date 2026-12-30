-- /imf report: a text to share when something goes wrong.
--   * every "an addon tried to use a protected action" the game raises
--     (ADDON_ACTION_FORBIDDEN / ADDON_ACTION_BLOCKED), whichever addon it
--     names, with where and when (zone, in a fight or not)
--   * every error our components caught (a piece that stopped, a setting)
--   * the versions: the game's, Immersed Forever's and each component's,
--     and every other addon loaded (a clash with one shows there)
-- Shown in a window to copy (Ctrl+C), and kept in the saved settings
-- (ImmersedForeverDB.report) so it's in the SavedVariables file on disk
-- too (WTF/Account/<account>/SavedVariables/ImmersedForever.lua).
-- The idea is Improved Forever's Diag.lua (MIT); written for this addon.
local IMF = ImmersedForever
local MAX = 40

local function Log()
    local db = _G.ImmersedForeverDB
    if not db then return nil end
    db.report = db.report or {}
    db.report.log = db.report.log or {}
    return db.report.log
end

local function Where()
    local zone = GetRealZoneText and GetRealZoneText() or "?"
    -- (select: "a and f()" keeps only f's first answer, so the kind was always lost)
    local kind = IsInInstance and select(2, IsInInstance())
    return zone .. (kind and kind ~= "none" and (" (" .. kind .. ")") or "") .. (InCombatLockdown() and ", in a fight" or "")
end

local function Add(kind, who, what)
    local log = Log()
    if not log then return end
    local text = ("%s: %s - %s"):format(kind, tostring(who), tostring(what))
    local last = log[#log]
    if last and last.text == text then
        last.count = (last.count or 1) + 1
        last.at = date and date("%Y-%m-%d %H:%M") or ""
        return
    end
    log[#log + 1] = { text = text, where = Where(), at = date and date("%Y-%m-%d %H:%M") or "", count = 1 }
    while #log > MAX do table.remove(log, 1) end
end

function IMF.LogError(label, err) Add("error", label, err) end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_ACTION_FORBIDDEN")
ev:RegisterEvent("ADDON_ACTION_BLOCKED")
ev:SetScript("OnEvent", function(_, event, addon, func)
    Add(event == "ADDON_ACTION_FORBIDDEN" and "forbidden" or "blocked", addon, func)
end)

---------------------------------------------------------------------------
-- The text. Components add parts of their own: IMF.ReportPart(title, fn),
-- fn(say) calling say(line) for each line (Sextant's probe)
---------------------------------------------------------------------------
IMF.reportParts = {}
function IMF.ReportPart(title, fn)
    for _, p in ipairs(IMF.reportParts) do
        if p.title == title then p.fn = fn return end
    end
    IMF.reportParts[#IMF.reportParts + 1] = { title = title, fn = fn }
end

function IMF.ReportText()
    local lines = {}
    local function add(s) lines[#lines + 1] = s end
    local version, build, _, toc = "?", "?", nil, "?"
    if GetBuildInfo then version, build, _, toc = GetBuildInfo() end
    add(("Immersed Forever %s - game %s (%s, %s), %s"):format(IMF.version, tostring(version), tostring(build),
        tostring(toc), GetLocale and GetLocale() or "?"))
    for _, c in ipairs(IMF.components) do add(("  %s %s"):format(c.title, tostring(c.version))) end
    local glyph = IMF.Glyphs and IMF.Glyphs.Style and IMF.Glyphs.Style() or "?"
    add("Glyphs: " .. tostring(glyph))
    local svc = {}
    for _, s in ipairs({ "prices", "verdict" }) do
        local p = IMF.Use(s)
        svc[#svc + 1] = s .. " = " .. (p and (p.name or p.key) or "none")
    end
    add("Sources: " .. table.concat(svc, ", "))
    add("Game data: recipes " .. (IMF.Data and IMF.Data.Recipes and IMF.Data.Recipes.build or "missing") ..
        ", QuestieDB " .. (IMF.Game and IMF.Game.HasQuestie() and "yes" or "no"))
    local profile = IMF.Profiles and IMF.Profiles.Current and IMF.Profiles.Current()
    local w, h
    if GetPhysicalScreenSize then
        local ok, a, b = pcall(GetPhysicalScreenSize)
        if ok then w, h = a, b end
    end
    add(("Profile: %s, screen %s x %s%s"):format(tostring(profile or "?"), tostring(w or "?"), tostring(h or "?"),
        (IMF.Deck and IMF.Deck.OnDeckScreen and IMF.Deck.OnDeckScreen()) and " (the Deck's)" or ""))
    -- what the components add
    for _, p in ipairs(IMF.reportParts) do
        add("")
        add(p.title .. ":")
        local ok, err = pcall(p.fn, function(line) add("  " .. tostring(line)) end)
        if not ok then add("  (couldn't: " .. tostring(err) .. ")") end
    end
    -- the log
    local log = Log() or {}
    add("")
    add(#log == 0 and "Nothing blocked or broken was logged." or ("Logged (%d, newest last):"):format(#log))
    for _, e in ipairs(log) do
        add(("  [%s] %s%s - %s"):format(e.at or "", e.text, (e.count or 1) > 1 and (" x" .. e.count) or "", e.where or ""))
    end
    -- other addons
    local others = {}
    local n = (C_AddOns and C_AddOns.GetNumAddOns or _G.GetNumAddOns or function() return 0 end)()
    local info = C_AddOns and C_AddOns.GetAddOnInfo or _G.GetAddOnInfo
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or _G.IsAddOnLoaded
    local meta = C_AddOns and C_AddOns.GetAddOnMetadata or _G.GetAddOnMetadata
    for i = 1, n do
        local ok, name = pcall(info, i)
        if ok and name and not name:find("^ImmersedForever") then
            local okL, on = pcall(loaded, name)
            if okL and on then
                local okV, v = pcall(meta, name, "Version")
                others[#others + 1] = name .. ((okV and v) and (" " .. v) or "")
            end
        end
    end
    add("")
    add(("Other addons loaded (%d): %s"):format(#others, table.concat(others, ", ")))
    return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local win
local function Window()
    if win then return win end
    local ok, f = pcall(CreateFrame, "Frame", "ImmersedForeverReport", UIParent, "DefaultPanelFlatTemplate")
    if not ok or not f then f = CreateFrame("Frame", "ImmersedForeverReport", UIParent) end
    f:SetSize(620, 460)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -6)
    title:SetText("Immersed Forever: report")
    f.title = title
    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("BOTTOMLEFT", 14, 12)
    hint:SetPoint("BOTTOMRIGHT", -14, 12)
    hint:SetJustifyH("LEFT")
    hint:SetText("Ctrl+C copies it. It's also saved in ImmersedForever.lua in your SavedVariables folder. "
        .. IMF.Glyphs.Markup("PAD2", hint) .. " or Escape closes.")
    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 14, -32)
    scroll:SetPoint("BOTTOMRIGHT", -32, 36)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(ChatFontNormal)
    edit:SetWidth(560)
    edit:SetScript("OnEscapePressed", function() f:Hide() end)
    scroll:SetScrollChild(edit)
    f.edit = edit
    local close = CreateFrame("Button", "ImmersedForeverReportClose", f)
    close:SetScript("OnClick", function() f:Hide() end)
    f:SetScript("OnShow", function()
        if not InCombatLockdown() then SetOverrideBindingClick(f, true, "PAD2", "ImmersedForeverReportClose") end
    end)
    f:SetScript("OnHide", function()
        if not InCombatLockdown() then ClearOverrideBindings(f) end
    end)
    tinsert(UISpecialFrames, "ImmersedForeverReport")
    f:Hide()
    win = f
    return f
end

-- A text in the window, selected to copy (the report, the self-check)
function IMF.ShowText(heading, text)
    local f = Window()
    f.title:SetText(heading)
    f.edit:SetText(text)
    f:Show()
    f.edit:SetFocus()
    f.edit:HighlightText()
end

function IMF.ShowReport()
    local text = IMF.ReportText()
    local db = _G.ImmersedForeverDB
    if db then
        db.report = db.report or {}
        db.report.text = text
    end
    IMF.ShowText("Immersed Forever: report", text)
end

IMF.Command("report", function(rest)
    if (rest or ""):lower() == "clear" then
        local log = Log()
        if log then wipe(log) end
        return IMF.Print("Report log cleared.")
    end
    IMF.ShowReport()
end, "/imf report [clear] - a text to share when something's wrong (blocked actions, errors, versions)")
