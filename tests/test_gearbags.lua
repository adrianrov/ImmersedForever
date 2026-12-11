-- Lens's gear and bags banners: said once as it gets worse, again after a fix
local T = ...
local IMF = T.IMF
local BN = IMF.Banners

local shown
local function Capture()
    shown = {}
    BN.Show = function(b) shown[#shown + 1] = b end
end

T.test("gear: low, then broken, then fine again after a repair", function()
    local savedShow = BN.Show
    Capture()
    local dur = { [5] = { 50, 100 }, [7] = { 15, 75 } }
    _G.GetInventoryItemDurability = function(slot) local d = dur[slot]; if d then return d[1], d[2] end end
    _G.GetInventoryItemLink = function(_, slot) return slot == 7 and "|cffffffff|Hitem:1|h[Worn Leggings]|h|r" or nil end
    _G.GetInventoryItemTexture = function() return 134586 end
    BN.CheckGear(false)
    T.eq(#shown, 1, "said once")
    T.eq(shown[1].title, "Gear needs repair", "title")
    T.eq(shown[1].sub, "Worn Leggings: 20%", "the piece")
    BN.CheckGear(false)
    T.eq(#shown, 1, "not said again")
    dur[7] = { 0, 75 }
    BN.CheckGear(false)
    T.eq(#shown, 2, "said when it breaks")
    T.eq(shown[2].title, "Gear broken", "broken")
    dur[7] = { 75, 75 }
    BN.CheckGear(false)
    dur[7] = { 10, 75 }
    BN.CheckGear(false)
    T.eq(#shown, 3, "said again after a repair")
    BN.Show = savedShow
end)

T.test("bags: almost full, full, and Satchel's pick named", function()
    local savedShow = BN.Show
    Capture()
    local free = { [0] = 5 }
    local savedFree = _G.C_Container.GetContainerNumFreeSlots
    _G.C_Container.GetContainerNumFreeSlots = function(bag) return free[bag] or 0, 0 end
    BN.CheckBags(false)
    T.eq(#shown, 0, "5 free: nothing")
    free[0] = 2
    IMF.Satchel = IMF.Satchel or {}
    local savedDiscard = IMF.Satchel.Discard
    IMF.Satchel.Discard = { list = { { name = "Broken Fang" } } }
    BN.CheckBags(false)
    T.eq(#shown, 1, "2 free: said")
    T.eq(shown[1].sub, "2 slots free", "slots")
    T.eq(shown[1].extra, "Least worth keeping: Broken Fang (marked in your bags)", "Satchel's pick")
    free[0] = 0
    BN.CheckBags(false)
    T.eq(shown[2].title, "Bags full", "full")
    free[0] = 6
    BN.CheckBags(false)
    T.eq(#shown, 2, "room again: nothing said")
    IMF.Satchel.Discard = savedDiscard
    _G.C_Container.GetContainerNumFreeSlots = savedFree
    BN.Show = savedShow
end)
