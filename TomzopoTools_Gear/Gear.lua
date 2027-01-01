-- Sets, custom items and collected tracking. No UI in here.
local _, ns = ...
local core = TomzopoTools

ns.COSMETIC = { [4] = true, [19] = true } -- shirt and tabard: shared by all sets, never counted
ns.PAIRED = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 } -- rings and trinkets go in either slot, so the two share their alternatives
ns.SLOT_ORDER = { 1, 2, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
ns.SLOT_INFO = {
  [1] = { "HeadSlot", "Head" }, [2] = { "NeckSlot", "Neck" }, [3] = { "ShoulderSlot", "Shoulders" },
  [4] = { "ShirtSlot", "Shirt" }, [19] = { "TabardSlot", "Tabard" },
  [5] = { "ChestSlot", "Chest" }, [6] = { "WaistSlot", "Waist" }, [7] = { "LegsSlot", "Legs" },
  [8] = { "FeetSlot", "Feet" }, [9] = { "WristSlot", "Wrists" }, [10] = { "HandsSlot", "Hands" },
  [11] = { "Finger0Slot", "Ring 1" }, [12] = { "Finger1Slot", "Ring 2" },
  [13] = { "Trinket0Slot", "Trinket 1" }, [14] = { "Trinket1Slot", "Trinket 2" },
  [15] = { "BackSlot", "Back" }, [16] = { "MainHandSlot", "Main Hand" },
  [17] = { "SecondaryHandSlot", "Off Hand" }, [18] = { "RangedSlot", "Ranged / Relic" },
}

local EQUIP_SLOTS = {
  INVTYPE_BODY = { 4 }, INVTYPE_TABARD = { 19 },
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
  INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
  INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
  INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16, 17 }, INVTYPE_WEAPONMAINHAND = { 16 },
  INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
  INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}

-- What a list's changes are saved under. The player's own lists have an id, so they can be renamed, and are the same in every version.
function ns.SetKey(class, spec, version, set)
  if set.id then return class .. "/" .. spec.name .. "/#" .. set.id end
  return table.concat({ class, spec.name, version.name, set.name }, "/")
end

-- Whether the player can change a list: the provided ones are only for copying.
function ns.CanChange(set) return set.id ~= nil end

-- What a list is called on screen. The names in the data stay as they are, since saved changes use them.
function ns.ListName(list)
  if list.id then return list.name end -- the player's own words
  return (list.name:gsub("^PreBiS", "Pre-Raid"):gsub("^BiS", "Tier 1"))
end

-- The same item under each side's name, such as PvP gear. Lists and saved changes can have either; the player sees their own.
local FACTION_TWINS = { Horde = {}, Alliance = ns.FactionTwins }
for horde, alliance in pairs(ns.FactionTwins) do FACTION_TWINS.Horde[alliance] = horde end
local function ForFaction(id)
  local twins = FACTION_TWINS[core.Faction() or ""]
  return twins and twins[id] or id
end

-- A list named "PreBiS (Darkspear)" is a variant of "PreBiS", picked in a dropdown of its own.
function ns.RepList(version, base)
  if base.id then return end -- the player's own can have any name
  for _, set in ipairs(version.sets) do if set.name == base.name .. " (Darkspear)" then return set end end
end

