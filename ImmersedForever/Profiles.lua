-- Profiles: sets of settings, shared or one for a character, and a text to
-- share them with (export / import), with a backup before anything replaces
-- them.
--   * Every character uses the Shared profile until it's given its own
--     ("Give this character its own settings" copies the ones in use).
--   * A profile holds every setting of the core and of each component: the
--     pieces' positions and sizes, the Edit Mode layouts' positions, custom
--     colours. What the addons learn as you play (prices seen, recent
--     searches, the report log, the Deck page's backup) isn't a setting:
--     it stays as it is when profiles change and is never exported.
--   * The settings in use live where they always have (ImmersedForeverDB's
--     sections), so nothing else needs to know about profiles; the others
--     wait in ImmersedForeverDB.profiles until a character switches to them.
--   * Export: only what differs from the defaults, as one line of text
--     ("IMF1:" ...). Import: the defaults, then the text's settings, into the
--     profile in use. Settings of a component that isn't installed are left
--     out; a value of the wrong kind is skipped.
--   * Before an import, a reset or an undo, the settings in use are kept
--     (the last five, ImmersedForeverDB.profileBackups): Undo puts the last
--     one back.
-- /imf profile [name | own | shared], /imf export, /imf import.
local IMF = ImmersedForever
local O = IMF.Options

local P = {}
IMF.Profiles = P

P.SHARED = "Shared"
P.PREFIX = "IMF1:"
local MAX_BACKUPS = 5
local MAX_DEPTH = 12

-- What a section keeps for itself and never swaps or shares (data, not settings)
P.data = { signet = { lastPrices = true, chars = true, buyRecent = true } }
function P.KeepOut(section, keys)
    P.data[section] = P.data[section] or {}
    for _, k in ipairs(keys) do P.data[section][k] = true end
end

---------------------------------------------------------------------------
-- Tables
---------------------------------------------------------------------------
local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end
P.Copy = Copy

local function DB()
    local db = _G.ImmersedForeverDB
    if type(db) ~= "table" then
        db = {}
        _G.ImmersedForeverDB = db
    end
    if type(db.profiles) ~= "table" then db.profiles = {} end
    if type(db.profileOf) ~= "table" then db.profileOf = {} end
    if type(db.profileBackups) ~= "table" then db.profileBackups = {} end
    if type(db.profile) ~= "string" or db.profile == "" then db.profile = P.SHARED end
    return db
end

-- The settings' sections: every one the core and the components registered
local function Sections()
    local list = {}
    for k in pairs(IMF.DEFAULTS) do list[#list + 1] = k end
    table.sort(list)
    return list
end
P.Sections = Sections

-- The settings in use, data left out
function P.Snapshot()
    local db, snap = DB(), {}
    for _, section in ipairs(Sections()) do
        local s = db[section]
        if type(s) == "table" then
            local skip, t = P.data[section] or {}, {}
            for k, v in pairs(s) do
                if not skip[k] then t[k] = Copy(v) end
            end
            snap[section] = t
        end
    end
    return snap
end

-- A snapshot becomes the settings in use (each section's data kept, the
-- defaults filling what it lacks)
local function Load(snap)
    local db = DB()
    for _, section in ipairs(Sections()) do
        local old = type(db[section]) == "table" and db[section] or {}
        local t = Copy(type(snap[section]) == "table" and snap[section] or {})
        for k in pairs(P.data[section] or {}) do
            if old[k] ~= nil then t[k] = old[k] end
        end
        IMF.Merge(t, IMF.DEFAULTS[section])
        db[section] = t
    end
end

local function Applied()
    IMF.ApplyAll()
    if IMF.Menu and IMF.Menu.Refresh then IMF.Menu.Refresh() end
end

---------------------------------------------------------------------------
-- Profiles
---------------------------------------------------------------------------
function P.CharKey()
    local ok, name = pcall(UnitName, "player")
    if not ok or type(name) ~= "string" or IMF.Secret(name) then name = "?" end
    local realm
    if GetRealmName then
        local ok2, r = pcall(GetRealmName)
        if ok2 and type(r) == "string" and r ~= "" and not IMF.Secret(r) then realm = r end
    end
    return realm and (name .. " - " .. realm) or name
end

function P.Current() return DB().profile end

-- Every profile's name: Shared first, the rest in order
function P.List()
    local db = DB()
    local seen, list = { [P.SHARED] = true }, {}
    local function Add(n) if type(n) == "string" and not seen[n] then seen[n] = true list[#list + 1] = n end end
    for n in pairs(db.profiles) do Add(n) end
    Add(db.profile)
    table.sort(list)
    table.insert(list, 1, P.SHARED)
    return list
end

function P.Exists(name)
    local db = DB()
    return name == P.SHARED or name == db.profile or db.profiles[name] ~= nil
end

-- The settings in use become another profile's (one not made yet starts
-- as a copy of the ones in use). Quiet: no applying, no words.
local function SwitchTo(name)
    local db = DB()
    if name == db.profile then return false end
    local snap = db.profiles[name]
    db.profiles[db.profile] = P.Snapshot()
    db.profiles[name] = nil
    db.profile = name
    if snap then Load(snap) end
    return true
end

-- This character uses a profile from now on
function P.Use(name)
    if type(name) ~= "string" or name == "" then return false end
    if IMF.InCombat() then IMF.Print("profiles change out of a fight.") return false end
    local db = DB()
    db.profileOf[P.CharKey()] = name ~= P.SHARED and name or nil
    if SwitchTo(name) then
        Applied()
        IMF.Print("settings: the " .. name .. " profile.")
    end
    return true
end

-- This character's own profile, a copy of the settings in use
function P.Own()
    local name = P.CharKey()
    if not P.Exists(name) then DB().profiles[name] = P.Snapshot() end
    return P.Use(name)
end

-- The profile in use deleted (never Shared): its characters go back to Shared
function P.Delete()
    local db = DB()
    local name = db.profile
    if name == P.SHARED then IMF.Print("the Shared profile stays.") return false end
    P.Backup("Delete " .. name)
    if not P.Use(P.SHARED) then return false end
    db.profiles[name] = nil
    for char, n in pairs(db.profileOf) do
        if n == name then db.profileOf[char] = nil end
    end
    IMF.Print("the " .. name .. " profile is deleted (Undo on the Profiles page puts its settings back).")
    return true
end

-- At login, before anything reads a setting: this character's profile
function P.OnLogin()
    local db = DB()
    local want = db.profileOf[P.CharKey()] or P.SHARED
    if not P.Exists(want) then want = P.SHARED end
    SwitchTo(want)
end

---------------------------------------------------------------------------
-- Profiles that switch by themselves: this character's rules, a profile for
-- each spec and for each screen (the Deck's own, or another: docked). A spec
-- rule beats a screen rule. Checked at login, when the spec or the screen
-- changes, and after a fight (never in one).
---------------------------------------------------------------------------
function P.Rules()
    local db = DB()
    if type(db.profileAuto) ~= "table" then db.profileAuto = {} end
    local key = P.CharKey()
    if type(db.profileAuto[key]) ~= "table" then db.profileAuto[key] = {} end
    return db.profileAuto[key]
end

-- The active spec: its number, and how many there are
function P.Spec()
    if GetSpecialization then
        local ok, i = pcall(GetSpecialization)
        if ok and IMF.Number(i) and i > 0 then
            local okN, n = pcall(_G.GetNumSpecializations or function() return 0 end)
            return i, math.max(i, okN and IMF.Number(n) and n or 2)
        end
    end
    if GetActiveTalentGroup then
        local ok, i = pcall(GetActiveTalentGroup)
        if ok and IMF.Number(i) and i > 0 then return i, 2 end
    end
    return nil, 2
end

-- A spec's name, where the game says it
function P.SpecName(i)
    if GetSpecializationInfo then
        local ok, _, name = pcall(GetSpecializationInfo, i)
        if ok and type(name) == "string" and name ~= "" and not IMF.Secret(name) then return name end
    end
    return "Spec " .. i
end

function P.Screen()
    return (IMF.Deck and IMF.Deck.OnDeckScreen and IMF.Deck.OnDeckScreen()) and "deck" or "monitor"
end

-- The profile the rules want now, if any (one that no longer exists: none)
function P.Wanted(spec, screen)
    local r = P.Rules()
    if spec == nil then spec = P.Spec() end
    screen = screen or P.Screen()
    local want = (spec and r["spec" .. spec]) or r[screen]
    if type(want) == "string" and want ~= "" and P.Exists(want) then return want end
    return nil
end

P.followPending = false
function P.Follow()
    local want = P.Wanted()
    if not want or want == P.Current() then P.followPending = false return false end
    if IMF.InCombat() then P.followPending = true return false end
    P.followPending = false
    return P.Use(want)
end

local follow = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
    "DISPLAY_SIZE_CHANGED", "PLAYER_REGEN_ENABLED" }) do
    pcall(follow.RegisterEvent, follow, e)
end
follow:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_SPECIALIZATION_CHANGED" and unit and unit ~= "player" then return end
    if event == "PLAYER_REGEN_ENABLED" and not P.followPending then return end
    local ok, err = pcall(P.Follow)
    if not ok then IMF.Print("profiles: " .. tostring(err)) end
end)

