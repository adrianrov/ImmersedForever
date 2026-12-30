-- Satchel: the bank on the pad. When the bank opens, a window in two
-- columns, your bags on the left and the bank on the right, one row per
-- item (every stack of it together), grouped (each group folds): what
-- your quests need first, then what you usually bank, reagents and trade
-- goods, gear, food and potions, recipes, the rest. Atop the bank: its bag
-- slots (on this game each is a bank tab: C_Bank), with a bag to put in an
-- empty one and the next to buy. Signet's buttons, as far as they fit:
--   D-pad up / down   move          D-pad left / right, L1 / R1   the other column
--   L2 / R2           the previous / next group
--   A                 move all of it to the other side; on a group: fold /
--                     unfold; on an empty bag slot: put a bag in; on the
--                     next bag slot: buy it (A twice)
--   X                 move one stack
--   Y                 bags: bank the usual (what you've banked before);
--                     bank: take what your quests need
--   L3                options: the order (by group, name, most, best), the
--                     game's clean up of either side, usually banked on /
--                     off, fold every group
--   R3                search by name (B clears it)
--   View              the item's tooltip
--   B                 leave it to the game's bank window (View brings it
--                     back; B there closes the bank)
-- Moving is the game's own right click (UseContainerItem), one stack a
-- step at the server's pace, each checked to still be where it was.
-- Out of a fight only: the pad's presses are lent to it while it's up.
-- The bank is read from the game's bank tabs where the client has them
-- (C_Bank), else the old bank bags; /imf satchel bank probe says which.
local IMF = ImmersedForever
local S = IMF.Satchel
local B = IMF.Module("SatchelBank")
S.Bank = B

IMF.RegisterDefaults({ satchel = { bank = true, bankHideGame = true, bankTip = true, bankOrder = "group" } })

