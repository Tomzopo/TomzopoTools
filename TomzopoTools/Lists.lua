-- The player's own lists, gear or consumables: what the modules' have in common. No UI in here.
-- They belong to a class and spec, whichever version is picked, and are in the player's order, each under one of their headings. Every list has a
-- name, an id that stays when it's renamed, its heading, and maybe an icon (the game's file number) and tags. What's in one is its module's.
-- A list can have builds, which are lists too: list.of is the id of the one they belong to, and their name is the build's. That list is itself
-- the first build, called list.build or Standard, with
-- list.buildIcon if the player gave it one. They're in the player's order too, and when another is put first it becomes the list (book.PlaceBuild).
-- One build of all a spec's lists, provided ones too, can be the player's favourite (book.Favourite): the spec opens on it.
local _, ns = ...

local NAME_MAX = 40 -- bytes
local DEFAULT = "My Lists"
local FIRST_BUILD = "Standard"

-- What a list can be tagged with: list.tags[id] = true.
ns.TAGS = { { id = "T", name = "Tank" }, { id = "H", name = "Healer" }, { id = "D", name = "Damage" }, { id = "E", name = "PvE" }, { id = "P", name = "PvP" } }

-- A name fit to show and save: one line, without the game's colour and icon codes, and not too long. nil if nothing is left.
function ns.CleanName(name)
  name = (name or ""):gsub("[%c|]", " "):gsub("%s+", " "):match("^ ?(.-) ?$")
  if #name > NAME_MAX then
    local last = NAME_MAX
    while last > 0 and (name:byte(last + 1) or 0) >= 128 and name:byte(last + 1) < 192 do last = last - 1 end -- not inside a letter
    name = name:sub(1, last):gsub(" $", "")
  end
  return name ~= "" and name or nil
end

local function SpecKey(class, specName) return class .. "/" .. specName end

