-- The list browser: a window of its own with the player's lists under their own headings, and the provided ones to copy. It floats
-- where it's dragged, or attaches to the side of the main window (TomzopoToolsGearDB.browserAttached). It belongs to the main window, so it closes
-- with it, and shows the lists of the spec that's open there.
local _, ns = ...
local core = TomzopoTools

local WIDTH, HEIGHT, MIN_ROOM = 340, 480, 8
local HEAD, FOOT = 62, 34 -- the portrait and the spec's name over the lists, and the buttons under them
local b -- the window
local f -- the main one, the core's

---------------------------------------------------------------- asking
-- Asks for a name. data: { text = what's in the box to start with, accept = function(name) }.
local function AcceptName(dialog, data)
  local name = core.PopupEditBox(dialog):GetText() or ""
  if ns.CleanName(name) then data.accept(name) end
end
StaticPopupDialogs["TOMZOPOTOOLS_LIST_NAME"] = {
  text = "%s", button1 = ACCEPT, button2 = CANCEL, hasEditBox = true, editBoxWidth = 260, maxLetters = 40,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  OnAccept = AcceptName,
  EditBoxOnEnterPressed = function(self)
    local dialog = self:GetParent()
    AcceptName(dialog, dialog.data)
    dialog:Hide()
  end,
  EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
}
local function AskForName(question, text, accept)
  StaticPopup_Hide("TOMZOPOTOOLS_LIST_NAME") -- so a second question replaces the first
  local dialog = StaticPopup_Show("TOMZOPOTOOLS_LIST_NAME", question, nil, { text = text, accept = accept })
  if not dialog then return end
  local box = core.PopupEditBox(dialog)
  box:SetText(text)
  box:HighlightText()
  box:SetFocus()
end

StaticPopupDialogs["TOMZOPOTOOLS_LIST_DELETE"] = {
  text = "Delete %s? This can't be undone.", button1 = DELETE or "Delete", button2 = CANCEL,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3, showAlert = true,
  OnAccept = function(_, accept) accept() end,
}

-- Opens an imported list, or says where it went: beside the character sheet there's only the player's own class.
local function Import(text)
  local read, why = ns.ReadList(text)
  if not read then return core.Print(why) end
  local list = ns.ImportList(read)
  core.Print("Imported " .. list.name .. " for " .. read.spec .. " " .. core.ClassName(read.class) .. ".")
  if f:IsShown() and not (core.Docked() and read.class ~= core.PlayerClass()) then ns.OpenList(list, read.class, read.spec) end
end
StaticPopupDialogs["TOMZOPOTOOLS_LIST_IMPORT"] = {
  text = "Paste a list shared from Tomzopo Tools:", button1 = ACCEPT, button2 = CANCEL, hasEditBox = true, editBoxWidth = 320, maxLetters = 0,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  OnShow = function(self) core.PopupEditBox(self):SetText(""); core.PopupEditBox(self):SetFocus() end,
  OnAccept = function(self) Import(core.PopupEditBox(self):GetText()) end,
  EditBoxOnEnterPressed = function(self)
    Import(self:GetText())
    self:GetParent():Hide()
  end,
  EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
}

---------------------------------------------------------------- what the menus do
-- The open list can be its tier, budget or reputation version: that's the one to copy or share.
local function Current(list)
  local _, _, _, listed, set = ns.Shown()
  return list == listed and set or list
end

-- from: nil for a blank list. heading: the one it goes under, if not the first.
local function AskForList(from, heading, editing)
  local class, spec, version = ns.Shown()
  local text = not from and "My list" or from.id and from.name .. " copy" or "My " .. ns.ListName(from)
  AskForName(from and "Name your copy of " .. ns.ListName(from) .. ":" or "Name your list:", text, function(name)
    local list = ns.NewList(class, spec.name, name, from, from and ns.SetKey(class, spec, version, from))
    list.heading = heading or list.heading
    ns.OpenList(list, class, spec.name, editing)
  end)
end

-- For the Edit button: a provided list can only be copied, and the copy opens in edit mode.
function ns.AskForCopy()
  local _, _, _, _, set = ns.Shown()
  AskForList(set, nil, true)
end

local function Share(list)
  local class, spec, version = ns.Shown()
  core.ShowLink("Share " .. ns.ListName(list), ns.ExportList(class, spec.name, list, ns.SetKey(class, spec, version, list)),
    "the list. Others paste it under Import in their list browser.")
end

local function AskForHeading(list)
  local class, spec = ns.Shown()
  AskForName("Name your section:", "", function(name)
    name = ns.AddHeading(class, spec.name, name)
    if list then list.heading = name end
    core.Refresh()
  end)
end

local function NewListMenu(owner, heading)
  MenuUtil.CreateContextMenu(owner, function(_, root)
    local _, _, version = ns.Shown()
    root:CreateTitle("Start from")
    root:CreateButton("A blank list", function() AskForList(nil, heading, true) end)
    for _, list in ipairs(ns.BaseLists(version)) do
      root:CreateButton(ns.ListName(list), function() AskForList(Current(list), heading, true) end)
    end
  end)
end

-- The open list, or the first if that's the one that was deleted.
local function Reopen() core.Select(core.selected.class, core.selected.spec.name, core.selected.version.name) end

local function ListMenu(owner, list)
  local class, spec = ns.Shown()
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(ns.ListName(list))
    root:CreateButton("Duplicate", function() AskForList(Current(list), list.heading) end)
    root:CreateButton("Share", function() Share(Current(list)) end)
    if not list.id then
      root:CreateButton("Source", function() core.ShowLink(ns.ListName(list) .. ", from " .. ns.Source(Current(list)), (select(2, ns.Source(Current(list))))) end)
      return
    end
    root:CreateButton("Name, icon and tags...", function() ns.EditList(b, class, spec.name, list) end)
    local move = root:CreateButton("Move to")
    local function To(text, heading)
      move:CreateRadio(text, function() return list.heading == heading end, function() list.heading = heading; core.Refresh() end)
    end
    for _, heading in ipairs(ns.Headings(class, spec.name)) do To(heading, heading) end
    move:CreateButton("New section...", function() AskForHeading(list) end)
    root:CreateDivider()
    root:CreateButton("Delete", function()
      StaticPopup_Show("TOMZOPOTOOLS_LIST_DELETE", list.name, nil, function()
        ns.DeleteList(class, spec.name, list)
        Reopen()
      end)
    end)
  end)
