-- The button prompt the game floats over whoever or whatever you can
-- interact with (its soft target icon) drawn in your glyph style: the
-- game picks its own (an Xbox X even with a DualSense); after it does, the
-- same key's glyph in Immersed Forever's style takes its place. Read after
-- the game (a post-hook on its nameplate driver), only the icon's picture
-- changed, never on a forbidden nameplate (in instances the game keeps its own).
local IMF = ImmersedForever
local Secret = IMF.Secret

local ST = IMF.Module("SoftTarget")

local lastSeen    -- (what the game drew last, for /imf softicon)

local function Restyle(frame)
    if not IMF.DB("general").softTargetGlyph then return end
    if type(frame) ~= "table" or (frame.IsForbidden and frame:IsForbidden()) then return end
    local uf = frame.UnitFrame
    local icon = uf and uf.SoftTargetFrame and uf.SoftTargetFrame.Icon
    if type(icon) ~= "table" or not icon.IsShown or not icon:IsShown() then return end
    local atlas = icon.GetAtlas and icon:GetAtlas()
    local texture = icon.GetTexture and icon:GetTexture()
    lastSeen = tostring(atlas or texture)
    if Secret(atlas) or Secret(texture) then return end
    local key = IMF.Glyphs.KeyOfAtlas(atlas)
    if not key and type(texture) == "string" then
        key = IMF.Glyphs.KeyOfAtlas(texture:match("([^\\/]+)$"))
    end
    if not key then return end
    local mine = IMF.Glyphs.Atlas(key)
    if mine and mine ~= atlas then pcall(icon.SetAtlas, icon, mine) end
end

local driver = _G.NamePlateDriverFrame
if driver and hooksecurefunc and type(driver.UpdateSoftTargetIconInternal) == "function" then
    pcall(hooksecurefunc, driver, "UpdateSoftTargetIconInternal", function(_, frame) Restyle(frame) end)
end

function ST.Apply()
    -- (a style changed: the shown prompts again, through the plates there are)
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if ok and type(plates) == "table" then
        for _, p in ipairs(plates) do Restyle(p) end
    end
end

function ST.Probe()
    IMF.Print("soft target prompt: the game last drew " .. tostring(lastSeen or "nothing yet")
        .. "; restyle " .. (IMF.DB("general").softTargetGlyph and "on" or "off") .. ", style " .. IMF.Glyphs.Style())
end
