local _, ns = ...

local CLASS_ORDER = { "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }
local FULL_W, FULL_H, BESIDE_W, BESIDE_MIN_H = 980, 588, 410, 464
local TOP, FOOT = 90, 24 -- heights of the header, and on the sheet the footer, around the tabs' own parts
local ICON = "Interface\\Icons\\INV_Sword_22" -- Teebu's Blazing Longsword: the window's portrait, and its tab on the character sheet
ns.TOP, ns.FOOT, ns.BESIDE_W = TOP, FOOT, BESIDE_W
-- The full window's header has two columns of dropdowns left of the progress: class and spec over the version, then a module's own.
local COLUMN_X, COLUMN_W = 68, 216
ns.COLUMN2_X, ns.COLUMN2_W = COLUMN_X + COLUMN_W + 8, 144
-- The buttons at the header's right, Manage lists over Gear's Edit. Beside the sheet there's just the first, narrower, as Lists.
local BUTTONS_W, BUTTONS_DOCKED_W = 132, 62
local PROGRESS_X = 450
local PROGRESS_W = FULL_W - PROGRESS_X - 10 - BUTTONS_W - 8 -- between the dropdowns and the buttons
function ns.ButtonWidth() return ns.Docked() and BUTTONS_DOCKED_W or BUTTONS_W end

local f                 -- main window
local page              -- the module whose tab is open
local selected = ns.selected
-- "float": the full window. "beside": next to the character sheet, own class only.
local mode = "float"
function ns.Docked() return mode ~= "float" end
local Docked = ns.Docked
-- The sheet and the full window each remember their own place, under this.
function ns.PlaceKey() return Docked() and "sheet" or "last" end

-- Bright, since they tint art that's darker than they are. Six steps from red through orange and yellow to yellow-green, a
-- sixth of the way each, and green only once everything is there, like the rows of the lists.
local PROGRESS_COLORS = {
  { 1, 0.25, 0.18 }, { 1, 0.42, 0.14 }, { 1, 0.58, 0.12 }, { 1, 0.74, 0.13 }, { 1, 0.9, 0.18 }, { 0.72, 1, 0.24 },
}
local function ProgressColor(part)
  if part >= 1 then return 0.25, 1, 0.35 end
  local c = PROGRESS_COLORS[math.floor(math.max(part, 0) * #PROGRESS_COLORS) + 1]
  return c[1], c[2], c[3]
end

local PlaceParts
-- parts: smaller bars under it, side by side, each { value, total, text, short text }, or nil for none. Only in the full window:
-- beside the sheet there's just the total.
function ns.SetProgress(value, total, text, parts)
  parts = not Docked() and parts or {}
  local part = total > 0 and value / total or 0
  f.progress.text:SetText(text)
  f.progress:SetPart(part, ProgressColor(part))
  for i, x in ipairs(parts) do
    f.parts[i] = f.parts[i] or f.NewPart()
    part = x[2] > 0 and x[1] / x[2] or 0
    f.parts[i].texts = { x[3], x[4] or x[3] }
    f.parts[i]:SetPart(part, ProgressColor(part))
  end
  if #parts ~= f.partsShown then
    f.partsShown = #parts
    ns.ApplyLayout() -- on the sheet the footer grows
  else
    PlaceParts()
  end
end

-- The height of what's under the tabs' own parts: beside the sheet, the progress. The full window has no footer.
function ns.Foot()
  if not Docked() then return ns.EDGE end
  return FOOT
end

-- They go under the progress, right of the second row's dropdowns (from x), so shorter when there are more of them. Each says its
-- long text if there's room.
function PlaceParts()
  local n = Docked() and 0 or f.partsShown
  local x = f.partsX or PROGRESS_X
  local width, gap = PROGRESS_X + PROGRESS_W - x, 4
  local each = n > 0 and math.floor((width - gap * (n - 1)) / n) or 0
  for i, bar in ipairs(f.parts) do
    bar:SetShown(i <= n)
    bar:ClearAllPoints()
    if i <= n then
      local w = i == n and width - (i - 1) * (each + gap) or each -- what rounding left over
      bar:SetPoint("TOPLEFT", x + (i - 1) * (each + gap), -58)
      bar:Shape(w, false)
      bar.text:SetWidth(w - 6)
      bar.text:SetWordWrap(false)
      bar.text:SetText(w >= 120 and bar.texts[1] or bar.texts[2])
    end
  end
end

---------------------------------------------------------------- selecting: class > spec > version
-- Names with their icon in front, for the dropdowns and their menus.
local function ClassColored(c, text)
  local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c]
  return color and color:WrapTextInColorCode(text) or text
end
local function ClassLabel(c)
  local atlas = "classicon-" .. c:lower()
  local icon = ns.HasAtlas(atlas) and "|A:" .. atlas .. ":18:18|a " or "|TInterface\\Icons\\ClassIcon_" .. c .. ":18:18|t "
  return icon .. ClassColored(c, ns.ClassName(c))
end
local function SpecLabel(s, text) return "|TInterface\\Icons\\" .. s.icon .. ":18:18:0:0:64:64:5:59:5:59|t " .. (text or s.name) end

-- The module whose tab is open.
function ns.Page() return page end

-- The spec's versions that have the open list, if it's a recommended one, as { { version, list }, ... }: Feral's Tier 1 is only for Cat. All of them
-- on a tab without lists, or before there is one.
local function OpenVersions()
  local all, lists = {}, page and page.lists
  local spec, listed, _
  if lists then _, spec, _, listed = lists.Shown() end -- a module has its own part of the spec and its versions
  for _, version in ipairs(selected.spec and selected.spec.versions or {}) do
    if not listed then table.insert(all, { version = version }) end
    for _, list in ipairs(listed and lists.Provided(ns.Named(spec.versions, version.name)) or {}) do
      if list.name == listed.name then table.insert(all, { version = version, list = list }) end
    end
  end
  return all
end

-- Class and spec over the version, or the builds of one of the player's own lists, and the open tab's list right of them. On the sheet one dropdown picks version and list. Modules can
-- then add dropdowns, and make room for them: under the list is free.
function ns.PlaceHeader()
  if not selected.version then return end
  local docked, lists = Docked(), page.lists
  local listed = lists and select(4, lists.Shown())
  local own = listed and listed.id ~= nil
  f.specDropdown:SetWidth(docked and BESIDE_W - 138 or COLUMN_W)
  ns.SetDropdownText(f.specDropdown, ns.SpecText(docked)) -- on the sheet it's always your own class, so that goes without saying
  f.dropdown:SetEnabled(own or docked and lists ~= nil or #OpenVersions() > 1) -- grey with only one to pick
  f.dropdown:ClearAllPoints()
  f.dropdown:SetPoint("TOPLEFT", COLUMN_X, -58)
  f.dropdown:SetWidth(docked and BESIDE_W - COLUMN_X - 16 - BUTTONS_DOCKED_W or COLUMN_W) -- room for the Lists button
  ns.SetDropdownText(f.dropdown, own and ns.BuildLabel(lists.BuildName(listed), listed) or ns.BuildLabel(selected.version.name))
  f.lists:SetShown(lists ~= nil and not docked)
  if lists then
    local main = lists.MainList(selected.class, selected.spec.name, listed)
    ns.SetDropdownText(f.lists, ns.ListLabel(lists, main))
    if docked then
      local label = ns.ListLabel(lists, main)
      if main ~= listed then label = ns.BuildLabel(listed.name, listed, lists.FullName(selected.class, selected.spec.name, listed))
      elseif not own and selected.version.name ~= "Standard" then
        label = ns.BuildLabel(selected.version.name, nil, selected.version.name .. ": " .. lists.Name(listed))
      end
      ns.SetDropdownText(f.dropdown, label)
    end
  end
  f.headerEnd = f.dropdown -- modules that add to the row set the last thing in it
  for _, module in ipairs(ns.modules) do if module.Header then module.Header(docked, module == page) end end
  if f.parts then -- the smaller bars start right of the dropdowns
    local right, left = f.headerEnd:GetRight(), f:GetLeft()
    f.partsX = right and left and math.max(PROGRESS_X, math.floor(right - left + 14)) or PROGRESS_X
    if not docked then PlaceParts() end
  end
end

-- With a newer version, if Updates.lua has heard of one. Beside the sheet there's no room for that.
function ns.DrawTitle()
  if not (f and f.SetTitle and selected.spec) then return end
  local tag = ns.BuildTag()
  f:SetTitle((tag and "|cffff8000" .. tag .. "|r " or "") .. "Tomzopo Tools: " .. selected.spec.name .. " " .. ns.ClassName(selected.class)
    .. (ns.update and not Docked() and " |cff40ff59(" .. ns.update .. " is available)|r" or ""))
end

-- The version of the spec's favourite, if that's a recommended list: the open tab's, or else another's.
local function FavouriteVersion(class, specName)
  local function Of(module)
    local _, provided
    if module and module.lists then _, provided = module.lists.Favourite(class, specName) end
    return provided and provided.version
  end
  local version = Of(page)
  for _, other in ipairs(ns.pages) do version = version or Of(other) end
  return version
end

-- Without a version it's the favourite's. Unknown or missing names fall back to the first of each.
-- opening: the window is being opened, rather than something picked in it.
function ns.Select(class, specName, versionName, opening)
  local spec = ns.Named(ns.Classes[class], specName)
  local version = ns.Named(spec.versions, versionName or FavouriteVersion(class, spec.name))
  selected.class, selected.spec, selected.version = class, spec, version
  TomzopoToolsCharDB[ns.PlaceKey()] = { class = class, spec = spec.name, version = version.name }
  ns.DrawTitle()
  ns.CallModules("Select", opening)
  ns.PlaceHeader()
  ns.Refresh()
end

-- Class and spec in one dropdown, here and in the list browser: each class opens its specs, and picking a spec picks both. On the sheet, just
-- your own class's specs.
function ns.CreateSpecDropdown(parent, width)
  local dropdown = ns.CreateDropdown(parent, width)
  local function AddSpecs(menu, c)
    for _, s in ipairs(ns.Classes[c]) do
      menu:CreateRadio(SpecLabel(s), function() return selected.spec == s end, function() ns.Select(c, s.name) end)
    end
  end
  dropdown:SetupMenu(function(_, root)
    if not selected.class then return end
    if Docked() then return AddSpecs(root, selected.class) end
    for _, c in ipairs(CLASS_ORDER) do -- a class does nothing when clicked, as it has no function of its own
      AddSpecs(root:CreateRadio(ClassLabel(c), function() return selected.class == c end), c)
    end
  end)
  return dropdown
end
-- What it says: the spec and class, or just the spec.
function ns.SpecText(short)
  return short and SpecLabel(selected.spec)
    or SpecLabel(selected.spec, ClassColored(selected.class, selected.spec.name .. " " .. ns.ClassName(selected.class)))
end

local function CreateSelectors()
  f.specDropdown = ns.CreateSpecDropdown(f)
  f.specDropdown:SetPoint("TOPLEFT", COLUMN_X, -29)
  f.dropdown = ns.CreateDropdown(f)
  f.dropdown:SetupMenu(function(_, root)
    if Docked() and selected.spec and page.lists then return ns.ListsMenu(root, page.lists) end
    if selected.spec and page.lists and select(4, page.lists.Shown()).id then return ns.BuildsMenu(root, page.lists) end
    local Add = selected.spec and page.lists and ns.StarRadios(root, page.lists) or function(...) root:CreateRadio(...) end
    for _, one in ipairs(OpenVersions()) do
      local v = one.version
      Add(ns.BuildLabel(v.name), function() return selected.version == v end, function() ns.Select(selected.class, selected.spec.name, v.name) end, one.list, v)
    end
  end)
  f.lists = ns.CreateDropdown(f, ns.COLUMN2_W)
  f.lists:SetPoint("TOPLEFT", ns.COLUMN2_X, -29)
  f.lists:SetupMenu(function(_, root)
    if selected.spec and page.lists then ns.ListsMenu(root, page.lists) end
  end)
end

---------------------------------------------------------------- building the window
-- The bar of the game's profession pages. Its template comes with the profession window, which may not be loaded, so this
-- draws the same art. The fill is Blacksmithing's, without its colour: the plain one is too dark to tint.
local PROGRESS_H, ART_W, CAP = 29, 451, 12
local FILL_FRAMES = 30 -- rows in the fill's sheet, of two pictures each. Only the first picture is used.
local function ProgressBar()
  local bar = CreateFrame("Frame", nil, f)
  -- The ends keep their shape, and only the middle is squeezed to the bar's width.
  local case = {}
  local function Slice(atlas, level)
    local function Piece(from, to)
      local t = bar:CreateTexture(nil, "ARTWORK", nil, level)
      t:SetAtlas(atlas)
      t:SetTexCoord(from / ART_W, to / ART_W, 0, 1)
      t:SetSize(CAP, PROGRESS_H)
      case[#case + 1] = t
      return t
    end
    local left, middle, right = Piece(0, CAP), Piece(CAP, ART_W - CAP), Piece(ART_W - CAP, ART_W)
    left:SetPoint("TOPLEFT")
    right:SetPoint("TOPRIGHT")
    middle:SetPoint("TOPLEFT", left, "TOPRIGHT")
    middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
  end
  Slice("Professions-skillbar-bg", 1)
  Slice("Professions-skillbar-frame", 4)

  local back = bar:CreateTexture(nil, "BACKGROUND") -- behind the strip, reaching under the window's border
  back:SetPoint("TOPLEFT", -3, 0)
  back:SetPoint("BOTTOMRIGHT", 3, 0)
  back:SetColorTexture(0, 0, 0, 1)

  bar.fill = bar:CreateTexture(nil, "ARTWORK", nil, 2)
  bar.fill:SetAtlas("Skillbar_Fill_Flipbook_Blacksmithing")
  bar.fill:SetDesaturated(true) -- so it takes the colour
  bar.flare = bar:CreateTexture(nil, "ARTWORK", nil, 3) -- the glow where the fill ends
  bar.flare:SetAtlas("Skillbar_Flare_Blacksmithing")
  bar.flare:SetPoint("RIGHT", bar.fill, "RIGHT")
  bar.flare:SetBlendMode("ADD")
  bar.flare:SetDesaturated(true)
  bar.text = bar:CreateFontString(nil, "OVERLAY", ns.Font("GameFontHighlightSmallOutline"))
  -- In the frame, the fill and flare are cut to the shape of its inside, as on the game's own bar, so their square ends don't show
  -- past its rounded ones. As long as the fill, from just inside its left end.
  local mask = ns.HasAtlas("Professions-skillbar-mask") and bar:CreateMaskTexture() or nil
  if mask then
    mask:SetAtlas("Professions-skillbar-mask", true)
    mask:SetPoint("LEFT", bar.fill, "LEFT", 1, 0)
    bar.masked = false
  end

  local part, inside, tall = 0, 0, 0
  local left, right, top, bottom -- the part of the fill's art that's used
  -- Cut to length, so its art isn't squeezed; in the frame the mask rounds its ends.
  local function Fill()
    local w = inside * part
    bar.fill:SetShown(w > 0) -- a width of 0 would show all of it
    bar.flare:SetShown(w > 0 and part < 1)
    if w <= 0 then return end
    bar.fill:SetSize(w, tall)
    bar.fill:SetTexCoord(left, left + (right - left) * part, top, bottom)
    bar.flare:SetSize(math.min(53, w), tall)
    if mask then mask:SetWidth(w) end
  end
  function bar:SetPart(new, r, g, b)
    part = math.min(new, 1)
    bar.fill:SetVertexColor(r, g, b)
    bar.flare:SetVertexColor(r, g, b)
    Fill()
  end
  -- strip: from edge to edge at the foot of the panel, whose own border frames it. Otherwise it has the art's frame.
  function bar:Shape(w, strip)
    local strip_h = FOOT - ns.EDGE
    for _, t in ipairs(case) do t:SetShown(not strip) end
    back:SetShown(strip)
    bar:SetSize(w, strip and strip_h or PROGRESS_H)
    bar.fill:ClearAllPoints()
    bar.text:ClearAllPoints()
    if mask and bar.masked ~= not strip then -- a strip has square ends
      bar.masked = not strip
      for _, t in ipairs({ bar.fill, bar.flare }) do
        if strip then t:RemoveMaskTexture(mask) else t:AddMaskTexture(mask) end
      end
    end
    if strip then
      inside, tall = w, strip_h
      left, right, top, bottom = 20 / 1712, 836 / 1712, 2 / 1020, 30 / 1020 -- without the art's cut corners
      bar.fill:SetPoint("TOPLEFT")
      bar.text:SetPoint("CENTER", bar, "BOTTOM", 0, 11) -- the middle of what the borders leave in view
    else
      -- 1 inside the frame's thin border all round: touching it, the fill and its glow show through it
      inside, tall = w - 12, 16
      left, right, top, bottom = 0, 0.5, 0, 1 / FILL_FRAMES
      bar.fill:SetPoint("TOPLEFT", 6, -4)
      bar.text:SetPoint("CENTER", bar, "TOP", 0, -12) -- the middle of the fill
    end
    Fill()
  end
  return bar
end

-- A panel attached to the window's right side, or nil for none. The tabs go on the panel's edge, so they're never between the two.
local side
function ns.SetSide(panel)
  side = panel
  local first = f.pages[ns.pages[1].id]
  first:ClearAllPoints()
  first:SetPoint("TOPLEFT", side or f, "TOPRIGHT", 0, -TOP)
  f:SetClampRectInsets(0, ns.TabsWidth() + (side and side:GetWidth() + 4 or 0), 0, 0) -- all of it stays on screen
end

-- They're hidden while a list's name and icon are picked, in a window that opens right where they are.
function ns.ShowTabs(shown)
  for _, tab in pairs(f.pages) do tab:SetShown(shown and #ns.pages > 1) end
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
  if page.Show then page.Show() end
  ns.Refresh()
end
ns.OpenPage = SelectPage

local function CreatePages()
  f.pages = {}
  page = ns.pages[1]
  local above
  for _, module in ipairs(ns.pages) do
    if module.id == TomzopoToolsCharDB.page then page = module end -- unless that one has been turned off
    local t = ns.MakeSideTab("TomzopoToolsPage" .. module.name, f, function(button) if button == "LeftButton" then SelectPage(module) end end)
    t.Icon:SetTexture(module.icon)
    t.tooltipText = module.name
    if above then t:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -2) end
    f.pages[module.id], above = t, t
  end
  ns.SetSide(nil)
  ns.ShowTabs(true)
end

local Expand
-- The game's own expand button, left of the cross. Only on the panel beside the sheet.
local function CreateExpandButton()
  local b = CreateFrame("Button", nil, f)
  b:SetSize(24, 24)
  if f.CloseButton then
    b:SetPoint("RIGHT", f.CloseButton, "LEFT", 1, 0)
    b:SetFrameLevel(f.CloseButton:GetFrameLevel()) -- over the window's border
  else
    b:SetPoint("TOPRIGHT", -24, 0)
  end
  b:SetNormalAtlas("RedButton-Expand")
  b:SetPushedAtlas("RedButton-Expand-Pressed")
  b:SetHighlightAtlas("RedButton-Highlight", "ADD")
  b:SetScript("OnClick", function()
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    GameTooltip:Hide()
    Expand()
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Open the full window")
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.expand = b
end

local function CreateWindow()
  f = CreateFrame("Frame", "TomzopoToolsFrame", UIParent, "PortraitFrameTemplate")
  f:SetPortraitToAsset(ICON)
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
  CreateExpandButton()
  tinsert(UISpecialFrames, "TomzopoToolsFrame")

  -- plain stone behind the header, as on the character sheet, over the template's streaks
  local strip = f:CreateTexture(nil, "BORDER", nil, 7)
  strip:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT")
  strip:SetHorizTile(true)
  strip:SetVertTile(true)
  strip:SetPoint("TOPLEFT", 3, -21)
  strip:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -3, -TOP)

  CreateSelectors()
  CreatePages()

  f.progress = ProgressBar()
  f.parts, f.partsShown = {}, 0 -- Gear's: the BiS, situational items and alternatives
  function f.NewPart()
    local bar = ProgressBar()
    bar:EnableMouse(true)
    bar:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:SetText(self.texts[1] .. " collected")
      GameTooltip:Show()
    end)
    bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return bar
  end
  f.settings = ns.IconButton(f, "Settings", function(t)
    t:SetAtlas("QuestLog-icon-setting")
    t:SetDesaturated(true)
  end, function() ns.OpenSettings() end)
  f.settings:SetPoint("CENTER", f, "TOPLEFT", 26, -70) -- under the portrait, level with the second row
  f.browse = ns.TextButton(f, BUTTONS_W, ns.ToggleBrowser)
  f.browse:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("Manage lists")
    GameTooltip:AddLine("Make, copy, share and import lists, and sort them into sections.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  f.browse:SetScript("OnLeave", function() GameTooltip:Hide() end)
  ns.CallModules("Create", f)

  f:SetScript("OnShow", function()
    if page.Show then page.Show() end
    ns.PlaceBrowser() -- which side it attaches to depends on where the window went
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

-- Manage lists has an arrow for the way the lists fold out of the window, or back in when they're open. Beside the sheet there's only room
-- for the arrow, not the book. They're part of the text, as on Gear's Edit button.
function ns.DrawBrowseButton(open, left)
  if not (f and f.browse) then return end
  local back = (open or false) ~= (left or false)
  local atlas = back and "common-icon-backarrow" or "common-icon-forwardarrow"
  local arrow = ns.HasAtlas(atlas) and " |A:" .. atlas .. ":12:12|a"
    or " |TInterface\\Buttons\\UI-SpellbookIcon-" .. (back and "Prev" or "Next") .. "Page-Up:16:16|t"
  local book = ns.HasAtlas("questlog-storylineicon") and "|A:questlog-storylineicon:14:14|a " or "|TInterface\\Icons\\INV_Misc_Book_09:14:14|t "
  f.browse:SetText((Docked() and "Lists" or book .. "Manage lists") .. arrow)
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
  f.expand:SetShown(docked)
  f.browse:ClearAllPoints()
  f.browse:SetPoint("TOPRIGHT", -10, docked and -60 or -31)
  f.browse:SetWidth(ns.ButtonWidth())
  f.browse:SetShown(page.lists ~= nil)

  f.progress:ClearAllPoints()
  if docked then
    f.progress:SetPoint("BOTTOM", 0, ns.EDGE)
    f.progress:Shape(w - 12, true)
  else
    f.progress:SetPoint("TOPLEFT", PROGRESS_X, -29)
    f.progress:Shape(PROGRESS_W, false)
  end
  PlaceParts()
  for _, module in ipairs(ns.modules) do
    if module.id then f.pages[module.id]:SetChecked(module == page) end
    if module.Layout then module.Layout(module == page, docked, w, h) end
  end
  ns.PlaceBrowser()
end

-- Draws the open tab.
function ns.Refresh()
  if f and f:IsShown() and selected.version and page.Refresh then page.Refresh(); ns.DrawBrowser() end
end

---------------------------------------------------------------- placing the window
local tab           -- on the character sheet
local watched = {}  -- the game's windows that already tell us when they close or change size
local squeezed      -- the player opened it where there was too little room, so it stays until another window opens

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

local function Fits(window)
  local room = (UIParent:GetRight() or 0) - RightEdge(window) / UIParent:GetEffectiveScale() - 4
  return room >= f:GetWidth() + ns.TabsWidth()
end

-- Right of the game's open windows. Too little room goes as with the game's own windows, where the newest stays: opened
-- by the player (mine) it closes the others, never the sheet it's beside, and otherwise it closes itself.
-- With none open, the panel goes beside the character sheet, and the full window where the game's own windows open, or
-- with besideWindows off, where it was last dragged to. Says whether it's still open.
local function Place(mine)
  if not f then return end
  local window = LastGameWindow()
  if mine then
    squeezed = nil
    while window and not Fits(window) do
      if InCombatLockdown() or (Docked() and window == CharacterFrame) then break end -- closing them is protected in combat
      HideUIPanel(window)
      if window:IsVisible() then break end
      window = LastGameWindow()
    end
    squeezed = window ~= nil and not Fits(window)
  elseif window and not squeezed and not Fits(window) then
    f:Hide()
    return false
  end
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
  return true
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
if ShowUIPanel then
  hooksecurefunc("ShowUIPanel", function()
    squeezed = nil
    ns.PlaceLater()
  end)
end

-- Each time they open, both the sheet and the full window start on the player's own spec, and on their favourite there or the first of their own
-- lists (the modules' Select). Without either it's as they left it, the version too.
local function StartingPlace()
  local at, class, spec = TomzopoToolsCharDB[ns.PlaceKey()], ns.PlayerClass(), ns.PlayerSpec().name
  local version = FavouriteVersion(class, spec) or at and at.class == class and at.spec == spec and at.version or nil
  return { class = class, spec = spec, version = version }
end

-- auto: it opens along with the sheet, rather than by the player. at: the class, spec and version to stay on, if it isn't to start afresh.
local function Open(newMode, auto, at)
  if #ns.pages == 0 then
    return ns.Print("There's nothing to show. Turn on a module, such as TZT: Gear, in the game's AddOns list.")
  end
  if not f then CreateWindow() end
  mode = newMode
  ns.ApplyLayout()
  if not Place(not auto) then return end
  f:Show()
  local place = at or StartingPlace()
  ns.Select(place.class, place.spec, place.version, not at)
  ns.UpdateTab()
end

-- From the panel beside the sheet to the full window, on the same class, spec, version and list. The panel still opens
-- with the sheet next time.
function Expand()
  TomzopoToolsCharDB.last = CopyTable(TomzopoToolsCharDB.sheet)
  ns.CallModules("Expand")
  Open("float", false, TomzopoToolsCharDB.last)
end

function ns.UpdateTab()
  if tab and tab.SetChecked then tab:SetChecked(f and Docked() and f:IsShown() and true or false) end
end

local function OnTabClick(button)
  if button == "RightButton" then
    return MenuUtil.CreateContextMenu(tab, function(_, root)
      root:CreateTitle("Tomzopo Tools")
      root:CreateButton(ns.MenuText("expand", "Open the full window"), function() Open("float") end)
      root:CreateButton(ns.MenuText("settings", "Settings"), function() ns.OpenSettings() end)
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
  C_Timer.After(0, function() -- once the game has put the sheet in its place, to see if there's room
    if TomzopoToolsDB.dock and CharacterFrame:IsShown() and not (f and f:IsShown()) then Open("beside", true) end
  end)
  -- other addons place their tabs and panels a moment after the sheet opens
  C_Timer.After(0.1, function() PlaceTab(); ns.PlaceLater() end)
  C_Timer.After(0.5, ns.PlaceLater)
end

local function CreateTab()
  if tab or not CharacterFrame or #ns.pages == 0 then return end
  tab = ns.MakeSideTab("TomzopoToolsCharacterTab", CharacterFrame, OnTabClick)
  tab.Icon:SetTexture(ICON)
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
loader:SetScript("OnEvent", function()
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