-- The lists of a version without their variants.
function ns.BaseLists(version)
  local lists = {}
  for _, set in ipairs(version.sets) do
    if not set.name:find(" (", 1, true) then lists[#lists + 1] = set end
  end
  return lists
end

-- A slot's BiS is the one item in use, and only that. Under it are these two sections, in order, with where what the player
-- adds to each is saved. Shirts and tabards only have the last.
ns.SECTIONS = {
  { id = "situational", store = "situational", list = "situational" }, { id = "alternatives", store = "added", list = "alts" },
}

-- The items the player has added to a section of a slot, in their order, as saved: maybe the other side's. They stay on offer
-- whichever is in use.
local function AddedItems(key, slot, store)
  local bySlot
  if not ns.COSMETIC[slot] then bySlot = TomzopoToolsGearDB[store][key]
  elseif store == "added" then bySlot = TomzopoToolsGearCharDB.added end
  return bySlot and bySlot[slot] or {}
end

local function SaveAdded(key, slot, ids, store)
  ids = ids[1] and ids or nil
  if ns.COSMETIC[slot] then
    if store == "added" then TomzopoToolsGearCharDB.added[slot] = ids end
    return
  end
  local bySlot = TomzopoToolsGearDB[store][key] or {}
  bySlot[slot] = ids
  TomzopoToolsGearDB[store][key] = next(bySlot) and bySlot or nil
end

-- The section the player added an item to, for a slot or the other of two rings or trinkets. nil if they didn't.
function ns.AddedTo(key, slot, id)
  for _, section in ipairs(ns.SECTIONS) do
    for _, s in ipairs({ slot, ns.PAIRED[slot] }) do
      for _, other in ipairs(AddedItems(key, s, section.store)) do if ForFaction(other) == ForFaction(id) then return section.id end end
    end
  end
end

function ns.RemoveItem(key, slot, id)
  for _, section in ipairs(ns.SECTIONS) do
    for _, s in ipairs({ slot, ns.PAIRED[slot] }) do
      local ids = {}
      for _, other in ipairs(AddedItems(key, s, section.store)) do
        if ForFaction(other) ~= ForFaction(id) then ids[#ids + 1] = other end
      end
      SaveAdded(key, s, ids, section.store)
    end
  end
end

-- Puts an item in a section, in front of another that was added there, or last. Two rings or trinkets share one order, so what was
-- added to either slot is saved under this one from then on.
function ns.MoveItem(key, slot, id, to, before)
  ns.RemoveItem(key, slot, id)
  local store
  for _, section in ipairs(ns.SECTIONS) do if section.id == to then store = section.store end end
  local ids, placed = {}, false
  for _, s in ipairs({ slot, ns.PAIRED[slot] }) do
    for _, other in ipairs(AddedItems(key, s, store)) do
      if before and ForFaction(other) == ForFaction(before) then ids[#ids + 1], placed = id, true end
      ids[#ids + 1] = other
    end
  end
  if not placed then ids[#ids + 1] = id end
  if ns.PAIRED[slot] then SaveAdded(key, ns.PAIRED[slot], {}, store) end
  SaveAdded(key, slot, ids, store)
end

-- Before the player first changes a slot's sections, the list's own items become theirs, in the same places, so they can be moved
-- and removed like the rest. From then on the slot shows only what's saved (TomzopoToolsGearDB.owned). The two rings or trinkets
-- go together, as they share their sections.
local function Owned(key, slot)
  local bySlot = key and TomzopoToolsGearDB.owned[key]
  return bySlot and bySlot[slot] or false
end

-- The list's BiS item for a slot is an alternative once another is in use.
local function OwnItems(set, section, slot, key)
  local own = set[section.list] and set[section.list][slot] or {}
  local first = set.items[slot]
  if section.id == "alternatives" and first and ForFaction(first) ~= ns.GetSlotItem(key, set, slot) then
    local ids = { first }
    for _, id in ipairs(own) do ids[#ids + 1] = id end
    return ids
  end
  return own
end

function ns.TakeOver(key, set, slot)
  if ns.COSMETIC[slot] or Owned(key, slot) then return end
  local slots, seen = { slot, ns.PAIRED[slot] }, {}
  for _, s in ipairs(slots) do -- what the player added keeps its place, and the list's own go first
    seen[ns.GetSlotItem(key, set, s) or 0] = true -- the BiS, which isn't in a section
    for _, section in ipairs(ns.SECTIONS) do
      for _, id in ipairs(AddedItems(key, s, section.store)) do seen[ForFaction(id)] = true end
    end
  end
  for _, section in ipairs(ns.SECTIONS) do
    for _, s in ipairs(slots) do
      local own, ids = OwnItems(set, section, s, key), {}
      for _, id in ipairs(own) do
        if not seen[ForFaction(id)] then seen[ForFaction(id)], ids[#ids + 1] = true, id end
      end
      for _, id in ipairs(AddedItems(key, s, section.store)) do ids[#ids + 1] = id end
      SaveAdded(key, s, ids, section.store)
    end
  end
  local bySlot = TomzopoToolsGearDB.owned[key] or {}
  for _, s in ipairs(slots) do bySlot[s] = true end
  TomzopoToolsGearDB.owned[key] = bySlot
end

-- Makes an item the slot's BiS, the one in use. The one it replaces takes its place in its section, or the alternatives' end.
function ns.Promote(key, set, slot, id)
  local current = ns.GetSlotItem(key, set, slot)
  if current == ForFaction(id) then return end
  ns.TakeOver(key, set, slot)
  local section, before = ns.AddedTo(key, slot, id) or "alternatives", nil
  for _, s in ipairs(ns.SECTIONS) do
    if s.id == section then
      local ids = {}
      for _, x in ipairs({ slot, ns.PAIRED[slot] }) do for _, other in ipairs(AddedItems(key, x, s.store)) do ids[#ids + 1] = other end end
      for i, other in ipairs(ids) do if ForFaction(other) == ForFaction(id) then before = ids[i + 1] end end
    end
  end
  ns.RemoveItem(key, slot, id)
  if current then ns.MoveItem(key, slot, current, section, before) end
  ns.SetSlotItem(key, set, slot, id)
end

-- Adds an item to a section, or moves it there. Without one (nil) it goes to the alternatives, unless it's already somewhere.
function ns.AddItem(key, slot, id, section)
  local now = ns.AddedTo(key, slot, id)
  if now and (not section or now == section) then return end
  ns.MoveItem(key, slot, id, section or "alternatives")
end

-- Other items for a slot, without the one in use: section by section, the list's own and then what the player added. Also
-- mine[id] = true for those added, sections[id] = the section, and all of them in order; these three have the one in use too, first,
-- as "bis". A ring or trinket slot has the other one's as well, but not what's in use there, unless the list has the same item in both.
function ns.GetAlternatives(set, slot, current, key)
  local list, mine, sections, all = {}, {}, {}, {}
  local slots, other, there = { slot }, ns.PAIRED[slot], nil
  if other then
    slots[2] = other
    if set.items[slot] ~= set.items[other] then there = ns.GetSlotItem(key, set, other) end
  end
  local function add(id, section, added)
    id = ForFaction(id)
    if sections[id] or id == there and id ~= current then return end
    sections[id], mine[id], all[#all + 1] = section, added, id
    if id ~= current then list[#list + 1] = id end
  end
  if current then add(current, "bis") end
  for _, section in ipairs(ns.SECTIONS) do
    if not Owned(key, slot) then
      for _, s in ipairs(slots) do for _, id in ipairs(OwnItems(set, section, s, key)) do add(id, section.id) end end
    end
    for _, s in ipairs(slots) do for _, id in ipairs(key and AddedItems(key, s, section.store) or {}) do add(id, section.id, true) end end
  end
  return list, mine, sections, all
end

-- Every shirt or tabard for the picker: collected ones first, then by name. Also returns mine, as GetAlternatives does.
local cosmeticIDs = {}
function ns.GetCosmeticOptions(slot, current)
  local ids = cosmeticIDs[slot]
  if not ids then
    ids = {}
    for id in pairs(ns.CosmeticNames) do if ns.FitsSlot(id, slot) then ids[#ids + 1] = id end end
    cosmeticIDs[slot] = ids
  end
  local list, seen, rank = {}, { [current or 0] = true }, {}
  local function add(id)
    if id and not seen[id] then
      seen[id] = true
      list[#list + 1] = id
      rank[id] = (ns.GetStatus(id) and "0" or "1") .. (ns.ItemText(id))
    end
  end
  for _, id in ipairs(ids) do add(id) end
  add(GetInventoryItemID("player", slot))
  if C_Container then -- ones the data doesn't know, from the bags
    for bag = 0, 5 do
      for i = 1, C_Container.GetContainerNumSlots(bag) or 0 do
        local id = C_Container.GetContainerItemID(bag, i)
        if id and ns.FitsSlot(id, slot) then add(id) end
      end
    end
  end
  local mine = {}
  for _, id in ipairs(AddedItems(nil, slot, "added")) do
    if not seen[id] then mine[id] = true; add(id) end
  end
  table.sort(list, function(a, b) return rank[a] < rank[b] end)
  return list, mine
end

-- The listed item for a slot, unless the player has replaced or cleared it.
function ns.GetSlotItem(key, set, slot)
  if ns.COSMETIC[slot] then
    local id = TomzopoToolsGearCharDB.cosmetic[slot]
    if id == 0 then return nil, true end
    if id then return id, true end
    return GetInventoryItemID("player", slot), false -- whatever is worn now
  end
  local custom = TomzopoToolsGearDB.custom[key]
  local id = custom and custom[slot]
  if id == 0 then return nil, true end
  if id then return ForFaction(id), true end
  return ForFaction(set.items[slot]), false
end

---------------------------------------------------------------- presets
-- A list can have presets: combinations of its own items, such as what to wear for a boss. They aren't lists and add no items.
--   list.presets = { { name = "Umbrinoth", items = { [slot] = itemID, or 0 for an empty slot } }, ... }
-- A slot that isn't in one keeps its BiS, and so does one whose item the list doesn't have any more. The one picked is saved for the
-- character by its name, under the list's ns.SetKey, so the player's own lists can have them too.
function ns.Preset(key, set)
  local name = TomzopoToolsGearCharDB.presets[key]
  for _, preset in ipairs(set.presets or {}) do if preset.name == name then return preset end end
end
function ns.PickPreset(key, preset) TomzopoToolsGearCharDB.presets[key] = preset and preset.name or nil end -- nil for the BiS

-- An example to try presets with, until there are ready-made ones. Cut from every release, as in the core's Core.lua.
--@do-not-package@
do
  local list = core.Named(core.Named(ns.Classes.ROGUE, "Subtlety").versions, "Hemorrhage").sets[1]
  list.situational = { [9] = { 278948 }, [12] = { 278433 }, [13] = { 18465 }, [16] = { 278555 }, [18] = { 278666 } }
  list.presets = { { name = "Valdrus", items = { [9] = 278948, [12] = 278433, [13] = 18465, [16] = 278555, [18] = 278666 } } }
end
--@end-do-not-package@

-- A slot's item with a preset (or nil), as ns.GetSlotItem returns it. The item has to be in one of the slot's sections, or be the BiS of
-- the other of two rings or trinkets.
function ns.PresetItem(key, set, slot, preset)
  local bis, custom = ns.GetSlotItem(key, set, slot)
  local id = preset and not ns.COSMETIC[slot] and ForFaction(preset.items[slot])
  if not id or id == bis then return bis, custom end
  if id == 0 then return nil, true end
  local _, _, sections = ns.GetAlternatives(set, slot, bis, key)
  local other = ns.PAIRED[slot]
  if sections[id] or other and id == ns.GetSlotItem(key, set, other) then return id, id ~= ForFaction(set.items[slot]) end
  return bis, custom
end

-- What ns.GetAlternatives gives, for a slot's page with a preset (or nil): "bis" is then the item the preset has in use. As when the player
-- swaps two, the BiS takes its place in its section, or the alternatives' end if it was in none. Nothing is saved.
function ns.GetOptions(key, set, slot, preset)
  local bis, custom = ns.GetSlotItem(key, set, slot)
  local list, mine, sections, all = ns.GetAlternatives(set, slot, bis, key)
  if not preset or ns.COSMETIC[slot] then return list, mine, sections, all end
  local pool, inUse, added = {}, {}, {}
  for _, id in ipairs(all) do if id ~= bis then pool[#pool + 1] = { id, sections[id] } end end
  local slots = { slot, ns.PAIRED[slot] }
  for _, s in ipairs(slots) do inUse[ns.PresetItem(key, set, s, preset) or 0] = true end
  for _, s in ipairs(slots) do
    local was, now = ns.GetSlotItem(key, set, s), ns.PresetItem(key, set, s, preset)
    if was and was ~= now and not inUse[was] then
      local place
      for _, item in ipairs(pool) do if item[1] == now then place = item end end
      if place then place[1] = was else pool[#pool + 1] = { was, "alternatives" } end
      added[was] = s == slot and custom or nil
    end
  end
  local now = ns.PresetItem(key, set, slot, preset)
  list, sections, all = {}, {}, {}
  if now then sections[now], all[1] = "bis", now end
  for _, item in ipairs(pool) do
    local id = item[1]
    if not inUse[id] and not sections[id] then
      sections[id], all[#all + 1], list[#list + 1] = item[2], id, id
      mine[id] = mine[id] or added[id]
    end
  end
  return list, mine, sections, all
end

function ns.SetSlotItem(key, set, slot, id)
  if ns.COSMETIC[slot] then TomzopoToolsGearCharDB.cosmetic[slot] = id; return end
  local custom = TomzopoToolsGearDB.custom[key] or {}
  local other = ns.PAIRED[slot]
  if not id and other and custom[other] and ForFaction(custom[other]) == ForFaction(set.items[slot]) then
    custom[other] = nil -- it had moved to the other slot: restoring it here would leave it in both
  end
  if id and ForFaction(id) == ForFaction(set.items[slot]) then id = nil end
  if id == 0 and not set.items[slot] then id = nil end
  custom[slot] = id
  TomzopoToolsGearDB.custom[key] = next(custom) and custom or nil
end

function ns.FitsSlot(id, slot)
  local _, _, _, equipLoc = C_Item.GetItemInfoInstant(id)
  for _, s in ipairs(EQUIP_SLOTS[equipLoc] or {}) do
    if s == slot then return true end
  end
  return false
end

-- The item IDs in what the player typed or pasted: numbers, item links and web addresses with item=, in any mix. Each once, in order.
function ns.ItemIDs(text)
  text = (text or ""):gsub("|Hitem:(%d+).-|h.-|h", " %1 "):gsub("|c%x%x%x%x%x%x%x%x", " "):gsub("|cn[^:]*:", " ")
  text = text:gsub("%S*item[:=](%d+)[^%s,;]*", " %1 ")
  local ids, seen = {}, {}
  for number in text:gmatch("%d+") do
    local id = core.ReadID(number)
    if id and not seen[id] then ids[#ids + 1], seen[id] = id, true end
  end
  return ids
end

-- Where a new weapon goes by itself: the main hand, or for a one-handed one either, unless the class or what's in the hands is in the way.
local DUAL_WIELD = { HUNTER = true, ROGUE = true, WARRIOR = true }
local function Hands(key, set, equipLoc)
  if equipLoc == "INVTYPE_2HWEAPON" then return { 16 } end
  if equipLoc ~= "INVTYPE_WEAPON" then return EQUIP_SLOTS[equipLoc] end
  local main, off = ns.GetSlotItem(key, set, 16), ns.GetSlotItem(key, set, 17)
  local mainLoc, offLoc = main and select(4, C_Item.GetItemInfoInstant(main)), off and select(4, C_Item.GetItemInfoInstant(off))
  if not DUAL_WIELD[key:match("^%u+") or ""] or mainLoc == "INVTYPE_2HWEAPON" or offLoc == "INVTYPE_SHIELD" or offLoc == "INVTYPE_HOLDABLE" then return { 16 } end
  return { 16, 17 }
end

-- Adds an item to whichever slot it goes in: in use if that's empty, or else with the alternatives. The hands don't share theirs, as rings do,
-- so a one-handed weapon goes with both: equipped in one, it's an alternative in the other. Returns the slot, or nil and whether the list has it already; without that either, it's nothing that
-- can be worn.
function ns.AddAnywhere(key, set, id)
  local _, _, _, equipLoc = C_Item.GetItemInfoInstant(id)
  local slots = EQUIP_SLOTS[equipLoc]
  if not slots then return end
  local slot = slots[1]
  if ns.COSMETIC[slot] then
    ns.AddItem(key, slot, id)
    ns.SetSlotItem(key, set, slot, id)
    return slot
  end
  local weapon = slot == 16 or slot == 17
  if weapon then slots = Hands(key, set, equipLoc) end
  local empty, known, without = nil, false, {}
  for _, s in ipairs(slots) do
    local current = ns.GetSlotItem(key, set, s)
    local _, _, sections = ns.GetAlternatives(set, s, current, key)
    if sections[ForFaction(id)] then known = true else without[#without + 1] = s end
    local main = s == 17 and ns.GetSlotItem(key, set, 16) -- nothing goes in the off hand beside a two-handed weapon
    if not current and not empty and not (main and select(4, C_Item.GetItemInfoInstant(main)) == "INVTYPE_2HWEAPON") then empty = s end
  end
  if known and not weapon or not without[1] then return nil, true end
  if known then empty = nil end
  if not weapon then without = { empty or slots[1] } end
  for _, s in ipairs(without) do
    if s == empty then ns.Promote(key, set, s, id)
    else
      ns.TakeOver(key, set, s)
      ns.AddItem(key, s, id, "alternatives")
    end
  end
  return empty or without[1]
end

-- Bags, bank and equipped. Bank contents are the game's own cached count.
local function CountNow(id)
  local n = C_Item.GetItemCount(id, true, false, true, true) or 0
  if n == 0 and C_Item.IsEquippedItem and C_Item.IsEquippedItem(id) then n = 1 end
  return n
end

-- "owned" (have it now), "seen" (had it before) or nil.
-- need is 2 for the second copy of an item a set uses twice.
function ns.GetStatus(id, need)
  need = need or 1
  local char = TomzopoToolsGearCharDB
  local now = CountNow(id)
  if now > (char.seen[id] or 0) then char.seen[id] = now end
  if now >= need then return "owned" end
  if (char.seen[id] or 0) >= need then return "seen" end
end

-- Remembers the enchants on what the character has: enchanted[itemID][enchantID] = copies. An
-- item's record is replaced when every copy is in sight, so changing an enchant drops the old
-- one. The bank only shows while it is open; until then its items keep what was seen.
local function ScanEnchants()
  local copies, found, stored = {}, {}, TomzopoToolsGearCharDB.enchanted
  local function See(link)
    local id, enchant = (link or ""):match("item:(%d+):(%d*)")
    id, enchant = tonumber(id), tonumber(enchant) or 0
    if not id then return end
    copies[id] = (copies[id] or 0) + 1
    if enchant > 0 then
      found[id] = found[id] or {}
      found[id][enchant] = (found[id][enchant] or 0) + 1
    end
  end
  for slot = 1, 18 do See(GetInventoryItemLink("player", slot)) end
  if C_Container and C_Container.GetContainerItemLink then
    for _, bag in pairs(Enum and Enum.BagIndex or { 0, 1, 2, 3, 4 }) do
      for i = 1, C_Container.GetContainerNumSlots(bag) or 0 do See(C_Container.GetContainerItemLink(bag, i)) end
    end
  end
  for id, n in pairs(copies) do
    if n >= CountNow(id) then stored[id] = found[id]
    elseif found[id] then
      stored[id] = stored[id] or {}
      for enchant, k in pairs(found[id]) do stored[id][enchant] = math.max(k, stored[id][enchant] or 0) end
    end
  end
end

local function EquipLoc(id) return (select(4, C_Item.GetItemInfoInstant(id))) end

-- Whether an item shows on the character. By item, since the ranged slot has both bows and relics.
local NO_LOOK = { INVTYPE_NECK = true, INVTYPE_FINGER = true, INVTYPE_TRINKET = true, INVTYPE_RELIC = true }
function ns.HasLook(id) return not NO_LOOK[EquipLoc(id)] end

-- The list's enchant for a slot. A swapped item keeps it if it's the same kind of item, so a
-- two-handed enchant doesn't end up on a dagger.
local function ListEnchant(set, slot, id, custom)
  local enchant = set.enchant and set.enchant[slot]
  if not (ns.Enchants[slot] and ns.Enchants[slot][enchant or 0]) then return nil end -- a player's list can have one the data has since dropped
  if custom and enchant and EquipLoc(id) ~= EquipLoc(set.items[slot]) then return nil end
  return enchant
end

-- Whether an enchant can go on an item in a slot.
local WAND = 19
local function EnchantFits(slot, enchant, id)
  local info = ns.Enchants[slot] and ns.Enchants[slot][enchant]
  if not info then return false end
  local loc = EquipLoc(id)
  if slot == 16 then return info.on == nil or loc == "INVTYPE_2HWEAPON" end
  if slot == 17 then return info.on == (loc == "INVTYPE_SHIELD" and "Shield" or loc == "INVTYPE_HOLDABLE" and "Off-hand" or nil) end
  if slot == 18 then -- scopes
    return loc ~= "INVTYPE_RELIC" and loc ~= "INVTYPE_THROWN" and select(7, C_Item.GetItemInfoInstant(id)) ~= WAND
  end
  return true
end

-- The enchant in use: the player's pick, if it goes on the item, or the list's. Nil if there's none, or the player took it off.
function ns.SlotEnchant(key, set, slot, id, custom)
  local pick = (TomzopoToolsGearDB.enchants[key] or {})[slot]
  if pick == 0 then return nil end
  if pick and EnchantFits(slot, pick, id) then return pick end
  return ListEnchant(set, slot, id, custom)
end

function ns.SetSlotEnchant(key, set, slot, enchant) -- 0 for none, nil restores the list's
  local id, custom = ns.GetSlotItem(key, set, slot)
  if enchant == (id and ListEnchant(set, slot, id, custom) or 0) then enchant = nil end
  local picks = TomzopoToolsGearDB.enchants[key] or {}
  picks[slot] = enchant
  TomzopoToolsGearDB.enchants[key] = next(picks) and picks or nil
end

-- Every enchant that goes on a slot's entry, in two lists: the ones the spec's lists use there, and the rest. Each has the same
-- stats together, the biggest first.
function ns.AllEnchants(class, spec, e)
  local used, sort = {}, {}
  for _, version in ipairs(spec.versions) do
    for _, set in ipairs(version.sets) do
      for _, list in ipairs({ set, set.tier }) do
        local enchant = list.enchant and list.enchant[e.slot]
        if enchant then used[enchant] = true end
      end
    end
  end
  local common, rest = {}, {}
  for enchant, info in pairs(ns.Enchants[e.slot] or {}) do
    if e.id and (info.class == nil or info.class == class) and EnchantFits(e.slot, enchant, e.id) then
      local list = used[enchant] and common or rest
      list[#list + 1] = enchant
      sort[enchant] = { (info[1]:gsub("%d+", "")), tonumber(info[1]:match("%d+")) or 0 }
    end
  end
  local function Before(a, b)
    local x, y = sort[a], sort[b]
    if x[1] ~= y[1] then return x[1] < y[1] end
    if x[2] ~= y[2] then return x[2] > y[2] end
    return a < b
  end
  table.sort(common, Before)
  table.sort(rest, Before)
  return common, rest
end

function ns.HasEnchant(id, enchant) return (TomzopoToolsGearCharDB.enchanted[id] or {})[enchant] ~= nil end

-- Everything the UI needs to draw a set, in slot order.
-- How many of a section's items are collected, and how many it has. sections and all are from GetAlternatives.
function ns.SectionCount(sections, all, section)
  local have, total = 0, 0
  for _, id in ipairs(all) do
    if sections[id] == section then
      total = total + 1
      if ns.GetStatus(id) then have = have + 1 end
    end
  end
  return have, total
end

-- For the progress: how many of all the slots' situational items are collected, and of the alternatives, as
-- { situational = { have, total }, alternatives = { have, total } }, leaving out what's in use (inUse[id]): those are the BiS.
-- Two rings or trinkets share theirs, so they're counted once.
function ns.SectionTotals(key, set, inUse)
  local totals = { situational = { 0, 0 }, alternatives = { 0, 0 } }
  for _, slot in ipairs(ns.SLOT_ORDER) do
    local other = ns.PAIRED[slot]
    if not ns.COSMETIC[slot] and not (other and other < slot) then
      local _, _, sections, all = ns.GetAlternatives(set, slot, ns.GetSlotItem(key, set, slot), key)
      for _, id in ipairs(all) do
        local count = totals[sections[id]]
        if count and not inUse[id] then
          count[2] = count[2] + 1
          if ns.GetStatus(id) then count[1] = count[1] + 1 end
        end
      end
    end
  end
  return totals
end

function ns.BuildEntries(key, set, preset)
  local entries, copies, enchants, have, total = {}, {}, {}, 0, 0
  for _, slot in ipairs(ns.SLOT_ORDER) do
    local cosmetic = ns.COSMETIC[slot]
    if not cosmetic or TomzopoToolsGearCharDB.showCosmetic then
    local id, custom = ns.PresetItem(key, set, slot, preset)
    local e = { slot = slot, id = id, custom = custom, cosmetic = cosmetic }
    if id then
      copies[id] = (copies[id] or 0) + 1
      e.status = ns.GetStatus(id, copies[id])
      e.suffix = not custom and set.suffix and set.suffix[slot] or nil
      if not cosmetic then
        local enchant = ns.SlotEnchant(key, set, slot, id, custom)
        if enchant then
          e.enchantID = enchant
          e.pickedEnchant = enchant ~= ListEnchant(set, slot, id, custom)
          e.enchant = ns.Enchants[slot][enchant] -- { effect, name, item or spell }
          local k = id .. ":" .. enchant -- a second copy of the item needs its own enchant
          enchants[k] = (enchants[k] or 0) + 1
          e.enchanted = ((TomzopoToolsGearCharDB.enchanted[id] or {})[enchant] or 0) >= enchants[k]
        end
        total = total + 1
        if e.status then have = have + 1 end
      end
    end
    entries[#entries + 1] = e
    end
  end
  return entries, have, total
end

-- The source of an item no list uses, which the data has by source.
local sources
local function OtherSource(id)
  if not sources then
    sources = {}
    for _, line in ipairs(ns.Sources) do
      for i in line[1]:gmatch("%d+") do sources[tonumber(i)] = line end
    end
  end
  local line = sources[id]
  return line and core.SideSource(line[2], line[3]) or ""
end

function ns.ItemText(id)
  local info = ns.Items[id] or {}
  local name, quality = core.ItemName(id, info[1] or ns.CosmeticNames[id], info[2])
  return name, quality, info[3] and core.SideSource(info[3], info[4]) or OtherSource(id)
end

-- There used to be cheap versions of some Pre-Raid lists, with their own saved changes. Their items are alternatives on the list
-- itself now, so what the player put on them goes there too.
local function MoveCheapLists()
  local db, cheap = TomzopoToolsGearDB, {}
  local stores = { "situational", "added", "custom", "owned", "enchants" }
  for _, store in ipairs(stores) do
    for key in pairs(db[store]) do cheap[key] = key:match("^(.+/PreBiS) %(Cheap%)$") or key:match("^(.+/PreBiS) %(Budget%)$") end
  end
  for key, base in pairs(cheap) do
    for i = 1, 3 do
      for slot, ids in pairs(db[stores[i]][key] or {}) do
        for _, id in ipairs(type(ids) == "table" and ids or { ids }) do
          if id ~= 0 and not ns.AddedTo(base, slot, id) then ns.AddItem(base, slot, id, i == 1 and "situational" or "alternatives") end
        end
      end
    end
    for _, store in ipairs(stores) do db[store][key] = nil end
  end
end

-- Bear's and Hybrid's only list was called Default before it was Pre-Raid, like Cat's.
local function MoveBearLists()
  local db = TomzopoToolsGearDB
  for _, version in ipairs({ "Bear", "Hybrid" }) do
    local old, now = "DRUID/Feral/" .. version .. "/Default", "DRUID/Feral/" .. version .. "/PreBiS"
    local stores = { TomzopoToolsGearCharDB.tooltipLists or {} }
    for _, name in ipairs({ "custom", "added", "situational", "enchants", "owned", "tooltipLists" }) do stores[#stores + 1] = db[name] end
    for _, saved in ipairs(stores) do
      if saved[old] ~= nil then
        if saved[now] == nil then saved[now] = saved[old] end
        saved[old] = nil
      end
    end
  end
  local favourite = (db.favourites or {})["DRUID/Feral"]
  if type(favourite) == "table" and favourite.list == "Default" then favourite.list = "PreBiS" end
  local folded = (TomzopoToolsDB.folded or {}).gear
  if folded then folded["DRUID/Feral/Default"] = nil end -- it's in a list with Cat's now, which has its own
end

function ns.InitDB()
  TomzopoToolsGearDB = TomzopoToolsGearDB or {}
  if TomzopoToolsGearDB.compactGear == nil then TomzopoToolsGearDB.compactGear = true end
  for _, name in ipairs({ "showEnchants", "listSources", "listEnchants" }) do if TomzopoToolsGearDB[name] == nil then TomzopoToolsGearDB[name] = true end end
  -- It was off by default, and saved as off for everybody, so it's turned on once for them too. After that it's as the player leaves it.
  if not TomzopoToolsGearDB.situationalOn then TomzopoToolsGearDB.trackSituational, TomzopoToolsGearDB.situationalOn = true, true end
  if TomzopoToolsGearDB.trackSituational == nil then TomzopoToolsGearDB.trackSituational = true end
  if TomzopoToolsGearDB.trackAlternatives == nil then TomzopoToolsGearDB.trackAlternatives = false end
  TomzopoToolsGearDB.custom = TomzopoToolsGearDB.custom or {}
  local new = not TomzopoToolsGearDB.added
  for _, name in ipairs({ "added", "situational", "enchants", "owned", "lists", "headings" }) do TomzopoToolsGearDB[name] = TomzopoToolsGearDB[name] or {} end
  -- BiS used to hold more than one: the others go first in the alternatives
  for key, bySlot in pairs(TomzopoToolsGearDB.bis or {}) do
    for slot, ids in pairs(bySlot) do
      local added = TomzopoToolsGearDB.added[key] or {}
      local now, have = {}, {}
      for _, id in ipairs(added[slot] or {}) do have[id] = true end
      for _, id in ipairs(ids) do if not have[id] then now[#now + 1], have[id] = id, true end end
      for _, id in ipairs(added[slot] or {}) do now[#now + 1] = id end
      added[slot] = now[1] and now or nil
      TomzopoToolsGearDB.added[key] = next(added) and added or nil
    end
  end
  TomzopoToolsGearDB.bis = nil
  MoveCheapLists()
  TomzopoToolsGearCharDB = TomzopoToolsGearCharDB or {}
  local char = TomzopoToolsGearCharDB
  char.cheap = nil -- which of the cheap lists' dropdown was picked
  char.manual = nil -- items marked as collected by hand, before that was removed
  for _, key in ipairs({ "seen", "cosmetic", "enchanted", "list", "listSpec", "added", "hidden", "hiddenWeapons", "presets" }) do char[key] = char[key] or {} end
  if char.showCosmetic == nil then char.showCosmetic = true end
  -- what was saved for specs that are part of another now
  ns.MoveSpecs()
  for _, name in ipairs({ "custom", "added", "situational", "enchants", "owned", "tooltipLists" }) do core.MoveSpecKeys(TomzopoToolsGearDB[name]) end
  core.MoveSpecKeys(char.tooltipLists)
  MoveBearLists()
  core.MoveSpecKeys(char.presets)
  core.EachOldSpec(function(old, now)
    for place, spec in pairs(char.listSpec) do if spec == old then char.listSpec[place] = now end end
  end)
  if new then -- items added before this was saved are only known from being in use
    for key, custom in pairs(TomzopoToolsGearDB.custom) do
      for slot, id in pairs(custom) do if id ~= 0 then ns.AddItem(key, slot, id) end end
    end
  end
end

-- Records every listed item the character has, and enchants, even while the window is closed.
function ns.ScanAll()
  ScanEnchants()
  for id in pairs(ns.Items) do ns.GetStatus(id) end
  for _, custom in pairs(TomzopoToolsGearDB.custom) do
    for _, id in pairs(custom) do
      if id ~= 0 then ns.GetStatus(ForFaction(id)) end
    end
  end
  for _, section in ipairs(ns.SECTIONS) do
    for _, bySlot in pairs(TomzopoToolsGearDB[section.store]) do
      for _, ids in pairs(bySlot) do
        for _, id in ipairs(ids) do ns.GetStatus(ForFaction(id)) end
      end
    end
  end
  for _, lists in pairs(TomzopoToolsGearDB.lists) do -- the player's own: see Lists.lua
    for _, list in ipairs(lists) do
      for _, id in pairs(list.items) do ns.GetStatus(ForFaction(id)) end
      for _, section in ipairs(ns.SECTIONS) do
        for _, ids in pairs(list[section.list]) do for _, id in ipairs(ids) do ns.GetStatus(ForFaction(id)) end end
      end
    end
  end
end
