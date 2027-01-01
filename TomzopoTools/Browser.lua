-- The list browser: a window of its own with the player's lists under their own headings, and the provided ones to copy. It folds out of
-- the side of the main window, or floats where it's dragged once it's popped out (TomzopoToolsDB.browserAttached is false). It belongs to the main window, so it closes
-- with it, and shows the open tab's lists for the spec that's open there. The top of Core.lua has what a module gives for its lists.
local _, ns = ...

local WIDTH, HEIGHT, MIN_ROOM = 340, 480, 8
local HEAD, FOOT = 62, 34 -- the portrait and the spec's name over the lists, and the buttons under them
local MAX_PROVIDED = 4 -- provided lists in view at the foot: with more, they scroll
local b -- the window
local f -- the main one

local function Lists() return ns.Page().lists end -- the open tab's

---------------------------------------------------------------- asking
-- Asks for a name. data: { text = what's in the box to start with, accept = function(name) }.
local function AcceptName(dialog, data)
  local name = ns.PopupEditBox(dialog):GetText() or ""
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
  local box = ns.PopupEditBox(dialog)
  box:SetText(text)
  box:HighlightText()
  box:SetFocus()
end

StaticPopupDialogs["TOMZOPOTOOLS_LIST_DELETE"] = {
  text = "Delete %s? This can't be undone.", button1 = DELETE or "Delete", button2 = CANCEL,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3, showAlert = true,
  OnAccept = function(_, accept) accept() end,
}

-- The text can be of a list for any tab, or of two linked together. Opens the list, on its own tab, or says where it went: beside the
-- character sheet there's only the player's own class. Nothing is saved unless all of it can be read.
-- to: the section whose icon was clicked, { page, class, spec, heading }. A list for another tab or spec goes under that one's first.
local function Import(text, to)
  local found, off = {}, false
  for part in (text or ""):gsub("%s", ""):gmatch("[^+]+") do
    local page
    for _, p in ipairs(ns.pages) do if p.lists and part:find("^" .. p.lists.prefix .. "%d+!") then page = p end end
    if page then
      local read, why = page.lists.Read(part)
      if not read then return ns.Print(why) end
      found[#found + 1] = { page = page, read = read }
    elseif part:find("^TZ%u%d+!") then off = true
    else return ns.Print("That isn't a list from Tomzopo Tools.") end
  end
  if off then ns.Print("Part of that is for a Tomzopo Tools module that's turned off, and was left out.") end
  if not found[1] then return not off and ns.Print("That isn't a list from Tomzopo Tools.") or nil end
  local open, linkable
  for _, one in ipairs(found) do
    if one.page == to.page and one.read.class == to.class and one.read.spec == to.spec then one.read.list.heading = to.heading end
    one.list = one.page.lists.Import(one.read)
    ns.Print("Imported " .. one.list.name .. " for " .. one.read.spec .. " " .. ns.ClassName(one.read.class) .. ".")
    if one.page.lists.linkable then linkable = one else open = open or one end
  end
  if open and linkable and open.read.class == linkable.read.class and open.read.spec == linkable.read.spec then open.list.link = linkable.list.id end
  open = open or linkable
  if f and f:IsShown() and not (ns.Docked() and open.read.class ~= ns.PlayerClass()) then
    ns.OpenPage(open.page)
    open.page.lists.Open(open.list, open.read.class, open.read.spec)
  end
end
StaticPopupDialogs["TOMZOPOTOOLS_LIST_IMPORT"] = {
  text = "Paste a list shared from Tomzopo Tools:", button1 = ACCEPT, button2 = CANCEL, hasEditBox = true, editBoxWidth = 320, maxLetters = 0,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  OnShow = function(self) ns.PopupEditBox(self):SetText(""); ns.PopupEditBox(self):SetFocus() end,
  OnAccept = function(self, to) Import(ns.PopupEditBox(self):GetText(), to) end,
  EditBoxOnEnterPressed = function(self)
    local dialog = self:GetParent()
    Import(self:GetText(), dialog.data)
    dialog:Hide()
  end,
  EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
}

---------------------------------------------------------------- the lists in the dropdowns
function ns.ListLabel(lists, list) return "|T" .. lists.Icon(list) .. ":18:18:0:0:64:64:5:59:5:59|t " .. lists.Name(list) end

-- What the provided lists are under.
local function ProvidedHeading(version) return version.name == "Standard" and "Recommended" or "Recommended: " .. version.name end

-- In the browser's order: the player's by heading, then the provided ones of these versions.
function ns.ListsMenu(root, lists, versions)
  local class, spec, version = lists.Shown()
  if not version then return end -- nothing is picked yet
  local function Add(list, versionName)
    root:CreateRadio(ns.ListLabel(lists, list), function() return select(4, lists.Shown()) == list end,
      function() lists.Open(list, class, spec.name, versionName) end)
  end
  for _, heading in ipairs(lists.Headings(class, spec.name)) do
    local under = lists.ListsUnder(class, spec.name, heading)
    if under[1] then root:CreateTitle(heading) end
    for _, list in ipairs(under) do Add(list, version.name) end
  end
  for _, v in ipairs(versions) do
    root:CreateTitle(ProvidedHeading(v))
    for _, list in ipairs(lists.Provided(v)) do Add(list, v.name) end
  end
  root:CreateDivider()
  root:CreateButton("Manage lists...", ns.OpenBrowser)
end

---------------------------------------------------------------- what the menus do
-- The open list can be its tier or reputation version: that's the one to copy or share.
local function Current(lists, list)
  local _, _, _, listed, set = lists.Shown()
  return list == listed and set or list
end

-- from: nil for a blank list. heading: the one it goes under, if not the first. made(list): called with it before it's opened.
local function AskForList(lists, from, heading, editing, made)
  local class, spec, version = lists.Shown()
  local text = not from and "My list" or from.id and from.name .. " copy" or lists.CopyName(from)
  local question = not from and "Name your list:" or made and "This list can't be changed. Name your own copy of it:" or "Name your copy of " .. lists.Name(from) .. ":"
  AskForName(question, text, function(name)
    local list = lists.New(class, spec, version, name, from)
    list.heading = heading or list.heading
    if made then made(list) end
    lists.Open(list, class, spec.name, version.name, editing)
  end)
end

-- For changing a provided list, which can only be copied. The copy opens, in edit mode where there is one.
function ns.AskForCopy(lists, made)
  AskForList(lists, select(5, lists.Shown()), nil, true, made)
end

-- linked: the list it's linked to, to go along.
local function Share(lists, list, linked)
  local class, spec, version = lists.Shown()
  local text = lists.Export(list, class, spec, version)
  if linked then text = text .. "+" .. ns.Linkable(lists).lists.Export(linked, class, spec, version) end
  ns.ShowLink("Share " .. lists.Name(list), text, "the list. Others import it with the note icon on a section in their list browser.")
end

local function AskForHeading(lists, list)
  local class, spec = lists.Shown()
  AskForName("Name your section:", "", function(name)
    name = lists.AddHeading(class, spec.name, name)
    if list then list.heading = name end
    ns.Refresh()
  end)
end

-- Always a blank one: to start from another list, that one is duplicated.
local function NewList(heading) AskForList(Lists(), nil, heading, true) end

-- The open list, or the first if that's the one that was deleted.
local function Reopen() ns.Select(ns.selected.class, ns.selected.spec.name, ns.selected.version.name) end

-- Which of the other module's lists opens with this one.
local function LinkMenu(root, lists, list)
  local page = ns.Linkable(lists)
  if not page then return end
  local class, spec, version, listed = lists.Shown()
  local menu = root:CreateButton("Linked " .. page.name:lower())
  local function Add(text, link)
    menu:CreateRadio(text, function() return list.link == link end, function()
      list.link = link
      if list == listed then
        ns.FollowLink(lists, class, spec.name, version.name, list)
        Reopen()
      else ns.Refresh() end
    end)
  end
  Add("None", nil)
  Add("Recommended", "recommended")
  for _, heading in ipairs(page.lists.Headings(class, spec.name)) do
    for _, other in ipairs(page.lists.ListsUnder(class, spec.name, heading)) do Add(other.name, other.id) end
  end
end

local function ListMenu(owner, list)
  local lists = Lists()
  local class, spec, version = lists.Shown()
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(lists.Name(list))
    -- in groups: what the module adds, the list itself, copies of it, and deleting it
    if lists.Options then
      lists.Options(root, Current(lists, list), class, spec, version)
      root:CreateDivider()
    end
    if list.id then
      root:CreateButton("Name, icon and tags...", function() ns.EditList(b, lists, class, spec.name, list) end)
      LinkMenu(root, lists, list)
      local move = root:CreateButton("Move to")
      local function To(text, heading)
        move:CreateRadio(text, function() return list.heading == heading end, function() list.heading = heading; ns.Refresh() end)
      end
      for _, heading in ipairs(lists.Headings(class, spec.name)) do To(heading, heading) end
      move:CreateButton("New section...", function() AskForHeading(lists, list) end)
      root:CreateDivider()
    end
    root:CreateButton("Duplicate", function() AskForList(lists, Current(lists, list), list.heading) end)
    root:CreateButton("Share", function() Share(lists, Current(lists, list)) end)
    if not list.id then
      root:CreateDivider()
      root:CreateButton("Source", function()
        local who, url = lists.Source(Current(lists, list))
        ns.ShowLink(lists.Name(list) .. ", from " .. who, url)
      end)
      return
    end
    local _, linked = ns.LinkedList(lists, class, spec.name, list)
    if linked then
      root:CreateButton("Share with its " .. ns.Linkable(lists).name:lower(), function() Share(lists, list, linked) end)
    end
    root:CreateDivider()
    root:CreateButton("Delete", function()
      StaticPopup_Show("TOMZOPOTOOLS_LIST_DELETE", list.name, nil, function()
        lists.DeleteList(class, spec.name, list)
        Reopen()
      end)
    end)
  end)
end

local function HeadingMenu(owner, name)
  local lists = Lists()
  local class, spec = lists.Shown()
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(name)
    root:CreateButton("New list...", function() NewList(name) end)
    root:CreateButton("Rename", function()
      AskForName("Rename " .. name .. ":", name, function(new) lists.RenameHeading(class, spec.name, name, new); ns.Refresh() end)
    end)
    root:CreateDivider()
    root:CreateButton("Delete", function()
      local function Delete() lists.DeleteHeading(class, spec.name, name); Reopen() end
      local count = #lists.ListsUnder(class, spec.name, name)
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
-- Also the name of the list it's linked to.
local function TagText(list)
  local lists, icons, names = Lists(), {}, {}
  local class, spec = lists.Shown()
  local linked = ns.LinkedList(lists, class, spec.name, list)
  if linked then icons[1] = "|T" .. ns.Linkable(lists).icon .. ":16:16:0:0:64:64:5:59:5:59|t" end
  for _, tag in ipairs(ns.TAGS) do
    if list.tags and list.tags[tag.id] then
      local atlas = ns.TAG_ICONS[tag.id]
      icons[#icons + 1], names[#names + 1] = ns.HasAtlas(atlas) and "|A:" .. atlas .. ":16:16|a" or tag.name, tag.name
    end
  end
  return table.concat(icons, " "), table.concat(names, ", "), linked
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
  local class, spec, version = Lists().Shown()
  Lists().Open(self.list, class, spec.name, version.name)
end

local function RowEnter(self)
  if not self.list then return end
  local _, names, linked = TagText(self.list)
  if names == "" and not linked then return end
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:SetText(Lists().Name(self.list))
  if names ~= "" then GameTooltip:AddLine(names, 1, 1, 1) end
  if linked then GameTooltip:AddLine("Opens with " .. linked .. " in " .. ns.Linkable(Lists()).name) end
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
    local class, spec = Lists().Shown()
    local headings, from, to = Lists().Headings(class, spec.name), 0, 0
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
  drag = drag or ns.RowDrag(b.rows, function()
    local row, under, group = DragTarget()
    LightGroup(group)
    return row, under
  end)
  drag:Begin(self, self.list and Lists().Icon(self.list) or "Interface\\Icons\\INV_Misc_Note_01", { list = self.list, heading = self.heading })
end

local function RowDragStop()
  if not (drag and drag.what) then return end
  local what, row, _, group, before = drag.what, DragTarget()
  EndDrag()
  if not row then return end
  local lists = Lists()
  local class, spec = lists.Shown()
  if what.heading then lists.PlaceHeading(class, spec.name, what.heading, before)
  else lists.PlaceList(class, spec.name, what.list, group, before) end
  ns.Refresh()
end

local function DrawPlus(t)
  if ns.HasAtlas("UI-Character-Info-Icon-Add") then t:SetAtlas("UI-Character-Info-Icon-Add")
  else t:SetTexture("Interface\\PaperDollInfoFrame\\Character-Plus") end
end

local function DrawImport(t)
  t:SetTexture("Interface\\Buttons\\UI-GuildButton-PublicNote-Up") -- a page of text, 16x16 as it's shown
  t:SetDesaturated(true) -- grey, like the gear, and as dark
  t:SetVertexColor(0.68, 0.68, 0.68)
end

local function AskForImport(heading)
  local class, spec = Lists().Shown()
  StaticPopup_Show("TOMZOPOTOOLS_LIST_IMPORT", nil, nil, { page = ns.Page(), class = class, spec = spec.name, heading = heading })
end

local function CreateRow(parent)
  local r = ns.CreateRow(parent)
  -- A heading is large text over a gold line. The band of the slot pages' headings has ornaments at its ends, which the grip ran into.
  r.title = r:CreateFontString(nil, "OVERLAY", ns.Font("GameFontNormalLarge"))
  r.title:SetPoint("LEFT", 4, 0)
  r.title:SetJustifyH("LEFT")
  r.title:SetWordWrap(false)
  r.line = r:CreateTexture(nil, "ARTWORK")
  if ns.HasAtlas("Options_HorizontalDivider") then
    r.line:SetAtlas("Options_HorizontalDivider")
    r.line:SetVertexColor(1, 0.82, 0)
  else r.line:SetColorTexture(1, 0.82, 0, 0.3) end
  r.line:SetHeight(2)
  r.line:SetPoint("BOTTOMLEFT", 0, 3)
  r.line:SetPoint("BOTTOMRIGHT", 0, 3)
  r.tags = r:CreateFontString(nil, "OVERLAY", ns.Font("GameFontHighlightSmall"))
  r:SetScript("OnClick", RowClick)
  r:SetScript("OnEnter", RowEnter)
  r:SetScript("OnDragStart", RowDragStart)
  r:SetScript("OnDragStop", RowDragStop)
  r.grip = ns.Grip(r)
  ns.MakeRowButton(r)
  r.options = ns.IconButton(r, "Options", function(t)
    t:SetAtlas("QuestLog-icon-setting")
    t:SetDesaturated(true)
  end, function() OpenRowMenu(r) end)
  r.add = ns.IconButton(r, "New list", DrawPlus, function() NewList(r.heading) end) -- on the player's headings: a list under it
  r.import = ns.IconButton(r, "Import list", DrawImport, function() AskForImport(r.heading) end) -- and one that goes under it
  r.import:SetPoint("RIGHT", r.options, "LEFT", -4, 0)
  r.add:SetPoint("RIGHT", r.import, "LEFT", -4, 0) -- first, so the grey ones are together
  return r
end

-- line: { list } or { heading, mine = it's the player's own }. group: on the player's
-- lists and headings, the heading they're under.
local function FillRow(r, line)
  local lists, list = Lists(), line.list
  local _, _, _, listed = lists.Shown()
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
  r.title:SetPoint("RIGHT", r.heading and -110 or -4, 0) -- the provided lists' has no buttons
  r.options:SetShown(list ~= nil or r.heading ~= nil)
  r.options:SetPoint("RIGHT", r.movable and -r.grip.width or -4, 0)
  r.add:SetShown(r.heading ~= nil)
  r.import:SetShown(r.heading ~= nil)
  r.tags:SetText(list and TagText(list) or "")
  if list then
    r.icon:SetTexture(lists.Icon(list))
    r.border:SetVertexColor(0.5, 0.5, 0.5)
    r.name:SetText(lists.Name(list))
    r.source:SetText(lists.Status(list) .. (list.id and "" or ", from " .. lists.Source(list)))
    local right = r.movable and 58 or 32
    r.tags:SetPoint("RIGHT", -right, 0)
    local tags = r.tags:GetStringWidth() or 0
    r:EndText(right + (tags > 0 and tags + 6 or 0))
  end
  r:Light(r:IsMouseOver() or false)
  r:Show()
end

-- The player's own lists, and the provided ones, which have a pane of their own.
local function Lines()
  local lists, lines = Lists(), {}
  local class, spec, version = lists.Shown()
  for _, heading in ipairs(lists.Headings(class, spec.name)) do
    lines[#lines + 1] = { heading = heading, mine = true, group = heading }
    for _, list in ipairs(lists.ListsUnder(class, spec.name, heading)) do lines[#lines + 1] = { list = list, group = heading } end
  end
  local provided = { { heading = ProvidedHeading(version) } }
  for _, list in ipairs(lists.Provided(version)) do provided[#provided + 1] = { list = list } end
  return lines, provided
end

---------------------------------------------------------------- the window
-- Whether it's attached, and whether that's on the left. Until the player picks, it is if there's room: on the sheet not on the left,
-- where it would cover the sheet.
local function Where()
  local left = f:GetLeft() or 0
  local right = (UIParent:GetRight() or 0) * UIParent:GetEffectiveScale() / f:GetEffectiveScale() - (f:GetRight() or 0) - ns.TabsWidth()
  local onLeft = right < WIDTH + MIN_ROOM and left >= WIDTH + MIN_ROOM
  local attached = TomzopoToolsDB.browserAttached
  if attached == nil then attached = right >= WIDTH + MIN_ROOM or onLeft and not ns.Docked() end
  return attached, attached and onLeft
end

local function DrawButton()
  f = f or TomzopoToolsFrame
  if f then ns.DrawBrowseButton(b and b.open and b:IsShown(), select(2, Where())) end
end

local attached
-- Attached, it's as tall as the main window and between it and its tabs, or left of it if only that side has the room.
local function Anchor()
  local onLeft
  attached, onLeft = Where()
  b.attach:SetText(attached and "Pop out" or "Attach")
  b:ClearAllPoints()
  -- floating, it's clear of the main window's border; attached, it's level with it
  b:SetFrameStrata(attached and f:GetFrameStrata() or "DIALOG")
  if not attached then
    ns.SetSide(nil)
    b:SetSize(WIDTH, HEIGHT)
    local p = TomzopoToolsDB.browserPos
    if p then b:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else b:SetPoint("CENTER") end
    return
  end
  b:SetSize(WIDTH, f:GetHeight())
  if onLeft then
    ns.SetSide(nil)
    b:SetPoint("TOPRIGHT", f, "TOPLEFT", -4, 0)
  else
    b:SetPoint("TOPLEFT", f, "TOPRIGHT", 4, 0) -- the portrait sticks out, next to the main window's cross
    ns.SetSide(b)
  end
end

-- Room for the scroll bar only while one of the two scrolls, and then on both, so their rows are as wide.
local function FitRows()
  if not b.provided then return end -- still being made
  local function Scrolls(rows) return (rows.child:GetHeight() or 0) > (rows:GetHeight() or 0) + 1 end
  local right = (Scrolls(b.rows) or Scrolls(b.provided)) and -24 or -10
  if b.right == right then return end
  b.right = right
  for _, rows in ipairs({ b.rows, b.provided }) do rows:SetPoint("BOTTOMRIGHT", right, 10) end
end

local function CreateBrowser()
  b = CreateFrame("Frame", "TomzopoToolsListsFrame", f, "PortraitFrameTemplate")
  b:Hide()
  b:SetPortraitToAsset("Interface\\Icons\\INV_Misc_Book_09")
  b:SetToplevel(true)
  b:EnableMouse(true)
  b:SetMovable(true)
  b:SetClampedToScreen(true)
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function() if not attached then b:StartMoving() end end)
  b:SetScript("OnDragStop", function()
    b:StopMovingOrSizing()
    if attached then return end
    local point, _, relPoint, x, y = b:GetPoint(1)
    TomzopoToolsDB.browserPos = { point, relPoint, x, y }
  end)
  -- Closed by its cross or Escape it stays closed, but not when it goes along with the main window.
  b:SetScript("OnHide", function()
    EndDrag()
    ns.SetSide(nil)
    if not b:IsShown() then b.open = false end
    DrawButton()
  end)
  tinsert(UISpecialFrames, "TomzopoToolsListsFrame")
  b.spec = ns.CreateSpecDropdown(b, 190) -- picks for the main window too
  b.spec:SetPoint("TOPLEFT", 66, -30)
  -- The provided lists are at the foot, in view however far the player's own scroll.
  b.providedPane = ns.SidePane(b)
  b.providedPane:SetPoint("BOTTOMLEFT", ns.EDGE, FOOT)
  b.providedPane:SetPoint("BOTTOMRIGHT", -ns.EDGE, FOOT)
  local pane = ns.SidePane(b)
  pane:SetPoint("TOPLEFT", ns.EDGE, -HEAD)
  pane:SetPoint("BOTTOMRIGHT", b.providedPane, "TOPRIGHT", 0, 2)
  local function RowsIn(parent)
    local rows = ns.CreateRowList(parent, CreateRow, FillRow)
    rows:SetPoint("TOPLEFT", 10, -10)
    rows:SetPoint("BOTTOMRIGHT", -10, 10)
    rows:HookScript("OnSizeChanged", FitRows)
    return rows
  end
  b.rows, b.provided = RowsIn(pane), RowsIn(b.providedPane)
  b.section = ns.TextButton(b, 130, function() AskForHeading(Lists()) end)
  b.section:SetPoint("BOTTOMLEFT", 10, 8)
  b.section:SetText("     New Section") -- room for the plus
  b.section.plus = b.section:CreateTexture(nil, "OVERLAY")
  b.section.plus:SetSize(14, 14)
  b.section.plus:SetPoint("LEFT", 10, 0)
  DrawPlus(b.section.plus)
  b.attach = ns.TextButton(b, 100, function()
    TomzopoToolsDB.browserAttached = not attached
    Anchor()
    DrawButton()
  end)
  b.attach:SetPoint("BOTTOMRIGHT", -10, 8)
end

-- It stays open from tab to tab, but for one without lists, and is sized with the main window.
function ns.PlaceBrowser()
  if not b then return DrawButton() end
  EndDrag() -- the tab may have changed
  local open = b.open
  local shown = open and ns.Page().lists ~= nil
  if shown then Anchor() end
  b:SetShown(shown or false)
  b.open = open
  DrawButton()
end

function ns.DrawBrowser()
  if not (b and b.open and b:IsShown()) then return end
  b:SetTitle(Lists().title)
  ns.SetDropdownText(b.spec, ns.SpecText())
  local own, provided = Lines()
  b.providedPane:SetHeight(b.provided:RowHeight() * math.min(#provided, MAX_PROVIDED + 1) + 20)
  b.rows:SetLines(own)
  b.provided:SetLines(provided)
  FitRows()
end

function ns.OpenBrowser()
  f = TomzopoToolsFrame
  if not b then CreateBrowser() end
  b.open = true
  Anchor()
  b:Show()
  DrawButton()
  ns.DrawBrowser()
end

-- The Manage lists button.
function ns.ToggleBrowser()
  PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  if b and b:IsShown() then b:Hide() else ns.OpenBrowser() end
end
