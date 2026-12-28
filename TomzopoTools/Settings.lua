-- The page in the game's own options, under AddOns. Modules add to it.
local _, ns = ...

local category

-- Every setting, the modules' too: Header(text) and Check(db, key, name, tooltip, onChange) are called for each.
function ns.ListSettings(Header, Check)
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
    .. "and close. Without enough room, the newest window stays and the others close. Turn this off to drag it anywhere; it then opens where you left it.", ns.ApplyWindowSetting)
  Header("Lists")
  Check(TomzopoToolsDB, "compactLists", "Compact lists",
    "One line for each item, so more fit without scrolling. Turn this off for taller rows with two lines, "
    .. "which also say where each boss or vendor is.", ns.Refresh)
  ns.CallModules("Settings", Header, Check)
end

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

  ns.ListSettings(Header, Check)

  Settings.RegisterAddOnCategory(category)
end

function ns.OpenSettings()
  if not category then return ns.Print("The settings page isn't available.") end
  if InCombatLockdown() then return ns.Print("The game's options can't be opened in combat.") end -- protected
  Settings.OpenToCategory(category:GetID())
end
