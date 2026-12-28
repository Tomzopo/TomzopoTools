local _, ns = ...

local CLASS_ORDER = { "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }
local FULL_W, FULL_H, BESIDE_W, BESIDE_MIN_H = 780, 612, 410, 464
local TOP, FOOT = 90, 28 -- heights of the header and footer around the tabs' own parts
ns.TOP, ns.FOOT, ns.BESIDE_W = TOP, FOOT, BESIDE_W

local f                 -- main window
local page              -- the module whose tab is open
local selected = ns.selected
-- "float": the full window. "beside": next to the character sheet, own class only.
local mode = "float"
function ns.Docked() return mode ~= "float" end
local Docked = ns.Docked
-- The sheet and the full window each remember their own place, under this.
function ns.PlaceKey() return Docked() and "sheet" or "last" end

---------------------------------------------------------------- the foot of the window
-- Everything is from WowSims unless its module says otherwise.
local function DrawCredit()
  f.credit:SetText(page.Credit and page.Credit() or page.credit .. " from WowSims, " .. ns.DataVersion:match("%S+$"))
end
local function Source()
  if page.Source then return page.Source() end
  return "WowSims", ns.SimPage(selected.spec)
end

function ns.SetProgress(value, total, text)
  f.progress:SetMinMaxValues(0, math.max(total, 1))
  f.progress:SetValue(value)
  f.progress.text:SetText(text)
end

---------------------------------------------------------------- selecting: class > spec > version
-- Names with their icon in front, for the dropdowns and their menus.
local function ClassLabel(c)
  local atlas = "classicon-" .. c:lower()
  local icon = ns.HasAtlas(atlas) and "|A:" .. atlas .. ":18:18|a " or "|TInterface\\Icons\\ClassIcon_" .. c .. ":18:18|t "
  local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c]
  return icon .. (color and color:WrapTextInColorCode(ns.ClassName(c)) or ns.ClassName(c))
end
local function SpecLabel(s) return "|TInterface\\Icons\\" .. s.icon .. ":18:18:0:0:64:64:5:59:5:59|t " .. s.name end

-- The module that splits versions into lists, if there is one: on the sheet one dropdown picks both.
local function Splitter()
  for _, module in ipairs(ns.modules) do if module.VersionMenu then return module end end
end

-- Class and spec, with the version under them. Modules can then add dropdowns, and make room for them.
function ns.PlaceHeader()
  if not selected.version then return end
  local docked = Docked()
  f.classDropdown:SetShown(not docked) -- on the sheet it's always your own class
  f.specDropdown:ClearAllPoints()
  f.specDropdown:SetPoint("TOPLEFT", docked and 68 or 246, -29)
  f.specDropdown:SetWidth(docked and BESIDE_W - 138 or 190)
  local dropdown = #selected.spec.versions > 1 or (docked and Splitter() ~= nil)
  f.dropdown:SetShown(dropdown)
  f.dropdown:ClearAllPoints()
  f.dropdown:SetPoint("TOPLEFT", 68, -58)
  f.dropdown:SetWidth(docked and BESIDE_W - 138 or 190)
  ns.SetDropdownText(f.dropdown, selected.version.name)
  f.heading:SetShown(not dropdown)
  f.heading:ClearAllPoints()
  f.heading:SetPoint("TOPLEFT", 72, -64)
  f.heading:SetText(selected.version.name == "Standard" and "" or selected.version.name)
  ns.CallModules("Header", docked)
end

-- Unknown or missing names fall back to the first of each.
function ns.Select(class, specName, versionName)
  local spec = ns.Named(ns.Classes[class], specName)
  local version = ns.Named(spec.versions, versionName)
  selected.class, selected.spec, selected.version = class, spec, version
  TomzopoToolsCharDB[ns.PlaceKey()] = { class = class, spec = spec.name, version = version.name }
  if spec.name:find("^Feral") then TomzopoToolsCharDB.feral = spec.name end -- for ns.PlayerSpec
  local tag = ns.BuildTag()
  if f.SetTitle then f:SetTitle((tag and "|cffff8000" .. tag .. "|r " or "") .. "Tomzopo Tools: " .. spec.name .. " " .. ns.ClassName(class)) end
  ns.SetDropdownText(f.classDropdown, ClassLabel(class))
  ns.SetDropdownText(f.specDropdown, SpecLabel(spec))
  ns.CallModules("Select")
  DrawCredit()
  ns.PlaceHeader()
  ns.Refresh()