---------------------------------------------------------------------------
-- Backups: the settings in use, kept before something replaces them
---------------------------------------------------------------------------
function P.Backup(why)
    local list = DB().profileBackups
    table.insert(list, 1, { at = time and time() or 0, why = why, profile = P.Current(), data = P.Snapshot() })
    while #list > MAX_BACKUPS do table.remove(list) end
end

function P.LastBackup() return DB().profileBackups[1] end

-- The last backup put back (the settings it replaces kept in its place:
-- Undo again to redo)
function P.Undo()
    local list = DB().profileBackups
    local b = table.remove(list, 1)
    if not (b and type(b.data) == "table") then IMF.Print("no backup to put back.") return false end
    P.Backup("Undo")
    Load(b.data)
    Applied()
    IMF.Print("settings put back from before: " .. tostring(b.why) .. ".")
    return true
end

-- Every setting back to its default, after a backup
function P.ResetAll()
    P.Backup("Reset")
    Load({})
    Applied()
    IMF.Print("every setting reset (Undo on the Profiles page puts them back).")
end

local function When(at)
    if type(at) ~= "number" or not date then return "" end
    local ok, s = pcall(date, "%H:%M", at)
    return ok and type(s) == "string" and s or ""
end
function P.BackupLabel(b)
    b = b or P.LastBackup()
    if not b then return "No backup yet" end
    local w = When(b.at)
    return tostring(b.why) .. (w ~= "" and (", " .. w) or "")
