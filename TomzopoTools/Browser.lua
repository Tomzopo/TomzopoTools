-- The list browser: a window of its own with the player's lists under their own headings, and the provided ones to copy. It folds out of
-- the side of the main window, or floats where it's dragged once it's popped out (TomzopoToolsDB.browserAttached is false). It belongs to the main window, so it closes
-- with it, and shows the open tab's lists for the spec that's open there. The top of Core.lua has what a module gives for its lists.
local _, ns = ...

local WIDTH, HEIGHT, MIN_ROOM = 340, 480, 8
local HEAD, FOOT = 62, 34 -- the portrait and the spec's name over the lists, and the buttons under them
local BUILDS_MAX = 30 -- in a shared list
local OWN_ROWS = 3 -- room the player's own lists always have: with more provided ones than fit under that, those scroll
local LEAST_ROWS = 2 -- the least either has once the player drags the divider between them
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

-- The text can be of a list for any tab, with all its builds or the consumables it's linked to: Lists.lua has how. Opens the list, on its own tab, or says where it went: beside the
-- character sheet there's only the player's own class. Nothing is saved unless all of it can be read.
-- to: the section whose icon was clicked, { page, class, spec, heading }. A list for another tab or spec goes under that one's first.
local function Import(text, to)
  local found, off = {}, false
  local first -- the list that builds after it belong to
  for part in (text or ""):gsub("%s", ""):gmatch("[^+]+") do
    local page
    for _, p in ipairs(ns.pages) do if p.lists and part:find("^" .. p.lists.prefix .. "%d+!") then page = p end end
    if page then
      local read, why = page.lists.Read(part)
      if not read then return ns.Print(why) end
      local one = { page = page, read = read, builds = 1 }
      if not read.of then first = one
      elseif first and first.page == page and first.read.class == read.class and first.read.spec == read.spec then
        one.first, first.builds = first, first.builds + 1
        if first.builds > BUILDS_MAX then return ns.Print("That list has more than " .. BUILDS_MAX .. " builds, which is too many to import.") end
      end -- without the list it's a build of, it's one of its own
      found[#found + 1] = one
    elseif part:find("^TZ%u%d+!") then off = true
    else return ns.Print("That isn't a list from Tomzopo Tools.") end
  end
  if off then ns.Print("Part of that is for a Tomzopo Tools module that's turned off, and was left out.") end
  if not found[1] then return not off and ns.Print("That isn't a list from Tomzopo Tools.") or nil end
  local open, linkable, linkables, links = nil, nil, {}, false
  for _, one in ipairs(found) do
    local read, lists = one.read, one.page.lists
    if one.page == to.page and read.class == to.class and read.spec == to.spec then read.list.heading = to.heading end
    one.list = lists.Import(read)
    if one.first then lists.MakeBuild(read.class, read.spec, one.first.list, one.list, read.build or read.name)
    else
      if not read.of then one.list.build, one.list.buildIcon = read.build, read.buildIcon end
      ns.Print("Imported " .. one.list.name .. (one.builds > 1 and ", with " .. one.builds .. " builds," or "") .. " for " .. read.spec .. " " .. ns.ClassName(read.class) .. ".")
    end
    if not lists.linkable then open, links = open or one, links or read.link ~= nil
    elseif not one.first then linkable, linkables[#linkables + 1] = one, one end
  end
  local function Link(one, with)
    if with and one.read.class == with.read.class and one.read.spec == with.read.spec then one.list.link = with.list.id end
  end
  for _, one in ipairs(links and found or {}) do
    if not one.page.lists.linkable then
      if one.read.link == 0 then one.list.link = "recommended" else Link(one, linkables[one.read.link]) end
    end
  end
  if open and not links then Link(open, linkable) end -- a text that doesn't say has just the two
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

StaticPopupDialogs["TOMZOPOTOOLS_BUILD_MOVE"] = {
  text = "Move %s", button1 = ACCEPT, button2 = CANCEL,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3, showAlert = true,
  OnAccept = function(_, accept) accept() end,
}

---------------------------------------------------------------- the lists in the dropdowns
function ns.ListLabel(lists, list, name) return "|T" .. lists.Icon(list) .. ":18:18:0:0:64:64:5:59:5:59|t " .. (name or lists.Name(list)) end

-- A build's icon: the one the player gave it, that of the spec's version by that name, or the spec's. list: the build, if it's the player's.
local function VersionIcon(name)
  for _, version in ipairs(ns.selected.spec.versions) do
    if version.name == name and version.icon then return "Interface\\Icons\\" .. version.icon end
  end
end
function ns.BuildIcon(name, list)
  local own = list and (list.of and list.icon or not list.of and list.buildIcon)
  if own then return own end
  return VersionIcon(name) or "Interface\\Icons\\" .. ns.selected.spec.icon
end
function ns.BuildLabel(name, list, text) return "|T" .. ns.BuildIcon(name, list) .. ":18:18:0:0:64:64:5:59:5:59|t " .. (text or name) end

---------------------------------------------------------------- the favourite's star
local function DrawStar(t, on)
  local atlas = on and "auctionhouse-icon-favorite" or "auctionhouse-icon-favorite-off"
  if ns.HasAtlas(atlas) then return t:SetAtlas(atlas) end
  t:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
  t:SetDesaturated(not on)
end

-- list: a build, and the version it's for if it's provided.
local function IsFavourite(lists, list, version)
  local class, spec = lists.Shown()
  return list ~= nil and lists.IsFavourite(class, spec.name, list, version)
end
local function StarTip(...) return IsFavourite(...) and "Favourite: this spec opens on it" or "Make this the favourite, which the spec opens on" end

local function ToggleFavourite(lists, list, version)
  local class, spec = lists.Shown()
  lists.SetFavourite(class, spec.name, not IsFavourite(lists, list, version) and list or nil, version)
  PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  ns.Refresh()
end

-- Builds in a dropdown, with a star at the right of each to click, which leaves the menu open. Returns Add(text, isSelected, pick, list, version).
function ns.StarRadios(root, lists)
  local draws = {} -- by row, since a click on one star can put out another
  local canStar = MenuTemplates and MenuTemplates.AttachBasicButton
  return function(text, isSelected, pick, list, version)
    local radio = root:CreateRadio(canStar and text .. "        " or text, isSelected, pick) -- room for the star
    if not (canStar and radio and radio.AddInitializer) then return end
    radio:AddInitializer(function(row)
      local star = row:AttachTexture() -- the menu takes back what's attached, so nothing is made on its rows
      star:SetSize(16, 16)
      star:SetPoint("RIGHT", -6, 0)
      draws[radio] = function() DrawStar(star, IsFavourite(lists, list, version)) end
      draws[radio]()
      local button = MenuTemplates.AttachBasicButton(row, 26, 20)
      button:SetPoint("RIGHT", -1, 0)
      local function Tip()
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        GameTooltip:SetText(StarTip(lists, list, version))
        GameTooltip:Show()
      end
      button:SetScript("OnEnter", Tip)
      button:SetScript("OnLeave", function() GameTooltip:Hide() end)
      button:SetScript("OnClick", function()
        ToggleFavourite(lists, list, version)
        for _, draw in pairs(draws) do draw() end
        Tip()
      end)
    end)
  end
end

-- The provided lists of a spec, each once however many versions have it: { { list, version, builds = { { list, version }, ... } }, ... }, where
-- list and version are the open version's, or the first that has it. They're in the versions' own order: one that only a later version has goes
-- in front of what comes after it there, so Tier 1 is over Pre-Raid also if the first version has no Tier 1.
function ns.ProvidedLists(lists, spec, open)
  local all, byName = {}, {}
  for _, version in ipairs(spec.versions) do
    local provided = lists.Provided(version)
    for i, list in ipairs(provided) do
      local one = byName[list.name]
      if not one then
        one = { list = list, version = version, builds = {} }
        local after, at
        for j = i + 1, #provided do after = after or byName[provided[j].name] end
        for j, other in ipairs(all) do if other == after then at = j end end
        table.insert(all, at or #all + 1, one)
        byName[list.name] = one
      end
      if version == open then one.list, one.version = list, version end
      table.insert(one.builds, { list = list, version = version })
    end
  end
  return all
end

-- In the browser's order: the player's by heading, then the provided ones. Builds are in a dropdown of their own, but for the sheet, which
-- has just this one: there a list with builds opens a submenu of them, as a class does with its specs.
function ns.ListsMenu(root, lists)
  local class, spec, version = lists.Shown()
  if not version then return end -- nothing is picked yet
  local function Listed() return (select(4, lists.Shown())) end
  local function Add(menu, label, list, v)
    menu:CreateRadio(label, function() return Listed() == list end, function() lists.Open(list, class, spec.name, v.name) end)
  end
  for _, heading in ipairs(lists.Headings(class, spec.name)) do
    local under = lists.ListsUnder(class, spec.name, heading)
    if under[1] then root:CreateTitle(heading) end
    for _, list in ipairs(under) do
      local builds = lists.Builds(class, spec.name, list)
      local function IsOpen() return Listed() == list or Listed().of == list.id end
      if ns.Docked() and builds[1] then
        local menu = root:CreateRadio(ns.ListLabel(lists, list), IsOpen)
        Add(menu, ns.BuildLabel(lists.BuildName(list), list), list, version)
        for _, build in ipairs(builds) do Add(menu, ns.BuildLabel(build.name, build), build, version) end
      else
        root:CreateRadio(ns.ListLabel(lists, list), IsOpen, function() lists.Open(list, class, spec.name, version.name) end)
      end
    end
  end
  -- Hidden, they're still here if there's nothing else to open
  local hidden = lists.HidesRecommended("Dropdown") and lists.MyLists(class, spec.name)[1]
  if not hidden then root:CreateTitle("Recommended") end
  for _, one in ipairs(hidden and {} or ns.ProvidedLists(lists, spec, version)) do
    if ns.Docked() and #spec.versions > 1 then
      local menu = root:CreateRadio(ns.ListLabel(lists, one.list), function() return Listed() == one.list end)
      for _, build in ipairs(one.builds) do Add(menu, ns.BuildLabel(build.version.name), build.list, build.version) end
    else Add(root, ns.ListLabel(lists, one.list), one.list, one.version) end
  end
  root:CreateDivider()
  root:CreateButton(ns.MenuText("lists", "Manage lists..."), ns.OpenBrowser)
end

---------------------------------------------------------------- what the menus do
-- The open list can be its tier or reputation version: that's the one to copy or share.
local function Current(lists, list)
  local _, _, _, listed, set = lists.Shown()
  return list == listed and set or list
end

-- An icon to save: the game's file number if it gives one, as shared lists only have those.
local function SavedIcon(icon)
  return type(icon) == "string" and GetFileIDFromPath and GetFileIDFromPath(icon) or icon
end

-- Gives a copy of a build its icon: the player's pick, or the one it had by its name if the copy's own name doesn't have one.
-- name: the build's, if it's a provided one.
local function CopyBuildIcon(lists, from, copy, name)
  local icon = lists.BuildIcon(from)
  if not icon and not VersionIcon(lists.BuildName(copy)) then icon = SavedIcon(VersionIcon(name or lists.BuildName(from))) end
  lists.SetBuildIcon(copy, icon)
end

-- from: nil for a blank list. fromVersion: the version it's provided for, if not the open one. heading: the one it goes under, if not the
-- first. made(list): called with it before it's opened.
local function AskForList(lists, from, fromVersion, heading, editing, made)
  local class, spec, version = lists.Shown()
  version = fromVersion or version
  local text = not from and "My list" or from.id and from.name .. " copy" or lists.CopyName(from)
  local question = not from and "Name your list:" or made and "This list can't be changed. Name your own copy of it:" or "Name your copy of " .. lists.Name(from) .. ":"
  AskForName(question, text, function(name)
    local list = lists.New(class, spec, version, name, from)
    list.heading = heading or list.heading
    if from and from.id then -- its builds too
      list.build, list.buildIcon = from.build, from.buildIcon
      for _, build in ipairs(lists.Builds(class, spec.name, from)) do
        local copy = lists.New(class, spec, version, build.name, build)
        lists.MakeBuild(class, spec.name, list, copy, build.name)
        CopyBuildIcon(lists, build, copy)
      end
    elseif from then -- a provided one: its icon, and the version's name for the build, which has an icon by that
      list.icon, list.build = SavedIcon(lists.Icon(from)), version.name
    end
    if made then made(list) end
    lists.Open(list, class, spec.name, version.name, editing)
  end)
end

-- A copy of a provided list with all its builds, one for each version that has it, named after them. The open version's opens.
local function AskForAllBuilds(lists, list)
  local class, spec, version = lists.Shown()
  local builds
  for _, one in ipairs(ns.ProvidedLists(lists, spec, version)) do if one.list.name == list.name then builds = one.builds end end
  AskForName("Name your copy of " .. lists.Name(list) .. ":", lists.CopyName(list), function(name)
    local main, open
    for _, build in ipairs(builds) do
      local copy = lists.New(class, spec, build.version, main and build.version.name or name, Current(lists, build.list))
      if main then lists.MakeBuild(class, spec.name, main, copy, build.version.name)
      else main, copy.build, copy.icon = copy, build.version.name, SavedIcon(lists.Icon(list)) end
      if build.version == version then open = copy end
    end
    lists.Open(open or main, class, spec.name, version.name)
  end)
end

-- A new build of one of the player's lists. from: the build it starts as a copy of, or nil for a blank one. It can be of another list, or a
-- provided one, and then fromVersion is the version it's for.
local function AskForBuild(lists, main, from, fromVersion)
  local class, spec, version = lists.Shown()
  local fromName = from and (from.id and lists.BuildName(from) or fromVersion.name)
  local own = from and from.id and lists.MainList(class, spec.name, from) == main
  AskForName("Name your build of " .. main.name .. ":", from and fromName .. (own and " copy" or "") or "", function(name)
    local build = lists.New(class, spec, fromVersion or version, name, from)
    lists.MakeBuild(class, spec.name, main, build, name)
    if from then CopyBuildIcon(lists, from, build, fromName) end
    lists.Open(build, class, spec.name, version.name, true)
  end)
end

-- A new list of just one of the player's builds, with the icon and tags of the list it's from.
local function AskForListOf(lists, from)
  local class, spec, version = lists.Shown()
  local main = lists.MainList(class, spec.name, from)
  AskForName("Name your new list:", main.name .. " copy", function(name)
    local list = lists.New(class, spec, version, name, from)
    list.build = from.of and from.name or from.build
    CopyBuildIcon(lists, from, list)
    list.heading, list.icon, list.tags = main.heading, main.icon, main.tags and CopyTable(main.tags)
    lists.Open(list, class, spec.name, version.name)
  end)
end

-- Duplicating a build: which of the player's lists the copy goes in, its own first, or a new one. version: the one it's provided for.
local function DuplicateBuildMenu(root, lists, list, version)
  local class, spec = lists.Shown()
  local function New()
    if list.id then AskForListOf(lists, list) else AskForList(lists, Current(lists, list), version) end
  end
  if not lists.MyLists(class, spec.name)[1] then return root:CreateButton(ns.MenuText("copy", "Duplicate"), New) end
  local menu = root:CreateButton(ns.MenuText("copy", "Duplicate to"))
  local own = list.id and lists.MainList(class, spec.name, list)
  local function Add(to) menu:CreateButton(ns.ListLabel(lists, to), function() AskForBuild(lists, to, Current(lists, list), version) end) end
  if own then Add(own) end
  for _, heading in ipairs(lists.Headings(class, spec.name)) do
    for _, to in ipairs(lists.ListsUnder(class, spec.name, heading)) do if to ~= own then Add(to) end end
  end
  menu:CreateDivider()
  menu:CreateButton(ns.MenuText("add", "New list..."), New)
end

-- Blank, or a copy of the open build, with its icon. If another list is open, it's a copy of this one's first, by name. A copy of any other is
-- made with Duplicate in its own menu: listing them all here was too much.
local function NewBuildMenu(root, lists, main)
  local class, spec, _, listed = lists.Shown()
  local open = lists.MainList(class, spec.name, listed) == main
  local from = open and listed or main
  local menu = root:CreateButton(ns.MenuText("add", "New build"))
  menu:CreateButton(ns.MenuText("blank", "Blank"), function() AskForBuild(lists, main) end)
  menu:CreateButton(ns.BuildLabel(lists.BuildName(from), from, "Copy of " .. (open and "current" or lists.BuildName(from))),
    function() AskForBuild(lists, main, from) end)
end

-- The builds of the open list, one of the player's, in place of the spec's versions.
function ns.BuildsMenu(root, lists)
  local class, spec, version, listed = lists.Shown()
  local main = lists.MainList(class, spec.name, listed)
  local builds = lists.Builds(class, spec.name, main)
  table.insert(builds, 1, main)
  local Add = ns.StarRadios(root, lists)
  for _, build in ipairs(builds) do
    Add(ns.BuildLabel(lists.BuildName(build), build), function() return select(4, lists.Shown()) == build end,
      function() lists.Open(build, class, spec.name, version.name) end, build)
  end
  root:CreateDivider()
  NewBuildMenu(root, lists, main)
end

-- All the builds of one of the player's lists, the first one first.
local function AllBuilds(lists, class, spec, list)
  local builds = lists.Builds(class, spec.name, list)
  table.insert(builds, 1, list)
  return builds
end

-- One of the player's lists with all its builds as text, or nil if it has too many. links: what each build's link is in it, if they go along.
local function WholeList(lists, class, spec, version, list, links)
  local builds, texts = AllBuilds(lists, class, spec, list), {}
  if #builds > BUILDS_MAX then return end
  for i, build in ipairs(builds) do
    texts[i] = lists.Export(Current(lists, build), class, spec, version, {
      name = lists.FullName(class, spec.name, build), of = i > 1, build = lists.BuildName(build),
      buildIcon = i == 1 and list.buildIcon or nil, link = links and links[build],
    })
  end
  return table.concat(texts, "+")
end

local function HasLinked(lists, class, spec, list)
  for _, build in ipairs(AllBuilds(lists, class, spec, list)) do
    if select(2, ns.LinkedList(lists, class, spec.name, build)) then return true end
  end
end

-- The same with every list its builds are linked to, each of those once and with its own builds. The first build's is last: that's the one
-- that versions which can't read the links give it.
local function WholeListLinked(lists, class, spec, version, list)
  local page, builds, links, texts, places = ns.Linkable(lists), AllBuilds(lists, class, spec, list), {}, {}, {}
  for i = #builds, 1, -1 do
    local build = builds[i]
    local name, linked = ns.LinkedList(lists, class, spec.name, build)
    if linked and not places[linked] then
      local text = WholeList(page.lists, class, spec, version, linked)
      if not text then return end
      texts[#texts + 1] = text
      places[linked] = #texts
    end
    links[build] = linked and places[linked] or name and 0 or nil
  end
  local text = WholeList(lists, class, spec, version, list, links)
  return text and text .. "+" .. table.concat(texts, "+")
end

-- For changing a provided list, which can only be copied. The copy opens, in edit mode where there is one.
function ns.AskForCopy(lists, made)
  AskForList(lists, select(5, lists.Shown()), nil, nil, true, made)
end

local function ShowShared(lists, list, text)
  ns.ShowLink("Share " .. lists.Name(list), text, "the list. Others import it with the note icon on a section in their list browser.")
end

-- One build. version: as in the module's own data. linked: the list it's linked to, to go along.
local function Share(lists, list, version, linked)
  local class, spec = lists.Shown()
  local text = lists.Export(list, class, spec, version)
  if linked then text = text .. "+" .. ns.Linkable(lists).lists.Export(linked, class, spec, version) end
  ShowShared(lists, list, text)
end

-- The list with all its builds. with: and what they're linked to.
local function ShareWhole(lists, list, version, with)
  local class, spec = lists.Shown()
  local text = (with and WholeListLinked or WholeList)(lists, class, spec, version, list)
  if text then ShowShared(lists, list, text)
  else ns.Print("A list with more than " .. BUILDS_MAX .. " builds can't be shared whole. Share its builds one at a time.") end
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
local function NewList(heading) AskForList(Lists(), nil, nil, heading, true) end

-- The open list, or the first if that's the one that was deleted.
local function Reopen() ns.Select(ns.selected.class, ns.selected.spec.name, ns.selected.version.name) end

-- Which of the other module's lists opens with this one.
local function LinkMenu(root, lists, list)
  local page = ns.Linkable(lists)
  if not page then return end
  local class, spec, version, listed = lists.Shown()
  local _, linked = ns.LinkedList(lists, class, spec.name, list)
  local now = linked and linked.id or list.link
  local menu = root:CreateButton("|T" .. page.icon .. ":16:16:0:0:64:64:5:59:5:59|t Linked " .. page.name:lower())
  local function Add(text, link)
    menu:CreateRadio(text, function() return now == link end, function()
      list.link, now = link, link
      if list == listed then
        ns.FollowLink(lists, class, spec.name, version.name, list)
        Reopen()
      else ns.Refresh() end
    end)
  end
  Add(ns.MenuText("none", "None"), nil)
  Add("|T" .. page.icon .. ":18:18:0:0:64:64:5:59:5:59|t Recommended", "recommended")
  for _, heading in ipairs(page.lists.Headings(class, spec.name)) do
    for _, other in ipairs(page.lists.ListsUnder(class, spec.name, heading)) do Add(ns.ListLabel(page.lists, other), other.id) end
  end
end

-- listVersion: the version a provided list is for. part: "list" for what's about all of it, or "build" for one. count: how
-- many builds the list has.
local function ListMenu(owner, list, listVersion, part, count)
  local lists = Lists()
  local class, spec, version = lists.Shown()
  version = listVersion or version
  local main = lists.MainList(class, spec.name, list)
  local buildName = part == "build" and (list.id and lists.BuildName(list) or version.name)
  local name = lists.Name(main) .. (buildName and ": " .. buildName or "")
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(name)
    -- in groups: what the module adds, the list itself, copies of it, and deleting it
    if lists.Options and part ~= "list" then
      lists.Options(root, Current(lists, list), class, spec, version)
      root:CreateDivider()
    end
    if list.id then
      root:CreateButton(ns.MenuText("edit", part == "build" and "Name and icon..." or "Name, icon and tags..."), function()
        ns.EditList(b, lists, class, spec.name, list, part == "build")
      end)
      if part ~= "list" then LinkMenu(root, lists, list) end
      if part ~= "build" then -- builds stay with their list
        local move = root:CreateButton(ns.MenuText("move", "Move to"))
        local function To(text, heading)
          move:CreateRadio(text, function() return list.heading == heading end, function() list.heading = heading; ns.Refresh() end)
        end
        for _, heading in ipairs(lists.Headings(class, spec.name)) do To(heading, heading) end
        move:CreateButton(ns.MenuText("add", "New section..."), function() AskForHeading(lists, list) end)
        NewBuildMenu(root, lists, list)
      end
      root:CreateDivider()
    end
    if part == "build" then DuplicateBuildMenu(root, lists, list, version)
    else
      root:CreateButton(ns.MenuText("copy", count > 1 and "Duplicate with its builds" or "Duplicate"), function()
        if not list.id then return AskForAllBuilds(lists, list) end
        AskForList(lists, Current(lists, list), version, list.heading)
      end)
    end
    local withLinked = "Share with its " .. (ns.Linkable(lists) and ns.Linkable(lists).name:lower() or "")
    if not list.id then -- no sharing: everybody has the provided ones
    elseif part == "list" then
      root:CreateButton(ns.MenuText("share", "Share"), function() ShareWhole(lists, list, version) end)
      if HasLinked(lists, class, spec, list) then
        root:CreateButton(ns.MenuText("share", withLinked), function() ShareWhole(lists, list, version, true) end)
      end
    else
      root:CreateButton(ns.MenuText("share", "Share"), function() Share(lists, Current(lists, list), version) end)
      local _, linked = ns.LinkedList(lists, class, spec.name, list)
      if linked then
        root:CreateButton(ns.MenuText("share", withLinked), function() Share(lists, list, version, linked) end)
      end
    end
    if not list.id then
      root:CreateDivider()
      root:CreateButton(ns.MenuText("source", "Source"), function()
        local who, url = lists.Source(Current(lists, list), version)
        ns.ShowLink(lists.Name(list) .. ", from " .. who, url)
      end)
      return
    end
    if part == "build" and not lists.Builds(class, spec.name, main)[1] then return end -- the only one: deleting it would be deleting the list
    root:CreateDivider()
    root:CreateButton(ns.MenuText("remove", "Delete"), function()
      StaticPopup_Show("TOMZOPOTOOLS_LIST_DELETE", name .. (part == "list" and count > 1 and " and its builds" or ""), nil, function()
        local open = select(4, lists.Shown()) == list
        local left = part == "build" and (main ~= list and main or lists.Builds(class, spec.name, list)[1]) -- the list once it's gone
        if part == "build" then lists.DeleteBuild(class, spec.name, list) else lists.DeleteList(class, spec.name, list) end
        if open and left then lists.Open(left, class, spec.name, version.name) else Reopen() end
      end)
    end)
  end)
end

local function HeadingMenu(owner, name)
  local lists = Lists()
  local class, spec = lists.Shown()
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(name)
    root:CreateButton(ns.MenuText("add", "New list..."), function() NewList(name) end)
    root:CreateButton(ns.MenuText("edit", "Rename"), function()
      AskForName("Rename " .. name .. ":", name, function(new) lists.RenameHeading(class, spec.name, name, new); ns.Refresh() end)
    end)
    root:CreateDivider()
    root:CreateButton(ns.MenuText("remove", "Delete"), function()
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
-- Also the name of the list it's linked to. Of a list with builds, the links are the builds', and the tags the list's.
local function TagText(list, part)
  local lists, icons, names = Lists(), {}, {}
  local class, spec = lists.Shown()
  local linked = part ~= "list" and ns.LinkedList(lists, class, spec.name, list)
  if linked then icons[1] = "|T" .. ns.Linkable(lists).icon .. ":16:16:0:0:64:64:5:59:5:59|t" end
  for _, tag in ipairs(ns.TAGS) do
    if list.tags and list.tags[tag.id] and part ~= "build" then
      local atlas = ns.TAG_ICONS[tag.id]
      icons[#icons + 1], names[#names + 1] = ns.HasAtlas(atlas) and "|A:" .. atlas .. ":16:16|a" or tag.name, tag.name
    end
  end
  return table.concat(icons, " "), table.concat(names, ", "), linked
end

-- A row is a list (row.list, and row.version if it's provided, and row.part and row.count as for ListMenu), one of the player's headings (row.heading) or a plain heading. Headings are
-- called sections on screen; in the code those are a slot's.
local function OpenRowMenu(row)
  if row.list then ListMenu(row, row.list, row.version, row.part, row.count) elseif row.heading then HeadingMenu(row, row.heading) end
end

local function RowClick(self, button)
  if button == "RightButton" then return OpenRowMenu(self) end
  if not self.list then return end
  PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  local class, spec, version = Lists().Shown()
  Lists().Open(self.list, class, spec.name, (self.version or version).name) -- a provided one opens its version too
end

local function RowEnter(self)
  if not self.list then return end
  local _, names, linked = TagText(self.list, self.part)
  if names == "" and not linked then return end
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:SetText(Lists().Name(self.list))
  if names ~= "" then GameTooltip:AddLine(names, 1, 1, 1) end
  if linked then GameTooltip:AddLine("Opens with " .. linked .. " in " .. ns.Linkable(Lists()).name) end
  GameTooltip:Show()
end

---- dragging one of the player's lists to another place or heading, a build within its list or to another, or a heading with its lists to another place
local drag -- drag.what is the row's { list, build = it's that build and not the list } or { heading } while there is one

-- Whether the mouse is in the lower half of a row.
local function InLowerHalf(row)
  local _, middle = row:GetCenter()
  local _, y = GetCursorPosition()
  return middle and y / row:GetEffectiveScale() < middle
end

-- The same as DragTarget for a build: among the rows of a list, its own or another. at: the row the mouse is on. Returns that list too.
local function BuildTarget(at)
  local rows, lists = b.rows.rows, Lists()
  local class, spec = lists.Shown()
  if not rows[at].list then return end
  local main = lists.MainList(class, spec.name, rows[at].list)
  local function Own(r) return r ~= nil and r:IsShown() and r.list ~= nil and lists.MainList(class, spec.name, r.list) == main end
  if rows[at].part == "list" and main ~= lists.MainList(class, spec.name, drag.what.list) then -- on another list itself it goes last
    while Own(rows[at + 1]) do at = at + 1 end
    return rows[at], true, nil, nil, main
  end
  if rows[at].part == "list" or InLowerHalf(rows[at]) then at = at + 1 end -- on its own list it goes first
  if Own(rows[at]) and rows[at].list == drag.what.list then at = at + 1 end
  if Own(rows[at]) then return rows[at], false, nil, rows[at].list, main end
  return rows[at - 1], true, nil, nil, main
end

-- Where it would go: the row to draw the line at, whether that's under it, the heading, what it goes in front of (nil: last), and for
-- a build the list it goes in.
local function DragTarget()
  local rows, what = b.rows.rows, drag.what
  if not b.rows:IsMouseOver() then return end -- rows scrolled out of view are still there
  local at
  for i, r in ipairs(rows) do if r:IsShown() and r.group and r:IsMouseOver() then at = i end end
  if not at then return end
  if what.build then return BuildTarget(at) end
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
  if at == first or InLowerHalf(rows[at]) then at = at + 1 end -- after this one; a heading's first place is under it
  if rows[at] and rows[at].list == what.list then at = at + 1 end
  while at <= last and rows[at].part == "build" do at = at + 1 end -- not between a list and its builds
  if at > last then return rows[last], true, group, nil end
  return rows[at], false, group, rows[at].list
end

-- Lights everything under a heading, or a list (to) with its builds.
local function LightGroup(group, to)
  for _, r in ipairs(b.rows.rows) do
    local lit = group and r.group == group or to and r.list and (r.list == to or r.list.of == to.id)
    r.tint:SetColorTexture(1, 0.82, 0, lit and 0.1 or 0)
  end
end

local function EndDrag()
  if not (drag and drag.what) then return end
  drag:End()
  LightGroup(nil)
end

local function RowDragStart(self)
  if not self.movable then return end
  drag = drag or ns.RowDrag(b.rows, function()
    local row, under, group, _, to = DragTarget()
    LightGroup(group, to)
    return row, under
  end)
  local lists, list, build = Lists(), self.list, self.part == "build"
  local icon = build and ns.BuildIcon(lists.BuildName(list), list) or list and lists.Icon(list) or "Interface\\Icons\\INV_Misc_Note_01"
  drag:Begin(self, icon, { list = list, build = build, heading = self.heading })
end

-- Moves a build to another list, after asking if that leaves its own without any.
local function MoveBuild(lists, build, to, before)
  local class, spec = lists.Shown()
  local function Move()
    StaticPopup_Hide("TOMZOPOTOOLS_LIST_DELETE")
    if TomzopoToolsListEditor then TomzopoToolsListEditor:Hide() end -- it may be about the list that's gone
    lists.MoveBuild(class, spec.name, build, to, before)
    ns.PlaceHeader()
    ns.Refresh()
  end
  if build.of or lists.Builds(class, spec.name, build)[1] then return Move() end
  StaticPopup_Show("TOMZOPOTOOLS_BUILD_MOVE", lists.BuildName(build) .. " to " .. to.name .. "? It's the only build of " .. build.name .. ", so that list will be deleted.", nil, Move)
end

local function RowDragStop()
  if not (drag and drag.what) then return end
  local what, row, _, group, before, to = drag.what, DragTarget()
  EndDrag()
  if not row then return end
  local lists = Lists()
  local class, spec = lists.Shown()
  if what.heading then lists.PlaceHeading(class, spec.name, what.heading, before)
  elseif what.build and to ~= lists.MainList(class, spec.name, what.list) then return MoveBuild(lists, what.list, to, before)
  elseif what.build then
    StaticPopup_Hide("TOMZOPOTOOLS_LIST_DELETE") -- what it asks about, the list or just a build, may be the other now
    lists.PlaceBuild(class, spec.name, what.list, before)
    ns.PlaceHeader() -- on the sheet only builds after the first have the list's name with theirs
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

local FOLD_W = 20 -- the minus or plus at the left of a list's row, and of the Recommended heading
-- The gold ones the game's quest tracker folds its sections with. Keep their colour: in grey they didn't look like the game's.
local function DrawFold(t, folded)
  local atlas = folded and "ui-questtrackerbutton-secondary-expand" or "ui-questtrackerbutton-secondary-collapse"
  if ns.HasAtlas(atlas) then t:SetAtlas(atlas)
  else t:SetTexture("Interface\\Buttons\\UI-" .. (folded and "Plus" or "Minus") .. "Button-Up") end
end

local function FoldTip(r)
  return (r.folded and "Show " or "Hide ") .. (r.list and "builds" or "recommended lists")
end

local function FoldClick(r) -- without a list it's the Recommended heading, and folds all of them
  PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  GameTooltip:Hide() -- it says what the click just did
  local class, spec = Lists().Shown()
  ns.SetFolded(Lists(), class, spec.name, r.list, not r.folded)
  ns.DrawBrowser()
end

-- The pin of a list tracked in item tooltips, if the module has that (lists.Tracks): the game's map pin, grey until it's tracked. Like the star it's on
-- every build, beside it. A folded list has one by its gear if any of its builds is tracked, and a click shows those.
local STAR_W, TRACK_W = 24, 20 -- the room builds are indented by, for each

local function DrawTrack(t, tracked)
  local atlas = tracked and "Waypoint-MapPin-Tracked" or "Waypoint-MapPin-Untracked"
  if ns.HasAtlas(atlas) then t:SetAtlas(atlas) else t:SetTexture("Interface\\Minimap\\Tracking\\None") end
  t:SetDesaturated(not tracked)
  local shade = tracked and 1 or 0.68 -- as dark as the gear
  t:SetVertexColor(shade, shade, shade)
end

local function TrackTip(r)
  if r.part == "list" then return "Tracked in item tooltips: " .. r.tracked .. ". Click to show its builds." end
  return r.tracked and "Tracked in item tooltips. Click to stop." or "Track in item tooltips"
end

local function TrackClick(r)
  if r.part == "list" then return FoldClick(r) end
  PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  local lists = Lists()
  local class, spec, version = lists.Shown()
  lists.Track(Current(lists, r.list), class, spec, r.version or version)
  ns.DrawBrowser()
  GameTooltip:SetText(TrackTip(r)) -- the mouse is still on it
  GameTooltip:Show()
end

-- The names of a list's tracked builds, or nil without any. builds: { { list, version }, ... }, the version for provided ones.
local function TrackedBuilds(lists, builds)
  if not lists.Tracks then return end
  local class, spec, version = lists.Shown()
  local names = {}
  for _, build in ipairs(builds) do
    if lists.Tracks(Current(lists, build.list), class, spec, build.version or version) then
      names[#names + 1] = build.list.id and lists.BuildName(build.list) or build.version.name
    end
  end
  return names[1] and table.concat(names, ", ")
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
  -- on a list: hides and shows its builds, and on the Recommended heading what's under it. As tall as the row, so a click just beside it doesn't open the list
  r.fold = ns.IconButton(r, function() return FoldTip(r) end, function(t) DrawFold(t, r.folded) end, function() FoldClick(r) end)
  r.fold:SetSize(FOLD_W, ns.TALL_ROW_H - 4)
  r.fold:SetPoint("LEFT", 3, 0)
  r.star = ns.IconButton(r, function() return StarTip(Lists(), r.list, r.version) end,
    function(t) DrawStar(t, IsFavourite(Lists(), r.list, r.version)) end, function(self) -- on builds
      ToggleFavourite(Lists(), r.list, r.version)
      self:GetScript("OnEnter")(self) -- its tooltip has changed
    end)
  r.star:SetPoint("LEFT", 1, 0) -- in the room that builds are indented by
  r.add = ns.IconButton(r, "New list", DrawPlus, function() NewList(r.heading) end) -- on the player's headings: a list under it
  r.import = ns.IconButton(r, "Import list", DrawImport, function() AskForImport(r.heading) end) -- and one that goes under it
  r.import:SetPoint("RIGHT", r.options, "LEFT", -4, 0)
  r.add:SetPoint("RIGHT", r.import, "LEFT", -4, 0) -- first, so the grey ones are together
  r.track = ns.IconButton(r, function() return TrackTip(r) end, function(t) DrawTrack(t, r.tracked) end, function() TrackClick(r) end)
  return r
end

-- line: { list, version = the one it's provided for, part, count = as for ListMenu, folded = its builds are hidden, tracked = TrackedBuilds of a folded one } or { heading, mine = it's the player's own, folds = it has a minus or plus, folded }. group: on the player's
-- lists and headings, the heading they're under.
local function FillRow(r, line)
  local lists, list = Lists(), line.list
  local class, spec, version, listed = lists.Shown()
  r.list, r.version, r.heading, r.group = list, line.version, line.mine and line.heading or nil, line.group
  local part = line.part
  r.part, r.count = part, line.count
  r.movable = r.heading ~= nil or list ~= nil and list.id ~= nil and (part ~= "build" or #lists.MyLists(class, spec.name) > 1) -- the only build of the only list has nowhere to go
  r:Indent(part == "build" and STAR_W + (lists.Tracks and TRACK_W or 0) or 0)
  r.folded = line.folded or false
  local folds = part == "list" or line.folds or false
  r.fold:SetShown(folds)
  if folds then r.fold:Draw() end
  if part == "list" then r.icon:SetPoint("LEFT", FOLD_W + 4 + ns.ROW_INSET, 0) end -- right of the minus, as is the title
  r.title:SetPoint("LEFT", folds and FOLD_W + 4 or 4, 0)
  r.grip:SetShown(r.movable)
  if r.movable then r:RegisterForDrag("LeftButton") else r:RegisterForDrag() end
  -- the open build is lit, and not its list, unless that's folded
  if part == "list" then r.selected = r.folded and lists.MainList(class, spec.name, listed) == list
  else r.selected = list ~= nil and list == listed end
  r.still = list == nil
  r:EnableMouse(list ~= nil or r.heading ~= nil)
  for _, part in ipairs({ r.box, r.icon, r.border, r.name, r.source }) do part:SetShown(list ~= nil) end
  r.mark:Hide()
  r.line:SetShown(line.heading ~= nil)
  r.title:SetText(line.heading or "")
  r.title:SetPoint("RIGHT", r.heading and -110 or -4, 0) -- the provided lists' has no buttons
  r.options:SetShown(list ~= nil or r.heading ~= nil)
  r.options:SetPoint("RIGHT", r.movable and -r.grip.width or -4, 0)
  local starred = part == "build"
  r.star:SetShown(starred)
  if starred then r.star:Draw() end
  r.add:SetShown(r.heading ~= nil)
  r.import:SetShown(r.heading ~= nil)
  r.tags:SetText(list and TagText(list, part) or "")
  r.tracked = line.tracked
  if part == "build" and lists.Tracks then r.tracked = lists.Tracks(Current(lists, list), class, spec, line.version or version) end
  r.track:SetShown(lists.Tracks ~= nil and (part == "build" or r.tracked ~= nil))
  r.track:ClearAllPoints()
  if part == "build" then r.track:SetPoint("LEFT", STAR_W - 3, 0) else r.track:SetPoint("RIGHT", r.options, "LEFT", -2, 0) end
  r.track:Draw()
  if list then
    local build = part == "build" and (list.id and lists.BuildName(list) or line.version.name)
    local from = not list.id and "from " .. lists.Source(list)
    local status = part == "list" and line.count .. (line.count == 1 and " build" or " builds") or lists.Status(list, line.version or version)
    r.icon:SetTexture(build and ns.BuildIcon(build, list) or lists.Icon(list))
    r.border:SetVertexColor(0.5, 0.5, 0.5)
    r.name:SetText(build or lists.Name(list))
    r.source:SetText(status .. (from and not build and ", " .. from or ""))
    local right = (r.movable and 58 or 32) + (part == "list" and r.track:IsShown() and 24 or 0)
    r.tags:SetPoint("RIGHT", -right, 0)
    local tags = r.tags:GetStringWidth() or 0
    r:EndText(right + (tags > 0 and tags + 6 or 0))
  end
  r:Light(r:IsMouseOver() or false)
  r:Show()
end

-- The player's own lists, and the provided ones, which have a pane of their own. A list has a row for itself and a short one for each of its builds,
-- also if there's just one. A folded list has only its own, and the folded Recommended section its heading. A setting leaves that out altogether.
local function Lines()
  local lists, lines = Lists(), {}
  local class, spec, version = lists.Shown()
  for _, heading in ipairs(lists.Headings(class, spec.name)) do
    lines[#lines + 1] = { heading = heading, mine = true, group = heading }
    for _, list in ipairs(lists.ListsUnder(class, spec.name, heading)) do
      local builds, folded = lists.Builds(class, spec.name, list), ns.IsFolded(lists, class, spec.name, list)
      local row = { list = list, group = heading, part = "list", count = #builds + 1, folded = folded }
      lines[#lines + 1] = row
      table.insert(builds, 1, list)
      if folded then
        local all = {}
        for i, build in ipairs(builds) do all[i] = { list = build } end
        row.tracked = TrackedBuilds(lists, all)
      end
      for _, build in ipairs(folded and {} or builds) do lines[#lines + 1] = { list = build, group = heading, part = "build", count = #builds, short = true } end
    end
  end
  if lists.HidesRecommended("Browser") then return lines, {} end
  local hidden = ns.IsFolded(lists, class, spec.name)
  local provided = { { heading = "Recommended", folds = true, folded = hidden } }
  for _, one in ipairs(hidden and {} or ns.ProvidedLists(lists, spec, version)) do
    local folded = ns.IsFolded(lists, class, spec.name, one.list)
    provided[#provided + 1] = { list = one.list, version = one.version, part = "list", count = #one.builds, folded = folded,
      tracked = folded and TrackedBuilds(lists, one.builds) or nil }
    for _, build in ipairs(folded and {} or one.builds) do
      provided[#provided + 1] = { list = build.list, version = build.version, part = "build", short = true }
    end
  end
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
  ns.LiftListEditor()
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

-- How much the two panes have between them, and the least one can be dragged to.
local function Room() return (b:GetHeight() or HEIGHT) - HEAD - FOOT - 2 end
local function Least() return LEAST_ROWS * b.rows:RowHeight() + 20 end

-- The provided lists' pane is as tall as what's in it (b.needs) if there's room, or less if the player has dragged it smaller.
local function SizePanes()
  local picked = TomzopoToolsDB.recommendedHeight
  local most = Room() - (picked and Least() or OWN_ROWS * b.rows:RowHeight() + 20)
  b.providedPane:SetHeight(math.min(b.needs, picked or most, most))
  local movable = b.needs > Least()
  b.split:EnableMouse(movable)
  b.split.grip:SetShown(movable)
end

-- Dragged to where it would be by itself, it's by itself again, so a spec with more lists isn't held to this one's height.
local function DragSplit(split)
  local _, y = GetCursorPosition()
  local height = math.max(Least(), math.min(split.height + y / b:GetEffectiveScale() - split.y, Room() - Least(), b.needs))
  local fits = b.needs <= Room() - (OWN_ROWS * b.rows:RowHeight() + 20)
  TomzopoToolsDB.recommendedHeight = not (fits and height >= b.needs) and height or nil
  SizePanes()
  for _, rows in ipairs({ b.rows, b.provided }) do rows:ScrollBy(0) end -- back in reach of their ends
  FitRows()
end

-- The divider between the panes, with the same arrows as rows that can be dragged.
local function CreateSplit()
  local split = CreateFrame("Frame", nil, b.providedPane)
  split:SetHeight(12)
  split:SetPoint("LEFT", b.providedPane, "TOPLEFT", 0, 1)
  split:SetPoint("RIGHT", b.providedPane, "TOPRIGHT", 0, 1)
  split:SetFrameLevel(b.providedPane:GetFrameLevel() + 20)
  local line = ns.LyingDivider(split, "ARTWORK")
  line:SetPoint("LEFT")
  line:SetPoint("RIGHT")
  local middle = CreateFrame("Frame", nil, split)
  middle:SetSize(30, 16)
  middle:SetPoint("CENTER")
  split.grip = ns.Grip(middle)
  function split:Stop()
    self:SetScript("OnUpdate", nil)
    self.grip:Light(self:IsMouseOver())
  end
  split:SetScript("OnEnter", function(self)
    self.grip:Light(true)
    if self:GetScript("OnUpdate") then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Drag to resize", 1, 1, 1)
    GameTooltip:Show()
  end)
  split:SetScript("OnLeave", function(self)
    GameTooltip:Hide()
    if not self:GetScript("OnUpdate") then self.grip:Light(false) end
  end)
  split:SetScript("OnMouseDown", function(self, button)
    if button ~= "LeftButton" then return end
    GameTooltip:Hide()
    local _, y = GetCursorPosition()
    self.y, self.height = y / b:GetEffectiveScale(), b.providedPane:GetHeight()
    self:SetScript("OnUpdate", DragSplit)
  end)
  split:SetScript("OnMouseUp", split.Stop)
  split:SetScript("OnHide", split.Stop)
  return split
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
  b.ownPane = pane -- its foot is set by ns.DrawBrowser
  local function RowsIn(parent)
    local rows = ns.CreateRowList(parent, CreateRow, FillRow)
    rows:SetPoint("TOPLEFT", 10, -10)
    rows:SetPoint("BOTTOMRIGHT", -10, 10)
    rows:HookScript("OnSizeChanged", FitRows)
    return rows
  end
  b.rows, b.provided = RowsIn(pane), RowsIn(b.providedPane)
  b.split = CreateSplit()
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
    ns.DrawBrowser() -- its height may have changed, and the provided lists go by that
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
  b.needs = b.provided:LinesHeight(provided) + 20
  SizePanes()
  local shown = provided[1] ~= nil
  b.providedPane:SetShown(shown)
  if shown then b.ownPane:SetPoint("BOTTOMRIGHT", b.providedPane, "TOPRIGHT", 0, 2) else b.ownPane:SetPoint("BOTTOMRIGHT", -ns.EDGE, FOOT) end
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
