-- Satchel's make room list: what it offers, A twice destroys, the loot after
local T = ...
local IMF = T.IMF
local S = IMF.Satchel
local R, D = S.Room, S.Discard
local savedGet = _G.C_Container.GetContainerItemInfo

T.test("candidates: junk first, then the cheapest; kept rules hold", function()
    local savedBags = S.Junk.Bags
    local savedInfo = S.ItemInfo
    S.ItemInfo = function(link)
        return { classID = link == "food" and 0 or 15 }
    end
    S.Junk.Bags = function()
        return {
            { bag = 0, slot = 1, link = "dear", verdict = "vendor", value = 500, quality = 1, count = 1 },
            { bag = 0, slot = 2, link = "grey", verdict = "junk", value = 900, quality = 0, count = 1 },
            { bag = 0, slot = 3, link = "cheap", verdict = "vendor", value = 20, quality = 1, count = 1 },
            { bag = 0, slot = 4, link = "food", verdict = "vendor", value = 1, quality = 1, count = 5 },
            { bag = 0, slot = 5, link = "epic", verdict = "vendor", value = 2, quality = 4, count = 1 },
            { bag = 0, slot = 6, link = "kept", verdict = "keep", value = 0, quality = 1, count = 1 },
            { bag = 0, slot = 7, link = "busy", verdict = "junk", value = 1, quality = 0, count = 1, locked = true },
        }
    end
    local list = D.Candidates()
    S.Junk.Bags, S.ItemInfo = savedBags, savedInfo
    T.eq(#list, 3, "food, epic, kept and locked left out")
    T.eq(list[1].link, "grey", "junk first")
    T.eq(list[2].link, "cheap", "then the cheapest")
    T.eq(list[3].link, "dear", "then dearer")
end)

T.test("A twice destroys the pick, then the loot that didn't fit is taken", function()
    local savedCandidates = D.Candidates
    local pick = { bag = 1, slot = 4, link = "|cff9d9d9d|Hitem:2|h[Broken Fang]|h|r", name = "Broken Fang",
        count = 1, quality = 0, value = 3, why = "grey" }
    D.Candidates = function() return { pick } end
    _G.C_Container.GetContainerItemInfo = function(bag, slot)
        if bag == 1 and slot == 4 and pick then return { hyperlink = pick.link } end
    end
    local onCursor, deleted, looted = false, 0, {}
    _G.C_Container.PickupContainerItem = function() onCursor = true end
    _G.CursorHasItem = function() return onCursor end
    _G.ClearCursor = function() onCursor = false end
    _G.DeleteCursorItem = function() deleted = deleted + 1; onCursor = false end
    _G.GetNumLootItems = function() return 2 end
    _G.GetLootSlotLink = function(i) if i == 2 then return "|cffffffff|Hitem:3|h[Linen Cloth]|h|r" end end
    _G.GetLootSlotInfo = function() return 132889, "Linen Cloth", 2 end
    _G.LootSlot = function(i) looted[#looted + 1] = i end

    R.SetLootOpen(true)
    T.eq(#R.Waiting(), 1, "one item waiting (money left out)")
    T.ok(R.Open(), "opens out of a fight")
    T.eq(#R.list, 1, "the list")
    R.Press("A")
    T.eq(deleted, 0, "the first A only asks")
    T.eq(R.armed, pick, "armed")
    R.Press("DOWN")
    T.eq(R.armed, nil, "moving away disarms")
    R.Press("A")
    R.Press("A")
    T.eq(deleted, 1, "the second A destroys")
    T.eq(#looted, 0, "loot waits for the bags to say so")
    T.W.Fire("BAG_UPDATE_DELAYED")
    T.eq(looted[1], 2, "the waiting item taken")
    R.SetLootOpen(false)
    D.Candidates = savedCandidates
end)

T.test("an item that moved is not destroyed", function()
    local savedCandidates = D.Candidates
    local pick = { bag = 1, slot = 4, link = "old", count = 1, quality = 0, value = 3 }
    D.Candidates = function() return { pick } end
    _G.C_Container.GetContainerItemInfo = function() return { hyperlink = "something else" } end
    local deleted = 0
    _G.DeleteCursorItem = function() deleted = deleted + 1 end
    T.eq(R.Destroy(pick), false, "refused")
    T.eq(deleted, 0, "nothing destroyed")
    D.Candidates = savedCandidates
end)

_G.C_Container.GetContainerItemInfo = savedGet
