-- Satchel: the bank on the pad. When the bank opens, a window in two
-- columns, your bags on the left and the bank on the right, one row per
-- item (every stack of it together), grouped: what your quests need first,
-- then what you usually bank, reagents and trade goods, gear, food and
-- potions, recipes, the rest. Signet's buttons, as far as they fit:
--   D-pad up / down   move          D-pad left / right, L1 / R1   the other column
--   L2 / R2           the previous / next group
--   A                 move all of it to the other side
--   X                 move one stack
--   Y                 bags: bank the usual (what you've banked before);
--                     bank: take what your quests need
--   L3                usually banked: on / off for the item
--   R3                sort that side (the game's own sort)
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

IMF.RegisterDefaults({ satchel = { bank = true, bankHideGame = true, bankTip = true } })

B.ROWS = 10        -- (rows on the screen at once, in each column)
B.STEP = 0.2       -- (seconds between moves: the server's pace)
B.side = 1         -- 1 bags, 2 bank
B.focus = { 1, 1 } -- (the focused row in each column)
B.rows = { {}, {} }

local open = false   -- (the bank is open)

local function Glyph(k, size) return IMF.Glyphs.Markup(k, size or 18) end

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

-- The rows of a side: headers and items
function B.Rows(side)
    local rows, last = {}, nil
    for _, it in ipairs(B.Items(side)) do
        if it.group ~= last then
            last = it.group
            rows[#rows + 1] = { kind = "header", text = GROUPS[ORDER[it.group]].text }
        end
        rows[#rows + 1] = { kind = "item", it = it }
    end
    return rows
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
local ROW_H, COL_W, PAD, HEAD, FOOT = 34, 380, 10, 62, 58
local frame, buttons = nil, {}
local cols = {}

local function Accent() return IMF.Color(IMF.DB("menu").accent, "gold") end
local function QualityColor(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

local function Row(col, i)
    local row = CreateFrame("Button", nil, col)
    row:SetSize(COL_W, ROW_H)
    row:SetPoint("TOPLEFT", 0, -HEAD - (i - 1) * ROW_H)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.bg:SetTexture(IMF.WHITE)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ROW_H - 6, ROW_H - 6)
    row.icon:SetPoint("LEFT", 4, 0)
    row.label = IMF.Text(row, IMF.FONT_PLAIN, 14)
    row.label:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 0)
    row.label:SetPoint("RIGHT", row, "RIGHT", -60, 0)
    row.label:SetJustifyH("LEFT")
    row.why = IMF.Text(row, IMF.FONT_PLAIN, 11)
    row.why:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 0)
    row.why:SetPoint("RIGHT", row, "RIGHT", -60, 0)
    row.why:SetJustifyH("LEFT")
    row.count = IMF.Text(row, IMF.FONT_PLAIN, 14)
    row.count:SetPoint("RIGHT", -8, 0)
    row.head = IMF.Text(row, IMF.FONT, 13)
    row.head:SetPoint("BOTTOMLEFT", 4, 4)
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
    -- (the focus on its group's first item: its header shown too)
    local rows = B.rows[side]
    if f == first and first > 1 and rows[first - 1] and rows[first - 1].kind == "header" then first = first - 1 end
    return first
end

local function Nearest(side, from, dir)
    local rows = B.rows[side]
    local i = from
    while rows[i] and rows[i].kind ~= "item" do i = i + (dir or 1) end
    if rows[i] then return i end
    i = from
    while i >= 1 and rows[i] and rows[i].kind ~= "item" do i = i - (dir or 1) end
    return rows[i] and rows[i].kind == "item" and i or 1
end

function B.Focused(side)
    side = side or B.side
    local r = B.rows[side][B.focus[side]]
    return r and r.kind == "item" and r.it or nil
end

local function DrawColumn(side)
    local col = cols[side]
    local rows = B.rows[side]
    local active = side == B.side
    local r, g, b = Accent()
    local first = First(side, #rows)
    col_first[side] = first
    local free, total = B.Free(side)
    col.title:SetText(side == 1 and "Your bags" or "Bank")
    if active then col.title:SetTextColor(r, g, b) else col.title:SetTextColor(0.75, 0.75, 0.75) end
    col.free:SetText(("%d of %d slots free"):format(free, total))
    local shown = math.min(B.ROWS, #rows)
    for i = 1, math.max(shown, #col.rows) do
        local row = col.rows[i] or (i <= shown and Row(col, i))
        local index = first + i - 1
        local e = i <= shown and rows[index]
        if row then
            row:SetShown(e and true or false)
            row.index = e and e.kind == "item" and index or nil
            if e and e.kind == "header" then
                row.icon:Hide(); row.label:SetText(""); row.why:SetText(""); row.count:SetText("")
                row.head:SetText(e.text)
                row.head:SetTextColor(r, g, b)
                row.bg:SetVertexColor(0, 0, 0, 0)
            elseif e then
                local it = e.it
                local focused = active and index == B.focus[side]
                row.head:SetText("")
                row.icon:Show()
                row.icon:SetTexture(it.icon)
                row.label:SetText(it.name or "?")
                row.label:SetTextColor(QualityColor(it.quality))
                local why = it.why or ""
                if #it.stacks > 1 then why = (why ~= "" and (why .. ", ") or "") .. #it.stacks .. " stacks" end
                row.why:SetText(why)
                if it.group == "quest" then row.why:SetTextColor(1, 0.5, 0.1) else row.why:SetTextColor(0.7, 0.7, 0.7) end
                row.count:SetText(it.count > 1 and ("x" .. it.count) or "")
                row.bg:SetVertexColor(r, g, b, focused and 0.3 or (index == B.focus[side] and 0.1 or 0))
            end
        end
    end
    if #rows == 0 then
        col.empty:SetText(side == 1 and "Nothing in your bags." or
            ((select(2, B.BagIDs())) == "none" and "No bank slots yet:\nbuy a tab in the game's bank." or "The bank is empty."))
        col.empty:Show()
    else
        col.empty:Hide()
    end
end

local function Tooltip()
    if not GameTooltip then return end
    local it = B.Focused()
    if not (frame and frame:IsShown() and IMF.DB("satchel").bankTip and it) then
        if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
        return
    end
    GameTooltip:SetOwner(frame, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    if B.side == 1 then GameTooltip:SetPoint("TOPRIGHT", frame, "TOPLEFT", -6, 0)
    else GameTooltip:SetPoint("TOPLEFT", frame, "TOPRIGHT", 6, 0) end
    -- (the old bank's own slots, bag -1, aren't a bag to the tooltip: the link)
    local st = it.stacks[1]
    local ok = st and st.bag >= 0 and pcall(GameTooltip.SetBagItem, GameTooltip, st.bag, st.slot)
    if not ok then pcall(GameTooltip.SetHyperlink, GameTooltip, it.link) end
    GameTooltip:Show()
end

local function Legend()
    local it = B.Focused()
    local toBank = B.side == 1
    local parts = {}
    if it then
        parts[#parts + 1] = ("%s %s"):format(Glyph("PAD1"), toBank and "Bank all" or "Take all")
        if #it.stacks > 1 then parts[#parts + 1] = ("%s One stack"):format(Glyph("PAD3")) end
    end
    if toBank then
        local n = #B.UsualInBags(Shown(1))
        if n > 0 then parts[#parts + 1] = ("%s Bank the usual (%d)"):format(Glyph("PAD4"), n) end
    else
        local n = #B.QuestInBank(Shown(2))
        if n > 0 then parts[#parts + 1] = ("%s Take quest items (%d)"):format(Glyph("PAD4"), n) end
    end
    if it then
        parts[#parts + 1] = ("%s %s"):format(Glyph("PADLSTICK"), it.usual and "Not usually banked" or "Usually banked")
    end
    local line1 = table.concat(parts, "    ")
    local line2 = ("%s Sort    %s Tooltip    %s Game's bank"):format(Glyph("PADRSTICK"), Glyph("PADBACK"), Glyph("PAD2"))
    return line1, line2
end

function B.Render()
    if not frame then return end
    for side = 1, 2 do DrawColumn(side) end
    local l1, l2 = Legend()
    frame.legend:SetText(l1)
    frame.legend2:SetText(l2)
    frame.message:SetText(B.message or "")
    frame:SetHeight(PAD * 2 + HEAD + B.ROWS * ROW_H + FOOT)
    Tooltip()
end

function B.Refresh()
    for side = 1, 2 do
        -- (the focus stays on the same item where it's still there)
        local was = B.Focused(side)
        B.rows[side] = B.Rows(side)
        local n = #B.rows[side]
        local found
        for i, r in ipairs(B.rows[side]) do
            if was and r.kind == "item" and r.it.key == was.key then found = i break end
        end
        B.focus[side] = found or math.max(1, math.min(B.focus[side], math.max(1, n)))
        if n > 0 then B.focus[side] = Nearest(side, B.focus[side], 1) end
    end
    B.Render()
end

local function Move(dir)
    local rows = B.rows[B.side]
    if #rows == 0 then return end
    local i = B.focus[B.side]
    for _ = 1, #rows do
        i = i + dir
        if i < 1 then i = #rows elseif i > #rows then i = 1 end
        if rows[i].kind == "item" then break end
    end
    B.focus[B.side] = i
end

local function Jump(dir)
    local rows = B.rows[B.side]
    local i = B.focus[B.side]
    -- (to the first item of the previous / next group)
    local heads = {}
    for k, r in ipairs(rows) do if r.kind == "header" then heads[#heads + 1] = k end end
    if #heads == 0 then return end
    local cur = 1
    for h, k in ipairs(heads) do if k < i then cur = h end end
    local nextH = heads[(cur - 1 + dir) % #heads + 1]
    B.focus[B.side] = Nearest(B.side, nextH + 1, 1)
end

local function Sound(kit, id)
    if PlaySound then PlaySound(SOUNDKIT and SOUNDKIT[kit] or id) end
end

function B.Press(name)
    if name == "B" then B.Close() return end
    local side = B.side
    if name == "UP" then Move(-1)
    elseif name == "DOWN" then Move(1)
    elseif name == "LEFT" or name == "RIGHT" or name == "TABPREV" or name == "TABNEXT" then
        B.side = side == 1 and 2 or 1
        Sound("U_CHAT_SCROLL_BUTTON", 1115)
    elseif name == "GROUPPREV" then Jump(-1)
    elseif name == "GROUPNEXT" then Jump(1)
    elseif name == "A" or name == "X" then
        local it = B.Focused()
        if it then
            local toBank = side == 1
            if toBank and name == "A" and it.group ~= "quest" then B.SetUsual(it.itemID, true) end
            B.Move(it, toBank, name == "X")
            Sound("IG_BACKPACK_OPEN", 862)
        end
    elseif name == "Y" then
        local list = side == 1 and B.UsualInBags() or B.QuestInBank()
        for _, it in ipairs(list) do B.Move(it, side == 1) end
        if #list == 0 then
            B.message = side == 1 and "Nothing you usually bank is in your bags. A on an item banks it and remembers it."
                or "Nothing your quests need is in the bank."
        end
    elseif name == "L3" then
        local it = B.Focused()
        if it and it.itemID then
            B.SetUsual(it.itemID, not it.usual)
            B.message = (B.IsUsual(it.itemID) and "%s: usually banked. Y banks it with the rest."
                or "%s: no longer usually banked."):format(it.name)
            return B.Refresh()
        end
    elseif name == "R3" then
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
        B.message = ok and (side == 1 and "Sorting your bags..." or "Sorting the bank...") or "The game has no sort for that here."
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
    col:SetPoint("TOPLEFT", PAD + (side - 1) * (COL_W + PAD), -PAD)
    col.side, col.rows = side, {}
    col.title = IMF.Text(col, IMF.FONT, 16)
    col.title:SetPoint("TOPLEFT", 4, -4)
    col.free = IMF.Text(col, IMF.FONT_PLAIN, 12)
    col.free:SetPoint("TOPLEFT", col.title, "BOTTOMLEFT", 0, -4)
    col.free:SetTextColor(0.75, 0.75, 0.75)
    col.empty = IMF.Text(col, IMF.FONT_PLAIN, 13)
    col.empty:SetPoint("TOP", 0, -HEAD - 12)
    col.empty:SetTextColor(0.75, 0.75, 0.75)
    cols[side] = col
end

local function Make()
    frame = CreateFrame("Frame", "ImmersedForeverSatchelBank", nil, "BackdropTemplate")
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetSize(COL_W * 2 + PAD * 3, 300)
    frame:SetPoint("CENTER", 0, 30)
    frame:EnableMouse(true)
    if frame.SetBackdrop then
        frame:SetBackdrop({ bgFile = IMF.WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        frame:SetBackdropColor(0.06, 0.05, 0.04, 0.94)
        frame:SetBackdropBorderColor(0.6, 0.5, 0.3, 1)
    end
    Column(1)
    Column(2)
    frame.divider = frame:CreateTexture(nil, "ARTWORK")
    frame.divider:SetTexture(IMF.WHITE)
    frame.divider:SetVertexColor(0.6, 0.5, 0.3, 0.4)
    frame.divider:SetWidth(1)
    frame.divider:SetPoint("TOP", 0, -PAD - 6)
    frame.divider:SetPoint("BOTTOM", 0, FOOT)
    frame.message = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.message:SetPoint("BOTTOM", 0, PAD + 40)
    frame.message:SetTextColor(1, 0.82, 0.2)
    frame.legend = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.legend:SetPoint("BOTTOM", 0, PAD + 20)
    frame.legend2 = IMF.Text(frame, IMF.FONT_PLAIN, 13)
    frame.legend2:SetPoint("BOTTOM", 0, PAD)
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
    "BANK_TABS_CHANGED", "PLAYER_REGEN_DISABLED", "GET_ITEM_INFO_RECEIVED" }) do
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
    local have = {}
    for _, name in ipairs({ "C_Bank.FetchPurchasedBankTabIDs", "C_Bank.CloseBankFrame", "C_Bank.AutoDepositItemsIntoBank", "C_Bank.CanViewBank",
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
