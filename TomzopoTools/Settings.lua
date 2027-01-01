-- The pages in the game's own options, under AddOns: the core's, and one under it for each module that has settings.
local _, ns = ...

local category

-- A switch under another one, which covers it: while that's on, this is ticked and grey, and what was picked here is kept for when it's off.
-- It's the game's own row with a template of ours (Settings.xml). The game's way, SetParentInitializer, can taint its options. What's here
-- only runs inside calls the game protects itself from, and the row's setting and the one above it are in its data.
TomzopoToolsSubCheckMixin = {}

function TomzopoToolsSubCheckMixin:Init(initializer)
  SettingsCheckboxControlMixin.Init(self, initializer)
  self.cbrHandles:SetOnValueChangedCallback(self.data.above:GetVariable(), self.EvaluateState, self)
end

function TomzopoToolsSubCheckMixin:IsEnabled()
  return SettingsCheckboxControlMixin.IsEnabled(self) and not self.data.above:GetValue()
end

function TomzopoToolsSubCheckMixin:EvaluateState()
  SettingsCheckboxControlMixin.EvaluateState(self)
  self.Checkbox:SetChecked(self.data.above:GetValue() or self:GetSetting():GetValue())
end

-- Such as by the game's Defaults button, which may get to this one first.
function TomzopoToolsSubCheckMixin:OnSettingValueChanged(setting, value)
  SettingsCheckboxControlMixin.OnSettingValueChanged(self, setting, value)
  self:EvaluateState()
end

-- Every setting, the core's and then each module's: Page(module) starts a module's, and Header(text) and
-- Check(db, key, name, tooltip, onChange, off, above) are called for what's on it, with off for those that are off by default, and above
-- for those that go under another: its key, in the same db. While that one is on, they count as on too.
-- Choose(db, key, name, tooltip, choices, onChange) is for a dropdown: choices are { value, text }, the first the default.
function ns.ListSettings(Page, Header, Check, Choose)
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
  for _, module in ipairs(ns.modules) do
    if module.Settings then
      Page(module)
      module.Settings(Header, Check, Choose)
    end
  end
end

function ns.RegisterSettings()
  if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting) then return end
  local page, layout, prefix -- the page being filled, and what its settings' names start with
  local settings = {} -- by name
  local nests = C_XMLUtil and C_XMLUtil.GetTemplateInfo("TomzopoToolsSubCheckTemplate") -- not until a restart, after an update with the game open
  category, layout = Settings.RegisterVerticalLayoutCategory("Tomzopo Tools")
  page, prefix = category, "TomzopoTools_"

  local function Page(module)
    page, layout = Settings.RegisterVerticalLayoutSubcategory(category, module.name)
    prefix = "TomzopoTools_" .. module.name .. "_" -- so modules can't take each other's
  end
  local function Header(text) layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(text)) end
  -- The game reads and writes db[key] itself; the default is for its Defaults button.
  local function Check(db, key, name, tooltip, onChange, off, above)
    local variable = prefix .. key
    local setting = Settings.RegisterAddOnSetting(page, variable, key, db, Settings.VarType.Boolean, name, not off)
    Settings.SetOnValueChangedCallback(variable, function() onChange() end)
    settings[variable] = setting
    if not (above and nests) then return Settings.CreateCheckbox(page, setting, tooltip) end
    local data = Settings.CreateSettingInitializerData(setting, nil, tooltip)
    data.indent, data.above = true, settings[prefix .. above]
    layout:AddInitializer(Settings.CreateSettingInitializer("TomzopoToolsSubCheckTemplate", data))
  end
  local function Choose(db, key, name, tooltip, choices, onChange)
    local variable = prefix .. key
    local setting = Settings.RegisterAddOnSetting(page, variable, key, db, Settings.VarType.String, name, choices[1][1])
    Settings.SetOnValueChangedCallback(variable, function() onChange() end)
    Settings.CreateDropdown(page, setting, function()
      local container = Settings.CreateControlTextContainer()
      for _, choice in ipairs(choices) do container:Add(choice[1], choice[2]) end
      return container:GetData()
    end, tooltip)
  end

  ns.ListSettings(Page, Header, Check, Choose)

  Settings.RegisterAddOnCategory(category)
end

function ns.OpenSettings()
  if not category then return ns.Print("The settings page isn't available.") end
  if InCombatLockdown() then return ns.Print("The game's options can't be opened in combat.") end -- protected
  Settings.OpenToCategory(category:GetID())
end
