-- Satchel's settings: its switches on its main page, a page per helper
local IMF = ImmersedForever
local O = IMF.Options
local Checkbox, Slider, Dropdown = O.Checkbox, O.Slider, O.Dropdown
local Colors, FontList, Header, Position = O.Colors, O.FontList, O.Header, O.Position
local Page = O.Page or function(root, name) return Settings.RegisterVerticalLayoutSubcategory(root, name) end

local STICKS = { { "PADLSTICK", "Left stick press (L3)" }, { "PADRSTICK", "Right stick press (R3)" }, { "none", "None" } }

function IMF.Satchel.Options(root, rootLayout)
    Header(rootLayout, "Satchel adds to the game's own bags; it never replaces them.")
    Checkbox(root, "satchel", "enabled", "Satchel", "All of Satchel's helpers.")
    Checkbox(root, "satchel", "upgrades", "Upgrade arrows", "An arrow on gear in your bags that beats what you wear.")
    Checkbox(root, "satchel", "sellJunk", "Sell junk at merchants", "Grey items sold as soon as a merchant opens.")
    Checkbox(root, "satchel", "repair", "Repair at merchants", "All your gear, as soon as a merchant who repairs opens.")
    Checkbox(root, "satchel", "cleanup", "Clean up with a stick press", "While the bags are open: the game's own sort.")
    Checkbox(root, "satchel", "full", "Full bags helper", "When the bags are nearly full: what to throw away, marked.")

    -- Upgrade arrows
    local cat = Page(root, "Upgrade arrows")
    Dropdown(cat, "satchel", "source", "Upgrades from", {
        { "auto", "Automatic (Pawn, else another upgrade addon, else Satchel)" },
        { "pawn", "Pawn" },
        { "builtin", "Satchel's own scoring" },
        { "none", "None (let another addon mark them)" } },
        "Pawn uses your Pawn scales. With Upgrade Scout or Cheap Upgrades, pick None or Automatic: they mark the bags themselves.")
    Dropdown(cat, "satchel", "scoring", "Satchel's scoring by", {
        { "auto", "Stats for your spec, else item level" },
        { "stats", "Stats for your spec" },
        { "ilvl", "Item level" } })
    Slider(cat, "satchel", "margin", "Better by at least (%)", 0, 25, 1, "Small gains below this get no arrow.")
    Checkbox(cat, "satchel", "armorOnly", "Only your armour type", "Plate for a warrior, cloth for a mage...")
    Dropdown(cat, "satchel", "arrowColor", "Arrow colour", Colors("satchel", "arrowColor"))
    Slider(cat, "satchel", "arrowSize", "Arrow size", 10, 30, 1)
    Dropdown(cat, "satchel", "arrowCorner", "Arrow corner", {
        { "TOPLEFT", "Top left" }, { "TOPRIGHT", "Top right" }, { "BOTTOMLEFT", "Bottom left" },
        { "BOTTOMRIGHT", "Bottom right" } })

    -- Merchants
    cat = Page(root, "Merchants")
    Checkbox(cat, "satchel", "guildRepair", "Repair from the guild bank first", "When your guild pays and the bank has enough.")
    Checkbox(cat, "satchel", "report", "Say what it came to", "A chat line: repaired for, sold for.")

    -- Clean-up
    local layout
    cat, layout = Page(root, "Clean-up")
    Dropdown(cat, "satchel", "cleanupKey", "Button", STICKS, "Only while the bags are open; changes wait for a fight to end.")
    Checkbox(cat, "satchel", "hint", "Show the button over the bags", "And how many slots are free.")

    -- Full bags
    cat, layout = Page(root, "Full bags")
    Slider(cat, "satchel", "fullAt", "Help when free slots are at most", 0, 10, 1)
    Slider(cat, "satchel", "picks", "How many to suggest", 1, 6, 1)
    Checkbox(cat, "satchel", "marks", "Mark them in the bags", "A red rim and cross.")
    Checkbox(cat, "satchel", "keepConsumables", "Never suggest food, potions and the like")
    Checkbox(cat, "satchel", "keepRare", "Never suggest rare or better")
    Dropdown(cat, "satchel", "prices", "Worth by", {
        { "auto", "Auction price (Auctionator) when known, else vendor" }, { "vendor", "Vendor price" } })
    Checkbox(cat, "satchel", "card", "A card on screen", "Off, or without Lens: a chat line.")
    Dropdown(cat, "satchel", "font", "Card title font", FontList())
    Slider(cat, "satchel", "titleSize", "Card title size", 10, 24, 1)
    Slider(cat, "satchel", "textSize", "Card text size", 9, 20, 1)
    Position(cat, layout, "satchel")
end
