-- The Handbook's settings
local IMF = ImmersedForever
local A = IMF.Handbook
local O = IMF.Options

function A.Options(root, rootLayout)
    O.Header(rootLayout, "Also from the quick menu (L3 + R3), with /imf handbook, or a key you bind.")
    O.Checkbox(root, "handbook", "enabled", "Handbook", "Off: no tab in the game's windows, gone from the quick menu, and L3 does nothing there. Its key is under Keybindings > AddOns > Immersed Forever: Handbook.")
    O.Checkbox(root, "handbook", "professions", "In the professions window", "A button in its title bar and a tab on its side. Opens it in that window's place, on the same profession: L3, R1 past the last tab, or a click. B goes back.")
    O.Checkbox(root, "handbook", "spellbook", "In the spellbook", "A button in its title bar and a tab on its side. Opens it in the spellbook's place, on your class's spells: L3 or a click. B goes back.")
    O.Checkbox(root, "handbook", "trainers", "L3 at a trainer", "Opens it beside the trainer's window: your class's spells, the weapon skills, or the recipes of the profession they teach. A row there learns everything at once.")
    O.Checkbox(root, "handbook", "hint", "Title bar button", "The book, L3 and \"Handbook\" in the title bar of the professions window and the spellbook, and over a trainer's window.")
    O.Checkbox(root, "handbook", "tip", "Tooltip beside it", "What the picked spell does, or the item a recipe makes. View turns it on and off in the window.")
    O.Checkbox(root, "handbook", "step", "Next step on screen", "A card on Lens's sidebar with the next thing to do: train, learn, or make. The quick menu picks what it follows.")
    O.Dropdown(root, "handbook", "stepArrow", "Arrow to the trainer", { { "town", "In town, or close by" },
        { "always", "Whenever there's something to learn" }, { "ask", "Only from the quick menu" } },
        "Lens's arrow leads to the trainer for the step on screen, then back to your quest.")
    O.Checkbox(root, "handbook", "stepSpells", "Spells to train on the step card", "Off: the card leaves out your class's spells (to train now, later, or from a quest) and shows only your professions. The Handbook still lists them.")
    O.Checkbox(root, "handbook", "stepFight", "Hide the step in a fight")
    O.Slider(root, "handbook", "ahead", "Class spells: levels ahead", 2, 60, 2, "How far past your level the Class page looks.")
    O.Header(rootLayout, "How many to make is \"about\": the odds are the ones measured in Classic.")
    O.Header(rootLayout, "Prices come from Signet or Auctionator, and merchants you've visited.")
end
