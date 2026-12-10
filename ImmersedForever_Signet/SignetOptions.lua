-- Signet's settings: its switches on its main page, a page per tab
local IMF = ImmersedForever
local O = IMF.Options
local SG = IMF.Signet
local Checkbox, Slider, Dropdown, Header = O.Checkbox, O.Slider, O.Dropdown, O.Header
local Page = O.Page or function(root, name) return Settings.RegisterVerticalLayoutSubcategory(root, name) end

function SG.Options(root, rootLayout)
    Header(rootLayout, "Signet is a tab of the game's auction window, made for the controller.")
    Checkbox(root, "signet", "enabled", "Signet", "Its tab at the auction house.")
    Checkbox(root, "signet", "openWithAH", "Open on Signet", "The auction house opens on Signet's tab. Off: the game's Buy tab, and Signet's a click (or /imf signet) away.")
    Dropdown(root, "signet", "place", "Where", { { "tab", "A tab of the auction window" }, { "beside", "A window beside it" } })
    Dropdown(root, "signet", "side", "Beside: which side", {
        { "auto", "Right, or left when there's no room" }, { "right", "Right" }, { "left", "Left" } })

    -- Budget
    local cat, layout = Page(root, "Budget")
    Dropdown(cat, "signet", "budget", "Budget", {
        { "carry", "What you carry" }, { "limit", "A limit you set" }, { "none", "No limit" } },
        "Y in the panel switches it too.")
    Slider(cat, "signet", "limit", "Your limit (gold)", 1, 1000, 1)
    Slider(cat, "signet", "reserve", "Keep for repairs (gold)", 0, 100, 1, "Taken off what you carry.")

    -- Upgrades
    cat, layout = Page(root, "Upgrades")
    Dropdown(cat, "signet", "view", "Show", { { "slots", "By slot" }, { "mix", "Best mix within budget" }, { "all", "All together" } }, "X in the panel switches it too.")
    Dropdown(cat, "signet", "sort", "All together, sorted by", {
        { "gain", "Biggest gain" }, { "pergold", "Gain a gold" }, { "price", "Price" } })
    Slider(cat, "signet", "perSlot", "Items a slot", 1, 8, 1, "Its Best deal always shows too.")
    Checkbox(cat, "signet", "beyond", "Show the strongest beyond your budget", "Dimmed: what to save for. Off by default: only what you can afford.")
    Checkbox(cat, "signet", "hideEmpty", "Hide slots with nothing better")
    Slider(cat, "signet", "minGain", "Upgrade at least (%)", 0, 100, 5, "Smaller gains are left out. L3 in the panel has this and the other filters.")
    Dropdown(cat, "signet", "valueBy", "Best deal counts", { { "price", "The buyout" }, { "cost", "What it costs you" } },
        "What it costs you: the buyout less what a vendor pays for the piece it replaces.")
    Slider(cat, "signet", "levelsBelow", "Search from this many levels below", 0, 60, 1,
        "Gear made for levels far below is rarely an upgrade; a smaller search is quicker.")
    Checkbox(cat, "signet", "autoScan", "Search as the auction house opens", "Off: R3 in the panel searches.")
    Header(layout, "How gear is scored (better by at least, the armour rule): Immersed Forever's Gear scoring page.")

    -- Another character
    cat, layout = Page(root, "Another character")
    Header(layout, "Your other characters are kept as they log in. For someone else's, describe it here; Back in the panel picks whom to shop for.")
    local classes = {}
    for _, c in ipairs(SG.CLASSES) do classes[#classes + 1] = { c, SG.CLASS_NAMES[c] } end
    Dropdown(cat, "signet", "customClass", "Class", classes)
    Dropdown(cat, "signet", "customTree", "Talent tree", function()
        local c = IMF.DB("signet").customClass
        local list = { { 0, "Any (the class's usual)" } }
        for i, name in ipairs(SG.TREES[c] or {}) do list[#list + 1] = { i, name } end
        return list
    end)
    Slider(cat, "signet", "customLevel", "Level", 1, 60, 1)

    -- Sell
    cat, layout = Page(root, "Sell")
    Slider(cat, "signet", "undercut", "Undercut (%)", 0, 20, 1, "Below Auctionator's price, or the lowest listed.")
    Dropdown(cat, "signet", "duration", "Auctions last", { { 1, "12 hours" }, { 2, "24 hours" }, { 3, "48 hours" } })
    Checkbox(cat, "signet", "noPrice", "List what has no price yet", "Items Auctionator hasn't seen: A looks them up.")
end