end

local function HeadingMenu(owner, name)
  local class, spec = ns.Shown()
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(name)
    root:CreateButton("New list...", function() NewListMenu(owner, name) end)
    root:CreateButton("Rename", function()
      AskForName("Rename " .. name .. ":", name, function(new) ns.RenameHeading(class, spec.name, name, new); core.Refresh() end)
    end)
    root:CreateDivider()
    root:CreateButton("Delete", function()
      local function Delete() ns.DeleteHeading(class, spec.name, name); Reopen() end
      local count = #ns.ListsUnder(class, spec.name, name)
      if count == 0 then return Delete() end
      StaticPopup_Show("TOMZOPOTOOLS_LIST_DELETE", name .. " and the " .. (count == 1 and "list" or count .. " lists") .. " under it", nil, Delete)
    end)
  end)
end

---------------------------------------------------------------- rows
-- The tags' icons, the game's own for roles and for quests, or their names if the client lacks them.
ns.TAG_ICONS = {
  T = "groupfinder-icon-role-micro-tank", H = "groupfinder-icon-role-micro-heal", D = "groupfinder-icon-role-micro-dps",
  E = "questlog-questtypeicon-raid", P = "questlog-questtypeicon-pvp",
}
local function TagText(list)
  local icons, names = {}, {}
  for _, tag in ipairs(ns.TAGS) do
    if list.tags and list.tags[tag.id] then
      local atlas = ns.TAG_ICONS[tag.id]
      icons[#icons + 1], names[#names + 1] = core.HasAtlas(atlas) and "|A:" .. atlas .. ":16:16|a" or tag.name, tag.name
    end
  end
  return table.concat(icons, " "), table.concat(names, ", ")
end

-- A row is a list (row.list), one of the player's headings (row.heading) or a plain heading. Headings are called sections on screen; in
-- the code those are a slot's.
local function OpenRowMenu(row)
  if row.list then ListMenu(row, row.list) elseif row.heading then HeadingMenu(row, row.heading) end
end

local function RowClick(self, button)
  if button == "RightButton" then return OpenRowMenu(self) end
  if not self.list then return end
  PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  ns.OpenList(self.list)
end

local function RowEnter(self)
  local names = self.list and select(2, TagText(self.list)) or ""
  if names == "" then return end
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:SetText(ns.ListName(self.list))
  GameTooltip:AddLine(names, 1, 1, 1)
  GameTooltip:Show()
end

---- dragging one of the player's lists to another place or heading, or a heading with its lists to another place
local drag -- drag.what is the row's { list } or { heading } while there is one

-- Where it would go: the row to draw the line at, whether that's under it, the heading, and what it goes in front of (nil: last).
local function DragTarget()
  local rows, what = b.rows.rows, drag.what
  if not b.rows:IsMouseOver() then return end -- rows scrolled out of view are still there
  local at
  for i, r in ipairs(rows) do if r:IsShown() and r.group and r:IsMouseOver() then at = i end end
  if not at then return end
  local group = rows[at].group
  local function Ends(i) return not (rows[i] and rows[i]:IsShown() and rows[i].group == group) end
  local first, last = at, at
  while not Ends(first - 1) do first = first - 1 end
  while not Ends(last + 1) do last = last + 1 end
  if what.heading then -- it takes the place of the one it's over
    if group == what.heading then return end
    local class, spec = ns.Shown()
    local headings, from, to = ns.Headings(class, spec.name), 0, 0
    for i, name in ipairs(headings) do
      if name == what.heading then from = i end
      if name == group then to = i end
    end
    if to > from then return rows[last], true, group, headings[to + 1] end
    return rows[first], false, group, group
  end
  local _, middle = rows[at]:GetCenter()
  local _, y = GetCursorPosition()
  if at == first or middle and y / rows[at]:GetEffectiveScale() < middle then at = at + 1 end -- after this one; a heading's first place is under it
  if rows[at] and rows[at].list == what.list then at = at + 1 end
  if at > last then return rows[last], true, group, nil end
  return rows[at], false, group, rows[at].list
end

local function LightGroup(group)
  for _, r in ipairs(b.rows.rows) do r.tint:SetColorTexture(1, 0.82, 0, group and r.group == group and 0.1 or 0) end
end

local function EndDrag()
  if not (drag and drag.what) then return end
  drag:End()
  LightGroup(nil)
end

local function RowDragStart(self)
  if not self.movable then return end
  drag = drag or core.RowDrag(b.rows, function()
    local row, under, group = DragTarget()
    LightGroup(group)
    return row, under
  end)
  drag:Begin(self, self.list and ns.ListIcon(self.list) or "Interface\\Icons\\INV_Misc_Note_01", { list = self.list, heading = self.heading })
end

local function RowDragStop()
  if not (drag and drag.what) then return end
  local what, row, _, group, before = drag.what, DragTarget()
  EndDrag()
  if not row then return end
  local class, spec = ns.Shown()
  if what.heading then ns.PlaceHeading(class, spec.name, what.heading, before)
  else ns.PlaceList(class, spec.name, what.list, group, before) end
  core.Refresh()
end

local function DrawPlus(t)
  if core.HasAtlas("UI-Character-Info-Icon-Add") then t:SetAtlas("UI-Character-Info-Icon-Add")
  else t:SetTexture("Interface\\PaperDollInfoFrame\\Character-Plus") end
end

local function CreateRow(parent)
  local r = core.CreateRow(parent)
  -- A heading is large text over a gold line. The band of the slot pages' headings has ornaments at its ends, which the grip ran into.
  r.title = r:CreateFontString(nil, "OVERLAY", core.Font("GameFontNormalLarge"))
  r.title:SetPoint("LEFT", 4, 0)
  r.title:SetJustifyH("LEFT")
  r.title:SetWordWrap(false)
  r.line = r:CreateTexture(nil, "ARTWORK")
  if core.HasAtlas("Options_HorizontalDivider") then
    r.line:SetAtlas("Options_HorizontalDivider")
    r.line:SetVertexColor(1, 0.82, 0)
  else r.line:SetColorTexture(1, 0.82, 0, 0.3) end
  r.line:SetHeight(2)
  r.line:SetPoint("BOTTOMLEFT", 0, 3)
  r.line:SetPoint("BOTTOMRIGHT", 0, 3)
  r.tags = r:CreateFontString(nil, "OVERLAY", core.Font("GameFontHighlightSmall"))
  r:SetScript("OnClick", RowClick)
  r:SetScript("OnEnter", RowEnter)
  r:SetScript("OnDragStart", RowDragStart)
  r:SetScript("OnDragStop", RowDragStop)
  r.grip = core.Grip(r)
  core.MakeRowButton(r)
  r.options = core.IconButton(r, "Options", function(t)
    t:SetAtlas("QuestLog-icon-setting")
    t:SetDesaturated(true)
  end, function() OpenRowMenu(r) end)
  r.add = core.IconButton(r, "New list", DrawPlus, function(self) NewListMenu(self, r.heading) end) -- on the player's headings: a list under it
  r.add:SetPoint("RIGHT", r.options, "LEFT", -4, 0)
  return r
end

-- line: { list, have, total } or { heading, mine = it's the player's own }. group: on the player's
-- lists and headings, the heading they're under.
local function FillRow(r, line)
  local _, _, _, listed = ns.Shown()
  local list = line.list
  r.list, r.heading, r.group = list, line.mine and line.heading or nil, line.group
  r.movable = r.heading ~= nil or list ~= nil and list.id ~= nil
  r.grip:SetShown(r.movable)
  if r.movable then r:RegisterForDrag("LeftButton") else r:RegisterForDrag() end
  r.selected, r.still = list ~= nil and list == listed, list == nil
  r:EnableMouse(list ~= nil or r.heading ~= nil)
  for _, part in ipairs({ r.box, r.icon, r.border, r.name, r.source }) do part:SetShown(list ~= nil) end
  r.mark:Hide()
  r.line:SetShown(line.heading ~= nil)
  r.title:SetText(line.heading or "")
  r.title:SetPoint("RIGHT", r.heading and -84 or -4, 0) -- the provided lists' has no buttons
  r.options:SetShown(list ~= nil or r.heading ~= nil)
  r.options:SetPoint("RIGHT", r.movable and -r.grip.width or -4, 0)
  r.add:SetShown(r.heading ~= nil)
  r.tags:SetText(list and TagText(list) or "")
  if list then
    r.icon:SetTexture(ns.ListIcon(list))
    r.border:SetVertexColor(0.5, 0.5, 0.5)
    r.name:SetText(ns.ListName(list))
    r.source:SetText((line.total > 0 and line.have .. " / " .. line.total .. " collected" or "Blank") .. (list.id and "" or ", from " .. ns.Source(list)))
    local right = r.movable and 58 or 32
    r.tags:SetPoint("RIGHT", -right, 0)
    local tags = r.tags:GetStringWidth() or 0
    r:EndText(right + (tags > 0 and tags + 6 or 0))
  end
  r:Light(r:IsMouseOver() or false)
  r:Show()
end

local function Lines()
  local class, spec, version = ns.Shown()
  local lines = {}
  local function Add(lists, group)
    for _, list in ipairs(lists) do
      local _, have, total = ns.BuildEntries(ns.SetKey(class, spec, version, list), list)
      lines[#lines + 1] = { list = list, have = have, total = total, group = group }
    end
  end
  for _, heading in ipairs(ns.Headings(class, spec.name)) do
    lines[#lines + 1] = { heading = heading, mine = true, group = heading }
    Add(ns.ListsUnder(class, spec.name, heading), heading)
  end
  lines[#lines + 1] = { heading = ns.ProvidedHeading(version) }
  Add(ns.BaseLists(version))
  return lines
end

---------------------------------------------------------------- the window
-- Attached, it's as tall as the main window and between it and its tabs, or left of it if only that side has the room.
local function Anchor()
  local attached = TomzopoToolsGearDB.browserAttached == true
  b.attach:SetText(attached and "Pop out" or "Attach")
  b:ClearAllPoints()
  -- floating, it's clear of the main window's border; attached, it's level with it
  b:SetFrameStrata(attached and f:GetFrameStrata() or "DIALOG")
  if not attached then
    core.SetSide(nil)
    b:SetSize(WIDTH, HEIGHT)
    local p = TomzopoToolsGearDB.browserPos
    if p then b:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else b:SetPoint("CENTER") end
    return
  end
  b:SetSize(WIDTH, f:GetHeight())
  local tabs = core.TabsWidth()
  local left = f:GetLeft() or 0
  local right = (UIParent:GetRight() or 0) * UIParent:GetEffectiveScale() / f:GetEffectiveScale() - (f:GetRight() or 0) - tabs
  if right < WIDTH + MIN_ROOM and left >= WIDTH + MIN_ROOM then
    core.SetSide(nil)
    b:SetPoint("TOPRIGHT", f, "TOPLEFT", -4, 0)
  else
    b:SetPoint("TOPLEFT", f, "TOPRIGHT", 4, 0) -- the portrait sticks out, next to the main window's cross
    core.SetSide(b)
  end
end

local function CreateBrowser()
  b = CreateFrame("Frame", "TomzopoToolsListsFrame", f, "PortraitFrameTemplate")
  b:Hide()
  b:SetPortraitToAsset("Interface\\Icons\\INV_Misc_Book_09")
  b:SetTitle("Gear Lists")
  b:SetToplevel(true)
  b:EnableMouse(true)
  b:SetMovable(true)
  b:SetClampedToScreen(true)
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function() if not TomzopoToolsGearDB.browserAttached then b:StartMoving() end end)
  b:SetScript("OnDragStop", function()
    b:StopMovingOrSizing()
    if TomzopoToolsGearDB.browserAttached then return end
    local point, _, relPoint, x, y = b:GetPoint(1)
    TomzopoToolsGearDB.browserPos = { point, relPoint, x, y }
  end)
  -- Closed by its cross or Escape it stays closed, but not when it goes along with the main window.
  b:SetScript("OnHide", function()
    EndDrag()
    core.SetSide(nil)
    if not b:IsShown() then b.open = false end
  end)
  tinsert(UISpecialFrames, "TomzopoToolsListsFrame")
  b.spec = b:CreateFontString(nil, "OVERLAY", core.Font("GameFontNormalLarge"))
  b.spec:SetPoint("TOPLEFT", 68, -34)
  local pane = core.SidePane(b)
  pane:SetPoint("TOPLEFT", core.EDGE, -HEAD)
  pane:SetPoint("BOTTOMRIGHT", -core.EDGE, FOOT)
  b.rows = core.CreateRowList(pane, CreateRow, FillRow)
  b.rows:SetPoint("TOPLEFT", 10, -10)
  b.rows:SetPoint("BOTTOMRIGHT", -24, 10) -- room for the scroll bar
  b.import = core.TextButton(b, 80, function() StaticPopup_Show("TOMZOPOTOOLS_LIST_IMPORT") end)
  b.import:SetPoint("TOPRIGHT", -10, -32) -- level with the spec's name
  b.spec:SetPoint("RIGHT", b.import, "LEFT", -8, 0)
  b.spec:SetJustifyH("LEFT")
  b.spec:SetWordWrap(false)
  b.import:SetText("Import")
  b.section = core.TextButton(b, 130, function() AskForHeading() end)
  b.section:SetPoint("BOTTOMLEFT", 10, 8)
  b.section:SetText("     New Section") -- room for the plus
  b.section.plus = b.section:CreateTexture(nil, "OVERLAY")
  b.section.plus:SetSize(14, 14)
  b.section.plus:SetPoint("LEFT", 10, 0)
  DrawPlus(b.section.plus)
  b.attach = core.TextButton(b, 100, function()
    TomzopoToolsGearDB.browserAttached = not TomzopoToolsGearDB.browserAttached
    Anchor()
  end)
  b.attach:SetPoint("BOTTOMRIGHT", -10, 8)
end

-- With the gear tab, and sized with the main window. shown: whether that tab is open.
function ns.PlaceBrowser(shown)
  if not b then return end
  local open = b.open
  if open and shown then Anchor() end
  b:SetShown(open and shown or false)
  b.open = open
end

function ns.DrawBrowser()
  if not (b and b.open) then return end
  local class, spec = ns.Shown()
  b.spec:SetText(spec.name .. " " .. core.ClassName(class))
  b.rows:SetLines(Lines())
end

function ns.OpenBrowser()
  f = TomzopoToolsFrame
  if not b then CreateBrowser() end
  b.open = true
  Anchor()
  b:Show()
  ns.DrawBrowser()
end
