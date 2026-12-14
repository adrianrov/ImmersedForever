-- The reagent bag is in the bags Signet sells from; Buy's categories open
-- into the item subclasses (trade bags) and its results say what kind
local T = ...
local W, IMF = T.W, T.IMF
local Buy = IMF.Signet.Buy

T.test("the reagent bag counts as one of your bags", function()
    T.eq(#IMF.BagIDs(), 5, "backpack and four bags on a client without one")
    _G.NUM_REAGENTBAG_SLOTS = 1
    local ids = IMF.BagIDs()
    T.eq(#ids, 6, "and the reagent bag")
    T.eq(ids[6], 5, "bag 5")
    _G.NUM_REAGENTBAG_SLOTS = nil
end)

T.test("a whole class opens into its subclasses", function()
    local names = { [0] = "Bag", "Soul Bag", "Herb Bag", "Enchanting Bag" }
    rawset(C_Item, "GetItemSubClassInfo", function(class, sub) return class == 1 and names[sub] or nil end)
    local subs = Buy.Subs({ name = "Containers", filters = { { classID = 1 } } })
    T.eq(#subs, 4, "one per subclass")
    T.eq(subs[3].name, "Herb Bag", "herb bags")
    T.eq(subs[3].filters[1].subClassID, 2, "searched by subclass")
    T.eq(Buy.Subs({ name = "Bag", filters = { { classID = 1, subClassID = 0 } } }), nil, "a subclass has none")
    local game = { { name = "Bag" } }
    T.eq(Buy.Subs({ name = "Containers", subCategories = game }), game, "the game's own first")
end)

T.test("a bag's kind says its slots", function()
    rawset(C_TooltipInfo, "GetItemByID", function(id)
        return { lines = { { leftText = "Red Linen Bag" }, { leftText = id == 5762 and "8 Slot Bag" or "Soulbound" } } }
    end)
    _G.CONTAINER_SLOTS = "%d Slot %s"
    _G.INVTYPE_CHEST = "Chest"
    T.eq(Buy.Slots(5762), 8, "8 slots")
    T.eq(Buy.Kind({ itemID = 5762, classID = 1, subclassID = 0, subType = "Bag" }), "8-slot Bag", "kind")
    T.eq(Buy.Kind({ classID = 4, subclassID = 2, subType = "Leather", equipLoc = "INVTYPE_CHEST" }),
        "Leather Chest", "armour: type and slot")
    T.eq(Buy.Kind({ classID = 7, subType = "Cloth" }), "Cloth", "else the subclass")
    W.timers = {}
end)