B.ROWS = 10        -- (rows on the screen at once, in each column)
B.STEP = 0.2       -- (seconds between moves: the server's pace)
B.side = 1         -- 1 bags, 2 bank
B.focus = { 1, 1 } -- (the focused row in each column)
B.rows = { {}, {} }

local open = false   -- (the bank is open)

local function Glyph(k, text) return IMF.Glyphs.Markup(k, text or 13) end

---------------------------------------------------------------------------
-- Where things are: the bank's bags, the bank type, free slots
---------------------------------------------------------------------------
local function Slots(bag)
    local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
    return ok and IMF.Number(n) and n or 0
end

local function CharacterBankType()
    return Enum and type(Enum.BankType) == "table" and Enum.BankType.Character or nil
end
B.BankType = CharacterBankType

-- The bank's bags, by id, and how they were found: "tabs" (the game's bank
-- tabs, C_Bank) or "bags" (the old bank: its main slots, its bags, the
-- reagent bank)
function B.BagIDs()
    local ids = {}
    local kind = CharacterBankType()
    if kind and C_Bank and C_Bank.FetchPurchasedBankTabIDs then
        local ok, tabs = pcall(C_Bank.FetchPurchasedBankTabIDs, kind)
        if ok and type(tabs) == "table" then
            for _, id in ipairs(tabs) do
                if type(id) == "number" and Slots(id) > 0 then ids[#ids + 1] = id end
            end
        end
        if #ids > 0 then return ids, "tabs" end
    end
    local main = tonumber(_G.BANK_CONTAINER) or -1
    if Slots(main) > 0 then ids[#ids + 1] = main end
    local carried = IMF.BagIDs()
    local first = carried[#carried] + 1
    for i = 0, (tonumber(_G.NUM_BANKBAGSLOTS) or 7) - 1 do
        if Slots(first + i) > 0 then ids[#ids + 1] = first + i end
    end
    local reagent = tonumber(_G.REAGENTBANK_CONTAINER)
    if reagent and IsReagentBankUnlocked and IsReagentBankUnlocked() and Slots(reagent) > 0 then
        ids[#ids + 1] = reagent
    end
    return ids, #ids > 0 and "bags" or "none"
end

local function FreeIn(ids)
    local free, total = 0, 0
    for _, bag in ipairs(ids) do
        local n = Slots(bag)
        local ok, f, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
        if ok and IMF.Number(f) and (family == 0 or family == nil) then free, total = free + f, total + n end
    end
    return free, total
end
-- Free slots on a side (1 bags, 2 bank): free, total
function B.Free(side)
    if side == 2 then return FreeIn((B.BagIDs())) end
    return FreeIn(IMF.BagIDs())
end

---------------------------------------------------------------------------
-- What you usually bank: learned as you bank things here, per character
---------------------------------------------------------------------------
local function Usual() local c = S.Char(); c.banked = c.banked or {}; return c.banked end
function B.IsUsual(itemID) return itemID ~= nil and Usual()[itemID] == true end
function B.SetUsual(itemID, on)
    if not itemID then return end
    Usual()[itemID] = on and true or nil
end

---------------------------------------------------------------------------
-- The lists: one row per item, every stack of it together
---------------------------------------------------------------------------
local GROUPS = {
    { key = "quest", text = "For your quests" },
    { key = "usual", text = "Usually banked" },
    { key = "reagent", text = "Reagents and trade goods" },
    { key = "gear", text = "Gear" },
    { key = "consumable", text = "Food, potions and the like" },
    { key = "recipe", text = "Recipes" },
    { key = "other", text = "Everything else" },
}
B.GROUPS = GROUPS
local ORDER = {}
for i, g in ipairs(GROUPS) do ORDER[g.key] = i end

local function NameOf(link)
    return type(link) == "string" and link:match("%[(.-)%]") or "?"
end

-- The group of an item on a side, and the line under its name
local function Kind(it)
    local cls = it.classID
    local line = it.itemID and IMF.Game and IMF.Game.ReagentFor and IMF.Game.ReagentFor(it.itemID)
    if line then return "reagent", "a reagent for your " .. (IMF.Game.SkillName(line) or "profession") end
    if cls == 7 or cls == 5 then return "reagent" end
    if cls == 2 or cls == 4 then return "gear" end
    if cls == 0 then return "consumable" end
    if cls == 9 then return "recipe" end
    return "other"
end
local function Sort(it, side)
    local ok, reason = pcall(S.Quest.Reason, it.bag, it.slot, it.name, it.itemID)
    if ok and reason then return "quest", reason end
    if side == 1 and it.usual then return "usual", "you usually bank it" end
    local group, why = Kind(it)
    if it.usual and not why then why = "you usually bank it" end
    return group, why
end

-- Every item on a side: { key, itemID, link, name, icon, quality, count,
-- stacks = { { bag, slot, link, count } }, group, why, usual }
function B.Items(side)
    local ids = side == 2 and (B.BagIDs()) or IMF.BagIDs()
    local byKey, list = {}, {}
    for _, bag in ipairs(ids) do
        for slot = 1, Slots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local link = info and info.hyperlink
            if link then
                local it = S.ItemInfo(link)
                local stackable = it and IMF.Number(it.stack) and it.stack > 1
                local key = (stackable and info.itemID) and ("id:" .. info.itemID) or link
                local e = byKey[key]
                if not e then
                    e = { key = key, itemID = info.itemID, link = link, name = it and it.name or NameOf(link),
                        icon = info.iconFileID, quality = it and it.quality or info.quality or 1, count = 0,
                        stacks = {}, classID = it and it.classID, bag = bag, slot = slot }
                    e.usual = B.IsUsual(e.itemID)
                    byKey[key] = e
                    list[#list + 1] = e
                end
                local n = info.stackCount or 1
                e.count = e.count + n
                e.stacks[#e.stacks + 1] = { bag = bag, slot = slot, link = link, count = n }
            end
        end
    end
    for _, e in ipairs(list) do e.group, e.why = Sort(e, side) end
    table.sort(list, function(a, b)
        if a.group ~= b.group then return ORDER[a.group] < ORDER[b.group] end
        if a.name ~= b.name then return a.name < b.name end
        return a.key < b.key
    end)
    return list
end

-- (the list's order: "group" (default), "name", "count" (most first),
-- "quality" (best first); folds per character, by side and group)
local ORDERS = { { "group", "By group" }, { "name", "By name" }, { "count", "Most first" }, { "quality", "Best first" } }
B.ORDERS = ORDERS
local function Order() return IMF.DB("satchel").bankOrder or "group" end
local function Folds() local c = S.Char(); c.bankFold = c.bankFold or {}; return c.bankFold end
function B.Folded(side, key) return Folds()[side .. ":" .. key] == true end
function B.SetFolded(side, key, on) Folds()[side .. ":" .. key] = on and true or nil end

B.search = ""
local function Matches(it)
    local q = B.search
    if q == "" then return true end
    return (it.name or ""):lower():find(q:lower(), 1, true) ~= nil
end

local SORTS = {
    name = function(a, b) if a.name ~= b.name then return a.name < b.name end return a.key < b.key end,
    count = function(a, b) if a.count ~= b.count then return a.count > b.count end return a.name < b.name end,
    quality = function(a, b)
        if (a.quality or 1) ~= (b.quality or 1) then return (a.quality or 1) > (b.quality or 1) end
        return a.name < b.name
    end,
}

-- The rows of a side: headers (kind "header": key, text, n, folded), items
-- (kind "item": it) and, on the bank's side, its bag slots (kind "bagslot")
function B.Rows(side)
    local rows = {}
    if side == 2 and B.search == "" then
        local slots = B.BagSlots()
        if #slots > 0 then
            local folded = B.Folded(2, "bags")
            local owned = 0
            for _, s in ipairs(slots) do if s.state ~= "buy" then owned = owned + 1 end end
            rows[#rows + 1] = { kind = "header", key = "bags", n = owned, folded = folded,
                text = ("Bank bags (%d of %d)"):format(owned, B.maxBags or owned) }
            if not folded then
                for _, s in ipairs(slots) do rows[#rows + 1] = { kind = "bagslot", slot = s } end
            end
        end
    end
    local items = {}
    for _, it in ipairs(B.Items(side)) do if Matches(it) then items[#items + 1] = it end end
    local order = Order()
    if order ~= "group" and SORTS[order] then
        table.sort(items, SORTS[order])
        for _, it in ipairs(items) do rows[#rows + 1] = { kind = "item", it = it } end
        return rows
    end
    local counts = {}
    for _, it in ipairs(items) do counts[it.group] = (counts[it.group] or 0) + 1 end
    local last, folded
    for _, it in ipairs(items) do
        if it.group ~= last then
            last = it.group
            folded = B.search == "" and B.Folded(side, it.group)
            rows[#rows + 1] = { kind = "header", key = it.group, n = counts[it.group], folded = folded,
                text = GROUPS[ORDER[it.group]].text }
        end
        if not folded then rows[#rows + 1] = { kind = "item", it = it } end
    end
    return rows
end

---------------------------------------------------------------------------
-- The bank's bag slots (this game: each is a bank tab, the first is the
-- bank itself): what's in each, a bag to put in, the next one to buy
---------------------------------------------------------------------------
B.maxBags = nil
local function TabBag() return Enum and type(Enum.BagIndex) == "table" and tonumber(Enum.BagIndex.Characterbanktab) or -2 end
local function TabContainer(n)
    local first = Enum and type(Enum.BagIndex) == "table" and tonumber(Enum.BagIndex.CharacterBankTab_1) or 6
    return first + n - 1
end

-- The best empty bag you carry, to put in a bank bag slot: bag, slot, name, icon
function B.SpareBag()
    local best
    for _, bag in ipairs(IMF.BagIDs()) do
        for slot = 1, Slots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local it = info and info.hyperlink and S.ItemInfo(info.hyperlink)
            if it and it.classID == 1 and (it.subclassID == 0 or it.subclassID == nil) and not info.isLocked then
                local q = it.quality or 1
                if not best or q > best.quality or (q == best.quality and (it.name or "") < best.name) then
                    best = { bag = bag, slot = slot, name = it.name or NameOf(info.hyperlink), icon = info.iconFileID,
                        quality = q, link = info.hyperlink }
                end
            end
        end
    end
    return best
end

-- { { n, state = "bag" | "empty" | "buy", name, icon, quality, slots, cost, canAfford } }
function B.BagSlots()
    local kind = CharacterBankType()
    if not (kind and C_Bank and C_Bank.FetchMaxNumBankTabs and C_Bank.FetchPurchasedBankTabData) then return {} end
    local okM, max = pcall(C_Bank.FetchMaxNumBankTabs, kind)
    local okD, data = pcall(C_Bank.FetchPurchasedBankTabData, kind)
    if not (okM and IMF.Number(max) and okD and type(data) == "table") then return {} end
    B.maxBags = math.max(0, max - 1)
    local out = {}
    for n = 2, max do
        if data[n] then
            local info = C_Container.GetContainerItemInfo(TabBag(), n)
            if info and info.hyperlink then
                local it = S.ItemInfo(info.hyperlink)
                out[#out + 1] = { n = n, state = "bag", name = it and it.name or NameOf(info.hyperlink),
                    icon = info.iconFileID, quality = it and it.quality or 1, slots = Slots(TabContainer(n)),
                    link = info.hyperlink }
            else
                out[#out + 1] = { n = n, state = "empty" }
            end
        else
            local okN, nextTab = pcall(C_Bank.FetchNextPurchasableBankTabData, kind)
            if okN and type(nextTab) == "table" then
                out[#out + 1] = { n = n, state = "buy", cost = nextTab.tabCost, canAfford = nextTab.canAfford }
            end
            break
        end
    end
    return out
end

-- A spare bag of yours into an empty bank bag slot
function B.PutBag(slot)
    local spare = B.SpareBag()
    if not spare then B.message = "You carry no empty bag to put in." return false end
    if CursorHasItem and CursorHasItem() then ClearCursor() end
    C_Container.PickupContainerItem(spare.bag, spare.slot)
    if not (CursorHasItem and CursorHasItem()) then return false end
    C_Container.PickupContainerItem(TabBag(), slot.n)
    if CursorHasItem and CursorHasItem() then
        ClearCursor()
        B.message = "The game wouldn't take that bag there."
        return false
    end
    B.message = ("%s is now a bank bag."):format(spare.name)
    return true
end

-- The next bank bag slot, bought (A twice)
function B.BuySlot(slot)
    if not slot.canAfford then B.message = "Not enough money for the next bag slot." return false end
    local ok = pcall(C_Bank.PurchaseBankTab, CharacterBankType())
    B.message = ok and ("Bought a bank bag slot for %s."):format(S.Money(slot.cost or 0)) or "The game didn't sell it."
    return ok
end

---------------------------------------------------------------------------
-- Moving: a queue of stacks, one a step
---------------------------------------------------------------------------
local queue, ticker = {}, CreateFrame("Frame")
ticker:Hide()
B.message = nil
local moved = { stacks = 0, names = {}, order = {} }

local function Say(text)
    B.message = text
    if B.IsOpen() then B.Render() end
end

local function Finish(why)
    wipe(queue)
    ticker:Hide()
    if moved.stacks > 0 then
        local names = {}
        for _, n in ipairs(moved.order) do names[#names + 1] = n end
        local what = #names == 1 and names[1] or (#names .. " kinds of item")
        Say(("Moved %s (%d %s)%s"):format(what, moved.stacks, moved.stacks == 1 and "stack" or "stacks",
            why and (". " .. why) or "."))
    elseif why then
        Say(why)
    end
    moved = { stacks = 0, names = {}, order = {} }
end

function B.Busy() return #queue > 0 end

local function Step()
    local job = queue[1]
    if not job then return Finish() end
    if not open then return Finish("Stopped: the bank closed.") end
    if IMF.InCombat() then return Finish("Stopped: a fight began.") end
    local info = C_Container.GetContainerItemInfo(job.bag, job.slot)
    if not info or info.hyperlink ~= job.link then
        table.remove(queue, 1)   -- (gone or moved: the rest go on)
        if #queue == 0 then Finish() end
        return
    end
    if info.isLocked then
        job.waits = (job.waits or 0) + 1
        if job.waits > 10 then table.remove(queue, 1) end
        if #queue == 0 then Finish() end
        return
    end
    if B.Free(job.toBank and 2 or 1) < 1 then
        return Finish(job.toBank and "The bank is full." or "Your bags are full.")
    end
    table.remove(queue, 1)
    if CursorHasItem and CursorHasItem() then ClearCursor() end
    local ok = pcall(C_Container.UseContainerItem, job.bag, job.slot, nil, job.toBank and CharacterBankType() or nil)
    if ok then
        moved.stacks = moved.stacks + 1
        if not moved.names[job.name] then
            moved.names[job.name] = true
            moved.order[#moved.order + 1] = job.name
        end
    end    if #queue == 0 then Finish() end
end
B.Step = Step

local wait = 0
ticker:SetScript("OnUpdate", function(self, elapsed)
    wait = wait - elapsed
    if wait > 0 then return end
    wait = B.STEP
    Step()
end)

-- it: an item of B.Items(side); toBank: which way; one: a stack only
function B.Move(it, toBank, one)
    if not (it and open) or IMF.InCombat() then return 0 end
    local n = 0
    for _, st in ipairs(it.stacks) do
        local dup = false
        for _, q in ipairs(queue) do
            if q.bag == st.bag and q.slot == st.slot then dup = true break end
        end
        if not dup then
            queue[#queue + 1] = { bag = st.bag, slot = st.slot, link = st.link, toBank = toBank, name = it.name }
            n = n + 1
        end
        if one then break end
    end
    if n > 0 and not ticker:IsShown() then
        wait = 0
        B.message = nil
        ticker:Show()
    end
    return n
end

-- (items: a side's B.Items, or by default read afresh)
-- Bags: what you usually bank (never what a quest needs)
function B.UsualInBags(items)
    local out = {}
    for _, it in ipairs(items or B.Items(1)) do
        if it.usual and it.group ~= "quest" then out[#out + 1] = it end
    end
    return out
end
-- Bank: what your quests need
function B.QuestInBank(items)
    local out = {}
    for _, it in ipairs(items or B.Items(2)) do
        if it.group == "quest" then out[#out + 1] = it end
    end
    return out
end
-- (the items of the rows on screen)
local function Shown(side)
    local out = {}
    for _, r in ipairs(B.rows[side]) do if r.kind == "item" then out[#out + 1] = r.it end end
    return out
end

---------------------------------------------------------------------------
-- The window: parented to nothing, so it stays when the interface is hidden
---------------------------------------------------------------------------
local ROW_H, COL_W, PAD, HEAD, FOOT, TITLE = 36, 380, 12, 62, 64, 26
local frame, buttons = nil, {}
local cols = {}
local searchBox
B.armed = nil      -- (the bag slot A was pressed on once: the next A buys it)
B.options = nil    -- (L3's list is open: the focused line)

local function Accent() return IMF.Color(IMF.DB("menu").accent, "gold") end
local function QualityColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end
local EMPTY_BAG = "Interface\\PaperDoll\\UI-Backpack-EmptySlot"
local LOCKED = "Interface\\Buttons\\LockButton-Locked-Up"

-- The game's own bank art (its vault look) where this client has it, else
-- a plain stand-in: true when the atlas was set
local function Atlas(tex, name)
    if not (tex.SetAtlas and C_Texture and C_Texture.GetAtlasInfo) then return false end
    local ok, info = pcall(C_Texture.GetAtlasInfo, name)
    if not (ok and type(info) == "table") then return false end
    return pcall(tex.SetAtlas, tex, name) == true
end
B.Atlas = Atlas
local function NewFrame(kind, name, parent, template)
    if template then
        local ok, f = pcall(CreateFrame, kind, name, parent, template)
        if ok and f then return f end
    end
    return CreateFrame(kind, name, parent)
end
-- (a focus band: the accent fading to the right, a bright edge on its left)
local function Band(row, r, g, b, a)
    local ok = a > 0 and CreateColor and pcall(row.bg.SetGradient, row.bg, "HORIZONTAL",
        CreateColor(r, g, b, a), CreateColor(r, g, b, a * 0.1))
    -- (the gradient is the band's colour itself: no vertex colour over it,
    -- which washed the focused row out to a pale grey)
    if not ok then row.bg:SetVertexColor(r, g, b, a) end
    row.edge:SetShown(a >= 0.25)
    row.edge:SetVertexColor(r, g, b, 1)
end

local function Row(col, i)
    local row = CreateFrame("Button", nil, col)
    row:SetSize(COL_W, ROW_H)
    row:SetPoint("TOPLEFT", 0, -HEAD - (i - 1) * ROW_H)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bg:SetTexture(IMF.WHITE)
    row.edge = row:CreateTexture(nil, "BORDER")
    row.edge:SetTexture(IMF.WHITE)
    row.edge:SetWidth(2)
    row.edge:SetPoint("TOPLEFT")
    row.edge:SetPoint("BOTTOMLEFT")
    row.edge:Hide()
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ROW_H - 10, ROW_H - 10)
    row.icon:SetPoint("LEFT", 8, 0)
    -- (the game's bank slot frame round the icon, and its quality's colour)
    -- (under the icon: drawn over it, the frame's grey middle dimmed it)
    row.rim = row:CreateTexture(nil, "BORDER", nil, 2)
    row.rim:SetPoint("TOPLEFT", row.icon, "TOPLEFT", -5, 5)
    row.rim:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 5, -5)
    if not Atlas(row.rim, "bank-frame-item-slotframe") then row.rim:Hide(); row.rim.none = true end
    row.quality = row:CreateTexture(nil, "OVERLAY", nil, 2)
    row.quality:SetAllPoints(row.icon)
    if row.quality:SetTexture("Interface\\Common\\WhiteIconFrame") == false then row.quality.none = true end
    row.quality:Hide()
    row.rule = row:CreateTexture(nil, "BORDER")
    row.rule:SetTexture(IMF.WHITE)
    row.rule:SetHeight(1)
    row.rule:SetPoint("BOTTOMLEFT", 4, 2)
    row.rule:SetPoint("BOTTOMRIGHT", -4, 2)
    row.rule:Hide()
    row.label = IMF.Text(row, IMF.FONT_PLAIN, 14)
    row.label:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, 0)
    row.label:SetPoint("RIGHT", row, "RIGHT", -60, 0)
    row.label:SetJustifyH("LEFT")
    row.why = IMF.Text(row, IMF.FONT_PLAIN, 11)
    row.why:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 10, 0)
    row.why:SetPoint("RIGHT", row, "RIGHT", -60, 0)
    row.why:SetJustifyH("LEFT")
    row.count = IMF.Text(row, IMF.FONT_PLAIN, 14)
    row.count:SetPoint("RIGHT", -8, 0)
    -- (a group's fold button: the game's plus / minus, as in Signet)
    row.toggle = row:CreateTexture(nil, "ARTWORK")
    row.toggle:SetSize(16, 16)
    row.toggle:SetPoint("BOTTOMLEFT", 4, 6)
    row.toggle:Hide()
    row.head = IMF.Text(row, IMF.FONT, 14)
    row.head:SetPoint("BOTTOMLEFT", 26, 7)
    row:SetScript("OnClick", function(self, mouse)
        if not self.index then return end
        B.side, B.focus[col.side] = col.side, self.index
        B.Press(mouse == "RightButton" and "X" or "A")
    end)
    col.rows[i] = row
    return row
end

-- (the first row shown, so the focus stays on screen)
local col_first = { 1, 1 }
local function First(side, n)
    local f = B.focus[side]
    local first = col_first[side]
    if f < first then first = f end
    if f > first + B.ROWS - 1 then first = f - B.ROWS + 1 end
    first = math.max(1, math.min(first, math.max(1, n - B.ROWS + 1)))
    return first
end

function B.FocusedRow(side)
    side = side or B.side
    return B.rows[side][B.focus[side]]
end
function B.Focused(side)
    local r = B.FocusedRow(side)
    return r and r.kind == "item" and r.it or nil
end

-- (the icon's frame: the game's slot frame, tinted by its quality)
local function Rim(row, quality, show)
    if not row.rim.none then row.rim:SetShown(show) end
    local q = show and not row.quality.none and quality and quality > 1
    row.quality:SetShown(q and true or false)
    if q then row.quality:SetVertexColor(QualityColor(quality)) end
end

local function DrawHeader(row, e, focused, r, g, b)
    row.icon:Hide(); row.label:SetText(""); row.why:SetText("")
    Rim(row, nil, false)
    row.rule:Show()
    local ok = CreateColor and pcall(row.rule.SetGradient, row.rule, "HORIZONTAL", CreateColor(r, g, b, 0.8), CreateColor(r, g, b, 0))
    if not ok then row.rule:SetVertexColor(r, g, b, 0.5) end
    row.head:SetText(e.text)
    row.toggle:SetTexture(e.folded and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
    row.toggle:Show()
    row.head:SetTextColor(r, g, b)
    row.count:SetText(e.n and e.n > 0 and ("(%d)"):format(e.n) or "")
    row.count:SetTextColor(0.75, 0.75, 0.75)
    Band(row, r, g, b, focused and 0.3 or 0)
end

local function DrawSlot(row, s, focused, r, g, b)
    row.head:SetText("")
    row.toggle:Hide()
    row.rule:Hide()
    row.icon:Show()
    Rim(row, s.state == "bag" and s.quality or nil, true)
    row.count:SetText("")
    row.why:SetTextColor(0.7, 0.7, 0.7)
    row.label:SetTextColor(1, 1, 1)
    if s.state == "bag" then
        row.icon:SetTexture(s.icon)
        row.label:SetText(s.name or "?")
        row.label:SetTextColor(QualityColor(s.quality))
        row.why:SetText(("%d slots"):format(s.slots or 0))
    elseif s.state == "empty" then
        row.icon:SetTexture(EMPTY_BAG)
        row.label:SetText("Empty bag slot")
        local spare = B.SpareBag()
        row.why:SetText(spare and ("%s puts in your %s"):format(Glyph("PAD1", 11), spare.name) or "Carry an empty bag to put one in")
    else
        if not Atlas(row.icon, "bankslot-icon-lock") then row.icon:SetTexture(LOCKED) end
        row.label:SetText("Buy a bag slot")
        local armed = B.armed == s.n
        if armed then
            row.why:SetText(("%s again: buy it for %s"):format(Glyph("PAD1", 11), S.Money(s.cost or 0)))
            row.why:SetTextColor(1, 0.35, 0.25)
        elseif s.canAfford == false then
            row.why:SetText(S.Money(s.cost or 0) .. " (not enough money)")
            row.why:SetTextColor(1, 0.35, 0.25)
        else
            row.why:SetText(S.Money(s.cost or 0))
        end
    end
    Band(row, r, g, b, focused and 0.35 or 0)
end

local function DrawItem(row, it, focused, faint, r, g, b)
    row.head:SetText("")
    row.toggle:Hide()
    row.rule:Hide()
    row.icon:Show()
    row.icon:SetTexture(it.icon)
    Rim(row, it.quality, true)
    row.label:SetText(it.name or "?")
    row.label:SetTextColor(QualityColor(it.quality))
    local why = it.why or ""
    if #it.stacks > 1 then why = (why ~= "" and (why .. ", ") or "") .. #it.stacks .. " stacks" end
    row.why:SetText(why)
    if it.group == "quest" then row.why:SetTextColor(1, 0.5, 0.1) else row.why:SetTextColor(0.7, 0.7, 0.7) end
    row.count:SetText(it.count > 1 and ("x" .. it.count) or "")
    row.count:SetTextColor(1, 1, 1)
    Band(row, r, g, b, focused and 0.35 or (faint and 0.12 or 0))
end

local function DrawColumn(side)
    local col = cols[side]
    local rows = B.rows[side]
    local active = side == B.side and not B.options
    local r, g, b = Accent()
    local first = First(side, #rows)
    col_first[side] = first
    local free, total = B.Free(side)
    col.title:SetText(side == 1 and "Your bags" or "Bank")
    if side == B.side then col.title:SetTextColor(r, g, b) else col.title:SetTextColor(0.75, 0.75, 0.75) end
    col.free:SetText(("%d of %d slots free"):format(free, total))
    local shown = math.min(B.ROWS, #rows)
    for i = 1, math.max(shown, #col.rows) do
        local row = col.rows[i] or (i <= shown and Row(col, i))
        local index = first + i - 1
        local e = i <= shown and rows[index]
        if row then
            row:SetShown(e and true or false)
            row.index = e and index or nil
            local focused = active and index == B.focus[side]
            if e and e.kind == "header" then DrawHeader(row, e, focused, r, g, b)
            elseif e and e.kind == "bagslot" then DrawSlot(row, e.slot, focused, r, g, b)
            elseif e then DrawItem(row, e.it, focused, index == B.focus[side], r, g, b) end
        end
    end
    if #rows == 0 then
        local text
        if B.search ~= "" then text = ('Nothing called "%s" here.'):format(B.search)
        elseif side == 1 then text = "Nothing in your bags."
        elseif (select(2, B.BagIDs())) == "none" then text = "No bank slots yet:\nbuy a tab in the game's bank."
        else text = "The bank is empty." end
        col.empty:SetText(text)
        col.empty:Show()
    else
        col.empty:Hide()
    end
end

local function Tooltip()
    if not GameTooltip then return end
    local row = B.FocusedRow()
    local it = row and (row.kind == "item" and row.it or row.kind == "bagslot" and row.slot.state == "bag" and row.slot)
    if not (frame and frame:IsShown() and IMF.DB("satchel").bankTip and it and not B.options) then
        if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
        return
    end
    GameTooltip:SetOwner(frame, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    if B.side == 1 then GameTooltip:SetPoint("TOPRIGHT", frame, "TOPLEFT", -6, 0)
    else GameTooltip:SetPoint("TOPLEFT", frame, "TOPRIGHT", 6, 0) end
    -- (the old bank's own slots, bag -1, aren't a bag to the tooltip: the link)
    local st = it.stacks and it.stacks[1]
    local ok = st and st.bag >= 0 and pcall(GameTooltip.SetBagItem, GameTooltip, st.bag, st.slot)
    if not ok then pcall(GameTooltip.SetHyperlink, GameTooltip, it.link) end
    GameTooltip:Show()
end

---------------------------------------------------------------------------
-- L3: the options (Signet's "filters and options" button)
---------------------------------------------------------------------------
function B.OptionLines()
    local lines = {}
    local order = Order()
    local name = "By group"
    for _, o in ipairs(ORDERS) do if o[1] == order then name = o[2] end end
    lines[#lines + 1] = { key = "order", text = ("Order:  %s  %s  %s"):format(Glyph("PADDLEFT", 14), name, Glyph("PADDRIGHT", 14)) }
    lines[#lines + 1] = { key = "cleanBags", text = "Clean up your bags (the game's sort)" }
    lines[#lines + 1] = { key = "cleanBank", text = "Clean up the bank (the game's sort)" }
    local it = B.Focused()
    if it and it.itemID then
        lines[#lines + 1] = { key = "usual", text = ("%s: %s"):format(it.name, it.usual and "stop calling it usually banked" or "usually banked (Y banks it)") }
    end
    local anyOpen = false
    for _, r in ipairs(B.rows[B.side]) do if r.kind == "header" and not r.folded then anyOpen = true end end
    lines[#lines + 1] = { key = anyOpen and "foldAll" or "unfoldAll", text = anyOpen and "Fold every group on this side" or "Unfold every group on this side" }
    return lines
end

local function CleanUp(side)
    local ok
    if side == 1 then
        ok = C_Container.SortBags and pcall(C_Container.SortBags)
    elseif C_Container.SortBank and CharacterBankType() then
        ok = pcall(C_Container.SortBank, CharacterBankType())
    elseif C_Container.SortBankBags then
        ok = pcall(C_Container.SortBankBags)
    elseif _G.SortBankBags then
        ok = pcall(_G.SortBankBags)
    end
    B.message = ok and (side == 1 and "Cleaning up your bags..." or "Cleaning up the bank...") or "The game has no clean up for that here."
end

local function CycleOrder(dir)
    local s, i = IMF.DB("satchel"), 1
    for k, o in ipairs(ORDERS) do if o[1] == Order() then i = k end end
    s.bankOrder = ORDERS[(i - 1 + dir) % #ORDERS + 1][1]
end

local function Option(name)
    local lines = B.OptionLines()
    B.options = math.max(1, math.min(B.options or 1, #lines))
    local line = lines[B.options]
    if name == "B" or name == "L3" then B.options = nil
    elseif name == "UP" then B.options = B.options <= 1 and #lines or B.options - 1
    elseif name == "DOWN" then B.options = B.options >= #lines and 1 or B.options + 1
    elseif line.key == "order" and (name == "LEFT" or name == "RIGHT" or name == "A") then
        CycleOrder(name == "LEFT" and -1 or 1)
        return B.Refresh()
    elseif name == "A" then
        if line.key == "cleanBags" then CleanUp(1)
        elseif line.key == "cleanBank" then CleanUp(2)
        elseif line.key == "usual" then
            local it = B.Focused()
            B.SetUsual(it.itemID, not it.usual)
            B.message = (B.IsUsual(it.itemID) and "%s: usually banked. Y banks it with the rest."
                or "%s: no longer usually banked."):format(it.name)
        elseif line.key == "foldAll" or line.key == "unfoldAll" then
            for _, r in ipairs(B.rows[B.side]) do
                if r.kind == "header" then B.SetFolded(B.side, r.key, line.key == "foldAll") end
            end
        end
        B.options = nil
        return B.Refresh()
    end
    B.Render()
end

local function DrawOptions()
    local o = frame.opts
    if not B.options then o:Hide() return end
    local lines = B.OptionLines()
    B.options = math.max(1, math.min(B.options, #lines))
    local r, g, b = Accent()
    for i = 1, math.max(#lines, #o.lines) do
        local l = o.lines[i]
        if not l then
            l = CreateFrame("Frame", nil, o)
            l:SetSize(360, 28)
            l:SetPoint("TOP", 0, -36 - (i - 1) * 28)
            l.bg = l:CreateTexture(nil, "BACKGROUND")
            l.bg:SetAllPoints()
            l.bg:SetTexture(IMF.WHITE)
            l.text = IMF.Text(l, IMF.FONT_PLAIN, 14)
            l.text:SetPoint("LEFT", 10, 0)
            o.lines[i] = l
        end
        l:SetShown(lines[i] ~= nil)
        if lines[i] then
            l.text:SetText(lines[i].text)
            l.bg:SetVertexColor(r, g, b, i == B.options and 0.3 or 0)
        end
    end
    o:SetHeight(48 + #lines * 28)
    o:Show()
end

---------------------------------------------------------------------------
-- R3: search by name (Steam + X brings the Deck's keyboard)
---------------------------------------------------------------------------
function B.Typing() return searchBox ~= nil and searchBox:HasFocus() == true end
function B.Search(text)
    B.search = text or ""
    if searchBox and searchBox:GetText() ~= B.search then searchBox:SetText(B.search) end
    for side = 1, 2 do B.focus[side] = 1 end
    B.Refresh()
end

local function Legend()
    if B.options then
        return ("%s Choose    %s Order    %s Close"):format(Glyph("PAD1"), Glyph("PADDLEFT") .. Glyph("PADDRIGHT"), Glyph("PAD2")), ""
    end
    if B.Typing() then
        return "Type a name. On the Steam Deck: Steam + X for its keyboard.", ("%s Done"):format(Glyph("PAD1"))
    end
    local row = B.FocusedRow()
    local toBank = B.side == 1
    local parts = {}
    if row and row.kind == "header" then
        parts[#parts + 1] = ("%s %s"):format(Glyph("PAD1"), row.folded and "Unfold" or "Fold")
    elseif row and row.kind == "bagslot" then
        local s = row.slot
        if s.state == "empty" and B.SpareBag() then parts[#parts + 1] = ("%s Put a bag in"):format(Glyph("PAD1"))
        elseif s.state == "buy" then parts[#parts + 1] = ("%s Buy (%s)"):format(Glyph("PAD1"), S.Money(s.cost or 0)) end
    elseif row then
        parts[#parts + 1] = ("%s %s"):format(Glyph("PAD1"), toBank and "Bank all" or "Take all")
        if #row.it.stacks > 1 then parts[#parts + 1] = ("%s One stack"):format(Glyph("PAD3")) end
    end
    if toBank then
        local n = #B.UsualInBags(Shown(1))
        if n > 0 then parts[#parts + 1] = ("%s Bank the usual (%d)"):format(Glyph("PAD4"), n) end
    else
        local n = #B.QuestInBank(Shown(2))
        if n > 0 then parts[#parts + 1] = ("%s Take quest items (%d)"):format(Glyph("PAD4"), n) end
    end
    local line1 = table.concat(parts, "    ")
    local search = B.search ~= "" and ('Search "%s"'):format(B.search) or "Search"
    local line2 = ("%s Options    %s %s    %s Tooltip    %s %s"):format(Glyph("PADLSTICK"), Glyph("PADRSTICK"), search,
        Glyph("PADBACK"), Glyph("PAD2"), B.search ~= "" and "Clear search" or "Game's bank")
    return line1, line2
end

function B.Render()
    if not frame then return end
    for side = 1, 2 do DrawColumn(side) end
    local l1, l2 = Legend()
    frame.legend:SetText(l1)
    frame.legend2:SetText(l2)
    frame.message:SetText(B.message or "")
    frame:SetHeight(PAD * 2 + TITLE + HEAD + B.ROWS * ROW_H + FOOT)
    if frame.money then frame.money:SetText(S.Money(GetMoney and GetMoney() or 0)) end
    DrawOptions()
    Tooltip()
end

function B.Refresh()
    for side = 1, 2 do
        -- (the focus stays on the same row where it's still there)
        local was = B.FocusedRow(side)
        local wasKey = was and (was.kind == "item" and was.it.key or was.kind == "header" and ("h:" .. was.key)
            or was.kind == "bagslot" and ("s:" .. was.slot.n))
        B.rows[side] = B.Rows(side)
        local n = #B.rows[side]
        local found
        for i, r in ipairs(B.rows[side]) do
            local key = r.kind == "item" and r.it.key or r.kind == "header" and ("h:" .. r.key) or ("s:" .. r.slot.n)
            if wasKey and key == wasKey then found = i break end
        end
        B.focus[side] = found or math.max(1, math.min(B.focus[side], math.max(1, n)))
    end
    B.Render()
end

local function Move(dir)
    local rows = B.rows[B.side]
    if #rows == 0 then return end
    local i = B.focus[B.side] + dir
    if i < 1 then i = #rows elseif i > #rows then i = 1 end
    B.focus[B.side] = i
end

local function Jump(dir)
    local rows = B.rows[B.side]
    local i = B.focus[B.side]
    local heads = {}
    for k, r in ipairs(rows) do if r.kind == "header" then heads[#heads + 1] = k end end
    if #heads == 0 then return end
    local cur = 0
    for h, k in ipairs(heads) do if k <= i then cur = h end end
    local target
    if dir > 0 then target = heads[cur % #heads + 1]
    else target = heads[cur > 1 and (rows[i].kind == "header" and cur - 1 or cur) or #heads] end
    B.focus[B.side] = target or heads[1]
end

local function Sound(kit, id)
    if PlaySound then PlaySound(SOUNDKIT and SOUNDKIT[kit] or id) end
end

function B.Press(name)
    if B.Typing() then
        if name == "A" or name == "B" or name == "R3" then searchBox:ClearFocus() end
        return B.Render()
    end
    if B.options then return Option(name) end
    local side = B.side
    local row = B.FocusedRow()
    if name ~= "A" then B.armed = nil end
    if name == "B" then
        if B.search ~= "" then return B.Search("") end
        B.Close()
        return
    elseif name == "UP" then Move(-1)
    elseif name == "DOWN" then Move(1)
    elseif name == "LEFT" or name == "RIGHT" or name == "TABPREV" or name == "TABNEXT" then
        B.side = side == 1 and 2 or 1
        Sound("U_CHAT_SCROLL_BUTTON", 1115)
    elseif name == "GROUPPREV" then Jump(-1)
    elseif name == "GROUPNEXT" then Jump(1)
    elseif name == "A" and row and row.kind == "header" then
        B.armed = nil
        B.SetFolded(side, row.key, not row.folded)
        Sound("U_CHAT_SCROLL_BUTTON", 1115)
        return B.Refresh()
    elseif name == "A" and row and row.kind == "bagslot" then
        local s = row.slot
        if s.state == "empty" then
            B.armed = nil
            B.PutBag(s)
        elseif s.state == "buy" then
            if B.armed ~= s.n then
                B.armed = s.n
                Sound("IG_MAINMENU_OPTION_CHECKBOX_ON", 856)
            else
                B.armed = nil
                B.BuySlot(s)
            end
        end
    elseif (name == "A" or name == "X") and row and row.kind == "item" then
        local it = row.it
        local toBank = side == 1
        if toBank and name == "A" and it.group ~= "quest" then B.SetUsual(it.itemID, true) end
        B.Move(it, toBank, name == "X")
        Sound("IG_BACKPACK_OPEN", 862)
    elseif name == "Y" then
        local list = side == 1 and B.UsualInBags() or B.QuestInBank()
        for _, it in ipairs(list) do B.Move(it, side == 1) end
        if #list == 0 then
            B.message = side == 1 and "Nothing you usually bank is in your bags. A on an item banks it and remembers it."
                or "Nothing your quests need is in the bank."
        end
    elseif name == "L3" then
        B.options = 1
    elseif name == "R3" then
        if searchBox then
            searchBox:SetFocus()
            if searchBox.HighlightText then searchBox:HighlightText() end
        end
    elseif name == "BACK" then
        local s = IMF.DB("satchel")
        s.bankTip = not s.bankTip
    end
    B.Render()
end

local NAV = {
    PADDUP = "UP", PADDDOWN = "DOWN", PADDLEFT = "LEFT", PADDRIGHT = "RIGHT",
    PAD1 = "A", PAD2 = "B", PAD3 = "X", PAD4 = "Y",
    PADLSHOULDER = "TABPREV", PADRSHOULDER = "TABNEXT", PADLTRIGGER = "GROUPPREV", PADRTRIGGER = "GROUPNEXT",
    PADBACK = "BACK", PADRSTICK = "R3", PADLSTICK = "L3",
    UP = "UP", DOWN = "DOWN", LEFT = "LEFT", RIGHT = "RIGHT", ENTER = "A", ESCAPE = "B",
}
B.NAV = NAV

local function Column(side)
    local col = CreateFrame("Frame", nil, frame)
    col:SetSize(COL_W, HEAD + B.ROWS * ROW_H)
    col:SetPoint("TOPLEFT", PAD + (side - 1) * (COL_W + PAD), -PAD - TITLE)
    col.side, col.rows = side, {}
    col.title = IMF.Text(col, IMF.FONT, 16)
    -- (on the left, clear of the game's portrait in the corner)
    col.title:SetPoint("TOPLEFT", (side == 1 and frame.portrait) and 50 or 4, -4)
    col.free = IMF.Text(col, IMF.FONT_PLAIN, 12)
    col.free:SetPoint("TOPLEFT", col.title, "BOTTOMLEFT", 0, -4)
    col.free:SetTextColor(0.75, 0.75, 0.75)
    col.empty = IMF.Text(col, IMF.FONT_PLAIN, 13)
    col.empty:SetPoint("TOP", 0, -HEAD - 12)
    col.empty:SetTextColor(0.75, 0.75, 0.75)
    cols[side] = col
end

local function MakeSearch()
    local edge = frame:CreateTexture(nil, "BORDER")
    edge:SetTexture(IMF.WHITE)
    edge:SetVertexColor(0.45, 0.4, 0.3, 1)
    edge:SetSize(220, 22)
    edge:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD - 4, -PAD - TITLE - 6)
    local fill = frame:CreateTexture(nil, "ARTWORK")
    fill:SetTexture(IMF.WHITE)
    fill:SetVertexColor(0.02, 0.02, 0.02, 1)
    fill:SetPoint("TOPLEFT", edge, "TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", -1, 1)
    searchBox = CreateFrame("EditBox", "ImmersedForeverSatchelBankSearch", frame)
    searchBox:SetAllPoints(edge)
    searchBox:SetAutoFocus(false)
    if searchBox.SetMaxLetters then searchBox:SetMaxLetters(40) end
    if searchBox.SetFontObject then searchBox:SetFontObject("GameFontHighlight") end
    if searchBox.SetTextInsets then searchBox:SetTextInsets(6, 6, 0, 0) end
    searchBox:SetScript("OnTextChanged", function(self, user)
        if user and self:GetText() ~= B.search then B.Search(self:GetText()) end
    end)
    searchBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    searchBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    searchBox:SetScript("OnEditFocusGained", function() edge:SetVertexColor(1, 0.82, 0.2, 1); B.Render() end)
    searchBox:SetScript("OnEditFocusLost", function() edge:SetVertexColor(0.45, 0.4, 0.3, 1); B.Render() end)
    frame.searchHint = IMF.Text(frame, IMF.FONT_PLAIN, 12)
    frame.searchHint:SetPoint("RIGHT", edge, "LEFT", -6, 0)
    frame.searchHint:SetText(Glyph("PADRSTICK", 12) .. " Search")
    frame.searchHint:SetTextColor(0.75, 0.75, 0.75)
end

-- The vault: the game's own bank window's frame (PortraitFrameTemplate, as
-- the game's BankFrame: its metal border, the banker's portrait, the title
-- and the close button, which closes the bank as the game's does), the dark
-- stone of the game's bank inside, your money at the foot. Where this
-- client lacks that template: its flat panel, else a plain edge.
local function Chrome()
    local chrome = NewFrame("Frame", nil, frame, "PortraitFrameTemplate")
    if not rawget(chrome, "NineSlice") then chrome = NewFrame("Frame", nil, frame, "DefaultPanelFlatTemplate") end
    chrome:SetAllPoints()
    chrome:SetFrameLevel(frame:GetFrameLevel())
    local tc = rawget(chrome, "TitleContainer")
    frame.titleText = type(tc) == "table" and type(tc.TitleText) == "table" and tc.TitleText
        or type(rawget(chrome, "TitleText")) == "table" and chrome.TitleText or nil
    frame.chrome = chrome
    -- (the panel's own flat grey-blue ground hidden; ours goes on the panel
    -- itself: a child frame draws over its parent's textures, so the
    -- panel's ground was laid over the stone and greyed everything out)
    for _, key in ipairs({ "Bg", "TopTileStreaks" }) do
        local t = rawget(chrome, key)
        if type(t) == "table" and t.Hide then t:Hide() end
    end
    -- (the close button: closes the bank, as the game's own window's does)
    local close = rawget(chrome, "CloseButton")
    if type(close) == "table" and close.SetScript then
        close:SetScript("OnClick", function() B.CloseBank() end)
        frame.close = close
    end
    local pc = rawget(chrome, "PortraitContainer")
    frame.portrait = type(pc) == "table" and type(pc.portrait) == "table" and pc.portrait or nil
    local ground = chrome:CreateTexture(nil, "BACKGROUND", nil, 2)
    ground:SetPoint("TOPLEFT", 2, -21)
    ground:SetPoint("BOTTOMRIGHT", -2, 2)
    ground:SetColorTexture(0.03, 0.03, 0.035, 0.97)
    local stone = chrome:CreateTexture(nil, "BACKGROUND", nil, 3)
    stone:SetAllPoints(ground)
    -- (the stone darkened: at full strength it washed the window out, as if
    -- it were turned off)
    if Atlas(stone, "bank-frame-background") then
        stone:SetVertexColor(0.42, 0.42, 0.45, 1)
    else
        if stone:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT") == false then
            stone:Hide()
        else
            if stone.SetHorizTile then stone:SetHorizTile(true); stone:SetVertTile(true) end
            stone:SetVertexColor(0.4, 0.4, 0.42, 1)
        end
    end
    -- (no flat panel on this client: a plain edge instead)
    if not frame.titleText and frame.SetBackdrop then
        frame:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 })
        frame:SetBackdropBorderColor(0.6, 0.6, 0.62, 1)
        frame.titleText = IMF.Text(frame, IMF.FONT, 14)
        frame.titleText:SetPoint("TOP", 0, -6)
    end
    -- (no portrait of the game's: our own face in a ring)
    local face = frame:CreateTexture(nil, "OVERLAY", nil, 1)
    face:SetSize(52, 52)
    face:SetPoint("TOPLEFT", -14, 14)
    local mask = frame.CreateMaskTexture and frame:CreateMaskTexture()
    if mask then
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(face)
        face:AddMaskTexture(mask)
    end
    local ring = frame:CreateTexture(nil, "OVERLAY", nil, 2)
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(88, 88)
    ring:SetPoint("TOPLEFT", face, "TOPLEFT", -6, 6)
    frame.face, frame.ring = face, ring
    if frame.portrait then face:Hide(); ring:Hide() end
    frame.money = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.money:SetPoint("BOTTOMRIGHT", -PAD - 4, PAD)
end

-- (who you're banking with: their face and name)
local function Banker()
    local name = UnitName and UnitName("npc")
    if frame.titleText then
        frame.titleText:SetText(type(name) == "string" and not IMF.Secret(name) and (name .. "'s vault") or "Bank")
    end
    local npc = UnitExists and UnitExists("npc")
    if frame.portrait then
        -- (the game's portrait: the banker, else the bank's own picture)
        local ok = npc and SetPortraitTexture and pcall(SetPortraitTexture, frame.portrait, "npc")
        if not ok then frame.portrait:SetTexture("Interface\\Icons\\INV_Misc_Bag_10") end
        return
    end
    local shown = npc and SetPortraitTexture and pcall(SetPortraitTexture, frame.face, "npc")
    frame.face:SetShown(shown and true or false)
    frame.ring:SetShown(shown and true or false)
end

local function Make()
    frame = CreateFrame("Frame", "ImmersedForeverSatchelBank", nil, "BackdropTemplate")
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetSize(COL_W * 2 + PAD * 3, 300)
    frame:SetPoint("CENTER", 0, 30)
    frame:EnableMouse(true)
    Chrome()
    Column(1)
    Column(2)
    MakeSearch()
    frame.divider = frame:CreateTexture(nil, "ARTWORK")
    frame.divider:SetTexture(IMF.WHITE)
    frame.divider:SetVertexColor(0.55, 0.55, 0.6, 0.45)
    frame.divider:SetWidth(1)
    frame.divider:SetPoint("TOP", 0, -PAD - TITLE - 34)
    frame.divider:SetPoint("BOTTOM", 0, FOOT)
    frame.message = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.message:SetPoint("BOTTOM", 0, PAD + 40)
    frame.message:SetTextColor(1, 0.82, 0.2)
    frame.legend = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.legend:SetPoint("BOTTOM", 0, PAD + 20)
    -- (a line over the foot: the game's metal edge where it has it)
    frame.foot = frame:CreateTexture(nil, "ARTWORK")
    frame.foot:SetHeight(8)
    frame.foot:SetPoint("BOTTOMLEFT", PAD, FOOT - 4)
    frame.foot:SetPoint("BOTTOMRIGHT", -PAD, FOOT - 4)
    if not Atlas(frame.foot, "_UI-Frame-DiamondMetal-EdgeTop") then
        frame.foot:SetTexture(IMF.WHITE)
        frame.foot:SetHeight(1)
        frame.foot:SetVertexColor(0.55, 0.55, 0.6, 0.45)
    end
    frame.legend2 = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.legend2:SetPoint("BOTTOM", 0, PAD)
    -- (L3's options, over the middle)
    local o = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    o:SetSize(380, 200)
    o:SetPoint("CENTER", 0, 20)
    o:SetFrameLevel(frame:GetFrameLevel() + 20)
    if o.SetBackdrop then
        o:SetBackdrop({ bgFile = IMF.WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        o:SetBackdropColor(0.04, 0.035, 0.03, 0.98)
        o:SetBackdropBorderColor(0.8, 0.65, 0.35, 1)
    end
    o.title = IMF.Text(o, IMF.FONT, 15)
    o.title:SetPoint("TOP", 0, -10)
    o.title:SetText("Options")
    o.lines = {}
    o:Hide()
    frame.opts = o
    frame:Hide()
    for key, name in pairs(NAV) do
        local b = CreateFrame("Button", "ImmersedForeverSatchelBankKey" .. key, frame)
        b:SetScript("OnClick", function() B.Press(name) end)
        buttons[key] = b
    end
    frame:SetScript("OnShow", function()
        if InCombatLockdown() then return end
        for key, b in pairs(buttons) do SetOverrideBindingClick(frame, true, key, b:GetName()) end
    end)
    frame:SetScript("OnHide", function()
        if not InCombatLockdown() then ClearOverrideBindings(frame) end
        if B.Typing() then searchBox:ClearFocus() end
        B.options, B.armed = nil, nil
        if GameTooltip and GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
    end)
end

function B.IsOpen() return frame ~= nil and frame:IsShown() == true end

---------------------------------------------------------------------------
-- The game's own bank window: faded while ours is up (setting
-- bankHideGame), given back as ours closes; View there brings ours back
-- and B closes the bank
---------------------------------------------------------------------------
local faded = {}
local function GameFrames()
    local list = {}
    if _G.BankFrame then list[#list + 1] = _G.BankFrame end
    for _, f in ipairs(S.Frames()) do list[#list + 1] = f end
    return list
end
local function Fade(on)
    if on and IMF.DB("satchel").bankHideGame then
        for _, f in ipairs(GameFrames()) do
            if f.IsShown and f:IsShown() and not faded[f] then
                faded[f] = f:GetAlpha() or 1
                f:SetAlpha(0)
            end
        end
    else
        for f, alpha in pairs(faded) do f:SetAlpha(alpha) end
        wipe(faded)
    end
end

local opener = CreateFrame("Button", "ImmersedForeverSatchelBankOpen", UIParent)
opener:SetSize(1, 1)
opener:RegisterForClicks("AnyDown")
opener:SetScript("OnClick", function() B.Open() end)
local closer = CreateFrame("Button", "ImmersedForeverSatchelBankClose", UIParent)
closer:SetSize(1, 1)
closer:RegisterForClicks("AnyDown")
closer:SetScript("OnClick", function() B.CloseBank() end)
local function Opener()
    if InCombatLockdown() then return end
    ClearOverrideBindings(opener)
    if open and S.On() and IMF.DB("satchel").bank and not B.IsOpen() then
        SetOverrideBindingClick(opener, true, "PADBACK", opener:GetName())
        SetOverrideBindingClick(opener, true, "PAD2", closer:GetName())
    end
end
B.Opener = Opener

function B.CloseBank()
    if C_Bank and C_Bank.CloseBankFrame then pcall(C_Bank.CloseBankFrame)
    elseif _G.CloseBankFrame then pcall(_G.CloseBankFrame) end
end

function B.Open()
    if IMF.InCombat() or not open then return false end
    if not frame then Make() end
    local ok, scale = pcall(UIParent.GetEffectiveScale, UIParent)
    if ok and IMF.Number(scale) and scale > 0 then frame:SetScale(scale) end
    B.message = nil
    Banker()
    frame:Show()
    Fade(true)
    B.Refresh()
    Opener()
    Sound("IG_CHARACTER_INFO_OPEN", 839)
    return true
end

function B.Close()
    if frame and frame:IsShown() then
        frame:Hide()
        Fade(false)
        IMF.Print(("Satchel: the game's bank. %s brings the pad's back, %s closes it."):format(
            Glyph("PADBACK", 14), Glyph("PAD2", 14)))
    end
    Opener()
end

---------------------------------------------------------------------------
-- When: the bank opens and closes
---------------------------------------------------------------------------
local function BankerType()
    return Enum and type(Enum.PlayerInteractionType) == "table" and Enum.PlayerInteractionType.Banker or nil
end

function B.OnOpened()
    if open then return end
    open = true
    local s = IMF.DB("satchel")
    if not (S.On() and s.bank) then return end
    -- (a moment later: after the game's own window and bags are up)
    C_Timer.After(0.1, function() if open and not B.IsOpen() then B.Open() end end)
end

function B.OnClosed()
    if not open then return end
    open = false
    if #queue > 0 then Finish("Stopped: the bank closed.") end
    if frame and frame:IsShown() then frame:Hide() end
    Fade(false)
    Opener()
end

local ev = CreateFrame("Frame")
for _, event in ipairs({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
    "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED",
    "BANK_TABS_CHANGED", "BAG_CONTAINER_UPDATE", "PLAYER_MONEY", "PLAYER_REGEN_DISABLED",
    "GET_ITEM_INFO_RECEIVED" }) do
    pcall(ev.RegisterEvent, ev, event)
end
local refreshSoon = false
ev:SetScript("OnEvent", function(_, event, a1)
    if event == "BANKFRAME_OPENED" then B.OnOpened()
    elseif event == "BANKFRAME_CLOSED" then B.OnClosed()
    elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then
        if a1 ~= nil and a1 == BankerType() then B.OnOpened() end
    elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
        if a1 ~= nil and a1 == BankerType() then B.OnClosed() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if B.IsOpen() then frame:Hide(); Fade(false) end
        if #queue > 0 then Finish("Stopped: a fight began.") end
    elseif B.IsOpen() and not refreshSoon then
        -- (many bag updates in a row: one redraw)
        refreshSoon = true
        C_Timer.After(0.05, function() refreshSoon = false; if B.IsOpen() then B.Refresh() end end)
    end
end)

-- (for the tests: the bank's state)
function B.SetBankOpen(on) open = on and true or false end

---------------------------------------------------------------------------
-- /imf satchel bank [probe]
---------------------------------------------------------------------------
function B.Probe()
    local ids, how = B.BagIDs()
    IMF.Print(("Satchel bank: read from %s; bags %s."):format(
        how == "tabs" and "the game's bank tabs (C_Bank)" or how == "bags" and "the old bank bags" or "nothing found",
        #ids > 0 and table.concat(ids, ", ") or "none"))
    local free, total = B.Free(2)
    IMF.Print(("Satchel bank: %d of %d slots free; bank open: %s; bank type: %s."):format(free, total,
        tostring(open), tostring(CharacterBankType())))
    -- (the warband bank, shared by your characters: not shown here yet; does
    -- this game have one, and can it be seen?)
    local account = Enum and type(Enum.BankType) == "table" and Enum.BankType.Account or nil
    if account == nil then
        IMF.Print("Satchel bank: warband bank: this game has no such bank type.")
    else
        local okV, canView = pcall(function() return C_Bank.CanViewBank(account) end)
        local okT, tabs = pcall(function() return C_Bank.FetchPurchasedBankTabIDs(account) end)
        local n = okT and type(tabs) == "table" and #tabs or 0
        IMF.Print(("Satchel bank: warband bank: type %s, can view %s, %d tabs bought%s."):format(tostring(account),
            okV and tostring(canView) or "unknown", n, n > 0 and (" (" .. table.concat(tabs, ", ") .. ")") or ""))
    end
    local slots = B.BagSlots()
    local parts = {}
    for _, sl in ipairs(slots) do
        parts[#parts + 1] = sl.state == "bag" and ("%d: %s (%d)"):format(sl.n, sl.name or "?", sl.slots or 0)
            or sl.state == "empty" and ("%d: empty"):format(sl.n) or ("%d: to buy, %s"):format(sl.n, S.Money(sl.cost or 0))
    end
    IMF.Print(("Satchel bank: bag slots (most %s): %s"):format(tostring(B.maxBags), #parts > 0 and table.concat(parts, "; ") or "none read"))
    local have = {}
    for _, name in ipairs({ "C_Bank.FetchPurchasedBankTabIDs", "C_Bank.CloseBankFrame", "C_Bank.AutoDepositItemsIntoBank", "C_Bank.CanViewBank",
        "C_Bank.FetchMaxNumBankTabs", "C_Bank.FetchPurchasedBankTabData", "C_Bank.FetchNextPurchasableBankTabData",
        "C_Bank.PurchaseBankTab",
        "C_Container.SortBank", "C_Container.SortBankBags", "SortBankBags", "CloseBankFrame", "BankFrame" }) do
        local v = _G
        for part in name:gmatch("[^%.]+") do v = type(v) == "table" and v[part] or nil end
        have[#have + 1] = name .. (v ~= nil and " yes" or " no")
    end
    IMF.Print("Satchel bank: " .. table.concat(have, ", "))
end

function B.Apply()
    if not (S.On() and IMF.DB("satchel").bank) and B.IsOpen() then frame:Hide(); Fade(false) end
    Opener()
end
