-- Every add-on's minimap button, gathered off the map into one tray (the
-- rail's add-ons tile, Lists.lua): LibDBIcon's buttons (most add-ons'), the
-- game's add-on compartment (the "4" it shows), and loose buttons an add-on
-- put on the map by itself. Their buttons are put away under the hidden
-- frame, never destroyed, and go back on the map when Sextant gives it back.
-- Using one from the tray clicks the add-on's own button (left: A or a
-- click, right: X or a right-click), set over the tray's row first so a
-- menu it opens shows there.
local IMF = ImmersedForever
local X = IMF.Sextant

local A = {}
X.Addons = A

local taken = false
local loose = {}         -- button -> true: put away by us, not LibDBIcon's
local using              -- the button set over a row (back under the hider later)

local function LDB()
    local stub = _G.LibStub
    if type(stub) ~= "table" and type(stub) ~= "function" then return nil end
    local ok, lib = pcall(stub, "LibDBIcon-1.0", true)
    if ok and type(lib) == "table" then return lib end
end
A.LDB = LDB

local function Named(f)
    local ok, n = pcall(f.GetName, f)
    return ok and type(n) == "string" and n or nil
end

-- A button by the look of its name: an add-on's minimap button
local function LooksLoose(f)
    local n = Named(f)
    if not n or n:find("^LibDBIcon") or n:find("^ImmersedForever") then return false end
    local kind = f.GetObjectType and f:GetObjectType()
    if kind ~= "Button" then return false end
    return n:find("MinimapButton") or n:find("MiniMapButton") or n:find("_Minimap") or n:find("MinimapIcon")
end
A.LooksLoose = LooksLoose

---------------------------------------------------------------------------
-- What the tray lists: { key, label, icon, kind, button | entry }
---------------------------------------------------------------------------
function A.List()
    local list, seen = {}, {}
    local lib = LDB()
    if lib and lib.GetButtonList then
        local ok, names = pcall(lib.GetButtonList, lib)
        if ok and type(names) == "table" then
            for _, name in ipairs(names) do
                local b = lib.GetMinimapButton and lib:GetMinimapButton(name)
                if b then
                    local obj = b.dataObject or {}
                    local label = type(obj.label) == "string" and obj.label ~= "" and obj.label or name
                    list[#list + 1] = { key = "ldb:" .. name, label = label, icon = obj.icon, kind = "LibDBIcon",
                        button = b, iconCoords = obj.iconCoords }
                    seen[label:lower()] = true
                    seen[name:lower()] = true
                end
            end
        end
    end
    for b in pairs(loose) do
        local n = Named(b) or "?"
        local label = n:gsub("_?Mini[Mm]ap.*$", ""):gsub("Button$", "")
        if label == "" then label = n end
        local icon = b.icon and b.icon.GetTexture and b.icon:GetTexture()
        list[#list + 1] = { key = "btn:" .. n, label = label, icon = icon, kind = "button", button = b }
        seen[label:lower()] = true
    end
    local comp = _G.AddonCompartmentFrame
    local entries = comp and comp.registeredAddons
    if type(entries) == "table" then
        for _, e in ipairs(entries) do
            local label = type(e.text) == "string" and e.text or nil
            if label and not seen[label:lower()] then
                list[#list + 1] = { key = "cmp:" .. label, label = label, icon = e.icon, kind = "compartment", entry = e }
                seen[label:lower()] = true
            end
        end
    end
    table.sort(list, function(a, b) return a.label:lower() < b.label:lower() end)
    return list
end

function A.Count() return #A.List() end

---------------------------------------------------------------------------
-- Off the map, and back
---------------------------------------------------------------------------
local function PutAwayButton(b)
    if X.Saved(b) and b:GetParent() == X.hider then return end
    X.PutAway(b)
end

local function Gather()
    if not taken then return end
    local lib = LDB()
    if lib and lib.GetButtonList then
        local ok, names = pcall(lib.GetButtonList, lib)
        if ok and type(names) == "table" then
            for _, name in ipairs(names) do
                local b = lib.GetMinimapButton and lib:GetMinimapButton(name)
                if b then PutAwayButton(b) end
            end
        end
    end
    if Minimap and Minimap.GetChildren then
        for _, child in ipairs({ Minimap:GetChildren() }) do
            if LooksLoose(child) and not loose[child] then
                loose[child] = true
                PutAwayButton(child)
            end
        end
    end
    if X.Rail and X.Rail.Update then X.Rail.Update(true) end
end
A.Gather = Gather

local callback = false
function A.Take()
    taken = true
    Gather()
    -- (an add-on that makes its button later: gathered then)
    local lib = LDB()
    if lib and not callback and lib.RegisterCallback then
        callback = true
        pcall(lib.RegisterCallback, A, "LibDBIcon_IconCreated", function()
            C_Timer.After(0, Gather)
        end)
    end
    -- (and loose ones made after login)
    C_Timer.After(3, Gather)
end

function A.Give()
    taken = false
    using = nil
    loose = {}
    -- (the buttons go back with everything else Sextant saved)
end

---------------------------------------------------------------------------
-- Using one: the add-on's own click, or its compartment entry
---------------------------------------------------------------------------
-- (the button over the row it's used from, unseen: a menu it opens anchors there)
local function Over(b, row)
    if not (row and b.SetParent) then return end
    b:SetParent(row)
    b:ClearAllPoints()
    b:SetPoint("CENTER", row, "LEFT", 20, 0)
    b:SetAlpha(0)
    using = b
end

function A.Back()
    local b = using
    using = nil
    if b and taken and b.SetParent then
        b:SetParent(X.hider)
        b:SetAlpha(1)
    end
end

-- Is an add-on's button out on its row now?
function A.InUse() return using ~= nil end

-- which: "LeftButton" or "RightButton"
function A.Use(item, which, row)
    which = which or "LeftButton"
    if item.button then
        A.Back()
        Over(item.button, row)
        local click = item.button.GetScript and item.button:GetScript("OnClick")
        if click then
            local ok, err = pcall(click, item.button, which, false)
            if not ok then IMF.Print(item.label .. ": " .. tostring(err)) end
        elseif item.button.Click then
            pcall(item.button.Click, item.button, which)
        end
        return true
    elseif item.entry and type(item.entry.func) == "function" then
        local ok, err = pcall(item.entry.func, item.label, which)
        if not ok then IMF.Print(item.label .. ": " .. tostring(err)) end
        return true
    end
    return false
end

-- Its tooltip (the add-on's own, from its data object), else its name
function A.Tip(item, owner)
    local tip = GameTooltip
    tip:SetOwner(owner, "ANCHOR_LEFT")
    local obj = item.button and item.button.dataObject
    if obj and type(obj.OnTooltipShow) == "function" then
        if not pcall(obj.OnTooltipShow, tip) then tip:SetText(item.label) end
    else
        tip:SetText(item.label)
    end
    tip:Show()
end
