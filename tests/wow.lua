-- A stand-in for the game, enough to load every addon file outside WoW and
-- test the parts that don't need the game. Anything not stubbed here
-- answers with a "whatever" object: any field, any call, returns another
-- one, so frame setup at load time goes through without a client.
local W = {}

local function Any(name)
    local t = {}
    return setmetatable(t, {
        __index = function(self, k)
            local v = Any(k)
            rawset(self, k, v)
            return v
        end,
        __call = function() return Any() end,
        __concat = function(a, b) return tostring(a) .. tostring(b) end,
        __tostring = function() return "<stub " .. tostring(name) .. ">" end,
    })
end
W.Any = Any

-- Frames keep their scripts and events, so tests can fire events
W.frames = {}
local Frame
function Frame(kind, name)
    local f = Any(name or kind)
    rawset(f, "CreateTexture", function() return Frame("Texture") end)
    rawset(f, "CreateFontString", function() return Frame("FontString") end)
    rawset(f, "CreateAnimationGroup", function() return Frame("AnimationGroup") end)
    rawset(f, "CreateAnimation", function() return Frame("Animation") end)
    local scripts, events = {}, {}
    rawset(f, "SetScript", function(self, what, fn) scripts[what] = fn end)
    rawset(f, "GetScript", function(self, what) return scripts[what] end)
    rawset(f, "HookScript", function(self, what, fn)
        local old = scripts[what]
        scripts[what] = function(...) if old then old(...) end fn(...) end
    end)
    rawset(f, "RegisterEvent", function(self, e) events[e] = true end)
    rawset(f, "RegisterUnitEvent", function(self, e) events[e] = true end)
    rawset(f, "UnregisterEvent", function(self, e) events[e] = nil end)
    rawset(f, "UnregisterAllEvents", function() for k in pairs(events) do events[k] = nil end end)
    rawset(f, "IsEventRegistered", function(self, e) return events[e] == true end)
    rawset(f, "IsShown", function() return false end)
    rawset(f, "IsVisible", function() return false end)
    rawset(f, "GetName", function() return name end)
    for _, k in ipairs({ "GetFrameLevel", "GetScale", "GetEffectiveScale", "GetAlpha", "GetValue" }) do
        rawset(f, k, function() return 1 end)
    end
    for _, k in ipairs({ "GetWidth", "GetHeight", "GetStringWidth", "GetStringHeight", "GetLeft", "GetRight", "GetTop", "GetBottom" }) do
        rawset(f, k, function() return 100 end)
    end
    rawset(f, "GetSize", function() return 100, 100 end)
    rawset(f, "GetCenter", function() return 50, 50 end)
    rawset(f, "GetNumPoints", function() return 0 end)
    rawset(f, "GetText", function() return "" end)
    rawset(f, "_events", events)
    rawset(f, "_scripts", scripts)
    W.frames[#W.frames + 1] = f
    if name then _G[name] = f end
    return f
end

function W.Fire(event, ...)
    for _, f in ipairs(W.frames) do
        local fn = f._events[event] and f._scripts.OnEvent
        if fn then fn(f, event, ...) end
    end
end

W.now = 1765400000           -- the clock time() answers; tests move it
W.timers = {}

-- Globals the addons feature-detect: other addons, absent unless a test adds them
local ABSENT = {
    Pawn = true, PawnVersion = true, PawnGetItemData = true, PawnGetSingleValueFromItem = true,
    PawnGetAllScalesEx = true, PawnIsInitialized = true, PawnShouldItemLinkHaveUpgradeArrow = true,
    PawnRegisterThirdPartyBag = true, PawnUnregisterThirdPartyBag = true,
    Auctionator = true, Questie = true, QuestieLoader = true, QuestieDB = true,
    ImprovedForever = true, EllesmereUI = true, BugGrabber = true,
    ImmersedForeverDB = true, ImmersedForeverCharDB = true, ImmersedForeverCreelChar = true,
    issecretvalue = true, UnitHealthPercent = true,
}

function W.Install()
    local G = _G
    G.time = function() return W.now end
    G.date = os.date
    G.GetTime = function() return W.now end
    G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
    G.tinsert, G.tremove = table.insert, table.remove
    G.strsplit = function(sep, s)
        local out = {}
        for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end
        return unpack(out)
    end
    G.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
    G.format, G.strfind, G.strmatch, G.gsub = string.format, string.find, string.match, string.gsub
    G.floor, G.ceil, G.max, G.min, G.abs = math.floor, math.ceil, math.max, math.min, math.abs
    G.hooksecurefunc = function() end
    G.CreateFrame = function(kind, name) return Frame(kind, name) end
    G.InCombatLockdown = function() return false end
    G.IsKeyDown = function() return false end
    G.GetRealmName = function() return "Testrealm" end
    G.UnitFactionGroup = function() return "Alliance" end
    G.UnitName = function() return "Tester" end
    G.UnitLevel = function() return 30 end
    G.UnitClass = function() return "Rogue", "ROGUE", 4 end
    G.GetMoney = function() return 0 end
    G.GetLocale = function() return "enUS" end
    G.GetBuildInfo = function() return "1.16.2", "0", "", 11602 end
    G.IsInInstance = function() return false, "none" end
    G.GetRealZoneText = function() return "Elwynn Forest" end
    G.C_Timer = {
        After = function(_, fn) W.timers[#W.timers + 1] = fn end,
        NewTimer = function(_, fn) W.timers[#W.timers + 1] = fn; return Any("timer") end,
        NewTicker = function() return Any("ticker") end,
    }
    G.C_AddOns = {
        IsAddOnLoaded = function() return false end,
        GetAddOnMetadata = function(_, field) if field == "Version" then return W.version end end,
        GetAddOnInfo = function(name) return name end,
        GetNumAddOns = function() return 0 end,
    }
    -- (bags: empty unless a test fills W.bags[bag][slot] = info)
    W.bags = {}
    G.C_Container = setmetatable({
        GetContainerNumSlots = function(bag) return W.bags[bag] and 16 or 0 end,
        GetContainerItemInfo = function(bag, slot) return W.bags[bag] and W.bags[bag][slot] end,
        GetContainerItemLink = function(bag, slot)
            local i = W.bags[bag] and W.bags[bag][slot]
            return i and i.hyperlink
        end,
        GetContainerItemQuestInfo = function() return { isQuestItem = false } end,
    }, { __index = function(t, k) local v = Any(k); rawset(t, k, v); return v end })
    G.SlashCmdList = {}
    G.NUM_CONTAINER_FRAMES, G.NUM_BAG_SLOTS = 13, 4
    G.Settings = Any("Settings")
    G.Settings.RegisterProxySetting = function()
        local s = Any("setting")
        s.GetVariableType = function() return "boolean" end
        return s
    end
    G.UIParent = Frame("Frame", "UIParent")
    G.GameTooltip = Frame("GameTooltip", "GameTooltip")
    setmetatable(G, {
        __index = function(t, k)
            if ABSENT[k] then return nil end
            local v = Any(k)
            rawset(t, k, v)
            return v
        end,
    })
end

-- Loads an addon's files in its TOC's order, as the game would
function W.LoadAddon(folder)
    local toc = assert(io.open(folder .. "/" .. folder .. ".toc"))
    local ns = {}
    for line in toc:lines() do
        line = line:gsub("\r", "")
        if line:match("^## Version:") then W.version = line:match("^## Version:%s*(.-)%s*$") end
        if line ~= "" and not line:match("^#") then
            local path = folder .. "/" .. line:gsub("\\", "/")
            if path:match("%.lua$") then
                local chunk = assert(loadfile(path))
                local ok, err = pcall(chunk, folder, ns)
                if not ok then error(path .. ": " .. tostring(err), 0) end
            end
        end
    end
    toc:close()
    return ns
end

return W
