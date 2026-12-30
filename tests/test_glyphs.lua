-- Controller glyphs: the style picked, its button names without art, and
-- reading the game's own atlas names back
local T = ...
local IMF = T.IMF
local G = IMF.Glyphs

-- (no atlas in the client: the names show instead)
local function NoArt(fn)
    local saved = _G.C_Texture
    _G.C_Texture = { GetAtlasInfo = function() return nil end }
    local ok, err = pcall(fn)
    _G.C_Texture = saved
    if not ok then error(err, 2) end
end

local function Style(s, fn)
    local db = IMF.DB("glyphs")
    local was = db.style
    db.style = s
    local ok, err = pcall(fn)
    db.style = was
    if not ok then error(err, 2) end
end

T.test("a style you pick holds; automatic follows the game", function()
    Style("playstation", function() T.eq(G.Style(), "playstation", "picked") end)
    Style("switch", function() T.eq(G.Style(), "switch", "picked") end)
    Style("auto", function()
        local saved = _G.InputDeviceIconSetManager
        _G.InputDeviceIconSetManager = { GetActiveInputDeviceIconSet = function() return "Shapes" end }
        T.eq(G.Style(), "playstation", "the game says Shapes")
        _G.InputDeviceIconSetManager = { GetActiveInputDeviceIconSet = function() return "Reverse" end }
        T.eq(G.Style(), "switch", "the game says Reverse")
        _G.InputDeviceIconSetManager = saved
    end)
    Style("nonsense", function()
        local saved = _G.InputDeviceIconSetManager
        _G.InputDeviceIconSetManager = { GetActiveInputDeviceIconSet = function() return "Letters" end }
        T.eq(G.Style(), "xbox", "an unknown setting is automatic")
        _G.InputDeviceIconSetManager = saved
    end)
end)

T.test("without art, each style names its own buttons", function()
    NoArt(function()
        Style("playstation", function()
            T.eq(G.Markup("PAD1"), "[Cross]", "A")
            T.eq(G.Markup("PADRTRIGGER"), "[R2]", "RT")
            T.eq(G.Markup("PADFORWARD"), "[Options]", "Start")
        end)
        Style("xbox", function()
            T.eq(G.Markup("PAD4"), "[Y]", "Y")
            T.eq(G.Markup("PADBACK"), "[View]", "Back")
        end)
        Style("switch", function()
            -- (Nintendo's A sits where the others' B does)
            T.eq(G.Markup("PAD1"), "[B]", "the bottom button")
            T.eq(G.Markup("PADLTRIGGER"), "[ZL]", "LT")
        end)
    end)
end)

T.test("with art, a glyph comes out one size whatever the text around it", function()
    local saved = _G.C_Texture
    _G.C_Texture = { GetAtlasInfo = function(name) return name == "gamepad-ps-buttoncrox-normal" and {} or nil end }
    Style("playstation", function()
        T.eq(G.Atlas("PAD1"), "gamepad-ps-buttoncrox-normal", "atlas")
        local function Asked(text) return tonumber(G.Markup("PAD1", text):match("^|A:gamepad%-ps%-buttoncrox%-normal:(%d+):%1|a$")) end
        T.eq(Asked(14), G.SIZE, "in size 14 text")
        -- (the game draws it in proportion to the text)
        for size = 10, 19 do T.near(Asked(size) * size / 14, G.SIZE, 0.7, "drawn in size " .. size) end
        T.eq(Asked({ GetFont = function() return "font", 12, "" end }), Asked(12), "a font string's own size")
        T.eq(Asked({ GetFont = function() end }), Asked(12), "a font string without a font yet")
        T.eq(Asked(nil), Asked(12), "no size given")
        T.eq(G.Sized("PAD1", 31), "|A:gamepad-ps-buttoncrox-normal:31:31|a", "a size of its own")
    end)
    _G.C_Texture = saved
end)

T.test("an atlas of any style reads back as its key", function()
    T.eq(G.KeyOfAtlas("Gamepad_Shp_Cross_64"), "A", "PlayStation cross")
    T.eq(G.KeyOfAtlas("GAMEPAD-PS-BUTTONCROX-NORMAL"), "A", "any case")
    T.eq(G.KeyOfAtlas("not-a-glyph"), nil, "unknown")
    T.eq(G.KeyOfAtlas(nil), nil, "nil")
end)
