-- The dev window: a strip under the main window. Left out of every release, with its lines in the .toc.
local ADDON, ns = ...

local TOOLS_W, TOOLS_H = 376, 48

-- The core and its modules, whichever are loaded.
local function OurAddons()
  local names = {}
  for i = 1, C_AddOns.GetNumAddOns() do
    local name = C_AddOns.GetAddOnInfo(i)
    if name:find("^" .. ADDON) and C_AddOns.IsAddOnLoaded(name) then table.insert(names, name) end
  end
  return names
end

-- Megabytes. Slow with many addons, since the game counts them all, so only when the window opens.
local function Memory()
  UpdateAddOnMemoryUsage()
  local kb = 0
  for _, name in ipairs(OurAddons()) do kb = kb + GetAddOnMemoryUsage(name) end
  return kb / 1024
end

-- Milliseconds a frame, over the last 60, or nil if the game isn't measuring.
local function Time()
  if not (C_AddOnProfiler and C_AddOnProfiler.IsEnabled()) then return end
  local ms = 0
  for _, name in ipairs(OurAddons()) do ms = ms + C_AddOnProfiler.GetAddOnMetric(name, Enum.AddOnProfilerMetric.RecentAverageTime) end
  return ms
end

-- The game's own tools, as /fstack, /etrace and /tinspect open them.
local function ToggleFrameStack()
  DebugTools_LoadUI()
  FrameStackTooltip_ToggleDefaults()
end
local function ToggleEventTrace()
  EventTrace_LoadUI()
  EventTrace:SetShown(not EventTrace:IsShown())
end
-- All our globals: the core (TomzopoTools), the saved data and the named frames. Click one there to look inside.
local function Inspect()
  DebugTools_LoadUI()
  local ours = {}
  for name, value in pairs(_G) do
    if type(name) == "string" and name:find("^" .. ADDON) then ours[name] = value end
  end
  DisplayTableInspectorWindow(ours, "Tomzopo Tools")
end

---------------------------------------------------------------- resets
local OWN = { devReopen = true, devAdvanced = true, devSettings = true, devBackup = true } -- this window's, which no reset touches

local function SavedData()
  local all = {}
  for name, value in pairs(_G) do
    if type(name) == "string" and name:find("^" .. ADDON .. ".*DB$") and type(value) == "table" then all[name] = value end
  end
  return all
end

-- "settings" unless the core or its module says otherwise.
local function Kind(name, key)
  if ns.saved[name .. "." .. key] then return ns.saved[name .. "." .. key] end
  for _, module in ipairs(ns.modules) do
    local kind = module.saved and module.saved[name .. "." .. key]
    if kind then return kind end
  end
  return "settings"
end

-- what: "settings", "lists" or "everything". What there was is kept with the character, since part of it is theirs.
local function Reset(what)
  local backup = {}
  for name, db in pairs(SavedData()) do
    local copy = {}
    for key, value in pairs(db) do
      if not OWN[key] then
        copy[key] = type(value) == "table" and CopyTable(value) or value
        if what == "everything" or Kind(name, key) == what then db[key] = nil end
      end
    end
    backup[name] = copy
  end
  TomzopoToolsCharDB.devBackup = backup
  ReloadUI() -- the defaults are filled in on loading
end

local function UndoReset()
  local backup = TomzopoToolsCharDB.devBackup
  for name, db in pairs(SavedData()) do
    if backup[name] then
      for key in pairs(db) do if not OWN[key] then db[key] = nil end end
      for key, value in pairs(backup[name]) do db[key] = value end
      backup[name] = nil
    end
  end
  if not next(backup) then TomzopoToolsCharDB.devBackup = nil end -- else a module is turned off: its part waits for it
  ReloadUI()
end

StaticPopupDialogs["TOMZOPOTOOLS_DEV"] = {
  text = "%s", button1 = YES or "Yes", button2 = CANCEL or "Cancel",
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  OnAccept = function(_, onAccept) onAccept() end,
}
local function Ask(text, onAccept) StaticPopup_Show("TOMZOPOTOOLS_DEV", text, nil, onAccept) end