end

local function CreateSelectors()
  f.classDropdown = ns.CreateDropdown(f, 170)
  f.classDropdown:SetPoint("TOPLEFT", 68, -29)
  f.classDropdown:SetupMenu(function(_, root)
    for _, c in ipairs(CLASS_ORDER) do
      root:CreateRadio(ClassLabel(c), function() return selected.class == c end, function() if c ~= selected.class then ns.Select(c) end end)
    end
  end)
  f.specDropdown = ns.CreateDropdown(f)
  f.specDropdown:SetupMenu(function(_, root)
    for _, s in ipairs(selected.class and ns.Classes[selected.class] or {}) do
      root:CreateRadio(SpecLabel(s), function() return selected.spec == s end, function() ns.Select(selected.class, s.name) end)
    end
  end)
  f.dropdown = ns.CreateDropdown(f)
  f.dropdown:SetupMenu(function(_, root)
    local versions = selected.spec and selected.spec.versions or {}
    local splitter = Docked() and Splitter()
    for _, v in ipairs(versions) do
      if splitter then
        if #versions > 1 then root:CreateTitle(v.name) end
        splitter.VersionMenu(root, v)
      else
        root:CreateRadio(v.name, function() return selected.version == v end, function() ns.Select(selected.class, selected.spec.name, v.name) end)
      end
    end
  end)
  f.heading = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
end

---------------------------------------------------------------- building the window
-- A bar like the ones on the reputation and skill pages.
local function ProgressBar()
  local bar = CreateFrame("StatusBar", nil, f)
  bar:SetStatusBarTexture("Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar")
  bar:SetStatusBarColor(0, 0.6, 0.1) -- the game's "Friendly" green
  local bg = bar:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0, 0, 0, 0.6)
  bar.border = bar:CreateTexture(nil, "OVERLAY", nil, -1)
  bar.border:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-Skills-BarBorder")
  bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  bar.text:SetPoint("CENTER")
  return bar
end

-- The border art is 256x32 around a 248x14 opening with cut corners, and scales with the bar.
-- The bar sits a little inside the opening, so its square corners don't stick out.
local function PlaceProgress(point, x, y, w)
  local sx, top = w / 248, 1.5
  local side = 2.5 * sx
  f.progress:ClearAllPoints()
  f.progress:SetPoint(point, x + side, y - (point:find("TOP") and top or 0))
  f.progress:SetSize(w - 2 * side, 14 - top)
  f.progress.border:SetSize(256 * sx, 32)
  f.progress.border:SetPoint("LEFT", -4 * sx - side, top / 2 - 1)
end

-- The modules that have one, as tabs on the right edge like the character sheet's own. Just one needs no tab.
local PAGE_TABS_W = 44
function ns.TabsWidth() return #ns.pages > 1 and PAGE_TABS_W or 0 end

local function SelectPage(module)
  if module == page then return f.pages[page.id]:SetChecked(true) end
  if page.Hide then page.Hide() end
  page = module
  TomzopoToolsCharDB.page = page.id
  ns.ApplyLayout()
  DrawCredit()
  if page.Show then page.Show() end
  ns.Refresh()
end

