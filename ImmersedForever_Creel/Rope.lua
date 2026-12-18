-- Creel's stringer: this session's catches hung on a short rope, as
-- Improved Forever's stringer has them, but small: at most `rows` lines
-- (6 to start), newest at the top, the rest folded into "+3 more". It hangs
-- beside Sextant's map (from its top-left corner) when Sextant is there,
-- else where you put it in Edit layout.
--   * a gold knot, the rope down from it, and on a short string out to the
--     left each thing caught: a diamond with its picture, edged in its
--     quality's colour, how many under it, its name beside it
--   * a new catch drops onto the rope and swings a moment; one you had
--     already goes back to the top, its count flashing gold; the others
--     slide down to make room. Nothing else moves.
--   * at the rope's foot: caught, got away, and an hour's pace
-- Shown while fishing and for `linger` seconds after.
local IMF = ImmersedForever
local C = IMF.Creel

local R = {}
C.Rope = R

local ROW, TILE, ROPE_X = 36, 30, 12
local STRING = 14
local NAME_W = 150
local HEMP = { 0.80, 0.68, 0.48 }
local HEMP_DARK = { 0.35, 0.28, 0.18 }
local GOLD = { 1, 0.82, 0.45 }
local MAX_ROWS = 10

local function S() return IMF.DB("creelrope") end
local function Rows() return math.max(2, math.min(MAX_ROWS, S().rows or 6)) end
local function Height() return 22 + Rows() * ROW + 40 end
local function Width() return ROPE_X + STRING + TILE + (S().names and (NAME_W + 10) or 4) end

local frame = CreateFrame("Frame", "ImmersedForeverCreelRope", UIParent)
frame:SetSize(Width(), Height())
frame:SetFrameStrata("LOW")
frame:EnableMouse(false)
frame:SetAlpha(0)
frame:Hide()
R.frame = frame

-- The knot and the rope (a lit side and a shadow side, so it reads as a cord)
local knot = frame:CreateTexture(nil, "OVERLAY")
knot:SetTexture(IMF.DIAMOND)
knot:SetSize(14, 14)
knot:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
knot:SetPoint("CENTER", frame, "TOPRIGHT", -ROPE_X, -7)
local rope = frame:CreateTexture(nil, "ARTWORK")
rope:SetTexture(IMF.WHITE)
rope:SetVertexColor(HEMP[1], HEMP[2], HEMP[3], 0.95)
rope:SetWidth(2)
rope:SetPoint("TOP", knot, "CENTER", 0, -4)
local shade = frame:CreateTexture(nil, "ARTWORK", nil, -1)
shade:SetTexture(IMF.WHITE)
shade:SetVertexColor(HEMP_DARK[1], HEMP_DARK[2], HEMP_DARK[3], 0.9)
shade:SetWidth(1)
shade:SetPoint("TOPLEFT", rope, "TOPRIGHT")
shade:SetPoint("BOTTOMLEFT", rope, "BOTTOMRIGHT")
local endKnot = frame:CreateTexture(nil, "OVERLAY")
endKnot:SetTexture(IMF.DIAMOND)
endKnot:SetSize(9, 9)
endKnot:SetVertexColor(HEMP[1], HEMP[2], HEMP[3])
endKnot:SetPoint("CENTER", rope, "BOTTOM")
local tally = IMF.Text(frame, IMF.FONT_PLAIN, 12, "OUTLINE")
tally:SetPoint("RIGHT", endKnot, "LEFT", -6, 0)
tally:SetJustifyH("RIGHT")
local more = IMF.Text(frame, IMF.FONT_PLAIN, 12, "OUTLINE")
more:SetTextColor(0.75, 0.75, 0.75)
R.tally, R.more = tally, more

---------------------------------------------------------------------------
-- A row: string, tile, count, name. Kept per thing caught, so it slides
-- to its new place rather than jumping
---------------------------------------------------------------------------
local rows = {}     -- (key -> row)
local pool = {}

local function Tile(parent)
    if IMF.BannerDiamond then return IMF.BannerDiamond(parent, TILE) end
    local d = CreateFrame("Frame", nil, parent)
    d:SetSize(TILE * 0.72, TILE * 0.72)
    d.icon = d:CreateTexture(nil, "ARTWORK")
    d.icon:SetAllPoints()
    d.border = d:CreateTexture(nil, "BACKGROUND")
    d.border:SetTexture(IMF.WHITE)
    d.border:SetPoint("TOPLEFT", -1, 1)
    d.border:SetPoint("BOTTOMRIGHT", 1, -1)
    return d