---------------------------------------------------------------- the window
local function Tooltip(frame, title, text)
  frame:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(title)
    GameTooltip:AddLine(text, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Button(parent, text, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(122, 22)
  b:SetText(text)
  b:SetScript("OnClick", onClick)
  return b
end

local function Check(parent, text, onClick)
  local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  check:SetSize(24, 24)
  check:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
  check.label = parent:CreateFontString(nil, "OVERLAY", ns.Font("GameFontHighlightSmall"))
  check.label:SetPoint("LEFT", check, "RIGHT", 1, 0)
  check.label:SetJustifyH("LEFT")
  check.label:SetWordWrap(false)
  check.label:SetText(text)
  return check
end

-- The settings pages' switches, one page at a time, and the resets. advanced:Arrange(wide) returns its height.
local function CreateAdvanced(dev)
  local advanced = CreateFrame("Frame", nil, dev)
  advanced.pages = { { name = "Core", icon = "Interface\\AddOns\\TomzopoTools\\Media\\Minimap", checks = {} } }
  local function Page(module) table.insert(advanced.pages, { name = module.name, icon = module.icon, checks = {} }) end
  local function Label(page) return (page.icon and "|T" .. page.icon .. ":16:16|t " or "") .. page.name end
  local function Skip() end -- no headings here
  ns.ListSettings(Page, Skip, function(db, key, name, tooltip, onChange, _, above)
    local check = Check(advanced, name, function(on)
      db[key] = on
      onChange()
    end)
    check.db, check.key, check.above = db, key, above
    Tooltip(check, name, tooltip)
    table.insert(advanced.pages[#advanced.pages].checks, check)
  end, Skip) -- nor room for the settings that are dropdowns

  -- The page picked, by name. The core's if that module is off.
  local function Shown()
    for _, page in ipairs(advanced.pages) do
      if page.name == TomzopoToolsDB.devSettings then return page end
    end
    return advanced.pages[1]
  end
  advanced.dropdown = ns.CreateDropdown(advanced, 150)
  advanced.dropdown:SetPoint("TOPLEFT")
  advanced.dropdown:SetupMenu(function(_, root)
    for _, page in ipairs(advanced.pages) do
      root:CreateRadio(Label(page), function() return Shown() == page end, function()
        TomzopoToolsDB.devSettings = page.name
        dev.Arrange()
      end)
    end
  end)

  -- In a menu, away from the switches, so none is a single click away. Its title is under the mouse when it opens, so a double click does nothing.
  local after = "\n\nThe UI reloads. Undo Reset brings back what you have now, until the next reset."
  advanced.reset = Button(advanced, "Reset...", function(self)
    MenuUtil.CreateContextMenu(self, function(_, root)
      local function Add(icon, text, question, onAccept) root:CreateButton(ns.MenuText(icon, text), function() Ask(question, onAccept) end) end
      root:CreateTitle("Reset to defaults")
      if TomzopoToolsCharDB.devBackup then
        Add("restore", "Undo Reset", "Undo this character's last reset? Anything changed since then is lost.\n\nThe UI reloads.", UndoReset)
        root:CreateDivider()
      end
      Add("settings", "Reset Settings", "Reset the addon's settings to their defaults?\n\nThat's the switches, the window and minimap button's places, and what was "
        .. "last looked at. Lists and what's collected stay." .. after, function() Reset("settings") end)
      Add("lists", "Reset Lists", "Reset all gear lists and consumables to their defaults, for every class?\n\nShirt, tabard and wanted amounts are this "
        .. "character's only." .. after, function() Reset("lists") end)
      Add("remove", "Reset Everything", "Reset everything the addon has saved, as for a new player?\n\nThat's settings, lists and what this character has collected. "
        .. "What other characters have saved for themselves stays." .. after, function() Reset("everything") end)
    end)
  end)
  advanced.reset:SetWidth(80)
  advanced.reset:SetPoint("TOPRIGHT", 0, -1)
  Tooltip(advanced.reset, "Reset", "The settings, the lists or everything. Each asks first, and can be undone.")

  function advanced:Update()
    for _, page in ipairs(self.pages) do
      for _, check in ipairs(page.checks) do
        local covered = check.above and check.db[check.above] == true -- ticked and grey, as in the options
        check:SetChecked(covered or check.db[check.key] == true)
        check:SetEnabled(not covered)
        check.label:SetAlpha(covered and 0.5 or 1)
      end
    end
  end
  function advanced:Arrange(wide)
    -- The switches go between the dropdown and Reset in the full window, and under them beside the sheet. At most two rows in the full
    -- window, so it fits on a screen 768 high. Names too long for that are in full in the tooltips.
    local shown = Shown()
    ns.SetDropdownText(self.dropdown, Label(shown))
    local columns = wide and math.max(4, math.ceil(#shown.checks / 2)) or 2
    local width = wide and math.floor(700 / columns) or 188
    local left, top = wide and 159 or 0, wide and 0 or 28
    for _, page in ipairs(self.pages) do
      for i, check in ipairs(page.checks) do
        check:SetShown(page == shown)
        check.label:SetShown(page == shown) -- it isn't the checkbox's child
        check:ClearAllPoints()
        check:SetPoint("TOPLEFT", left + (i - 1) % columns * width - 3, -top - math.floor((i - 1) / columns) * 22)
        check.label:SetWidth(width - 28)
      end
    end
    return math.max(top + math.ceil(#shown.checks / columns) * 22, 26) + 10
  end
  return advanced
end

-- Called by Window.lua once the main window f exists. A child of it, so the two show and hide together.
function ns.CreateDevWindow(f)
  local dev = CreateFrame("Frame", "TomzopoToolsDevFrame", f, "TooltipBackdropTemplate")
  f.dev = dev
  dev:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -2)
  dev:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -2)
  dev:EnableMouse(true)

  local function Line(y, font, text)
    local line = dev:CreateFontString(nil, "OVERLAY", font)
    line:SetPoint("TOPLEFT", 12, y)
    line:SetWidth(225)
    line:SetJustifyH("LEFT")
    line:SetWordWrap(false)
    line:SetText(text)
    return line
  end
  -- Addons can't run Git: cargo addon dev writes DevInfo.lua.
  local info = ns.devInfo
  dev.version = Line(-11, ns.Font("GameFontHighlight"), info and info.version or "Version not known")
  dev.checkout = Line(-29, ns.Font("GameFontNormalSmall"), info and (info.worktree .. ", " .. (info.branch ~= "" and "on " .. info.branch or "no branch"))
    or "Run cargo addon dev, then restart the game")
  dev.asOf = Line(-47, ns.Font("GameFontDisableSmall"), info and "As of the last switch, " .. info.date or "")
  dev.usage = Line(-65, ns.Font("GameFontDisableSmall"), "")

  dev.reload = Button(dev, "Reload UI", function() ReloadUI() end)
  dev.reload:SetWidth(130)
  dev.reload:SetPoint("TOPRIGHT", -12, -11)
  -- Not in the text, where it sits too high. Held by the text, so it moves with it when pressed; the two are centred together.
  local text, icon = dev.reload:GetFontString(), dev.reload:CreateTexture(nil, "OVERLAY")
  text:ClearAllPoints()
  text:SetPoint("CENTER", 9, 0)
  icon:SetTexture("Interface\\Buttons\\UI-RefreshButton")
  icon:SetSize(14, 14)
  icon:SetPoint("RIGHT", text, "LEFT", -4, -1)
  dev.reopen = Check(dev, "Open after reload", function(on) TomzopoToolsDB.devReopen = on or nil end)
  dev.reopen:SetPoint("TOPLEFT", dev.reload, "TOPLEFT", -2, -26)
  dev.reopen:SetChecked(TomzopoToolsDB.devReopen == true)
  -- The game's own setting, so it's for every addon's errors, and stays on without this window.
  dev.showErrors = Check(dev, "Show Lua errors", function(on) SetCVar("scriptErrors", on and "1" or "0") end)
  dev.showErrors:SetPoint("TOPLEFT", dev.reload, "TOPLEFT", -2, -48)

  local tools = CreateFrame("Frame", nil, dev)
  tools:SetSize(TOOLS_W, TOOLS_H)
  local function Tool(column, row, text, onClick)
    local b = Button(tools, text, onClick)
    b:SetPoint("TOPLEFT", (column - 1) * 127, -(row - 1) * 26)
    return b
  end
  dev.frameStack = Tool(1, 1, "Frame Stack", ToggleFrameStack)
  dev.eventTrace = Tool(2, 1, "Event Trace", ToggleEventTrace)
  dev.inspect = Tool(3, 1, "Inspect", Inspect)
  -- The game keeps errors even when it isn't showing them.
  dev.errors = Tool(1, 2, "Errors", function() ScriptErrorsFrame:SetShown(not ScriptErrorsFrame:IsShown()) end)
  dev.advanced = CreateAdvanced(dev)

  -- The tools go between the text and Reload UI in the full window, and under them beside the sheet.
  local function Arrange()
    local wide, open = not ns.Docked(), TomzopoToolsDB.devAdvanced == true
    local height = wide and 90 or 147
    tools:ClearAllPoints()
    if wide then tools:SetPoint("TOPRIGHT", -162, -11) else tools:SetPoint("TOPLEFT", 12, -88) end
    dev.toggle:SetText(open and "Hide Advanced" or "Show Advanced")
    dev.advanced:SetShown(open)
    if open then
      dev.advanced:ClearAllPoints()
      dev.advanced:SetPoint("TOPLEFT", 12, -height)
      dev.advanced:SetPoint("BOTTOMRIGHT", -12, 0)
      height = height + dev.advanced:Arrange(wide)
    end
    dev:SetHeight(height)
    f:SetClampRectInsets(0, ns.TabsWidth(), 0, -height - 2) -- on screen with the main window and its tabs
  end

  local memory, wait = 0, 0
  local function Update()
    local ms = Time()
    dev.usage:SetText(("%.1f MB when opened"):format(memory) .. (ms and (", %.2f ms a frame"):format(ms) or ""))
    local errors = ScriptErrorsFrame:GetCount()
    dev.errors:SetText(errors > 0 and "Errors (" .. errors .. ")" or "Errors")
    dev.errors:SetEnabled(errors > 0)
    dev.showErrors:SetChecked(GetCVarBool("scriptErrors") == true) -- it can be changed elsewhere, as can the settings
    dev.advanced:Update()
  end
  dev.toggle = Tool(2, 2, "", function()
    TomzopoToolsDB.devAdvanced = not TomzopoToolsDB.devAdvanced or nil
    Arrange()
  end)
  -- The side in view, until the next reload: its symbol is lit, the other's grey.
  dev.sides = {}
  local function ShowSide()
    for side, b in pairs(dev.sides) do
      local on = ns.Faction() == side
      b.icon:SetDesaturated(not on)
      b.icon:SetAlpha(on and 1 or 0.5)
    end
  end
  for i, side in ipairs({ "Alliance", "Horde" }) do
    local b = ns.IconButton(tools, side, function(texture)
      texture:SetTexture("Interface\\TargetingFrame\\UI-PVP-" .. side)
      texture:SetTexCoord(2 / 64, 38 / 64, 2 / 64, 38 / 64) -- the rest of it is empty
    end, function()
      ns.otherFaction = side ~= UnitFactionGroup("player") and side or nil
      ShowSide()
      ns.PlaceHeader() -- it names a reputation
      ns.Refresh()
    end)
    b:SetSize(26, 24)
    b.icon:SetSize(24, 24)
    b:SetPoint("CENTER", tools, "TOPLEFT", 315 + (i == 1 and -18 or 18), -37) -- in the middle of the third column
    Tooltip(b, "View as " .. side, "Shows this side's gear and sources, until the UI reloads. Your character stays as it is.")
    dev.sides[side] = b
  end
  ShowSide()

  dev.Arrange = Arrange -- for the settings dropdown
  Arrange()
  f:HookScript("OnSizeChanged", Arrange) -- from beside the sheet to the full window, or back
  dev:SetScript("OnShow", function()
    memory, wait = Memory(), 0
    Arrange()
    Update()
  end)
  dev:SetScript("OnUpdate", function(_, elapsed)
    wait = wait + elapsed
    if wait < 1 then return end
    wait = 0
    Update()
  end)
end

-- After a /reload only: not on login, nor on a loading screen.
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function(_, _, _, isReload)
  if not (isReload and TomzopoToolsDB.devReopen) then return end
  C_Timer.After(0, function()
    if not (TomzopoToolsFrame and TomzopoToolsFrame:IsShown()) then TomzopoTools_Toggle() end
  end)
end)
