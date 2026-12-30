-- Immersed Forever: Lens, the HUD. A quest arrow, a compass, a cast bar
-- placed for the gamepad layout, nameplates, a target frame, a player and
-- pet frame, a centred gamepad action bar and a sidebar with your quests and
-- the world tooltip. Built on the Immersed Forever core (needs it).
local IMF = ImmersedForever
local Secret = IMF.Secret

IMF.Lens = IMF.Component({ key = "lens", title = "Lens", addon = "ImmersedForever_Lens",
    icon = 134441, about = "The HUD: arrow, compass, frames, bars, quests.",   -- (INV_Misc_Spyglass_02)
    notes = "The HUD: arrow, compass, cast bar, nameplates, frames, gamepad bar, sidebar." })

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------
IMF.RegisterDefaults({
    arrow = {
        enabled = true, x = 0, y = 250, scale = 1.0,
        colorMode = "direction",  -- "direction" (green ahead -> red behind) or "fixed"
        color = "gold", textColor = "gold",
        showName = true, showYards = true, combatSmall = true, useTracked = true,
        font = "morpheus", nameSize = 15, yardsSize = 14, background = false, flourish = true,
        withTarget = false,   -- (false: it steps out while you have a target)
    },
    banners = {
        enabled = true, zones = true, subzones = true, levels = true, quests = true, questLog = true, skills = true,
        copyErrors = true, hold = 3.5, scale = 1.0, font = "morpheus", titleSize = 28, textSize = 16,
        noticeSize = 18, noticeOffset = 175,
        -- (where: dock in the quest arrow's place; moved in Edit layout, at x, y)
        dock = true, x = 0, y = 250,
        repair = true, repairAt = 20, bags = true, bagsAt = 2, upkeep = true, upkeepWarn = 60,
    },
    timers = { enabled = true, hideGame = true, scale = 1.0, offset = 105, flight = true,
        dock = true, x = 0, y = 100 },   -- (dock: under the banners; moved: at x, y)
    -- the game's error and info line, ours (banners.copyErrors): under the
    -- banners (banners.noticeOffset) while docked; moved: at x, y
    errline = { dock = true, x = 0, y = 80, scale = 1.0 },
    -- the spell tracker's alerts, right of your character
    alerts = { x = 260, y = 60, scale = 1.0 },
    compass = {
        enabled = true, x = 0, y = 330, width = 440, scale = 1.0, fov = 180,
        bgAlpha = 0.55, tickColor = "white", letterColor = "gold",
        questColor = "gold", otherQuestColor = "white", partyColor = "class",
        showOtherQuests = true, showParty = true, showPartyNames = true, showDistance = true,
        hideInCombat = false, runes = true, facingGlow = true, raidMarks = true, nameFormat = "first",
    },
    cast = {
        enabled = true, x = 0, y = -150, width = 340, scale = 1.0, matchTarget = true,
        castColor = "gold", channelColor = "green", textColor = "gold",
        showName = true, showTimer = true, hideGame = true,
    },
    plates = {
        enabled = true, combatLook = "combat",  -- "combat", "always", "never"
        width = 180, scale = 1.0, targetSize = 1.25,
        -- (up or down from the game's own place, over the head)
        lift = 0,
        backing = 0.8, palette = "standard",   -- "standard", "safe" (colour-blind)
        healthText = true, cast = true, signs = true, onYou = true,
        debuffs = true, debuffsMineOnly = true, othersDebuffs = false, crowd = true, shields = true,
        classColors = true, nameColors = true,   -- (the game's: friends green...)
        prompt = true, promptWord = true,        -- (the interact button over what it's for)
        friendlyBars = false, apart = true,
        friendlyNpcs = true,   -- (turns the game's own setting for them on)
        font = "friz", nameFormat = "full",   -- (players': with the last name)
        markSize = 24,   -- (the game's raid marker beside the name)
    },
    target = {
        enabled = true, x = 0, y = 170, scale = 1.0, width = 460, showFor = "all", hideGame = true,
        -- "wide": the name, kind and numbers beside the diamond, low;
        -- "stacked": the name and kind hung under it
        layout = "wide",
        -- (sized for the Deck: nothing under 12. The names white; the colour
        -- is on the health line, where it needs less contrast than words do)
        font = "friz", outline = "OUTLINE", nameSize = 16, nameColor = "white", lineHeight = 8, compactInCombat = true, shimmer = true,
        nameFormat = "first",
        healthNumbers = true, healthPercent = true, showPower = true, powerNumbers = true, showCast = true,
        showToT = true, showThreat = true,
        -- the health's words: "short" ("1,240 · 62%") or "full" ("1,240 / 2,000 · 62%")
        textStyle = "short",
        -- what there is to do with it (Signs.lua): quest kill or drop, loot,
        -- someone else's; their counts and words; the PvP shield
        signs = true, signWords = true, signPvP = true,
        debuffs = true, debuffsMineOnly = false, buffs = true, auraSize = 22, auraMax = 8,
        -- the player frame's backing (Plate.lua), darker: at 0.6 snow and
        -- sand still showed through enough to wash the words out
        plate = "band", plateAlpha = 0.8, numberSize = 13,
    },
    pet = { x = -560, y = -380, scale = 1.0 },
    player = {
        enabled = true, x = 0, y = 0, placed = false, scale = 1.0, width = 300, align = "auto", hideGame = true,
        font = "friz", outline = "", showName = false, healthNumbers = true, healthPercent = true,
        showPower = true, powerNumbers = true, showXP = true, showPet = true,
        -- your pet: "corner" (the bottom-left: petX / petY in from the
        -- edges), "side" (beside you, on your health line), "below", "free"
        -- (dragged); its width and size in every place
        petAt = "corner", petWidth = 240, petScale = 1.3, petX = 30, petY = 30,
        -- your buffs and debuffs: auraPerLine icons a line, auraRows lines
        -- (as the game's own: past that they're left out)
        debuffs = true, buffs = true, auraSize = 22, auraRows = 2,
        -- the words: "full" ("HP 814 / 814") or "short" ("HP 814  100%",
        -- "MP 620", "XP 45%")
        textStyle = "full",
        numberLabels = "short", xpText = "both", showRested = true, restedColor = "teal", xpToGo = true,
        namePos = "top", nameFormat = "first",
        auraSides = "buffsLeft", auraAt = "top", auraOrder = "debuffsNear", hideGameAuras = false,
        buffAxis = "horizontal", buffGrowX = "auto", buffGrowY = "auto",
        debuffAxis = "horizontal", debuffGrowX = "auto", debuffGrowY = "auto", auraSpacing = 3, auraPerLine = 8,
        hpPctPos = "numbers",
        castInFrame = true, heartbeat = true, zzz = true, bubbles = true,
        -- the backing behind the lines and their words: "band", "box", "none";
        -- how dark it is; the numbers' size (power and experience a point less)
        plate = "band", plateAlpha = 0.6, numberSize = 13,
        -- faded while nothing on it changes and nobody targets you (as the
        -- gamepad bar's idle fade)
        idleFade = true, idleDelay = 8, idleAlpha = 0.4, idleCombat = true,
        -- (and a gamepad press wakes it, as it does the bar)
        idlePress = true,
    },
    party = {
        enabled = true, x = 0, y = 0, placed = false, scale = 1.25, width = 190, portrait = "left",
        orientation = "vertical", growY = "down", growX = "right", spacing = 10, showPets = false,
        showPower = true, healthNumbers = false, healthPercent = true, nameFormat = "first",
        font = "friz", outline = "", lowHealth = true, rangeFade = true, roles = true,
        debuffs = "dispel", inRaid = false, hideGame = true,
        targetGlow = true, targetColor = "gold", gameMenu = true, partyMenu = true,
        padTargeting = true,
    },
    notices = {
        enabled = true, x = 0, y = 0, placed = false, scale = 1.0, buffs = true, debuffs = true,
        minDuration = 0, hold = 5, gap = 8, font = "morpheus", titleSize = 15, textSize = 12,
        maxShown = 3, grow = "down",
    },
    tracker = {
        enabled = true, showBar = true, hideGame = true, dock = true, dockGap = 26, x = 0, y = -120, scale = 1.0,
        essential = true, utility = true, buffs = true, bars = true, size = 40, barWidth = 220, rowGap = 6,
        alertStyle = "ready", alertEssential = true, alertUtility = false, alertBuffs = true, alertMin = 8,
        alertHold = 3, alertX = 260, alertY = 60, gap = 8, font = "morpheus", titleSize = 15, textSize = 12,
    },
    sidebar = {
        enabled = true, x = 0, y = 0, placed = false, scale = 1.0,
        align = "right", grow = "up", gap = 14, deco = "left", minWidth = 240, tooltipAt = "top",
        collapsed = false, showTab = true, tabSize = 15, tabOnlyCollapsed = false, toggleChord = "view_double", maxWidth = 360, overflow = "wrap", sameWidth = true, flourish = true,
        collapseInCombat = false, tooltipWhenCollapsed = true,
        quests = true, allObjectives = true, showDistance = true, maxLines = 16, hideGameTracker = true,
        order = "near", sayOrder = true, questLevels = true,
        tooltip = true,
        titleFont = "morpheus", titleSize = 20, textFont = "friz", textSize = 13,
    },
    general = { auraTooltips = false, units = "yards", softTargetGlyph = true, hideXPBar = true },
    bar = {
        enabled = true, dock = true, dockGap = 4, x = 0, y = -250, scale = 1.0,
        faceSize = 32, dpadSize = 32, spacing = 4, glyphSize = 36, iconFit = 0.62, gap = 60,
        pipsFade = true, pipsHold = 3,
        idleFade = false, idleDelay = 8, idleAlpha = 0.35, idleCombat = true,
        glyphs = true, emptyGlyphs = true, triggers = true, bumpers = true,
        pressAnim = "shrink", pressGlow = true, pressColor = "gold", previews = false, previewSize = 12, cooldownText = true, classActions = true,
        petMenu = "bar",  -- (your pet's menus: "bar", a page of ours, or "wheel", the game's: PetBar.lua)
        hideGame = true,  -- (layout: set by the login step below, never a default)
    },
})

IMF.ColorSettings({
    "arrow.color", "arrow.textColor",
    "compass.tickColor", "compass.letterColor", "compass.questColor", "compass.otherQuestColor", "compass.partyColor",
    "cast.castColor", "cast.channelColor", "cast.textColor", "bar.pressColor",
})

-- Distances in the unit you pick (General: yards or metres), rounded to 5
-- (the number alone, e.g. for the compass; and with its unit)
local YD_TO_M = 0.9144
function IMF.DistanceNumber(yards)
    local metric = IMF.DB("general").units == "meters"
    local v = metric and yards * YD_TO_M or yards
    local r = math.floor(v / 5 + 0.5) * 5
    return r < 1000 and tostring(r) or ("%.1fk"):format(r / 1000), metric
end
function IMF.Distance(yards)
    local metric = IMF.DB("general").units == "meters"
    local v = metric and yards * YD_TO_M or yards
    if metric then
        if v >= 1000 then return ("%.1f km"):format(v / 1000) end
        return ("%d m"):format(math.floor(v / 5 + 0.5) * 5)
    end
    local r = math.floor(v / 5 + 0.5) * 5
    return (r < 1000 and tostring(r) or ("%.1fk"):format(r / 1000)) .. " yds"
end

BINDING_HEADER_IMMERSEDFOREVER = "Immersed Forever"
BINDING_NAME_IMMERSEDFOREVER_TOGGLESIDEBAR = "Collapse / expand the sidebar"

-- Your casts drawn on your player frame (the cast bar steps aside)
function IMF.CastInFrame()
    local p = IMF.DB("player")
    return p and p.enabled and p.castInFrame and true or false
end

-- Every gamepad button: D-pad, face, bumpers, triggers, stick clicks,
-- Start / Select and the back paddles
IMF.PAD_KEYS = { "PADDLEFT", "PADDUP", "PADDRIGHT", "PADDDOWN", "PAD1", "PAD2", "PAD3", "PAD4", "PAD5", "PAD6",
    "PADLSHOULDER", "PADRSHOULDER", "PADLTRIGGER", "PADRTRIGGER", "PADLSTICK", "PADRSTICK", "PADFORWARD", "PADBACK",
    "PADPADDLE1", "PADPADDLE2", "PADPADDLE3", "PADPADDLE4", "PADSOCIAL" }

-- Any of these gamepad buttons held right now (all of IMF.PAD_KEYS by default)
function IMF.PadPressed(keys)
    if not IsKeyDown then return false end
    for _, k in ipairs(keys or IMF.PAD_KEYS) do
        local ok, down = pcall(IsKeyDown, k)
        if ok and down and not Secret(down) then return true end
    end
    return false
end

---------------------------------------------------------------------------
-- Auras (shared by the nameplates and the target frame)
---------------------------------------------------------------------------
-- (the debuff border's art has empty padding round it: drawn at 40/30 of the
-- icon its inner edge meets the icon's, as Improved Forever sizes it)
local BORDER_OUT = 40 / 30
IMF.auraButtons = {}
IMF.ownAura = {}
local function StyleAura(size, harmful, textSize)
    return function(b)
        b:SetSize(size, size)
        -- (known as ours: its tooltip hidden while you play on the controller,
        -- the icon still clickable; IMF tooltip watch below)
        IMF.auraButtons[#IMF.auraButtons + 1] = b
        IMF.ownAura[b] = true
        local back = b:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        back:SetColorTexture(0, 0, 0, 0.9)
        local icon = b:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", 1, -1)
        icon:SetPoint("BOTTOMRIGHT", -1, 1)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        count:SetPoint("BOTTOMRIGHT", 2, -1)
        local time = b:CreateFontString(nil, "OVERLAY")
        time:SetFont(STANDARD_TEXT_FONT, textSize or math.max(8, math.floor(size * 0.45)), "OUTLINE")
        time:SetPoint("CENTER", b, "CENTER", 0, 0)
        -- (the time left as a dark sweep, as the game's own buttons show it)
        pcall(function()
            local sweep = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
            sweep:SetPoint("TOPLEFT", 1, -1)
            sweep:SetPoint("BOTTOMRIGHT", -1, 1)
            sweep:SetHideCountdownNumbers(true)
            sweep:SetDrawEdge(false)
            sweep:SetDrawBling(false)
            sweep:SetReverse(true)
            sweep:SetSwipeColor(0, 0, 0, 0.5)
            b:SetDurationCooldown(sweep)
        end)
        pcall(b.SetIcon, b, icon)
        pcall(b.SetApplicationCount, b, count)
        pcall(b.SetDurationText, b, time)
        if harmful then
            local styles = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
            local border = b:CreateTexture(nil, "OVERLAY")
            border:SetPoint("CENTER")
            border:SetSize(size * BORDER_OUT, size * BORDER_OUT)
            pcall(b.AddDispelTypeTexture, b, border, {
                style = styles and styles.Border or 0,
                showWhenHarmful = true, showWithoutDispelType = true,
            })
        end
    end
end

-- (textSize: the time left's, else from the icon's size)
function IMF.AuraRow(p, filter, size, max, spacing, textSize)
    if not (AuraContainerSortMethod and AuraContainerSortDirection) then return nil end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, p, "CustomAuraContainerTemplate")
    if not (ok and c) then return nil end
    pcall(c.AddAuraGroup, c, "auras", filter, {
        maxFrameCount = max,
        sortMethod = AuraContainerSortMethod.Expiration,
        sortDirection = AuraContainerSortDirection.Reverse,
        layout = { elementSpacing = spacing or 2, lineSpacing = spacing or 2, groupSpacing = 0,
            elementWidth = size, elementHeight = size },
        initializeFrame = StyleAura(size, filter:find("HARMFUL") ~= nil, textSize),
    })
    c:Hide()
    return c
end

-- How a row flows (the container's flow layout): `axis` "horizontal" or
-- "vertical", growing `growX` "left" / "right" and `growY` "up" / "down"
-- from its corner (that corner is returned, to anchor the row by), `perLine`
-- icons before it wraps. The directions' names are read from the game's own
-- tables; without them the row keeps the game's default flow.
local function EnumValue(tbl, names)
    if type(tbl) ~= "table" then return nil end
    for _, want in ipairs(names) do
        for k, v in pairs(tbl) do
            if type(k) == "string" and k:lower() == want then return v end
        end
    end
end
local DIR_NAMES = {
    right = { "right", "forward", "positive", "normal" }, left = { "left", "reverse", "backward", "negative" },
    down = { "down", "forward", "positive", "normal" }, up = { "up", "reverse", "backward", "negative" },
}
function IMF.AuraFlow(c, axis, growX, growY, perLine, size, spacing)
    local corner = (growY == "up" and "BOTTOM" or "TOP") .. (growX == "left" and "RIGHT" or "LEFT")
    if not c then return corner end
    local key = table.concat({ axis, growX, growY, perLine or 0, size or 0, spacing or 0 }, "|")
    if c.flowKey == key then return corner end
    c.flowKey = key
    local util = _G.AnchorUtil
    local ax = util and EnumValue(util.FlowLayoutAxis, { axis == "vertical" and "vertical" or "horizontal" })
    local dirs = util and util.FlowDirection
    local h, v = EnumValue(dirs, DIR_NAMES[growX == "left" and "left" or "right"]),
        EnumValue(dirs, DIR_NAMES[growY == "up" and "up" or "down"])
    if ax ~= nil then pcall(c.SetFlowLayoutAxis, c, ax) end
    if h ~= nil and v ~= nil then pcall(c.SetFlowLayoutGrowthDirection, c, h, v) end
    pcall(c.SetFlowLayoutAnchorPoint, c, corner)
    if perLine and size then pcall(c.SetFlowLayoutMaximumLineSize, c, perLine * (size + (spacing or 2))) end
    return corner
end

-- A row shown for `unit` or hidden (unit nil). `fresh`: the token now names
-- someone else (a new target): the row is emptied and filled again, or the
-- old auras would stay alongside the new ones.
function IMF.AuraShow(c, unit, fresh)
    if not c then return end
    local on = unit and true or false
    if on and (fresh or c.unit ~= unit) then
        if c.unit then pcall(c.SetUnit, c, nil) end
        pcall(c.SetEnabled, c, false)
        pcall(c.SetUnit, c, unit)
        c.unit = unit
    end
    if c:IsShown() ~= on or fresh then
        c:SetShown(on)
        pcall(c.SetEnabled, c, on)
    end
    if not on then c.unit = nil end
end

-- The tooltip watch. A buff's tooltip under a parked cursor while you play on
-- the controller is hidden, whoever owns it: we learn a tooltip is a buff's
-- from the game filling it (post-hooks only, nothing changed), not from the
-- icon, so a frame we can't see popping it is caught too. The game's own buff
-- frame, while shown, keeps its tooltips (its gamepad browsing uses them).
IMF.gameAuraFrames = {}
local function Owned(owner, set)
    for _ = 1, 8 do
        if not owner then return false end
        if set[owner] then return true end
        local ok, parent = pcall(owner.GetParent, owner)
        owner = ok and parent or nil
    end
    return false
end
local function Describe(owner)
    local names = {}
    for _ = 1, 6 do
        if not owner then break end
        local ok, n = pcall(owner.GetDebugName or owner.GetName, owner)
        names[#names + 1] = (ok and type(n) == "string" and not Secret(n)) and n or "?"
        local okp, parent = pcall(owner.GetParent, owner)
        owner = okp and parent or nil
    end
    return table.concat(names, " < ")
end
local auraTip = false
IMF.lastAuraTip = nil
local function MarkAura()
    auraTip = true
    local ok, owner = pcall(GameTooltip.GetOwner, GameTooltip)
    IMF.lastAuraTip = ok and owner and Describe(owner) or "no owner"
end
if GameTooltip then
    for _, m in ipairs({ "SetUnitAura", "SetUnitBuff", "SetUnitDebuff", "SetUnitBuffByAuraInstanceID",
        "SetUnitDebuffByAuraInstanceID", "SetUnitAuraByAuraInstanceID", "SetPlayerBuff" }) do
        if type(GameTooltip[m]) == "function" and hooksecurefunc then
            pcall(hooksecurefunc, GameTooltip, m, MarkAura)
        end
    end
    local tdp = _G.TooltipDataProcessor
    local types = Enum and Enum.TooltipDataType
    if tdp and tdp.AddTooltipPostCall and types and types.UnitAura then
        pcall(tdp.AddTooltipPostCall, types.UnitAura, function(tip)
            if tip == GameTooltip then MarkAura() end
        end)
    end
    local function Clear() auraTip = false end
    pcall(GameTooltip.HookScript, GameTooltip, "OnHide", Clear)
    pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipCleared", Clear)
end
local tipWatch = CreateFrame("Frame")
tipWatch:SetScript("OnUpdate", function()
    local hide = false
    if GameTooltip and GameTooltip:IsShown() then
        local ok, owner = pcall(GameTooltip.GetOwner, GameTooltip)
        owner = ok and owner or nil
        local p = IMF.DB("player")
        local gameHidden = p.enabled and p.hideGameAuras
        local ofGame = owner and Owned(owner, IMF.gameAuraFrames)
        if ofGame then
            hide = gameHidden and true or false
        elseif (auraTip or (owner and IMF.ownAura[owner])) and IMF.OnController()
            and not IMF.DB("general").auraTooltips then
            hide = true
        end
    end
    if hide ~= tipWatch.hidden then
        tipWatch.hidden = hide
        IMF.FadeFor(GameTooltip, "auraTips", hide)
    end
end)

---------------------------------------------------------------------------
-- The game's experience and reputation bars, drawn at 0 while you'd rather
-- (the player frame has your experience)
---------------------------------------------------------------------------
local GB = IMF.Module("GameBars")
local GAME_XP = { "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer", "StatusTrackingBarManager",
    "MainMenuExpBar", "ReputationWatchBar", "MainMenuBarMaxLevelBar" }
function GB.Apply()
    local hide = IMF.DB("general").hideXPBar and true or false
    for _, n in ipairs(GAME_XP) do
        local f = _G[n]
        if f then IMF.FadeFor(f, "xpbar", hide) end
    end
end

---------------------------------------------------------------------------
-- /imf words
---------------------------------------------------------------------------
IMF.Command({ "sidebar", "toggle" }, function()
    if IMF.Sidebar and IMF.Sidebar.Toggle then IMF.Sidebar.Toggle() end
end, "/imf sidebar - collapse / expand the sidebar")
IMF.Command("test", function(rest)
    if (rest or ""):lower():find("^cool") then
        if IMF.GamepadBar and IMF.GamepadBar.TestCooldown then IMF.GamepadBar.TestCooldown() end
        return IMF.Print("Every bar button on an 8-second cooldown.")
    end
    if IMF.CastBar and IMF.CastBar.Demo then IMF.CastBar.Demo() end
    if IMF.PlayerFrame and IMF.PlayerFrame.Demo then IMF.PlayerFrame.Demo() end
    if IMF.Nameplates and IMF.Nameplates.Demo then IMF.Nameplates.Demo() end
    IMF.Print("Showing a test cast.")
end, "/imf test [cooldown] - a test cast on the cast bar, or a cooldown on every bar button")
IMF.Command({ "banner", "banners" }, function()
    if IMF.Banners and IMF.Banners.Demo then IMF.Banners.Demo() end
    if IMF.Timers and IMF.Timers.Demo then IMF.Timers.Demo() end
end, "/imf banner - one of each banner, and a breath bar")
IMF.Command({ "softicon", "prompt" }, function()
    if IMF.SoftTarget and IMF.SoftTarget.Probe then IMF.SoftTarget.Probe() end
    if IMF.Prompt then IMF.Prompt.Probe() end
end, "/imf softicon - the game's interact prompt over a target, and ours")
IMF.Command({ "signs", "sign" }, function()
    if IMF.Signs and IMF.Signs.Probe then IMF.Signs.Probe() end
end, "/imf signs - what the game says about your target's quests and loot")
IMF.Command({ "tracker", "notices" }, function()
    if IMF.Notices and IMF.Notices.Demo then IMF.Notices.Demo() end
    if IMF.Tracker and IMF.Tracker.Demo then IMF.Tracker.Demo() end
end, "/imf tracker - a buff notice and spell alerts, to see them")
IMF.Command("party", function(rest)
    if not IMF.PartyFrames then return end
    if rest and rest:match("probe") then IMF.PartyFrames.Probe() return end
    IMF.PartyFrames.Preview()
end, "/imf party - preview the party frames (you in every place); /imf party probe - the game's party pieces")
IMF.Command("arrow", function()
    if IMF.QuestArrow and IMF.QuestArrow.Probe then IMF.QuestArrow.Probe() end
end, "/imf arrow - where the arrow points and why")
IMF.Command({ "tooltip", "tip" }, function()
    IMF.Print("last buff tooltip came from: " .. tostring(IMF.lastAuraTip or "none yet"))
    IMF.Print("on the controller: " .. tostring(IMF.OnController()))
end, "/imf tooltip - what popped the last buff tooltip")

---------------------------------------------------------------------------
-- Login: old settings moved to new names, and a word if Immersion is on too
---------------------------------------------------------------------------
IMF.OnLogin(function()
    local db = _G.ImmersedForeverDB
    -- (0.4's two aura sizes are one now: the debuffs' carries over)
    local tg = db.target
    if tg and tg.debuffSize then
        tg.auraSize = tg.debuffSize
        tg.debuffSize, tg.buffSize = nil, nil
    end
    if db.plates and IMF.Nameplates then IMF.Nameplates.Upgrade(db.plates) end
    if tg and IMF.TargetFrame then IMF.TargetFrame.Upgrade(tg) end
    -- (0.8.0's bar had a smaller D-pad and tight tiles: 0.8.1's even layout)
    local bar = db.bar
    if bar and (bar.layout or 1) < 2 then
        if bar.faceSize == 34 and bar.dpadSize == 28 then bar.faceSize, bar.dpadSize = 32, 32 end
        if bar.gap == 70 then bar.gap = 60 end
        bar.layout = 2
    end
    -- (0.8.2: glyphs the size of the game's footer glyphs, spacing by the borders)
    if bar and (bar.layout or 1) < 3 then
        if bar.glyphSize == 28 then bar.glyphSize = 36 end
        if bar.spacing == 8 then bar.spacing = 4 end
        bar.layout = 3
    end
    -- (0.9.0: 0.8.1's step never ran for a bar saved by 0.8.0, its old sizes kept)
    if bar and (bar.layout or 1) < 4 then
        if bar.faceSize == 34 and bar.dpadSize == 28 then bar.faceSize, bar.dpadSize = 32, 32 end
        bar.layout = 4
    end
    -- (0.9.2: buffs and debuffs grow each their own way; the one shared setting carries over to both)
    local pl = db.player
    if pl and pl.auraAxis then
        for _, k in ipairs({ "buff", "debuff" }) do
            pl[k .. "Axis"], pl[k .. "GrowX"], pl[k .. "GrowY"] = pl.auraAxis, pl.auraGrowX or "auto", pl.auraGrowY or "auto"
        end
        pl.auraAxis, pl.auraGrowX, pl.auraGrowY = nil, nil, nil
    end
    -- (Lens 0.11: the banners' words bigger; old defaults move up)
    local bn = db.banners
    if bn and not bn.v2 then
        if bn.titleSize == 22 then bn.titleSize = 28 end
        if bn.textSize == 13 then bn.textSize = 16 end
        if bn.noticeSize == 15 then bn.noticeSize = 18 end
        if bn.noticeOffset == 165 then bn.noticeOffset = 175 end
        bn.v2 = true
    end
    if db.timers and db.timers.offset == 90 then db.timers.offset = 105 end
    -- (1.0.1: party frames and the tracker bigger; old defaults move up)
    if db.party and db.party.width == 120 and db.party.scale == 1.0 then
        db.party.width, db.party.scale, db.party.placed = 190, 1.25, false
    end
    if db.tracker and db.tracker.size == 30 then db.tracker.size = 40 end
    -- (0.3's chords are gone: their players move to the View double-tap)
    local sb = db.sidebar
    if sb and (sb.toggleChord == "lr_left" or sb.toggleChord == "lr_right" or sb.toggleChord == "sticks") then
        sb.toggleChord = "view_double"
    end
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("ImprovedForever_Immersion") then
        IMF.Print("Improved Forever: Immersion is also on. Turn off its quest arrow, cast bar and nameplates "
            .. "(or the module) so they don't show twice.")
    end
end)
