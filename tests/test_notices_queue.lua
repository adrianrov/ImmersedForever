-- Lens's buff notices: how many show at once, the rest waiting their turn
local T = ...
local IMF = T.IMF
local W = T.W
local NT = IMF.Notices
local st = NT.stack

local function Content(key) return { key = key, sig = key, lines = { { lt = key } } } end
local function Shown()
    local out = {}
    for i = 1, st:Max() do
        local it = st.items[i]
        if it then out[#out + 1] = it.content.key end
    end
    return table.concat(out, ",")
end

local saved = {}
local function Setup()
    local s = IMF.DB("notices")
    saved.max, saved.grow, saved.now = s.maxShown, s.grow, W.now
    st:Clear()
    W.now = 100
end
local function Teardown()
    local s = IMF.DB("notices")
    s.maxShown, s.grow, W.now = saved.max, saved.grow, saved.now
    st:Clear()
end

T.test("notices: 3 at once and stacking down by default", function()
    local s = IMF.DB("notices")
    T.eq(IMF.DEFAULTS.notices.maxShown, 3, "maxShown")
    T.eq(IMF.DEFAULTS.notices.grow, "down", "grow")
    T.eq(s.maxShown, 3, "db maxShown")
end)

T.test("notices: the fourth waits, its time not running, then shows", function()
    Setup()
    for i = 1, 5 do st:Push(Content("a" .. i), 5) end
    T.eq(Shown(), "a1,a2,a3", "three show")
    T.eq(#st.items, 5, "two wait")
    T.eq(st.items[4].untilT, nil, "waiting: no time yet")
    W.now = 104
    st:Update(0.1)
    T.eq(Shown(), "a1,a2,a3", "still the first three")
    W.now = 105.5
    st:Update(0.1)
    T.eq(Shown(), "a4,a5", "the waiting ones show")
    T.near(st.items[1].untilT, 110.5, 1e-6, "its time starts when it shows")
    W.now = 111
    st:Update(0.1)
    T.eq(#st.items, 0, "all gone")
    Teardown()
end)

T.test("notices: the same one waiting is changed in place", function()
    Setup()
    for i = 1, 4 do st:Push(Content("a" .. i), 5) end
    st:Push(Content("a4"), 7)
    T.eq(#st.items, 4, "not twice")
    T.eq(st.items[4].hold, 7, "new hold")
    T.eq(st.items[4].untilT, nil, "still waiting")
    Teardown()
end)

T.test("notices: the most at once follows the setting", function()
    Setup()
    IMF.DB("notices").maxShown = 1
    for i = 1, 3 do st:Push(Content("a" .. i), 5) end
    st:Update(0.1)
    T.eq(Shown(), "a1", "one at a time")
    IMF.DB("notices").maxShown = 2
    st:Update(0.1)
    T.eq(Shown(), "a1,a2", "two now")
    T.ok(st.items[2].untilT, "second's time starts")
    IMF.DB("notices").grow = "up"
    st:Update(0.1)
    Teardown()
end)

T.test("notices: other stacks still drop rather than wait", function()
    local other = IMF.CardStack.New("TestNoticeStack", "tracker", "right", 2, "alerts")
    W.now = 100
    for i = 1, 6 do other:Push(Content("b" .. i), 3) end
    T.eq(#other.items, 4, "kept twice the max")
    T.eq(other.items[1].content.key, "b3", "oldest dropped")
    T.ok(other.items[4].untilT, "time runs for all")
end)