---------------------------------------------------------------- folded
-- Lists whose builds are hidden in the list browser: TomzopoToolsDB.folded[the tab's id][key]. Ids are each module's own, so each tab has a
-- table. The player's lists go by their id, which stays when they're renamed, and the provided ones by class, spec and name, for all versions.
-- lists: a page's. Without a list, it's the whole Recommended section, for every spec.
local function FoldPlace(lists, class, specName, list)
  for _, page in ipairs(ns.pages) do
    if page.lists == lists then return page.id, not list and "recommended" or list.id and "#" .. list.id or SpecKey(class, specName) .. "/" .. list.name end
  end
end
function ns.IsFolded(lists, class, specName, list)
  local id, key = FoldPlace(lists, class, specName, list)
  local folded = TomzopoToolsDB.folded and TomzopoToolsDB.folded[id]
  return folded and folded[key] or false
end
function ns.SetFolded(lists, class, specName, list, on)
  local id, key = FoldPlace(lists, class, specName, list)
  if not id then return end
  TomzopoToolsDB.folded = TomzopoToolsDB.folded or {}
  TomzopoToolsDB.folded[id] = TomzopoToolsDB.folded[id] or {}
  TomzopoToolsDB.folded[id][key] = on or nil
end

---------------------------------------------------------------- books
-- A module's lists: the functions to read and change them. db(): its saved data, which keeps them in lists["CLASS/Spec"], the headings in
-- headings["CLASS/Spec"], the favourite in favourites["CLASS/Spec"] and the last id given in lastList. forget(class, specName, list), if given: a list is being deleted.
function ns.NewBook(db, forget)
  local book = {}

  ---- lists
  -- The player's lists for a spec. Only for reading: it's a new table when there are none.
  function book.MyLists(class, specName) return (db().lists or {})[SpecKey(class, specName)] or {} end

  function book.FindList(class, specName, id)
    for _, list in ipairs(book.MyLists(class, specName)) do if list.id == id then return list end end
  end

  ---- builds
  function book.Builds(class, specName, list) -- but for the first, which is the list
    local builds = {}
    for _, other in ipairs(book.MyLists(class, specName)) do if list.id and other.of == list.id then builds[#builds + 1] = other end end
    return builds
  end
  -- The list a build belongs to, or the list itself.
  function book.MainList(class, specName, list) return list.of and book.FindList(class, specName, list.of) or list end
  function book.BuildName(list) return list.of and list.name or list.build or FIRST_BUILD end
  -- With the list's name in front of a build's, for where it's on its own.
  function book.FullName(class, specName, list)
    local main = book.MainList(class, specName, list)
    return main == list and list.name or ns.CleanName(main.name .. ": " .. list.name)
  end

  -- The name, with a number if another of the spec's lists has it, or for a build another of its list's.
  local function FreeName(class, specName, name, list)
    local taken = {}
    for _, other in ipairs(book.MyLists(class, specName)) do if other ~= list and other.of == list.of then taken[other.name] = true end end
    if list.of then taken[book.BuildName(book.MainList(class, specName, list))] = true end
    local free, n = name, 2
    while taken[free] do free, n = name .. " " .. n, n + 1 end
    return free
  end

  -- Saves a list's contents as a new one of the spec's, last, under its heading or the first.
  function book.SaveList(class, specName, name, list)
    local saved, key = db(), SpecKey(class, specName)
    list.name = FreeName(class, specName, ns.CleanName(name) or "My list", list)
    saved.lastList = (saved.lastList or 0) + 1
    list.id = saved.lastList
    list.heading = list.heading or book.HomeHeading(class, specName)
    saved.lists = saved.lists or {}
    saved.lists[key] = saved.lists[key] or {}
    table.insert(saved.lists[key], list)
    return list
  end

  function book.RenameList(class, specName, list, name)
    name = ns.CleanName(name)
    if name then list.name = FreeName(class, specName, name, list) end
  end

  -- Makes a list that's just been saved a build of another.
  function book.MakeBuild(class, specName, main, list, name)
    main = book.MainList(class, specName, main)
    list.of, list.heading = main.id, main.heading
    book.RenameList(class, specName, list, name)
  end

  function book.BuildIcon(list) if list.of then return list.icon end return list.buildIcon end -- the player's pick, or nil
  function book.SetBuildIcon(list, icon) if list.of then list.icon = icon else list.buildIcon = icon end end

  -- Names the first build, which is the list itself.
  local function NameFirstBuild(class, specName, main, name)
    name = ns.CleanName(name)
    if not name then return end
    local taken, free, n = {}, name, 2
    for _, build in ipairs(book.Builds(class, specName, main)) do taken[build.name] = true end
    while taken[free] do free, n = name .. " " .. n, n + 1 end
    main.build = free
  end
  function book.NameBuild(class, specName, list, name)
    if list.of then book.RenameList(class, specName, list, name) else NameFirstBuild(class, specName, list, name) end
  end

  -- With its builds.
  function book.DeleteList(class, specName, list)
    for _, build in ipairs(book.Builds(class, specName, list)) do book.DeleteList(class, specName, build) end
    if forget then forget(class, specName, list) end
    if book.IsFavourite(class, specName, list) then book.SetFavourite(class, specName, nil) end
    if ns.IsFolded(book, class, specName, list) then ns.SetFolded(book, class, specName, list, false) end
    local lists = book.MyLists(class, specName)
    for i, other in ipairs(lists) do
      if other == list then
        table.remove(lists, i)
        if not lists[1] then db().lists[SpecKey(class, specName)] = nil end
        return
      end
    end
  end

  -- Puts a list under a heading, in front of another there, or last.
  function book.PlaceList(class, specName, list, heading, before)
    if list == before then return end
    local lists = book.MyLists(class, specName)
    for i, other in ipairs(lists) do if other == list then table.remove(lists, i) break end end
    local at = #lists + 1
    for i, other in ipairs(lists) do if other == before then at = i end end
    list.heading = heading
    table.insert(lists, at, list)
  end

  -- Makes another build the list, and the one that was a build of it. What's about the list goes over: its name, place, tags, icon,
  -- being folded and the links to it. Both keep their ids, and so what's in them, what's saved about that and which of them is open.
  local function HandOver(class, specName, old, new)
    local name, icon = book.BuildName(old), old.buildIcon
    new.build, new.buildIcon, new.of = new.name, new.icon, nil
    new.name, new.icon, new.tags, new.heading = old.name, old.icon, old.tags, old.heading
    old.name, old.icon, old.tags, old.build, old.buildIcon = name, icon, nil, nil, nil
    for _, other in ipairs(book.MyLists(class, specName)) do if other.of == old.id then other.of = new.id end end
    old.of = new.id
    if ns.IsFolded(book, class, specName, old) then
      ns.SetFolded(book, class, specName, new, true)
      ns.SetFolded(book, class, specName, old, false)
    end
    ns.MoveLinks(book, class, specName, old.id, new.id)
  end

  -- Puts a build in front of another of the same list, or last.
  function book.PlaceBuild(class, specName, build, before)
    local lists, main = book.MyLists(class, specName), book.MainList(class, specName, build)
    if build == before or before and book.MainList(class, specName, before) ~= main then return end
    local builds, places = { main }, {}
    for i, other in ipairs(lists) do
      if other == main then table.insert(places, 1, i) -- the list's place among the others
      elseif other.of == main.id then
        builds[#builds + 1] = other
        places[#places + 1] = i
      end
    end
    for i, other in ipairs(builds) do if other == build then table.remove(builds, i) break end end
    local at = #builds + 1
    for i, other in ipairs(builds) do if other == before then at = i end end
    table.insert(builds, at, build)
    for i, place in ipairs(places) do lists[place] = builds[i] end
    if builds[1] ~= main then HandOver(class, specName, main, builds[1]) end
  end

  -- Moves a build to another list, in front of one of its builds or last. The list it was in goes to its next build, or is gone if this was
  -- its only one: then the build has that list's name, unless it had its own.
  function book.MoveBuild(class, specName, build, to, before)
    if book.FindList(class, specName, build.id) ~= build or book.FindList(class, specName, to.id) ~= to then return end -- deleted meanwhile
    to = book.MainList(class, specName, to)
    if book.MainList(class, specName, build) ~= to then
      local next = book.Builds(class, specName, build)[1]
      if next then book.PlaceBuild(class, specName, next, build)
      elseif not build.of then
        ns.SetFolded(book, class, specName, build, false)
        ns.MoveLinks(book, class, specName, build.id, to.id)
        build.name, build.icon, build.tags, build.build, build.buildIcon = build.build or build.name, build.buildIcon, nil, nil, nil
      end
      local lists = book.MyLists(class, specName)
      for i, other in ipairs(lists) do if other == build then table.remove(lists, i) break end end
      lists[#lists + 1] = build -- so it's the last of its new list's
      book.MakeBuild(class, specName, to, build, build.name)
      if not before then return end
    end
    book.PlaceBuild(class, specName, build, before)
  end

  -- Just the one build. The list stays as long as it has another: deleting the first makes the next one the list.
  function book.DeleteBuild(class, specName, build)
    local next = book.Builds(class, specName, build)[1]
    if next then book.PlaceBuild(class, specName, next, build) end
    book.DeleteList(class, specName, build)
  end

  ---- headings
  -- The player's own, for each spec: names in order. Every list is under one, by its name. Until the player changes them there's just
  -- the default, which is like any other: it can be renamed, or removed so there are none.
  function book.Headings(class, specName) return (db().headings or {})[SpecKey(class, specName)] or { DEFAULT } end
  local function OwnHeadings(class, specName) -- to change
    local saved, key = db(), SpecKey(class, specName)
    saved.headings = saved.headings or {}
    saved.headings[key] = saved.headings[key] or { DEFAULT }
    return saved.headings[key]
  end

  local function HeadingAt(class, specName, name)
    for i, other in ipairs(book.Headings(class, specName)) do if other == name then return i end end
  end

  -- Returns the heading's name as saved. One that's there already is used again.
  function book.AddHeading(class, specName, name)
    name = ns.CleanName(name)
    if name and not HeadingAt(class, specName, name) then table.insert(OwnHeadings(class, specName), name) end
    return name
  end

  -- Where a list goes without one being picked: the first, or the default again if there are none.
  function book.HomeHeading(class, specName) return book.Headings(class, specName)[1] or book.AddHeading(class, specName, DEFAULT) end

  -- To the name of another one, the two become one.
  function book.RenameHeading(class, specName, old, name)
    name = ns.CleanName(name)
    local at = HeadingAt(class, specName, old)
    if not (name and at) or name == old then return end
    local headings = OwnHeadings(class, specName)
    if HeadingAt(class, specName, name) then table.remove(headings, at) else headings[at] = name end
    for _, list in ipairs(book.MyLists(class, specName)) do if list.heading == old then list.heading = name end end
  end

  -- With the lists under it.
  function book.DeleteHeading(class, specName, name)
    local at = HeadingAt(class, specName, name)
    if not at then return end
    for _, list in ipairs(book.ListsUnder(class, specName, name)) do book.DeleteList(class, specName, list) end
    table.remove(OwnHeadings(class, specName), at)
  end

  -- Puts a heading, with its lists, in front of another, or last.
  function book.PlaceHeading(class, specName, name, before)
    local at, headings = HeadingAt(class, specName, name), OwnHeadings(class, specName)
    if not at or name == before then return end
    table.remove(headings, at)
    table.insert(headings, HeadingAt(class, specName, before) or #headings + 1, name)
  end

  -- The player's lists under a heading, in order, without their builds. One whose heading is gone goes under the first.
  function book.ListsUnder(class, specName, name)
    local lists = {}
    for _, list in ipairs(book.MyLists(class, specName)) do
      if not HeadingAt(class, specName, list.heading) then list.heading = book.HomeHeading(class, specName) end
      if list.heading == name and book.MainList(class, specName, list) == list then lists[#lists + 1] = list end
    end
    return lists
  end

  ---- the favourite
  -- A build of any list: the id of one of the player's, or { version, list }, the names of a provided one.
  local function SavedFavourite(class, specName) return (db().favourites or {})[SpecKey(class, specName)] end

  -- The player's list, or nil and the names if it's a provided one.
  function book.Favourite(class, specName)
    local saved = SavedFavourite(class, specName)
    if type(saved) == "table" then return nil, saved end
    return saved and book.FindList(class, specName, saved)
  end

  -- version: the one a provided list is for.
  function book.IsFavourite(class, specName, list, version)
    local saved = SavedFavourite(class, specName)
    if not saved then return false end
    if list.id then return saved == list.id end
    return type(saved) == "table" and saved.list == list.name and saved.version == version.name
  end

  -- list: nil for none.
  function book.SetFavourite(class, specName, list, version)
    local saved = db()
    saved.favourites = saved.favourites or {}
    saved.favourites[SpecKey(class, specName)] = list and (list.id or { version = version.name, list = list.name }) or nil
  end

  -- What a spec opens on until another is picked: the favourite, as book.Favourite gives it, or the first of the player's lists in the order
  -- they're shown, or nil.
  function book.FirstList(class, specName)
    local favourite, provided = book.Favourite(class, specName)
    if favourite or provided then return favourite, provided end
    if not book.MyLists(class, specName)[1] then return end
    for _, name in ipairs(book.Headings(class, specName)) do
      local first = book.ListsUnder(class, specName, name)[1]
      if first then return first end
    end
  end

  ---- specs that are part of another now
  -- Their lists go after the ones it has, and under its sections where they have the same name. The ids stay, and so what's saved by them. Two
  -- favourites can't both stay: the first is kept.
  function book.MoveSpecs()
    local saved = db()
    local function All(name) return saved[name] or {} end
    ns.EachOldSpec(function(old, new, class, specName)
      local lists, headings = All("lists")[old], All("headings")[old]
      if lists and not headings then headings = { DEFAULT } end
      if not headings then return end
      if not All("lists")[new] and not All("headings")[new] then
        saved.headings = All("headings")
        saved.headings[new] = headings
      else
        for _, name in ipairs(headings) do book.AddHeading(class, specName, name) end
      end
      for _, list in ipairs(lists or {}) do
        saved.lists[new] = saved.lists[new] or {}
        if not list.of then list.name = FreeName(class, specName, list.name, list) end
        table.insert(saved.lists[new], list)
      end
      All("lists")[old], All("headings")[old] = nil, nil
    end)
    ns.MoveSpecKeys(saved.favourites)
  end

  ---- hiding the provided lists
  -- Settings of the module's own, in its saved data: in one place, "Browser" or "Dropdown", or both with the one over them.
  function book.HidesRecommended(where) return db().hideRecommended or db()["hideRecommended" .. where] end

  -- For the module to call from its Settings, with what that's given.
  function book.RecommendedSettings(Header, Check)
    local saved = db()
    local function Add(key, name, tooltip, above)
      if saved[key] == nil then saved[key] = false end
      Check(saved, key, name, tooltip, ns.DrawBrowser, true, above)
    end
    local stay = "\n\nThe dropdown still has them for a spec you have no lists of your own for."
    Header("Recommended lists")
    Add("hideRecommended", "Hide all recommended lists",
      "Hides them both in Manage lists and in the list dropdown on this tab. Untick it to pick just one of the two." .. stay)
    Add("hideRecommendedBrowser", "Hide them in Manage lists",
      "Leaves the Recommended section out of Manage lists on this tab, so your own lists have all the room.", "hideRecommended")
    Add("hideRecommendedDropdown", "Hide them in the dropdown",
      "Leaves only your own lists in this tab's dropdown, in the full window and beside the character sheet." .. stay, "hideRecommended")
  end

  return book
end

---------------------------------------------------------------- links
-- A list can be linked to one of another module's: opening it opens that one too. list.link is that list's id, or "recommended". Only one
-- module's can be linked to, the one whose lists say so (linkable): consumables. Several lists can share one.
function ns.Linkable(lists)
  for _, page in ipairs(ns.pages) do
    if page.lists and page.lists.linkable and page.lists ~= lists then return page end
  end
end

-- One of a module's lists is another one now, so the links to it are too.
function ns.MoveLinks(lists, class, specName, from, to)
  for _, page in ipairs(ns.pages) do
    local linkable = page.lists and ns.Linkable(page.lists)
    if linkable and linkable.lists == lists then
      for _, list in ipairs(page.lists.MyLists(class, specName)) do if list.link == from then list.link = to end end
    end
  end
end

-- The name of the list one is linked to, and the list unless it's the recommended one. nil without a link, or if that list is gone.
function ns.LinkedList(lists, class, specName, list)
  local page = list.id and list.link and ns.Linkable(lists)
  if not page then return end
  if list.link == "recommended" then return "Recommended" end
  local linked = page.lists.FindList(class, specName, list.link)
  if not linked then return end
  linked = page.lists.MainList(class, specName, linked) -- the links weren't moved if this module was off then
  return linked.name, linked
end

-- Makes the linked list the one that's open in its module, from the next ns.Select.
function ns.FollowLink(lists, class, specName, versionName, list)
  local name, linked = ns.LinkedList(lists, class, specName, list)
  if name then ns.Linkable(lists).lists.Choose(class, specName, versionName, linked and linked.id or "recommended") end
end

---------------------------------------------------------------- sharing
-- A list as text is "FORMAT!class!spec!name", then "!" and a part for its icon (i:132150), its tags (t:TP) and each thing in it, then
-- "!" and a checksum. Its module writes those last parts and gives the format: a prefix for its kind of list, and a number to change if
-- older versions couldn't read a new one. Two lists linked together have a + between them.
-- A list shared with all its builds is a text for each, with a + between them, and a part more that says what they are to each other:
--   b:Ranged:1009   the first build, which is the list itself: the build's name, and its icon if the player gave it one
--   o:Melee         another build of the one before. Its icon is in the usual part
--   l:2             on a gear list's build, the consumables it's linked to: the second consumable list in the text, or 0 for the recommended one
-- Versions from before this skip those parts, and make a list of each, by its name: "Shots", "Shots: Melee".
-- Names have everything but letters and digits as %20 and so on, so chats and websites leave the text as it is, and any spaces
-- or line breaks they add can be dropped.
function ns.Encode(text) return (text:gsub("[^%w]", function(c) return ("%%%02X"):format(c:byte()) end)) end
function ns.Decode(text) return (text:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end)) end

-- Adler-32, in two halves that stay exact in the game's numbers.
local function Checksum(text)
  local a, b = 1, 0
  for i = 1, #text do
    a = (a + text:byte(i)) % 65521
    b = (b + a) % 65521
  end
  return ("%04X%04X"):format(b, a)
end

-- as: only with all its builds, what to share it as: { name, build = its name, buildIcon, of = it isn't the first, link }.
function ns.PackList(format, class, specName, name, list, body, as)
  as = as or {}
  local parts, tags = { format, class, ns.Encode(specName), ns.Encode(as.name or name) }, ""
  for _, tag in ipairs(ns.TAGS) do if list.tags and list.tags[tag.id] then tags = tags .. tag.id end end
  if type(list.icon) == "number" then parts[#parts + 1] = "i:" .. list.icon end
  if tags ~= "" then parts[#parts + 1] = "t:" .. tags end
  if as.build then
    parts[#parts + 1] = (as.of and "o:" or "b:") .. ns.Encode(as.build) .. (type(as.buildIcon) == "number" and ":" .. as.buildIcon or "")
  end
  if as.link then parts[#parts + 1] = "l:" .. as.link end
  parts[#parts + 1] = body
  local text = table.concat(parts, "!")
  return text .. "!" .. Checksum(text)
end

-- A number from a shared list, such as an item's ID, or nil.
function ns.ReadID(text)
  local n = text and text:match("^%d+$") and #text <= 9 and tonumber(text)
  return n and n > 0 and n or nil
end

-- It's from another player, so nothing in it is trusted. Returns { class, spec, name, icon, tags, build, buildIcon, of, link }, the last
-- four as in PackList, and its module's parts, or nil and what's wrong, for the player.
function ns.UnpackList(format, text)
  text = (text or ""):gsub("%s", "")
  local prefix = format:match("^%u+")
  local version = text:match("^" .. prefix .. "(%d+)!")
  if not version then return nil, "That isn't a list from Tomzopo Tools." end
  if prefix .. version ~= format then return nil, "That list is from another version of Tomzopo Tools. Update the addon to import it." end
  local body, sum = text:match("^(.*)!(%x+)$")
  if not body or sum ~= Checksum(body) then return nil, "Part of the list is missing or changed. Copy all of it and try again." end
  local class, specName, name, rest = body:match("^%u+%d+!(%u+)!([^!]+)!([^!]+)!(.*)$")
  specName = specName and ns.Decode(specName)
  local spec = specName and ns.SpecNamed(class, specName)
  if not spec then return nil, "That list is for a spec this version of Tomzopo Tools doesn't have." end

  local read = { class = class, spec = spec.name, name = ns.CleanName(ns.Decode(name)) or "Imported list" }
  read.icon = ns.ReadID(rest:match("^i:(%d+)") or rest:match("!i:(%d+)"))
  local tags = rest:match("^t:(%u+)") or rest:match("!t:(%u+)") or ""
  for _, tag in ipairs(ns.TAGS) do
    if tags:find(tag.id, 1, true) then
      read.tags = read.tags or {}
      read.tags[tag.id] = true
    end
  end
  local all = "!" .. rest .. "!"
  local first, buildIcon = all:match("!b:([^!:]+):?(%d*)!")
  local build = first or all:match("!o:([^!:]+)!")
  read.build, read.of = build and ns.CleanName(ns.Decode(build)), build ~= nil and not first
  read.buildIcon = ns.ReadID(buildIcon)
  local link = all:match("!l:(%d+)!")
  read.link = link == "0" and 0 or ns.ReadID(link)
  return read, rest
end
