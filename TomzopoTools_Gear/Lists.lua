-- The player's own lists: made from nothing or from another list, and shared as text. No UI in here.
-- They belong to a class and spec, whichever version is picked, and are saved whole in TomzopoToolsGearDB.lists["CLASS/Spec"],
-- in the player's order. Each has the fields of a list in the data, with an id that stays when it's renamed, the heading it's
-- under in the list browser, and maybe an icon (the game's file number) and tags. What the player changes in one later is saved apart from it, like changes to the provided lists used
-- to be, under its ns.SetKey: so "Restore original item" goes back to what was copied or imported.
local _, ns = ...
local core = TomzopoTools

local NAME_MAX, SLOT_MAX = 40, 40 -- bytes in a name, and items in one section of a slot
local STORES = { "custom", "added", "situational", "enchants", "owned" } -- where changes to lists are saved

local function SpecKey(class, specName) return class .. "/" .. specName end

-- The player's lists for a spec. Only for reading: it's a new table when there are none.
function ns.MyLists(class, specName) return TomzopoToolsGearDB.lists[SpecKey(class, specName)] or {} end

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

-- The name, with a number if another of the spec's lists has it.
local function FreeName(class, specName, name, except)
  local taken = {}
  for _, list in ipairs(ns.MyLists(class, specName)) do if list ~= except then taken[list.name] = true end end
  local free, n = name, 2
  while taken[free] do free, n = name .. " " .. n, n + 1 end
  return free
end

-- What's in a list as the player sees it, with their changes saved under key, as a list of its own. Two rings or trinkets share
-- their sections, so those are kept under the first of the two slots.
local function Flatten(set, key)
  local flat = { items = {}, enchant = {}, suffix = {}, suffixID = {}, situational = {}, alts = {} }
  for _, slot in ipairs(ns.SLOT_ORDER) do
    if not ns.COSMETIC[slot] then
      local id, custom = ns.GetSlotItem(key, set, slot)
      if id then
        flat.items[slot] = id
        flat.enchant[slot] = ns.SlotEnchant(key, set, slot, id, custom)
        if not custom then
          flat.suffix[slot] = set.suffix and set.suffix[slot]
          flat.suffixID[slot] = set.suffixID and set.suffixID[slot]
        end
      end
      local other = ns.PAIRED[slot]
      if not (other and other < slot) then
        local _, _, sections, all = ns.GetAlternatives(set, slot, id, key)
        local there = other and ns.GetSlotItem(key, set, other)
        for _, section in ipairs(ns.SECTIONS) do
          local ids = {}
          for _, item in ipairs(all) do if sections[item] == section.id and item ~= there then ids[#ids + 1] = item end end
          flat[section.list][slot] = ids[1] and ids or nil
        end
      end
    end
  end
  return flat
end

-- What a list can be tagged with: list.tags[id] = true.
ns.TAGS = { { id = "T", name = "Tank" }, { id = "H", name = "Healer" }, { id = "D", name = "Damage" }, { id = "E", name = "PvE" }, { id = "P", name = "PvP" } }

-- Saves a list's contents as a new one of the spec's, last, under its heading or the first.
local HomeHeading -- below
local function Save(class, specName, name, list)
  local db, key = TomzopoToolsGearDB, SpecKey(class, specName)
  list.name = FreeName(class, specName, ns.CleanName(name) or "My list")
  db.lastList = (db.lastList or 0) + 1
  list.id = db.lastList
  list.heading = list.heading or HomeHeading(class, specName)
  db.lists[key] = db.lists[key] or {}
  table.insert(db.lists[key], list)
  return list
end

-- Makes a list, blank or as a copy of another, provided or the player's. key: that one's ns.SetKey, for the changes in it.
function ns.NewList(class, specName, name, from, key)
  local list = Flatten(from or { items = {} }, key)
  if from then list.icon, list.tags = from.icon, from.tags and CopyTable(from.tags) end
  return Save(class, specName, name, list)
end

function ns.RenameList(class, specName, list, name)
  name = ns.CleanName(name)
  if name then list.name = FreeName(class, specName, name, list) end
end

function ns.DeleteList(class, specName, list)
  local key = SpecKey(class, specName)
  for _, store in ipairs(STORES) do TomzopoToolsGearDB[store][key .. "/#" .. list.id] = nil end
  local lists = TomzopoToolsGearDB.lists[key] or {}
  for i, other in ipairs(lists) do
    if other == list then
      table.remove(lists, i)
      if not lists[1] then TomzopoToolsGearDB.lists[key] = nil end
      return
    end
  end
end

-- Puts a list under a heading, in front of another there, or last.
function ns.PlaceList(class, specName, list, heading, before)
  if list == before then return end
  local lists = ns.MyLists(class, specName)
  for i, other in ipairs(lists) do if other == list then table.remove(lists, i) break end end
  local at = #lists + 1
  for i, other in ipairs(lists) do if other == before then at = i end end
  list.heading = heading
  table.insert(lists, at, list)
end

---------------------------------------------------------------- headings
-- The player's own, for each spec: names in order, in TomzopoToolsGearDB.headings["CLASS/Spec"]. Every list is under one, by its name. Until
-- the player changes them there's just the default, which is like any other: it can be renamed, or removed so there are none.
local DEFAULT = "My Lists"
function ns.Headings(class, specName) return TomzopoToolsGearDB.headings[SpecKey(class, specName)] or { DEFAULT } end
local function OwnHeadings(class, specName) -- to change
  local db, key = TomzopoToolsGearDB.headings, SpecKey(class, specName)
  db[key] = db[key] or { DEFAULT }
  return db[key]
end

local function HeadingAt(class, specName, name)
  for i, other in ipairs(ns.Headings(class, specName)) do if other == name then return i end end
end

-- Returns the heading's name as saved. One that's there already is used again.
function ns.AddHeading(class, specName, name)
  name = ns.CleanName(name)
  if name and not HeadingAt(class, specName, name) then table.insert(OwnHeadings(class, specName), name) end
  return name
end

-- Where a list goes without one being picked: the first, or the default again if there are none.
function HomeHeading(class, specName) return ns.Headings(class, specName)[1] or ns.AddHeading(class, specName, DEFAULT) end

-- To the name of another one, the two become one.
function ns.RenameHeading(class, specName, old, name)
  name = ns.CleanName(name)
  local at = HeadingAt(class, specName, old)
  if not (name and at) or name == old then return end
  local headings = OwnHeadings(class, specName)
  if HeadingAt(class, specName, name) then table.remove(headings, at) else headings[at] = name end
  for _, list in ipairs(ns.MyLists(class, specName)) do if list.heading == old then list.heading = name end end
end

-- With the lists under it.
function ns.DeleteHeading(class, specName, name)
  local at = HeadingAt(class, specName, name)
  if not at then return end
  for _, list in ipairs(ns.ListsUnder(class, specName, name)) do ns.DeleteList(class, specName, list) end
  table.remove(OwnHeadings(class, specName), at)
end

-- Puts a heading, with its lists, in front of another, or last.
function ns.PlaceHeading(class, specName, name, before)
  local at, headings = HeadingAt(class, specName, name), OwnHeadings(class, specName)
  if not at or name == before then return end
  table.remove(headings, at)
  table.insert(headings, HeadingAt(class, specName, before) or #headings + 1, name)
end

-- The player's lists under a heading, in order. One whose heading is gone goes under the first.
function ns.ListsUnder(class, specName, name)
  local lists = {}
  for _, list in ipairs(ns.MyLists(class, specName)) do
    if not HeadingAt(class, specName, list.heading) then list.heading = HomeHeading(class, specName) end
    if list.heading == name then lists[#lists + 1] = list end
  end
  return lists
end

---------------------------------------------------------------- sharing
-- A list as text is "TZT1!class!spec!name", then "!" and a part for each slot or section, then "!" and a checksum:
--   1:278457:2543:12734   a slot's item, its enchant and its suffix, 0 for none
--   i:132150   t:TP       its icon and tags, if it has any
--   s1:2,3   a1:4,5       a slot's situational items, and its alternatives
-- Names have everything but letters and digits as %20 and so on, so chats and websites leave the text as it is, and any spaces
-- or line breaks they add can be dropped.
local FORMAT = "TZT1"
local SECTION_LETTERS = { s = "situational", a = "alts" }

local function Encode(text) return (text:gsub("[^%w]", function(c) return ("%%%02X"):format(c:byte()) end)) end
local function Decode(text) return (text:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end)) end

-- Adler-32, in two halves that stay exact in the game's numbers.
local function Checksum(text)
  local a, b = 1, 0
  for i = 1, #text do
    a = (a + text:byte(i)) % 65521
    b = (b + a) % 65521
  end
  return ("%04X%04X"):format(b, a)
end

local function Body(list)
  local parts = {}
  for _, slot in ipairs(ns.SLOT_ORDER) do
    local id = list.items[slot]
    if id then parts[#parts + 1] = table.concat({ slot, id, list.enchant[slot] or 0, list.suffixID[slot] or 0 }, ":") end
    for _, letter in ipairs({ "s", "a" }) do
      local ids = list[SECTION_LETTERS[letter]][slot]
      if ids and ids[1] then parts[#parts + 1] = letter .. slot .. ":" .. table.concat(ids, ",") end
    end
  end
  return table.concat(parts, "!")
end

-- A list as text, provided or the player's, with the changes saved under key.
function ns.ExportList(class, specName, list, key)
  local parts, tags = { FORMAT, class, Encode(specName), Encode(ns.ListName(list)) }, ""
  for _, tag in ipairs(ns.TAGS) do if list.tags and list.tags[tag.id] then tags = tags .. tag.id end end
  if type(list.icon) == "number" then parts[#parts + 1] = "i:" .. list.icon end
  if tags ~= "" then parts[#parts + 1] = "t:" .. tags end
  parts[#parts + 1] = Body(Flatten(list, key))
  local text = table.concat(parts, "!")
  return text .. "!" .. Checksum(text)
end

-- The name of each random suffix in the data's lists, such as "of Magic", by its ID.
local suffixes
local function SuffixName(id)
  if not suffixes then
    suffixes = {}
    for _, specs in pairs(ns.Classes) do for _, spec in ipairs(specs) do for _, version in ipairs(spec.versions) do
      for _, set in ipairs(version.sets) do
        for slot, suffix in pairs(set.suffixID or {}) do suffixes[suffix] = set.suffix and set.suffix[slot] end
      end
    end end end
  end
  return suffixes[id]
end

local function ID(text)
  local n = text and text:match("^%d+$") and #text <= 9 and tonumber(text)
  return n and n > 0 and n or nil
end

-- Reads a list from text, without saving it. It's from another player, so nothing in it is trusted. Returns { class, spec, name, list },
-- or nil and what's wrong, for the player.
function ns.ReadList(text)
  text = (text or ""):gsub("%s", "")
  local version = text:match("^TZT(%d+)!")
  if not version then return nil, "That isn't a list from Tomzopo Tools." end
  if "TZT" .. version ~= FORMAT then return nil, "That list is from another version of Tomzopo Tools. Update the addon to import it." end
  local body, sum = text:match("^(.*)!(%x+)$")
  if not body or sum ~= Checksum(body) then return nil, "Part of the list is missing or changed. Copy all of it and try again." end
  local class, specName, name, rest = body:match("^TZT%d+!(%u+)!([^!]+)!([^!]+)!(.*)$")
  specName = specName and Decode(specName)
  local spec
  for _, s in ipairs(class and ns.Classes[class] or {}) do if s.name == specName then spec = s end end
  if not spec then return nil, "That list is for a spec this version of Tomzopo Tools doesn't have." end

  local list = { items = {}, enchant = {}, suffix = {}, suffixID = {}, situational = {}, alts = {} }
  list.icon = ID(rest:match("^i:(%d+)") or rest:match("!i:(%d+)"))
  local tags = rest:match("^t:(%u+)") or rest:match("!t:(%u+)") or ""
  for _, tag in ipairs(ns.TAGS) do
    if tags:find(tag.id, 1, true) then
      list.tags = list.tags or {}
      list.tags[tag.id] = true
    end
  end
  for part in rest:gmatch("[^!]+") do
    local letter, slot, values = part:match("^([sa]?)(%d+):(.+)$")
    slot = tonumber(slot)
    if slot and ns.SLOT_INFO[slot] and not ns.COSMETIC[slot] then
      if letter == "" then
        local id, enchant, suffix = values:match("^(%d+):(%d+):(%d+)$")
        list.items[slot] = ID(id)
        if list.items[slot] then
          enchant, suffix = ID(enchant), ID(suffix)
          if enchant and ns.Enchants[slot] and ns.Enchants[slot][enchant] then list.enchant[slot] = enchant end
          if suffix and SuffixName(suffix) then list.suffixID[slot], list.suffix[slot] = suffix, SuffixName(suffix) end
        end
      else
        local ids, seen = {}, {}
        for value in values:gmatch("[^,]+") do
          local id = ID(value)
          if id and not seen[id] and #ids < SLOT_MAX then ids[#ids + 1], seen[id] = id, true end
        end
        list[SECTION_LETTERS[letter]][slot] = ids[1] and ids or nil
      end
    end
  end
  return { class = class, spec = specName, name = ns.CleanName(Decode(name)) or "Imported list", list = list }
end

-- Saves what ns.ReadList gave as one of the player's lists.
function ns.ImportList(read) return Save(read.class, read.spec, read.name, read.list) end

---------------------------------------------------------------- changes to the provided lists
-- Moves the changes players made to the provided lists, from when those could be edited, to lists of their own: "My Tier 1", with the version where
-- the spec has several. Changes that leave a list as it was are dropped, and those to lists that no longer exist stay where they are.
-- Returns how many lists it made.
function ns.MoveChanges()
  local db, made = TomzopoToolsGearDB, 0
  for class, specs in pairs(ns.Classes) do
    for _, spec in ipairs(specs) do
      for _, version in ipairs(spec.versions) do
        local function Move(set)
          local key, changed = ns.SetKey(class, spec, version, set), false
          for _, store in ipairs(STORES) do changed = changed or db[store][key] ~= nil end
          if not changed then return end
          if Body(Flatten(set, key)) ~= Body(Flatten(set)) then
            ns.NewList(class, spec.name, "My " .. (#spec.versions > 1 and version.name .. " " or "") .. ns.ListName(set), set, key)
            made = made + 1
          end
          for _, store in ipairs(STORES) do db[store][key] = nil end
        end
        for _, set in ipairs(version.sets) do
          Move(set)
          if set.tier then Move(set.tier) end
        end
      end
    end
  end
  return made
end
