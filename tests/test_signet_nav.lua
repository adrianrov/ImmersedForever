-- Signet's pad navigation: a focus move draws the rows built before (not
-- built again), a row the list scrolls under a still pointer doesn't take
-- the focus, and the pad's pointer is put away while the pad drives it
local T = ...
local W, IMF = T.W, T.IMF
local SG = IMF.Signet
local P = SG.Panel

T.test("Signet: moving the focus doesn't build the rows again", function()
    rawset(P.frame, "IsShown", function() return true end)
    local tab = P.Current()
    local rows = tab.Rows
    local built = 0
    tab.Rows = function()
        built = built + 1
        return { { kind = "header", text = "A" }, { kind = "item", id = "1", text = "one" },
            { kind = "item", id = "2", text = "two" }, { kind = "item", id = "3", text = "three" } }
    end
    P.state.filters = false
    P.Render()
    T.eq(built, 1, "built once")
    P.Focus(3, true)
    P.Focus(4, true)
    T.eq(built, 1, "still once after two moves")
    T.eq(P.Focused().id, "3", "on the third row")
    P.Render()
    T.eq(built, 2, "a full draw builds them")
    tab.Rows = rows
    rawset(P.frame, "IsShown", function() return false end)
end)

T.test("Signet: a still pointer doesn't take the focus; the pad's pointer is put away", function()
    local x, y = 100, 200
    local saved = { pos = rawget(_G, "GetCursorPosition"), is = rawget(_G, "IsGamePadCursorControlEnabled"),
        set = rawget(_G, "SetGamePadCursorControl") }
    local control = true
    _G.GetCursorPosition = function() return x, y end
    _G.IsGamePadCursorControlEnabled = function() return control end
    _G.SetGamePadCursorControl = function(on) control = on end
    P.PadPressed()
    T.eq(P.MouseMoved(), false, "the pointer hasn't moved since the press")
    T.eq(control, false, "the pad's pointer is put away")
    x = 140
    T.eq(P.MouseMoved(), true, "it moved: the mouse is choosing")
    P.PointerBack()
    T.eq(control, true, "given back as the panel closes")
    -- (kept when the setting says so)
    _G.ImmersedForeverDB.signet.padPointer = "keep"
    P.PadPressed()
    T.eq(control, true, "kept")
    _G.ImmersedForeverDB.signet.padPointer = "hide"
    P.PointerBack()
    _G.GetCursorPosition, _G.IsGamePadCursorControlEnabled, _G.SetGamePadCursorControl = saved.pos, saved.is, saved.set
end)