local function CreatePages()
  f.pages = {}
  page = ns.pages[1]
  local above
  for _, module in ipairs(ns.pages) do
    if module.id == TomzopoToolsCharDB.page then page = module end -- unless that one has been turned off
    local t = ns.MakeSideTab("TomzopoToolsPage" .. module.name, f, function(button) if button == "LeftButton" then SelectPage(module) end end)
    t.Icon:SetTexture(module.icon)
    t.tooltipText = module.name
    if above then t:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -2) else t:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, -TOP) end
    t:SetShown(#ns.pages > 1)
    f.pages[module.id], above = t, t
  end
  f:SetClampRectInsets(0, ns.TabsWidth(), 0, 0) -- the tabs stay on screen too
end

local function CreateWindow()
  f = CreateFrame("Frame", "TomzopoToolsFrame", UIParent, "PortraitFrameTemplate")
  f:SetPortraitToAsset("Interface\\Icons\\INV_Sword_22") -- Teebu's Blazing Longsword
  f:Hide()
  f:SetSize(FULL_W, FULL_H)
  f:SetPoint("CENTER")
  f:SetFrameStrata("HIGH")
  f:SetToplevel(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function()
    if not (Docked() or TomzopoToolsDB.besideWindows) then f:StartMoving() end -- the game's own windows can't be moved
  end)
  f:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    if Docked() or TomzopoToolsDB.besideWindows then return end
    local point, _, relPoint, x, y = f:GetPoint(1)
    TomzopoToolsDB.pos = { point, relPoint, x, y }
  end)
  if f.CloseButton then -- closing the panel keeps it closed; Escape or closing the sheet doesn't
    f.CloseButton:HookScript("OnClick", function() if Docked() then TomzopoToolsDB.dock = false end end)
  end
  tinsert(UISpecialFrames, "TomzopoToolsFrame")

  CreateSelectors()
  CreatePages()

  f.progress = ProgressBar()
  f.settings = ns.IconButton(f, "Settings", function(t)
    t:SetAtlas("QuestLog-icon-setting")
    t:SetDesaturated(true)
  end, function() ns.OpenSettings() end)
  ns.CallModules("Create", f)

  f.credit = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.credit:SetPoint("BOTTOMLEFT", 14, 10)
  f.source = CreateFrame("Button", nil, f)
  f.source:SetPoint("TOPLEFT", f.credit, -4, 4)
  f.source:SetPoint("BOTTOMRIGHT", f.credit, 4, -4)
  f.source:SetScript("OnClick", function() ns.ShowLink(Source()) end)
  f.source:SetScript("OnEnter", function(self)
    f.credit:SetTextColor(1, 1, 1)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Click for a link to " .. (Source()))
    GameTooltip:Show()
  end)
  local function Rest() f.credit:SetTextColor(0.44, 0.84, 1); GameTooltip:Hide() end -- the game's link colour
  f.source:SetScript("OnLeave", Rest)
  Rest()

  f:SetScript("OnShow", function()
    if page.Show then page.Show() end
    ns.Refresh()
  end)
  f:HookScript("OnShow", ns.UpdateTab)
  f:HookScript("OnHide", function()
    if page.Hide then page.Hide() end
    ns.UpdateTab()
  end)
  if ns.CreateDevWindow then ns.CreateDevWindow(f) end -- Dev.lua, which releases leave out
  ns.ApplyLayout()
end

-- Sizes the window, and each tab's part of it.
function ns.ApplyLayout()
  if not f then return end
  local docked = Docked()
  local w, h = FULL_W, FULL_H
  if docked then
    w, h = BESIDE_W, math.min(FULL_H, math.max(BESIDE_MIN_H, CharacterFrame:GetHeight()))
  end
  f:SetSize(w, h)
  ns.PlaceHeader()
  f.credit:SetShown(not docked)
  f.source:SetShown(not docked)
  f.settings:ClearAllPoints()
  f.settings:SetPoint("TOPRIGHT", -10, docked and -60 or -31)

  if docked then
    PlaceProgress("BOTTOMLEFT", 14, 9, w - 28)
  else
    PlaceProgress("TOPLEFT", 450, -34, 258) -- between the spec dropdown and the icons
  end
  for _, module in ipairs(ns.modules) do
    if module.id then f.pages[module.id]:SetChecked(module == page) end
    if module.Layout then module.Layout(module == page, docked, w, h) end
  end
end

-- Draws the open tab.
function ns.Refresh()
  if f and f:IsShown() and selected.version and page.Refresh then page.Refresh() end
end

---------------------------------------------------------------- placing the window
local tab           -- on the character sheet
local watched = {}  -- the game's windows that already tell us when they close or change size
local MIN_SCALE = 0.7

