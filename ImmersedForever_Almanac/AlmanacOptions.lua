-- The Almanac's settings
local IMF = ImmersedForever
local A = IMF.Almanac
local O = IMF.Options

function A.Options(root, rootLayout)
    O.Header(rootLayout, "Open it from the quick menu (L3 + R3), with /imf guide, or a key you bind.")
    O.Checkbox(root, "almanac", "enabled", "Almanac", "Off: gone from the quick menu, and L3 does nothing in the game's windows. Its key is under Keybindings > AddOns > Immersed Forever: Almanac.")
    O.Checkbox(root, "almanac", "professions", "L3 in the professions window", "Opens the Almanac on that profession's next step.")
    O.Checkbox(root, "almanac", "trainers", "L3 at a trainer", "Opens it on your class, or on the profession they teach.")
    O.Checkbox(root, "almanac", "hint", "Say so over those windows", "A small \"L3 Almanac\" over their top right corner while you play on the controller.")
    O.Checkbox(root, "almanac", "tip", "Tooltip beside it", "What the picked spell does, or the item a recipe makes. View turns it on and off in the window.")
    O.Slider(root, "almanac", "ahead", "Class spells: levels ahead", 2, 60, 2, "How far past your level the Class page looks.")
    O.Header(rootLayout, "How many to make is \"about\": the odds are the ones measured in Classic.")
    O.Header(rootLayout, "Prices come from Signet or Auctionator, and merchants you've visited.")
end
