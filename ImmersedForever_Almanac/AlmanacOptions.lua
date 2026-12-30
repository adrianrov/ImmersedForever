-- The Almanac's settings
local IMF = ImmersedForever
local A = IMF.Almanac
local O = IMF.Options

function A.Options(root, rootLayout)
    O.Header(rootLayout, "The class spells you can train, what to make next to level a profession, and the way to the right trainer. Open it from the quick menu (L3 + R3), with /imf guide, or bind \"Open the Almanac\" (Keybindings > AddOns > Immersed Forever: Almanac).")
    O.Checkbox(root, "almanac", "enabled", "Almanac", "Off: gone from the quick menu, and L3 does nothing in the game's windows.")
    O.Checkbox(root, "almanac", "professions", "L3 in the professions window", "Opens the Almanac on that profession's next step.")
    O.Checkbox(root, "almanac", "trainers", "L3 at a trainer", "Opens it on your class, or on the profession they teach.")
    O.Checkbox(root, "almanac", "hint", "Say so over those windows", "A small \"L3 Almanac\" over their top right corner while you play on the controller.")
    O.Checkbox(root, "almanac", "tip", "Tooltip beside it", "What the picked spell does, or the item a recipe makes. View turns it on and off in the window.")
    O.Slider(root, "almanac", "ahead", "Class spells: levels ahead", 2, 60, 2, "How far past your level the Class page looks.")
    O.Header(rootLayout, "How many to make is \"about\": yellow recipes raise your skill about 3 times in 4 and green ones 1 in 4, as measured in Classic. The cheapest way uses today's prices from Signet or Auctionator, and merchants you've visited.")
end