-- Where a window ends on the right, in screen pixels, with any tabs or panel attached to that side.
local function RightEdge(window)
  local edge = (window:GetRight() or 0) * window:GetEffectiveScale()
  local right = edge
  local function Add(other)
    if other:IsVisible() and other:GetRight() and other:GetLeft() then
      local s = other:GetEffectiveScale()
      if math.abs(other:GetLeft() * s - edge) < 90 * s then right = math.max(right, other:GetRight() * s) end
    end
  end
  if window == CharacterFrame then
    if tab then Add(tab) end
    if ClassCodexPanel then Add(ClassCodexPanel) end
  else
    for _, child in ipairs({ window:GetChildren() }) do
      -- only tabs: anything wider belongs to the window and says little about its edge
      if not (child.IsForbidden and child:IsForbidden()) and (child:GetWidth() or 0) < 90 then Add(child) end
    end
  end
  return right, edge
end

-- The game window furthest right. Ones the game centres (its menu, for example) don't share the screen.
local function LastGameWindow()
  if not (TomzopoToolsDB.besideWindows and GetUIPanel) then return end
  local last, lastRight
  for _, place in ipairs({ "left", "doublewide", "center", "right" }) do
    local window = GetUIPanel(place)
    local info = window and UIPanelWindows and UIPanelWindows[window:GetName() or ""]
    if window and window:IsVisible() and not (info and info.area == "center") then
      if not watched[window] then
        watched[window] = true
        window:HookScript("OnHide", ns.PlaceLater)
        window:HookScript("OnSizeChanged", ns.PlaceLater)
      end
      local right = RightEdge(window)
      if not last or right > lastRight then last, lastRight = window, right end
    end
  end
  return last
end

-- Right of the game's open windows, smaller if there's too little room. With none open, the panel goes beside the
-- character sheet, and the full window where the game's own windows open, or with besideWindows off, where it was
-- last dragged to.
local function Place()
  if not f then return end
  local window = LastGameWindow()
  local scale = 1
  if window then
    local s = UIParent:GetEffectiveScale()
    local room = (UIParent:GetRight() or 0) - RightEdge(window) / s - 4
    scale = math.max(MIN_SCALE, math.min(1, room / (f:GetWidth() + ns.TabsWidth())))
  end
  f:SetScale(scale)
  f:ClearAllPoints()
  window = window or Docked() and CharacterFrame
  if window then
    local right, edge = RightEdge(window)
    f:SetPoint("TOPLEFT", window, "TOPRIGHT", (right - edge) / f:GetEffectiveScale() + 4, 0)
  elseif TomzopoToolsDB.besideWindows then
    local at = GetUIPanelLayoutAttribute
    local x, y = at and at("LEFT_OFFSET") or 16, at and at("TOP_OFFSET") or -116
    if ClampUIPanelY then y = ClampUIPanelY(f, y) end -- the game moves tall windows up
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, y)
  else
    local p = TomzopoToolsDB.pos
    if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("CENTER") end
  end
end

-- A moment later, once the game has arranged its windows.
local placing
function ns.PlaceLater()
  if placing or not (f and f:IsShown()) then return end
  placing = true
  C_Timer.After(0, function()
    placing = false
    if f:IsShown() then Place() end
  end)
end
if ShowUIPanel then hooksecurefunc("ShowUIPanel", ns.PlaceLater) end

-- On login both the sheet and the full window start on the player's own spec, then stay where they're left, even
-- through a /reload.
local fresh = {}
local function StartingPlace()
  local key, class = ns.PlaceKey(), ns.PlayerClass()
  local at = TomzopoToolsCharDB[key]
  if fresh[key] or not at or not ns.Classes[at.class] or (Docked() and at.class ~= class) then
    fresh[key] = nil
    local spec = ns.PlayerSpec().name
    if not (at and at.class == class and at.spec == spec) then at = { class = class, spec = spec } end -- else keep its version
  end
  return at
end

local function Open(newMode)
  if #ns.pages == 0 then
    return ns.Print("There's nothing to show. Turn on a module, such as TZT: Gear, in the game's AddOns list.")
  end
  if not f then CreateWindow() end
  mode = newMode
  ns.ApplyLayout()
  Place()
  f:Show()
  local at = StartingPlace()
  ns.Select(at.class, at.spec, at.version)
  ns.UpdateTab()