end

---------------------------------------------------------------------------
-- The text: a table written out (sorted, so the same settings make the same
-- text), base64, and a checksum to tell a text cut short
---------------------------------------------------------------------------
local function Esc(s)
    return '"' .. s:gsub('[%c"\\]', function(c) return ("\\%03d"):format(c:byte()) end) .. '"'
end

local function Write(v, out, depth)
    local t = type(v)
    if t == "string" then out[#out + 1] = Esc(v)
    elseif t == "boolean" then out[#out + 1] = v and "T" or "F"
    elseif t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return false end
        if v == math.floor(v) and math.abs(v) < 1e15 then out[#out + 1] = ("%.0f"):format(v)
        else out[#out + 1] = ("%.14g"):format(v) end
    elseif t == "table" then
        if depth > MAX_DEPTH then return false end
        local keys = {}
        for k in pairs(v) do
            if type(k) == "string" or type(k) == "number" then keys[#keys + 1] = k end
        end
        table.sort(keys, function(a, b)
            if type(a) == type(b) then return a < b end
            return type(a) == "number"
        end)
        out[#out + 1] = "{"
        for _, k in ipairs(keys) do
            local mark = #out
            Write(k, out, depth + 1)
            out[#out + 1] = "="
            if Write(v[k], out, depth + 1) == false then
                for i = #out, mark + 1, -1 do out[i] = nil end
            else
                out[#out + 1] = ","
            end
        end
        out[#out + 1] = "}"
    else
        return false
    end
end

function P.Serialize(v)
    local out = {}
    Write(v, out, 0)
    return table.concat(out)
end

-- The reader: only strings, numbers, T / F and tables (nothing is run)
function P.Deserialize(s)
    local pos = 1
    local function Fail(why) error({ why = why }, 0) end
    local Value
    local function String()
        local buf = {}
        pos = pos + 1
        while true do
            local c = s:sub(pos, pos)
            if c == "" then Fail("the text ends inside a word") end
            if c == '"' then pos = pos + 1 break end
            if c == "\\" then
                local d = s:sub(pos + 1, pos + 3)
                if not d:match("^%d%d%d$") then Fail("a bad escape") end
                buf[#buf + 1] = string.char(tonumber(d) % 256)
                pos = pos + 4
            else
                buf[#buf + 1] = c
                pos = pos + 1
            end
        end
        return table.concat(buf)
    end
    function Value(depth)
        if depth > MAX_DEPTH + 1 then Fail("nested too deep") end
        local c = s:sub(pos, pos)
        if c == '"' then return String()
        elseif c == "T" then pos = pos + 1 return true
        elseif c == "F" then pos = pos + 1 return false
        elseif c == "{" then
            pos = pos + 1
            local t = {}
            while s:sub(pos, pos) ~= "}" do
                if pos > #s then Fail("the text ends inside a table") end
                local k = Value(depth + 1)
                if type(k) ~= "string" and type(k) ~= "number" then Fail("a bad key") end
                if s:sub(pos, pos) ~= "=" then Fail("a key without a value") end
                pos = pos + 1
                t[k] = Value(depth + 1)
                if s:sub(pos, pos) ~= "," then Fail("a missing comma") end
                pos = pos + 1
            end
            pos = pos + 1
            return t
        else
            local num = s:match("^%-?%d+%.?%d*[eE]?[%+%-]?%d*", pos)
            local n = num and num ~= "" and tonumber(num)
            if not n then Fail("something unreadable at " .. pos) end
            pos = pos + #num
            return n
        end
    end
    local ok, v = pcall(Value, 0)
    if not ok then return nil, type(v) == "table" and v.why or tostring(v) end
    if pos <= #s then return nil, "more after the end" end
    return v
end

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64IDX = {}
for i = 1, 64 do B64IDX[B64:sub(i, i)] = i - 1 end

function P.Encode64(s)
    local out = {}
    for i = 1, #s, 3 do
        local a, b, c = s:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local c1, c2 = math.floor(n / 262144), math.floor(n / 4096) % 64
        local c3, c4 = math.floor(n / 64) % 64, n % 64
        out[#out + 1] = B64:sub(c1 + 1, c1 + 1) .. B64:sub(c2 + 1, c2 + 1)
            .. (b and B64:sub(c3 + 1, c3 + 1) or "=") .. (c and B64:sub(c4 + 1, c4 + 1) or "=")
    end
    return table.concat(out)
end

function P.Decode64(s)
    s = s:gsub("=+$", "")
    if s:find("[^%w%+/]") then return nil end
    local out = {}
    for i = 1, #s, 4 do
        local chunk = s:sub(i, i + 3)
        if #chunk == 1 then return nil end
        local n = 0
        for j = 1, 4 do n = n * 64 + (B64IDX[chunk:sub(j, j)] or 0) end
        local a, b, c = math.floor(n / 65536), math.floor(n / 256) % 256, n % 256
        out[#out + 1] = string.char(a)
        if #chunk > 2 then out[#out + 1] = string.char(b) end
        if #chunk > 3 then out[#out + 1] = string.char(c) end
    end
    return table.concat(out)
end

-- (Fletcher-16: four hex digits)
function P.Checksum(s)
    local a, b = 0, 0
    for i = 1, #s do
        a = (a + s:byte(i)) % 255
        b = (b + a) % 255
    end
    return ("%02x%02x"):format(b, a)
end

---------------------------------------------------------------------------
-- Export and import
---------------------------------------------------------------------------
-- What differs from the defaults (a table in full where the default has none)
local function Diff(v, d)
    local out = {}
    for k, x in pairs(v) do
        local dx = type(d) == "table" and d[k] or nil
        if type(x) == "table" then
            if type(dx) == "table" then
                local sub = Diff(x, dx)
                if next(sub) ~= nil then out[k] = sub end
            elseif next(x) ~= nil then
                out[k] = Copy(x)
            end
        elseif x ~= dx then
            out[k] = x
        end
    end
    return out
end

-- The settings in use as text to share
function P.Export()
    local snap, sets = P.Snapshot(), {}
    for section, t in pairs(snap) do
        local d = Diff(t, IMF.DEFAULTS[section])
        if next(d) ~= nil then sets[section] = d end
    end
    local body = P.Encode64(P.Serialize({ v = 1, from = IMF.version, name = P.Current(), s = sets }))
    local text = P.PREFIX .. body .. "." .. P.Checksum(body)
    -- (kept in the saved settings too, for the file on disk:
    -- WTF/Account/<account>/SavedVariables/ImmersedForever.lua)
    DB().export = text
    return text
end

-- Read a text: its settings, or nil and why not
function P.Read(text)
    text = tostring(text or ""):gsub("%s+", "")
    if text == "" then return nil, "Paste a text first." end
    local at = text:find(P.PREFIX, 1, true)
    if not at then return nil, "That isn't an Immersed Forever settings text (it starts with " .. P.PREFIX .. ")." end
    local body, sum = text:sub(at + #P.PREFIX):match("^([%w%+/=]+)%.(%x%x%x%x)")
    if not body then return nil, "The text is cut short: copy all of it." end
    if P.Checksum(body) ~= sum:lower() then return nil, "The text was changed or cut short: copy all of it." end
    local raw = P.Decode64(body)
    if not raw then return nil, "The text is damaged." end
    local data, why = P.Deserialize(raw)
    if type(data) ~= "table" or type(data.s) ~= "table" then return nil, "The text is damaged (" .. tostring(why) .. ")." end
    if type(data.v) ~= "number" or data.v > 1 then return nil, "The text is from a newer Immersed Forever: update first." end
    return data
end

-- A value from a text laid over the defaults: a default's kind is kept
local function Lay(into, from, d, counts)
    for k, v in pairs(from) do
        local dk = type(d) == "table" and d[k] or nil
        if dk ~= nil and type(dk) ~= type(v) then
            counts.skipped = counts.skipped + 1
        elseif type(v) == "table" then
            if type(into[k]) ~= "table" then into[k] = {} end
            Lay(into[k], v, dk, counts)
        else
            into[k] = v
            counts.set = counts.set + 1
        end
    end
end

-- A text's settings become the ones in use (after a backup). Returns a
-- line saying what happened, or nil and why not.
function P.Import(text)
    local data, why = P.Read(text)
    if not data then return nil, why end
    if IMF.InCombat() then return nil, "Settings change out of a fight." end
    local snap, counts, missing = {}, { set = 0, skipped = 0 }, {}
    for _, section in ipairs(Sections()) do
        local t = Copy(IMF.DEFAULTS[section])
        local from = type(data.s[section]) == "table" and Copy(data.s[section]) or {}
        for k in pairs(P.data[section] or {}) do from[k] = nil end
        Lay(t, from, IMF.DEFAULTS[section], counts)
        snap[section] = t
    end
    for section in pairs(data.s) do
        if IMF.DEFAULTS[section] == nil then missing[#missing + 1] = tostring(section) end
    end
    table.sort(missing)
    P.Backup("Import")
    Load(snap)
    Applied()
    local msg = ("Imported %d setting%s into %s."):format(counts.set, counts.set == 1 and "" or "s", P.Current())
    if #missing > 0 then msg = msg .. " Not installed, left out: " .. table.concat(missing, ", ") .. "." end
    if counts.skipped > 0 then msg = msg .. " " .. counts.skipped .. " unreadable, skipped." end
    IMF.Print(msg .. " Undo on the Profiles page puts yours back.")
    return msg
end

---------------------------------------------------------------------------
-- The share window: the text to copy, or a box to paste one in. On the
-- pad (with the settings window open): A selects all to copy / imports, X
-- clears, Y puts the cursor in the box, B closes.
---------------------------------------------------------------------------
local win
local function Make()
    local ok, f = pcall(CreateFrame, "Frame", "ImmersedForeverShare", UIParent, "DefaultPanelFlatTemplate")
    if not ok or not f then f = CreateFrame("Frame", "ImmersedForeverShare", UIParent) end
    f:SetSize(620, 340)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:Hide()
    f.heading = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.heading:SetPoint("TOP", 0, -34)
    local okS, scroll = pcall(CreateFrame, "ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    if not okS or not scroll then scroll = CreateFrame("ScrollFrame", nil, f) end
    scroll:SetPoint("TOPLEFT", 24, -60)
    scroll:SetPoint("BOTTOMRIGHT", -40, 80)
    local box = CreateFrame("EditBox", "ImmersedForeverShareBox", scroll)
    box:SetMultiLine(true)
    box:SetMaxLetters(0)
    box:SetAutoFocus(false)
    box:SetFontObject(ChatFontNormal)
    box:SetWidth(550)
    scroll:SetScrollChild(box)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnTextChanged", function(self, user)
        -- (the export stays as it was: a keyboard press can't change it)
        if f.mode == "export" and user then self:SetText(f.text or "") self:HighlightText() end
    end)
    -- (the pad while typing: what the window would do with it)
    box:HookScript("OnKeyDown", function(self, key)
        if type(key) == "string" and key:find("^PAD") and IMF.Menu and IMF.Menu.PadPress then
            IMF.Menu.PadPress(key)
        end
    end)
    f.box = box
    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.status:SetPoint("BOTTOMLEFT", 26, 48)
    f.status:SetPoint("BOTTOMRIGHT", -26, 48)
    f.status:SetJustifyH("LEFT")
    f.status:SetWordWrap(true)
    f.legend = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.legend:SetPoint("BOTTOMLEFT", 26, 18)
    local function Btn(text, fn)
        local okB, b = pcall(CreateFrame, "Button", nil, f, "UIPanelButtonTemplate")
        if not okB or not b then b = CreateFrame("Button", nil, f) end
        b:SetSize(110, 24)
        b:SetText(text)
        b:SetScript("OnClick", fn)
        return b
    end
    f.close = Btn("Close", function() P.CloseShare() end)
    f.close:SetPoint("BOTTOMRIGHT", -20, 16)
    f.go = Btn("Import", function() P.SharePress("A") end)
    f.go:SetPoint("RIGHT", f.close, "LEFT", -8, 0)
    win = f
end

local function Legend()
    local G = IMF.Glyphs
    local function g(k) return G and G.Markup and G.Markup(k, win.legend) or k end
    if win.mode == "export" then
        win.legend:SetText(("%s Select all    %s Close"):format(g("PAD1"), g("PAD2")))
    else
        win.legend:SetText(("%s Import    %s Type or paste    %s Clear    %s Close"):format(
            g("PAD1"), g("PAD4"), g("PAD3"), g("PAD2")))
    end
end

local function Show(mode)
    if not win then Make() end
    win.mode = mode
    if IMF.Menu and IMF.Menu.SetModal then IMF.Menu.SetModal(P.SharePress, function()
        win.box:ClearFocus()
        win:Hide()
    end) end
    win:Show()
    if mode == "export" then
        win.text = P.Export()
        win.heading:SetText("Export: " .. P.Current())
        win.box:SetText(win.text)
        win.status:SetText("Copy it with Ctrl+C (on the Deck, give Ctrl+C a back button in Steam Input). It's also in the saved settings file, ImmersedForever.lua, as export.")
        win.go:Hide()
        win.box:SetFocus()
        win.box:HighlightText()
    else
        local saved = DB().import
        win.heading:SetText("Import into: " .. P.Current())
        win.box:SetText(type(saved) == "string" and saved or "")
        win.status:SetText("Paste a text with Ctrl+V (on the Deck, give Ctrl+V a back button in Steam Input), then A. Your settings are kept first: Undo on the Profiles page puts them back.")
        win.go:Show()
        win.box:SetFocus()
    end
    Legend()
end

function P.OpenExport() Show("export") end
function P.OpenImport() Show("import") end

function P.CloseShare()
    if win then
        win.box:ClearFocus()
        win:Hide()
    end
    if IMF.Menu and IMF.Menu.SetModal then IMF.Menu.SetModal(nil) end
end

function P.ShareShown() return win ~= nil and win:IsShown() == true end

-- A press while the window is up (the settings window passes them on)
function P.SharePress(name)
    if not win then return end
    if name == "B" then
        if win.box:HasFocus() == true then win.box:ClearFocus() else P.CloseShare() end
    elseif name == "SEARCH" then
        win.box:SetFocus()
    elseif win.mode == "export" then
        if name == "A" then win.box:SetFocus() win.box:HighlightText() end
    elseif name == "RESET" then
        win.box:SetText("")
        DB().import = nil
        win.status:SetText("Cleared. Paste a text, then A.")
    elseif name == "A" then
        local msg, why = P.Import(win.box:GetText())
        if msg then
            DB().import = nil
            P.CloseShare()
        else
            win.status:SetText("|cffff6060" .. tostring(why) .. "|r")
        end
    end
end

---------------------------------------------------------------------------
-- The Profiles page
---------------------------------------------------------------------------
function P.Page(root)
    local cat, layout = O.Page(root, "Profiles")
    O.Header(layout, "Every character uses Shared until it gets its own. Text and data the addons learn stay as they are.")
    O.Bound(cat, { kind = "dropdown", key = "profile", label = "This character uses",
        tip = "The settings this character uses: Shared, or a profile of its own. Changing it applies at once.",
        get = P.Current, set = P.Use,
        choices = function()
            local list = {}
            for _, n in ipairs(P.List()) do list[#list + 1] = { n, n } end
            return list
        end })
    O.Button(cat, layout, "Give this character its own settings", "Own settings", function() P.Own() end,
        "A profile named after this character, starting as a copy of the settings in use. Other characters keep theirs.",
        nil, function() return P.Current() == P.CharKey() and "In use" or "Copies these" end)
    O.Button(cat, layout, "Delete the profile in use", "Delete", function() P.Delete() end,
        "Its characters go back to Shared. Undo below puts its settings back. The Shared profile can't be deleted.",
        nil, function() return P.Current() == P.SHARED and "Shared stays" or P.Current() end)
    O.Header(layout, "Switch by themselves (this character; a spec beats a screen)")
    local function RuleChoices()
        local list = { { "", "No rule" } }
        for _, n in ipairs(P.List()) do list[#list + 1] = { n, n } end
        return list
    end
    local function Rule(key, label, tip)
        O.Bound(cat, { kind = "dropdown", key = "profileAuto_" .. key, label = label, tip = tip,
            choices = RuleChoices,
            get = function() return P.Rules()[key] or "" end,
            set = function(v)
                P.Rules()[key] = (v ~= "" and v) or nil
                P.Follow()
            end })
    end
    Rule("deck", "On the Deck's screen", "This profile whenever the game runs on the Deck's own 1280 x 800 screen.")
    Rule("monitor", "Docked (another screen)", "This profile on any other screen: a monitor or TV the Deck is docked to, or a PC.")
    local _, specs = P.Spec()
    for i = 1, math.min(specs or 2, 4) do
        Rule("spec" .. i, "With " .. P.SpecName(i), "This profile while this spec is active (it beats a screen rule). A rule wins over a profile picked by hand at the next check.")
    end
    O.Header(layout, "Share")
    O.Button(cat, layout, "Export the settings in use", "Export", function() P.OpenExport() end,
        "A line of text with every setting you changed, positions included, to share or keep. Also /imf export.")
    O.Button(cat, layout, "Import settings from a text", "Import", function() P.OpenImport() end,
        "Paste a text someone shared: it replaces the settings in use, after a backup. Also /imf import.")
    O.Header(layout, "Backups: kept before an import, a reset, a delete or an undo")
    O.Button(cat, layout, "Undo the last import or reset", "Undo", function() P.Undo() end,
        "Puts back the settings from before the last import, reset, delete or undo (Undo again to redo). The last five are kept.",
        nil, function() return P.BackupLabel() end)
    O.Button(cat, layout, "Reset every setting to its default", "Reset all", function() P.ResetAll() end,
        "Every setting of every component back to its default, after a backup. Also /imf reset all.")
    return cat, layout
end

---------------------------------------------------------------------------
-- /imf profile, /imf export, /imf import
---------------------------------------------------------------------------
local function OpenPage()
    return O.OpenAt and O.OpenAt("Immersed Forever", "Profiles")
end

IMF.Command({ "profile", "profiles" }, function(rest)
    rest = tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if rest == "" then
        if OpenPage() then return end
        IMF.Print("profile in use: " .. P.Current() .. ". Profiles: " .. table.concat(P.List(), ", ") .. ".")
    elseif rest:lower() == "own" then P.Own()
    elseif rest:lower() == "shared" then P.Use(P.SHARED)
    else P.Use(rest) end
end, "/imf profile [own | shared | <name>] - the settings this character uses")

IMF.Command("export", function()
    if OpenPage() then P.OpenExport() return end
    IMF.Print("export: open the settings window out of a fight.")
end, "/imf export - your settings as a text to share")

IMF.Command("import", function()
    if OpenPage() then P.OpenImport() return end
    IMF.Print("import: open the settings window out of a fight.")
end, "/imf import - settings from a text someone shared")
