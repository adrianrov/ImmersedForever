-- Lens's nameplates: where they stand, the plate or the tag, what's on them
local T = ...
local IMF = T.IMF
local N = IMF.Nameplates
local Plate = IMF.UnitPlate

local SECRET = setmetatable({}, { __eq = function() error("compared a secret") end })

-- One plate, for nameplate1, in a made-up world `w`
local function Case(name, fn)
    T.test(name, function()
        local w = { shown = {}, points = {}, text = {}, target = false, combat = false, attack = true }
        local s = IMF.DB("plates")
        local before = {}
        for k, v in pairs(s) do before[k] = v end
        local game = CreateFrame("Frame")
        rawset(game, "SetStackingBoundsFrame", function(_, f) w.bounds = f end)
        local globals = {
            C_NamePlate = { GetNamePlateForUnit = function() return game end, GetNamePlates = function() return {} end },
            InCombatLockdown = function() return w.combat end,
            UnitAffectingCombat = function() return w.combat end,
            UnitIsUnit = function(_, b) return b == "target" and w.target end,
            UnitCanAttack = function() return w.attack end,
            UnitIsPlayer = function() return w.player or false end,
            UnitIsFriend = function() return not w.attack end,
            UnitIsDead = function() return false end, UnitIsDeadOrGhost = function() return false end,
            UnitIsTapDenied = function() return w.taken or false end,
            UnitThreatSituation = function() return w.threat end,
            UnitSelectionColor = function() if w.neutral then return 1, 1, 0 end return 1, 0, 0 end,
            UnitClassification = function() return w.kind or "normal" end,
            UnitNameplateShowsWidgetsOnly = function() return false end,
            UnitGUID = function() return "Creature-0-1" end,
            UnitName = function() return "Defias Pillager" end,
            UnitHealth = function() return w.secret and SECRET or 62 end,
            UnitHealthMax = function() return w.secret and SECRET or 100 end,
            UnitCastingInfo = function() if w.cast then return "Fireball", "Fireball", 1, 1000, 3000, false, 1, w.locked end end,
            UnitChannelInfo = function() end,
            UnitInParty = function() return false end, UnitInRaid = function() end,
            GetCreatureDifficultyColor = function() return { r = 1, g = 0.5, b = 0.25 } end,
            GetRaidTargetIndex = function() end, EditModeManagerFrame = false,
            C_TooltipInfo = { GetUnit = function() end },
            issecretvalue = function(v) return rawequal(v, SECRET) end,
        }
        local saved = {}
        for k, v in pairs(globals) do saved[k] = { rawget(_G, k) } rawset(_G, k, v) end
        local p
        function w.Add()
            local real = _G.table.remove
            -- (a new plate each time, watched as it's built)
            local create = _G.CreateFrame
            _G.table.remove = function(t, ...) if #t > 0 and rawget(t[#t], "health") then return nil end return real(t, ...) end
            _G.CreateFrame = function(...)
                local f = create(...)
                if not p then p = f; w.p = f end
                rawset(f, "SetShown", function(self, v) rawset(self, "on_", v) end)
                rawset(f, "Show", function(self) rawset(self, "on_", true) end)
                rawset(f, "Hide", function(self) rawset(self, "on_", false) end)
                rawset(f, "IsShown", function(self) return rawget(self, "on_") == true end)
                rawset(f, "SetPoint", function(self, ...) rawset(self, "at", { ... }) end)
                rawset(f, "SetStatusBarColor", function(self, ...) rawset(self, "color", { ... }) end)
                local tex, str = f.CreateTexture, f.CreateFontString
                for method, make in pairs({ CreateTexture = tex, CreateFontString = str }) do
                    rawset(f, method, function(...)
                        local r = make(...)
                        rawset(r, "SetShown", function(self, v) rawset(self, "on_", v) end)
                        rawset(r, "Show", function(self) rawset(self, "on_", true) end)
                        rawset(r, "Hide", function(self) rawset(self, "on_", false) end)
                        rawset(r, "IsShown", function(self) return rawget(self, "on_") == true end)
                        rawset(r, "SetText", function(self, v) rawset(self, "says", v) end)
                        rawset(r, "SetFont", function(self, _, size) rawset(self, "size", size) return true end)
                        return r
                    end)
                end
                return f
            end
            T.W.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
            _G.CreateFrame, _G.table.remove = create, real
            return p
        end
        function w.Again() T.W.Fire("PLAYER_TARGET_CHANGED") end
        local ok, err = pcall(fn, w, s, game)
        T.W.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
        for k in pairs(s) do if before[k] == nil then s[k] = nil end end
        for k, v in pairs(before) do s[k] = v end
        for k in pairs(globals) do rawset(_G, k, saved[k][1]) end
        if not ok then error(err, 0) end
        T.eq(IMF.stopped["The nameplates"], nil, "still running")
    end)
end

Case("walking around: a name tag on the game's plate's bottom edge", function(w, _, game)
    local p = w.Add()
    T.eq(p.health.on_, false, "no health bar")
    T.eq(p.tagLevel.says, "30", "the level")
    T.eq(p.name.says, "Defias Pillager", "the name")
    T.eq(p.at[1], "BOTTOM", "by its foot")
    T.eq(p.at[2], game, "on the game's plate")
    T.eq(p.at[3], "BOTTOM", "at its foot")
    T.eq(p.at[5], 0, "right over the head")
end)

Case("in a fight: the plate, up from there with room for the cast bar", function(w, s)
    w.combat = true
    local p = w.Add()
    T.eq(p.health.on_, true, "health bar")
    T.eq(p.rim[1].on_, false, "no target frame")
    local rest = p.at[5]
    T.ok(rest >= 17, "room under the health for the cast")
    w.cast = true
    T.W.Fire("UNIT_SPELLCAST_START", "nameplate1")
    w.Again()
    T.eq(p.cast.on_, true, "casting")
    T.eq(p.at[5], rest, "the health bar stays where it was")
    s.lift = 20
    w.Again()
    T.eq(p.at[5], rest + 20, "Height moves it")
end)

Case("your target gets the plate before the fight, framed", function(w)
    local p = w.Add()
    T.eq(p.health.on_, false, "a tag to start")
    w.target = true
    w.Again()
    T.eq(p.health.on_, true, "health bar")
    T.eq(p.rim[1].on_, true, "white frame")
    T.eq(p.arrows[1].on_, true, "arrows")
    T.eq(p.goalScale, 1.25, "bigger")
end)

Case("Never: names only, target or not; friends too unless asked", function(w, s)
    s.combatLook, w.combat, w.target = "never", true, true
    local p = w.Add()
    T.eq(p.health.on_, false, "never")
    s.combatLook, w.attack = "always", false
    w.Again()
    T.eq(p.health.on_, false, "a friend")
    s.friendlyBars = true
    w.Again()
    T.eq(p.health.on_, true, "friends' bars on")
end)

Case("! only on what attacks you", function(w)
    w.combat = true
    local p = w.Add()
    T.ok(not p.onYou.on_, "nothing on you")
    w.threat = 1
    w.Again()
    T.ok(not p.onYou.on_, "in its list, not its target")
    w.threat = 3
    w.Again()
    T.eq(p.onYou.on_, true, "on you")
end)

Case("elite and rare have the dragon, others don't", function(w)
    w.combat = true
    local p = w.Add()
    T.eq(p.elite.on_, false, "normal")
    w.kind = "elite"
    w.Again()
    T.eq(p.elite.on_, true, "elite")
    T.eq(p.level.says, "30+", "and a + on the level")
end)

Case("far over your level: one skull on the plate, beside the sword", function(w)
    local real, read = rawget(IMF, "Signs"), { { kind = "danger" }, { kind = "kill", text = "3/8" } }
    local drawn
    IMF.Signs = { Forget = function() end, Read = function() return read end, Row = function()
        local row = CreateFrame("Frame")
        rawset(row, "Set", function(_, list)
            drawn = {}
            for i, sign in ipairs(list) do drawn[i] = sign.kind end
            return 20
        end)
        return row
    end }
    local ok, err = pcall(function()
        w.Add()
        T.eq(table.concat(drawn, " "), "danger kill", "the tag: both")
        w.target = true
        w.Again()
        T.eq(table.concat(drawn, " "), "kill", "the plate: the skull is on the bar")
        T.eq(#read, 2, "the reader's list left alone")
    end)
    IMF.Signs = real
    if not ok then error(err, 0) end
end)

Case("players have their last name, on a plate wide enough for it", function(w, s)
    local before = rawget(_G, "UnitFullName")
    rawset(_G, "UnitFullName", function() return "Defias Pillager", "Brightwater" end)
    local ok, err = pcall(function()
        w.player, w.combat, s.classColors = true, true, false
        local p, wide = w.Add(), nil
        T.eq(p.name.says, "Defias Pillager Brightwater", "whole by default")
        rawset(p, "SetSize", function(_, x) wide = x end)
        rawset(p.name, "GetUnboundedStringWidth", function() return 180 end)
        w.Again()
        T.ok(wide >= 180 and wide <= 288, "wider for it")
        rawset(p.name, "GetUnboundedStringWidth", function() return 900 end)
        w.Again()
        T.eq(wide, 288, "never without end")
        s.nameFormat = "first"
        w.Again()
        T.eq(p.name.says, "Defias Pillager", "off when asked")
    end)
    rawset(_G, "UnitFullName", before)
    if not ok then error(err, 0) end
end)

Case("hidden health and an odd answer never stop them", function(w)
    w.combat, w.secret, w.kind = true, true, SECRET
    local p = w.Add()
    T.eq(p.health.on_, true, "still up")
    T.eq(p.elite.on_, false, "unknown kind")
end)

Case("the game stacks them by our size, and by its own once they're gone", function(w, s)
    w.combat = true
    w.Add()
    T.ok(w.bounds, "told the game")
    T.eq(w.bounds.at[1], "BOTTOMRIGHT", "laid over ours")
end)

T.test("words are never under 12 of the screen's pixels", function()
    local size, scale = rawget(_G, "GetPhysicalScreenSize"), UIParent.GetEffectiveScale
    for _, case in ipairs({ { 800, 1 }, { 800, 0.64 }, { 1440, 0.7 }, { 2160, 1 } }) do
        rawset(_G, "GetPhysicalScreenSize", function() return 1280, case[1] end)
        rawset(UIParent, "GetEffectiveScale", function() return case[2] end)
        local floor = N.Floor()
        for _, want in ipairs({ 0.5, 1 }) do
            for _, far in ipairs({ 0.6, 1 }) do
                local px = 12 * N.Scale(want, 1, far, floor) * case[2] * case[1] / 768
                T.ok(px >= 11.99, ("%dp at %.2f: %.1f px"):format(case[1], case[2], px))
                T.ok(N.Scale(want, 1.25, far, floor) > N.Scale(want, 1, far, floor) * 1.2, "the target still stands out")
            end
        end
    end
    rawset(_G, "GetPhysicalScreenSize", size)
    rawset(UIParent, "GetEffectiveScale", scale)
end)

Case("white words read on every bar, in both colour sets", function(w, s)
    w.combat = true
    local p = w.Add()
    for _, set in ipairs({ "standard", "safe" }) do
        s.palette = set
        for _, how in ipairs({ "hostile", "neutral", "taken" }) do
            w.neutral, w.taken = how == "neutral", how == "taken"
            w.Again()
            T.ok(Plate.Contrast(1, 1, 1, p.health.color) >= Plate.LC, set .. " " .. how)
        end
        for _, locked in ipairs({ false, true }) do
            w.cast, w.locked = true, locked
            T.W.Fire("UNIT_SPELLCAST_START", "nameplate1")
            T.ok(Plate.Contrast(1, 1, 1, p.cast.color) >= Plate.LC, set .. " cast")
        end
    end
    for set, colors in pairs(N.PALETTES) do
        for name, c in pairs(colors) do
            T.ok(Plate.Contrast(1, 1, 1, c) >= Plate.LC, ("%s %s (%.0f)"):format(set, name, Plate.Contrast(1, 1, 1, c)))
        end
    end
    -- (a priest's white, a rogue's yellow)
    for _, c in ipairs({ { 1, 1, 1 }, { 1, 0.96, 0.41 } }) do
        T.ok(Plate.Contrast(1, 1, 1, { N.Ground(c[1], c[2], c[3]) }) >= Plate.LC, "class colour")
    end
end)

T.test("an old default width moves up once, your own stays", function()
    local s = { width = 130 }
    N.Upgrade(s)
    T.eq(s.width, 180, "old default")
    s.width = 130
    N.Upgrade(s)
    T.eq(s.width, 130, "set again by hand")
    local last = { width = 150, panel = true }
    N.Upgrade(last)
    T.eq(last.width, 180, "1.26's default")
    local mine = { width = 200 }
    N.Upgrade(mine)
    T.eq(mine.width, 200, "yours")
end)

T.test("friendly NPCs' nameplates turned on, and put back", function()
    local NPCS, ALWAYS = "nameplateShowFriendlyNpcs", "nameplateShowAll"
    local w = { cvars = { [NPCS] = "0", [ALWAYS] = "0" } }
    local globals = {
        C_CVar = { GetCVar = function(n) return w.cvars[n] end, SetCVar = function(n, v) w.cvars[n] = v end },
        InCombatLockdown = function() return w.combat or false end,
        IsInInstance = function() return w.instance or false end,
    }
    local saved = {}
    for k, v in pairs(globals) do saved[k] = { rawget(_G, k) } rawset(_G, k, v) end
    local s, db = IMF.DB("plates"), _G.ImmersedForeverDB
    db.plateCVars = nil
    local function Are(npcs, always, why)
        T.eq(w.cvars[NPCS], npcs, why .. ": NPCs")
        T.eq(w.cvars[ALWAYS], always, why .. ": always")
    end
    local ok, err = pcall(function()
        w.combat = true
        N.FriendlyNpcs()
        Are("0", "0", "not in a fight")
        w.combat = false
        T.W.Fire("PLAYER_REGEN_ENABLED")
        Are("1", "1", "after it")
        w.instance = true
        N.FriendlyNpcs()
        Are("0", "1", "a dungeon")
        w.instance = false
        N.FriendlyNpcs()
        Are("1", "1", "outside")
        s.friendlyNpcs = false
        N.FriendlyNpcs()
        Are("0", "0", "turned off")
        w.cvars[NPCS], w.cvars[ALWAYS] = "1", "1"
        s.friendlyNpcs = true
        N.FriendlyNpcs()
        s.friendlyNpcs = false
        N.FriendlyNpcs()
        Are("1", "1", "on by your own hand")
    end)
    s.friendlyNpcs = true
    db.plateCVars = nil
    for k in pairs(globals) do rawset(_G, k, saved[k][1]) end
    if not ok then error(err, 0) end
end)

Case("a friendly NPC has the tag, with what they do", function(w)
    w.attack, w.combat = false, true
    rawset(_G, "C_TooltipInfo", { GetUnit = function() return { lines = { {}, { leftText = "Innkeeper" } } } end })
    local p = w.Add()
    T.eq(p.health.on_, false, "no health bar")
    T.eq(p.title.says, "<Innkeeper>", "what they do")
end)

Case("names have the game's colours, light enough to read", function(w, s)
    local p = w.Add()
    local function Color(why)
        local c
        rawset(p.name, "SetTextColor", function(_, r, g, b) c = { r, g, b } end)
        w.Again()
        T.ok(Plate.Contrast(c[1], c[2], c[3]) >= Plate.LC - 0.5, why .. " reads")
        return c
    end
    local c = Color("an enemy")
    T.ok(c[1] == 1 and c[2] < 0.9 and c[2] == c[3], "red")
    w.neutral = true
    c = Color("neutral")
    T.ok(c[1] == 1 and c[2] == 1 and c[3] < 0.5, "yellow")
    w.neutral, w.attack = false, false
    c = Color("a friend")
    T.ok(c[2] == 1 and c[1] < 0.6 and c[3] < 0.6, "green")
    s.nameColors = false
    c = Color("off")
    T.eq(c[1] + c[2] + c[3], 3, "white")
end)

Case("arrows on who you'd hit next, only without a target", function(w)
    local soft, has = true, false
    rawset(_G, "UnitIsUnit", function(_, b) return b == "softenemy" and soft end)
    local exists = rawget(_G, "UnitExists")
    rawset(_G, "UnitExists", function(u) return u == "target" and has end)
    local ok, err = pcall(function()
        local p = w.Add()
        T.eq(p.arrows[1].on_, true, "the next")
        T.eq(p.rim[1].on_, false, "not framed")
        has = true
        w.Again()
        T.eq(p.arrows[1].on_, false, "you have a target")
        has, soft = false, false
        w.Again()
        T.eq(p.arrows[1].on_, false, "someone else")
    end)
    rawset(_G, "UnitExists", exists)
    if not ok then error(err, 0) end
end)

Case("a damage shield, hidden or not, and crowd control in a row of its own", function(w, s)
    w.combat = true
    local absorbs, row, show = rawget(_G, "UnitGetTotalAbsorbs"), IMF.AuraRow, IMF.AuraShow
    local amount, filters, on = 40, {}, {}
    rawset(_G, "UnitGetTotalAbsorbs", function() return amount end)
    IMF.AuraRow = function(_, filter)
        filters[#filters + 1] = filter
        local f = CreateFrame("Frame")
        rawset(f, "filter", filter)
        return f
    end
    IMF.AuraShow = function(c, unit) if c then on[c.filter] = unit or false end end
    local ok, err = pcall(function()
        local p, value = w.Add(), nil
        rawset(p.shield, "SetValue", function(_, v) value = v end)
        w.Again()
        T.eq(p.shield.on_, true, "the shield")
        T.eq(value, 40, "its size")
        amount = SECRET
        w.Again()
        T.ok(rawequal(value, SECRET), "a hidden one goes as it is")
        T.eq(on["HARMFUL|CROWD_CONTROL"], "nameplate1", "crowd control, not your target either")
        w.target = true
        w.Again()
        T.eq(on["HARMFUL|PLAYER|!CROWD_CONTROL"], "nameplate1", "not twice")
        s.shields, s.crowd = false, false
        w.Again()
        T.eq(p.shield.on_, false, "shields off")
        T.eq(on["HARMFUL|CROWD_CONTROL"], false, "crowd control off")
        T.eq(on["HARMFUL|PLAYER"], "nameplate1", "all debuffs together again")
    end)
    IMF.AuraRow, IMF.AuraShow = row, show
    rawset(_G, "UnitGetTotalAbsorbs", absorbs)
    if not ok then error(err, 0) end
end)