end

function ns.UpdateTab()
  if tab and tab.SetChecked then tab:SetChecked(f and Docked() and f:IsShown() and true or false) end
end

local function OnTabClick(button)
  if button == "RightButton" then
    return MenuUtil.CreateContextMenu(tab, function(_, root)
      root:CreateTitle("Tomzopo Tools")
      root:CreateButton("Open the full window", function() Open("float") end)
      root:CreateButton("Settings", function() ns.OpenSettings() end)
    end)
  end
  if f and Docked() and f:IsShown() then
    TomzopoToolsDB.dock = false
    f:Hide()
  else
    TomzopoToolsDB.dock = true
    Open("beside")
  end
end

-- Above Class Codex's tab if it has one, otherwise at the foot of the sheet's own tab column.
local function PlaceTab()
  local other = ClassCodexCharacterTab
  tab:ClearAllPoints()
  if other and other:IsShown() then
    tab:SetPoint("BOTTOMLEFT", other, "TOPLEFT", 0, 2)
  else
    tab:SetPoint("BOTTOMLEFT", CharacterFrame, "BOTTOMRIGHT", 0, 30)
  end
end

local function OnSheetShown()
  if not TomzopoToolsDB.sheetTab then return end
  PlaceTab()
  if TomzopoToolsDB.dock and not (f and f:IsShown()) then Open("beside") end
  -- other addons place their tabs and panels a moment after the sheet opens
  C_Timer.After(0.1, function() PlaceTab(); ns.PlaceLater() end)
  C_Timer.After(0.5, ns.PlaceLater)
end

local function CreateTab()
  if tab or not CharacterFrame or #ns.pages == 0 then return end
  tab = ns.MakeSideTab("TomzopoToolsCharacterTab", CharacterFrame, OnTabClick)
  tab.Icon:SetTexture("Interface\\Icons\\INV_Chest_Plate16")
  tab.tooltipText = "Tomzopo Tools (right-click for options)"
  tab:SetShown(TomzopoToolsDB.sheetTab)
  -- a child of the sheet, so it shows and hides with it
  local eye = CreateFrame("Frame", nil, CharacterFrame)
  eye:SetScript("OnShow", OnSheetShown)
  eye:SetScript("OnHide", function() if f and Docked() then f:Hide() end end)
  CharacterFrame:HookScript("OnSizeChanged", function()
    if f and Docked() and f:IsShown() then ns.ApplyLayout(); Place() end
  end)
  if ClassCodexPanel then
    ClassCodexPanel:HookScript("OnShow", ns.PlaceLater)
    ClassCodexPanel:HookScript("OnHide", ns.PlaceLater)
    ClassCodexPanel:HookScript("OnSizeChanged", ns.PlaceLater)
  end
  if CharacterFrame:IsShown() then OnSheetShown() end
end

---------------------------------------------------------------- changes made on the settings page
function ns.ApplySheetSettings()
  if not tab then return end
  tab:SetShown(TomzopoToolsDB.sheetTab)
  if not (TomzopoToolsDB.sheetTab and TomzopoToolsDB.dock) then
    if f and Docked() then f:Hide() end
  elseif CharacterFrame:IsShown() then
    OnSheetShown()
  end
end

function ns.ApplyWindowSetting()
  if f and f:IsShown() then Place() end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_ENTERING_WORLD")
loader:SetScript("OnEvent", function(_, _, isLogin)
  if isLogin then fresh.last, fresh.sheet = true, true end
  CreateTab()
end)

-- The full window. Place decides where.
function TomzopoTools_Toggle()
  if f and f:IsShown() and not Docked() then return f:Hide() end
  Open("float")
end

SLASH_TOMZOPOTOOLS1 = "/tzt"
SLASH_TOMZOPOTOOLS2 = "/tomzopotools"
SlashCmdList["TOMZOPOTOOLS"] = function(msg)
  if (msg or ""):lower():find("^%s*settings") then ns.OpenSettings() else TomzopoTools_Toggle() end
end
