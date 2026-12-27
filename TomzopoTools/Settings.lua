-- The page in the game's own options, under AddOns.
local _, ns = ...

local category

function ns.RegisterSettings()
  if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting) then return end
  local layout
  category, layout = Settings.RegisterVerticalLayoutCategory("Tomzopo Tools")

  local function Header(text) layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text)) end
  -- The game reads and writes db[key] itself; every one of these is on by default.
  local function Check(db, key, name, tooltip, onChange)
    local variable = "TomzopoTools_" .. key
    local setting = Settings.RegisterAddOnSetting(category, variable, key, db, Settings.VarType.Boolean, name, true)
    Settings.SetOnValueChangedCallback(variable, function() onChange() end)
    Settings.CreateCheckbox(category, setting, tooltip)
  end

  Header("Minimap")
  Check(TomzopoToolsDB, "minimap", "Show the minimap button",
    "Click the button to open or close the full window, right-click it for these settings, or drag it around the minimap.", ns.ApplyMinimapSetting)
  Header("Character sheet")
  Check(TomzopoToolsDB, "sheetTab", "Show the tab on the character sheet",
    "Without the tab, nothing is added to the character sheet. Type /tzt to open the full window.", ns.ApplySheetSettings)
  Check(TomzopoToolsDB, "dock", "Open with the character sheet",
    "Shows your list beside the character sheet whenever you open it. Needs the tab. "
    .. "Opening or closing the list there changes this too.", ns.ApplySheetSettings)
  Header("Window")
  Check(TomzopoToolsDB, "besideWindows", "Snap to game windows",
    "Opens where the game's own windows do, and moves to the right of them, such as your professions, as they open "
    .. "and close. It shrinks a little if there isn't enough room. Turn this off to drag it anywhere; it then opens where you left it.", ns.ApplyWindowSetting)
  Header("Dressing room")
  Check(TomzopoToolsCharDB, "showCosmetic", "Shirt and tabard slots",
    "Adds your shirt and tabard to the dressing room. To hide just one of them for now, right-click its slot. "
    .. "Saved for this character only.", ns.ApplyCosmeticSetting)

  Settings.RegisterAddOnCategory(category)
end

function ns.OpenSettings()
  if not category then return ns.Print("The settings page isn't available.") end
  if InCombatLockdown() then return ns.Print("The game's options can't be opened in combat.") end -- protected
  Settings.OpenToCategory(category:GetID())
end
