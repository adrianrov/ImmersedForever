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
    Dropdown(root, "signet", "padPointer", "The game's pointer", { { "hide", "Put away while the pad drives Signet" },
        { "keep", "Keep it" } }, "The pad's pointer shows apart from the row you're on; put away, it comes back as Signet closes.")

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
    Checkbox(cat, "signet", "autoScan", "Search as Upgrades opens", "Off: R3 in the panel searches.")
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
    local d = SG.Sell.Durations()
    Dropdown(cat, "signet", "duration", "Auctions last", { { 1, d[1] }, { 2, d[2] }, { 3, d[3] } }, "The game's own three.")
    Dropdown(cat, "signet", "pricing", "The price starts at", { { "undercut", "Undercut the lowest" },
        { "match", "Match the lowest" }, { "sold", "What you sold it for" }, { "usual", "The usual price" } },
        "With nobody listing it: what you sold it for, then its usual price, then your last price. Y in the panel steps through them.")
    Dropdown(cat, "signet", "undercutBy", "Undercut by", { { "1c", "1 copper" }, { "1s", "1 silver" }, { "1%", "1%" },
        { "5%", "5%" }, { "0", "Nothing (match it)" } }, "Under the lowest anyone else asks; never under your own.")
    Dropdown(cat, "signet", "sellQty", "How many to post", { { "all", "All you carry" }, { "stack", "A stack" }, { "one", "One" } },
        "X in the panel changes it for one sale.")
    Checkbox(cat, "signet", "autoFullScan", "Scan the auction house when it opens",
        "Every listing's price, when the last full scan was 15 minutes ago or more (the game's limit).")
    Checkbox(cat, "signet", "vendorFloor", "Never under what a vendor pays", "After the auction house's 5% cut.")
    Dropdown(cat, "signet", "sellMinGain", "Worth selling here when it beats a vendor by",
        { { 1, "Anything" }, { 100, "1 silver" }, { 500, "5 silver" }, { 1000, "10 silver" }, { 5000, "50 silver" } },
        "All you carry at its usual price, after the 5% cut and the deposit, against what a vendor pays for it. Less goes under \"Everything else\".")
    Checkbox(cat, "signet", "noPrice", "List what has no price yet", "Items no price source has seen.")
    Checkbox(cat, "signet", "sellOthers", "List everything else you could sell", "Items a vendor would take too.")

    -- Crafting
    cat, layout = Page(root, "Crafting")
    Header(layout, "What your professions can make, at today's prices. Open each profession's window once so Signet learns your recipes.")
    Dropdown(cat, "signet", "craftWhich", "Which recipes", { { "known", "The ones you know" },
        { "all", "Every recipe of your professions" } })
    Dropdown(cat, "signet", "craftSort", "Order", { { "selling", "What's selling first" }, { "profit", "Most profit first" },
        { "margin", "Most profit for each gold spent" }, { "name", "By name" } }, "X in the panel switches it too.")
    Checkbox(cat, "signet", "craftGroup", "Group by profession")
    Checkbox(cat, "signet", "craftProfitOnly", "Only the ones that make a profit")
    Checkbox(cat, "signet", "craftUnpriced", "Show the ones not priced yet", "At the end of the list; R3 in the panel checks their prices.")
    Dropdown(cat, "signet", "recipeSort", "Recipes worth buying: order", { { "selling", "What sells first" }, { "soon", "Pays for itself soonest" },
        { "profit", "Most profit first" }, { "price", "Cheapest first" } }, "X on that page switches it too.")
    Checkbox(cat, "signet", "recipeLater", "Recipes worth buying: show the ones above your skill")

    -- Crates
    cat, layout = Page(root, "Crates")
    Header(layout, "Waylaid Crates: what filling each costs you, against the Merchant's Favor it gives. R3 in the panel checks prices.")
    Dropdown(cat, "signet", "crateSort", "Order", { { "favor", "Cheapest Favor first" },
        { "pay", "Least to pay first" }, { "name", "By tier" } }, "X in the panel switches it too.")
    Dropdown(cat, "signet", "crateCarry", "What you carry", { { "free", "Counts as free (it's yours)" },
        { "price", "Counts at its price" } }, "Free: a crate or materials in your bags cost you nothing more. At its price: what you could sell them for counts too.")
    Checkbox(cat, "signet", "crateLevel", "Only crates your level can fill", "Expert crates from level 20, Artisan from 35. Crates you carry always show.")
    Dropdown(cat, "signet", "crateKind", "Which crates", { { "all", "All" },
        { "raw", "Gathered: herbs, ore, textiles, curiosities" }, { "made", "Crafted: fabrics, ingots, parts" } })
    Checkbox(cat, "signet", "crateUnpriced", "Show the ones not priced yet", "At the end of the list.")
end
