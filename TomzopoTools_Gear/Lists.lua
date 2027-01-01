-- The player's own gear lists: made from nothing or from another list, and shared as text. No UI in here.
-- The core's Lists.lua has what they share with consumables. Each has the fields of a list in the data too. What the player changes in one later is
-- saved apart from it, like changes to the provided lists used to be, under its ns.SetKey: so "Restore original item" goes back to what was
-- copied or imported.
local _, ns = ...
local core = TomzopoTools

local SLOT_MAX = 40 -- items in one section of a slot
local PRESET_MAX = 30 -- presets in a shared list
local STORES = { "custom", "added", "situational", "enchants", "owned" } -- where changes to lists are saved

ns.book = core.NewBook(function() return TomzopoToolsGearDB end, function(class, specName, list)
  for _, store in ipairs(STORES) do TomzopoToolsGearDB[store][class .. "/" .. specName .. "/#" .. list.id] = nil end
  TomzopoToolsGearCharDB.presets[class .. "/" .. specName .. "/#" .. list.id] = nil
end)
for name, fn in pairs(ns.book) do ns[name] = fn end -- ns.MyLists and so on

-- What's in a list as the player sees it, with their changes saved under key, as a list of its own. Two rings or trinkets share
-- their sections, so those are kept under the first of the two slots.
local function Flatten(set, key)
  local flat = { items = {}, enchant = {}, suffix = {}, situational = {}, alts = {}, presets = set.presets and CopyTable(set.presets) }
  for _, slot in ipairs(ns.SLOT_ORDER) do
    if not ns.COSMETIC[slot] then
      local id, custom = ns.GetSlotItem(key, set, slot)
      if id then
        flat.items[slot] = id
        flat.enchant[slot] = ns.SlotEnchant(key, set, slot, id, custom)
        if not custom then flat.suffix[slot] = set.suffix and set.suffix[slot] end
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

-- Makes a list, blank or as a copy of another, provided or the player's. key: that one's ns.SetKey, for the changes in it.
function ns.NewList(class, specName, name, from, key)
  local list = Flatten(from or { items = {} }, key)
  if from then list.icon, list.tags, list.link = from.icon, from.tags and CopyTable(from.tags), from.link end
  return ns.SaveList(class, specName, name, list)
end

---------------------------------------------------------------- sharing
-- As the core's ns.PackList has it, with a part for each slot or section:
--   1:278457:2543:of%20Magic   a slot's item, its enchant or 0, and its suffix if it has one
--   s1:2,3   a1:4,5            a slot's situational items, and its alternatives
--   p:Umbrinoth:3:12640,16:0   a preset's name, and its slots with the item in each, or 0 for none. Versions without presets skip it
local FORMAT = "TZT1"
local SECTION_LETTERS = { s = "situational", a = "alts" }

local function Body(list)
  local parts = {}
  for _, slot in ipairs(ns.SLOT_ORDER) do
    local id = list.items[slot]
    if id then parts[#parts + 1] = table.concat({ slot, id, list.enchant[slot] or 0, core.Encode(list.suffix[slot] or "") }, ":") end
    for _, letter in ipairs({ "s", "a" }) do
      local ids = list[SECTION_LETTERS[letter]][slot]
      if ids and ids[1] then parts[#parts + 1] = letter .. slot .. ":" .. table.concat(ids, ",") end
    end
  end
  for _, preset in ipairs(list.presets or {}) do
    local slots = {}
    for _, slot in ipairs(ns.SLOT_ORDER) do if preset.items[slot] then slots[#slots + 1] = slot .. ":" .. preset.items[slot] end end
    parts[#parts + 1] = "p:" .. core.Encode(preset.name) .. ":" .. table.concat(slots, ",")
  end
  return table.concat(parts, "!")
end

-- A list as text, provided or the player's, with the changes saved under key. as: see the core's PackList.
function ns.ExportList(class, specName, list, key, as)
  return core.PackList(FORMAT, class, specName, list.of and ns.FullName(class, specName, list) or ns.ListName(list), list, Body(Flatten(list, key)), as)
end

-- A random suffix, such as "of Magic", or nil if the text isn't like one.
local function Suffix(text)
  text = core.Decode(text)
  return #text <= 40 and text:match("^of [%a ']+$") or nil
end

-- Adds a preset from a shared list, unless its name is missing or taken. Items the list doesn't have are never used (ns.PresetItem).
local function ReadPreset(list, name, values)
  name = core.CleanName(core.Decode(name))
  list.presets = list.presets or {}
  for _, other in ipairs(list.presets) do if other.name == name then return end end
  if not name or #list.presets >= PRESET_MAX then return end
  local preset = { name = name, items = {} }
  for slot, id in values:gmatch("(%d+):(%d+)") do
    slot = tonumber(slot)
    if ns.SLOT_INFO[slot] and not ns.COSMETIC[slot] then preset.items[slot] = id == "0" and 0 or core.ReadID(id) end
  end
  table.insert(list.presets, preset)
end

-- Reads a list from text, without saving it. Returns { class, spec, name, list }, or nil and what's wrong, for the player.
function ns.ReadList(text)
  local read, rest = core.UnpackList(FORMAT, text)
  if not read then return nil, rest end
  local list = { items = {}, enchant = {}, suffix = {}, situational = {}, alts = {}, icon = read.icon, tags = read.tags }
  for part in rest:gmatch("[^!]+") do
    local preset, items = part:match("^p:([^:]+):(.*)$")
    if preset then ReadPreset(list, preset, items) end
    local letter, slot, values = part:match("^([sa]?)(%d+):(.+)$")
    slot = tonumber(slot)
    if slot and ns.SLOT_INFO[slot] and not ns.COSMETIC[slot] then
      if letter == "" then
        local id, enchant, suffix = values:match("^(%d+):(%d+):([^:]*)$")
        list.items[slot] = core.ReadID(id)
        if list.items[slot] then
          enchant = core.ReadID(enchant)
          if enchant and ns.Enchants[slot] and ns.Enchants[slot][enchant] then list.enchant[slot] = enchant end
          list.suffix[slot] = Suffix(suffix)
        end
      else
        local ids, seen = {}, {}
        for value in values:gmatch("[^,]+") do
          local id = core.ReadID(value)
          if id and not seen[id] and #ids < SLOT_MAX then ids[#ids + 1], seen[id] = id, true end
        end
        list[SECTION_LETTERS[letter]][slot] = ids[1] and ids or nil
      end
    end
  end
  read.list = list
  return read
end

-- Saves what ns.ReadList gave as one of the player's lists.
function ns.ImportList(read) return ns.SaveList(read.class, read.spec, read.name, read.list) end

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
