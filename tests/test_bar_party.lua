-- The gamepad bar on L1's party page: portraits drawn again (they can't be
-- copied), a raid marker keeps its corner of the sheet, a button the game
-- turned off is dimmed
local T = ...
local IMF = T.IMF
local B = IMF.GamepadBar

local function Rec()
    local r = { calls = {} }
    return setmetatable(r, { __index = function(_, k)
        return function(_, ...) r.calls[k] = { ... } end
    end })
end
local function Tile()
    local t = Rec()
    t.icon, t.empty, t.count, t.timer, t.lit, t.cd = Rec(), Rec(), Rec(), Rec(), Rec(), Rec()
    return t
end
local function Special(o)
    return {
        IsShown = function() return true end,
        GetAtlas = function() return o.atlas end,
        GetTexture = function() return o.texture end,
        GetTexCoord = function() return unpack(o.coords or { 0, 0, 0, 1, 1, 0, 1, 1 }) end,
    }
end
local function Native(o)
    return {
        IsShown = function() return true end,
        GetAlpha = function() return o.alpha or 1 end,
        GetAttribute = function(_, k) return (o.attrs or {})[k] end,
        SpecialActionIcon = o.special,
        icon = { IsShown = function() return false end },
    }
end

T.test("a party member's button draws their portrait", function()
    local savedE, savedP = _G.UnitExists, _G.SetPortraitTexture
    local drawn
    _G.UnitExists = function(u) return u == "party1" end
    _G.SetPortraitTexture = function(_, u) drawn = u end
    local n = Native({ attrs = { type = "target", unit = "party1" }, special = Special({ texture = 12345 }) })
    local has, texture, atlas, _, unit = B.Picture(n)
    T.eq(has, true, "has") T.eq(unit, "party1", "unit") T.eq(texture, nil, "no texture") T.eq(atlas, nil, "no atlas")
    local t = Tile()
    B.Mirror(t, n)
    _G.UnitExists, _G.SetPortraitTexture = savedE, savedP
    T.eq(drawn, "party1", "portrait drawn")
    T.eq(t.calls.SetAlpha[1], 1, "full")
end)

T.test("the raid marker keeps the game's crop", function()
    local n = Native({ special = Special({ texture = "Interface\\TargetingFrame\\UI-RaidTargetingIcons",
        coords = { 0.25, 0, 0.25, 0.25, 0.5, 0, 0.5, 0.25 } }), alpha = 0.3 })
    local t = Tile()
    B.Mirror(t, n)
    T.eq(t.icon.calls.SetTexCoord[1], 0.25, "left")
    T.eq(t.icon.calls.SetTexCoord[8], 0.25, "bottom")
    T.eq(t.calls.SetAlpha[1], 0.35, "dimmed: no target to mark")
end)

T.test("an icon is trimmed as before", function()
    local n = Native({ special = Special({ texture = "Interface\\Icons\\UI_Chat" }) })
    local t = Tile()
    B.Mirror(t, n)
    T.eq(t.icon.calls.SetTexCoord[1], 0.07, "trimmed")
end)

T.test("an empty party seat is dimmed", function()
    local n = Native({ attrs = { type = "target", unit = "party3" }, alpha = 0.3,
        special = { IsShown = function() return false end } })
    local t = Tile()
    B.Mirror(t, n)
    T.eq(t.calls.SetAlpha[1], 0.35, "dimmed")
end)