end

local function NewRow()
    local r = table.remove(pool)
    if r then return r end
    r = CreateFrame("Frame", nil, frame)
    r:SetSize(Width(), ROW)
    r.string = r:CreateTexture(nil, "ARTWORK")
    r.string:SetTexture(IMF.WHITE)
    r.string:SetVertexColor(HEMP[1], HEMP[2], HEMP[3], 0.85)
    r.string:SetHeight(1)
    r.tile = Tile(r)
    r.count = IMF.Text(r, IMF.FONT_PLAIN, 12, "OUTLINE")
    r.name = IMF.Text(r, IMF.FONT_PLAIN, 13, "OUTLINE")
    r.name:SetJustifyH("RIGHT")
    r.name:SetWidth(NAME_W)
    return r
end

local function Free(key)
    local r = rows[key]
    if not r then return end
    rows[key] = nil
    r:Hide()
    r.key = nil
    pool[#pool + 1] = r
end

-- (lay out a row's parts, its swing offset dx and drop offset dy)
local function Lay(r, dx, dy)
    local right = -ROPE_X
    r.string:ClearAllPoints()
    r.string:SetPoint("RIGHT", r, "RIGHT", right, 0)
    r.string:SetWidth(STRING + dx * 0.5)
    r.tile:ClearAllPoints()
    r.tile:SetPoint("CENTER", r, "RIGHT", right - STRING - TILE / 2 + 2 + dx, dy)
    r.count:ClearAllPoints()
    r.count:SetPoint("BOTTOMRIGHT", r.tile, "BOTTOMRIGHT", 4, -3)
    r.name:ClearAllPoints()
    r.name:SetPoint("RIGHT", r.tile, "LEFT", -4, 0)
end

local function Paint(r, item)
    r.tile.icon:SetTexture(item.icon or C.ICON)
    local q = item.quality or 1
    local cr, cg, cb = C.QualityColor(q)
    if r.tile.border then
        if q >= 2 then r.tile.border:SetVertexColor(cr, cg, cb) else r.tile.border:SetVertexColor(1, 1, 1) end
    end
    r.count:SetText(item.count > 1 and ("x" .. item.count) or "")
    r.name:SetText(S().names and (item.name or "") or "")
    r.name:SetTextColor(cr, cg, cb)
    r.item = item
end

---------------------------------------------------------------------------
-- The session to rows
---------------------------------------------------------------------------
local animating = {}    -- (row -> { kind = "drop" | "bump", at })
R.animating = animating

function R.Layout(newKeys)
    local s = C.Session()
    local list = s and s.order or {}
    local n = Rows()
    local keep = {}
    for i = 1, math.min(n, #list) do
        local key = list[i]
        local item = s.items[key]
        if item then
            keep[key] = true
            local r = rows[key]
            local fresh = not r
            if fresh then
                r = NewRow()
                r.key = key
                rows[key] = r
                r.y = -(22 + (i - 1) * ROW + ROW / 2)
            end
            r.goalY = -(22 + (i - 1) * ROW + ROW / 2)
            Paint(r, item)
            r:Show()
            if newKeys and newKeys[key] then
                animating[r] = { kind = (fresh or newKeys[key] == "new") and "drop" or "bump", at = GetTime() }
                if fresh then r.y = r.goalY end
            end
        end
    end
    for key in pairs(rows) do if not keep[key] then Free(key) end end
    local hidden = #list - n
    more:SetText(hidden > 0 and ("+" .. hidden .. " more") or "")
    more:ClearAllPoints()
    more:SetPoint("RIGHT", frame, "TOPRIGHT", -ROPE_X - 8, -(22 + math.min(n, #list) * ROW + 6))
    -- (the rope reaches just past the last thing on it)
    local shown = math.min(n, #list)
    local length = math.max(ROW, 12 + shown * ROW + (hidden > 0 and 16 or 0))
    rope:SetHeight(length)
    R.Tally()
end

function R.Tally()
    local s = C.Session()
    if not s then tally:SetText("") return end
    local text = ("%d caught"):format(s.catches)
    if s.misses > 0 then text = text .. ("  |cffff6655%d got away|r"):format(s.misses) end
    local mins = (time() - s.start) / 60
    if s.catches > 0 and mins >= 3 then
        text = text .. ("  |cffb3b3b3%d an hour|r"):format(math.floor(s.catches * 60 / mins + 0.5))
    end
    tally:SetText(text)
end

C.Listen(function(what, a)
    if what == "catch" then
        local fresh = {}
        for _, it in ipairs(a) do fresh[it.id or it.name] = it.new and "new" or "again" end
        R.Layout(fresh)
    elseif what == "mode" or what == "session" then
        R.Layout()
    elseif what == "miss" then
        R.Tally()
    end
end)

---------------------------------------------------------------------------
-- Placing: beside Sextant's map, else where you put it
---------------------------------------------------------------------------
local placedKey
function R.Place(force)
    local s = S()
    local map = _G.ImmersedForeverSextant
    local docked = s.dock and map and map.IsShown and map:IsShown()
    local key = table.concat({ tostring(docked), s.x, s.y, s.scale, Rows(), tostring(s.names) }, "|")
    if key == placedKey and not force then return end
    placedKey = key
    frame:SetSize(Width(), Height())
    for _, r in pairs(rows) do r:SetWidth(Width()) end
    if docked then
        frame:SetScale(math.max(0.3, math.min(3, s.scale or 1)))
        frame:ClearAllPoints()
        frame:SetPoint("TOPRIGHT", map, "TOPLEFT", -6, -4)
    else
        if not s.placed then
            local uw = IMF.Number(UIParent:GetWidth()) and UIParent:GetWidth() or 1280
            s.x, s.y = math.floor(uw / 2 - Width() / 2 - 260), 60
            s.placed = true
        end
        IMF.Place(frame, "creelrope")
    end
end

IMF.Movable(frame, "creelrope", "Creel: stringer", { moved = function(s) s.placed = true end })

---------------------------------------------------------------------------
-- Each frame while it shows: fading, rows sliding, a drop and a swing
---------------------------------------------------------------------------
local alpha, lingerUntil = 0, 0
C.Listen(function(what, on)
    if what == "mode" then
        if on then frame:Show() R.Place(true) else lingerUntil = GetTime() + (S().linger or 8) end
    end
end)

function R.Step(elapsed, now)
    local s = S()
    local want = (s.enabled and C.Usable() and (C.on or now < lingerUntil)) or IMF.unlocked
    local goal = want and 1 or 0
    if goal > alpha then alpha = math.min(goal, alpha + elapsed / 0.25)
    elseif goal < alpha then alpha = math.max(goal, alpha - elapsed / 0.6) end
    frame:SetAlpha(alpha)
    if alpha <= 0 and not want then frame:Hide() return end
    R.Place()
    for _, r in pairs(rows) do
        -- (slide toward its place)
        local y = r.y or r.goalY
        if y ~= r.goalY then
            local step = elapsed * ROW * 6
            if math.abs(r.goalY - y) <= step then y = r.goalY else y = y + (r.goalY > y and step or -step) end
            r.y = y
        end
        r:ClearAllPoints()
        r:SetPoint("RIGHT", frame, "TOPRIGHT", 0, y)
        local dx, dy = 0, 0
        local a = animating[r]
        if a then
            local t = now - a.at
            if a.kind == "drop" then
                -- (down from above onto its string, then a damped swing)
                if t < 0.3 then
                    local p = t / 0.3
                    dy = (1 - p) * (1 - p) * 18
                    r.tile:SetAlpha(p)
                    r.name:SetAlpha(p)
                else
                    r.tile:SetAlpha(1)
                    r.name:SetAlpha(1)
                end
                local st = math.max(0, t - 0.25)
                dx = 5 * math.sin(st * 11) * math.exp(-st * 4.5)
            else
                local st = t
                dx = 3 * math.sin(st * 12) * math.exp(-st * 5)
            end
            -- (the count gold a moment)
            if t < 1.2 then r.count:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) else r.count:SetTextColor(1, 1, 1) end
            if t > 1.2 then animating[r] = nil end
        end
        Lay(r, dx, dy)
    end
end

frame:SetScript("OnUpdate", function(_, elapsed) R.Step(elapsed, GetTime()) end)
IMF.OnLogin(function() R.Place(true) R.Layout() end)
