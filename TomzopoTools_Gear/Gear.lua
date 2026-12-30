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
  [15] = { "BackSlot", "Back" }, [16] = { "MainHandSlot", "Main hand" },
  [17] = { "SecondaryHandSlot", "Off hand" }, [18] = { "RangedSlot", "Ranged / relic" },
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

function ns.SetKey(class, spec, version, set) return table.concat({ class, spec.name, version.name, set.name }, "/") end

-- What a list is called on screen. The names in the data stay as they are, since saved changes use them.
function ns.ListName(list)
  return (list.name:gsub("^PreBiS", "Pre-Raid"):gsub("^BiS", "Tier 1"))
end

-- The same item under each side's name, such as PvP gear. Lists and saved changes can have either; the player sees their own.
local FACTION_TWINS = { Horde = {}, Alliance = ns.FactionTwins }
for horde, alliance in pairs(ns.FactionTwins) do FACTION_TWINS.Horde[alliance] = horde end
local function ForFaction(id)
  local twins = FACTION_TWINS[core.Faction() or ""]
  return twins and twins[id] or id
end

-- Lists named "PreBiS (Cheap)" and so on are variants of "PreBiS", each picked in a dropdown of its own.
local CHEAP, REP = { "Cheap", "Budget" }, { "Darkspear" }
local function Variant(version, base, names)
  for _, name in ipairs(names) do
    for _, set in ipairs(version.sets) do
      if set.name == base.name .. " (" .. name .. ")" then return set, name end
    end
  end
end
function ns.CheapList(version, base) return Variant(version, base, CHEAP) end
function ns.RepList(version, base) return Variant(version, base, REP) end

-- The lists of a version without their variants.
function ns.BaseLists(version)
  local lists = {}
  for _, set in ipairs(version.sets) do
    if not set.name:find(" (", 1, true) then lists[#lists + 1] = set end
  end
  return lists
end

-- The items the player has added to a slot, in the order they were added, as saved: maybe the other side's. They stay on offer whichever is in use.
local function AddedItems(key, slot)
  local bySlot
  if ns.COSMETIC[slot] then bySlot = TomzopoToolsGearCharDB.added else bySlot = TomzopoToolsGearDB.added[key] end
  return bySlot and bySlot[slot] or {}
end

local function SaveAdded(key, slot, ids)
  ids = ids[1] and ids or nil
  if ns.COSMETIC[slot] then TomzopoToolsGearCharDB.added[slot] = ids; return end
  local bySlot = TomzopoToolsGearDB.added[key] or {}
  bySlot[slot] = ids
  TomzopoToolsGearDB.added[key] = next(bySlot) and bySlot or nil
end

function ns.AddItem(key, slot, id)
  local ids = AddedItems(key, slot)
  for _, other in ipairs(ids) do if ForFaction(other) == ForFaction(id) then return end end
  ids[#ids + 1] = id
  SaveAdded(key, slot, ids)
end

local function RemoveFrom(key, slot, id)
  local ids = {}
  for _, other in ipairs(AddedItems(key, slot)) do
    if ForFaction(other) ~= ForFaction(id) then ids[#ids + 1] = other end
  end
  SaveAdded(key, slot, ids)
end

function ns.RemoveItem(key, slot, id)
  RemoveFrom(key, slot, id)
  if ns.PAIRED[slot] then RemoveFrom(key, ns.PAIRED[slot], id) end
end

-- Other items for a slot, without the one in use: the list's own item and its alternatives, if it has any. Then what
-- the player added, which the second table returned has as mine[id] = true. A ring or trinket slot has the other one's
-- too, but not what's in use there, unless the list has the same item in both.
function ns.GetAlternatives(set, slot, current, key)
  local list, used = {}, { [current or 0] = true }
  local function add(id)
    id = id and ForFaction(id)
    if id and not used[id] then used[id] = true; list[#list + 1] = id end
  end
  local slots, other = { slot }, ns.PAIRED[slot]
  if other then
    slots[2] = other
    local there = ns.GetSlotItem(key, set, other)
    if there and set.items[slot] ~= set.items[other] then used[there] = true end
  end
  for _, s in ipairs(slots) do
    add(set.items[s]) -- the first choice stays on offer after swapping
    for _, id in ipairs(set.alts and set.alts[s] or {}) do add(id) end
  end
  local mine = {}
  for _, s in ipairs(slots) do
    for _, id in ipairs(key and AddedItems(key, s) or {}) do
      id = ForFaction(id)
      if not used[id] then used[id], mine[id] = true, true; list[#list + 1] = id end
    end
  end
  return list, mine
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
  for _, id in ipairs(AddedItems(nil, slot)) do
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

-- Bags, bank and equipped. Bank contents are the game's own cached count.
local function CountNow(id)
  local n = C_Item.GetItemCount(id, true, false, true, true) or 0
  if n == 0 and C_Item.IsEquippedItem and C_Item.IsEquippedItem(id) then n = 1 end
  return n
end

-- "owned" (have it now), "seen" (had it before), "manual" (marked by hand) or nil.
-- need is 2 for the second copy of an item a set uses twice.
function ns.GetStatus(id, need)
  need = need or 1
  local char = TomzopoToolsGearCharDB
  local now = CountNow(id)
  if now > (char.seen[id] or 0) then char.seen[id] = now end
  if now >= need then return "owned" end
  if char.manual[id] then return "manual" end
  if (char.seen[id] or 0) >= need then return "seen" end
end

function ns.SetManual(id, collected)
  TomzopoToolsGearCharDB.manual[id] = collected or nil
  if not collected then TomzopoToolsGearCharDB.seen[id] = nil end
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

-- A list with the player's own changes, for export: { [slotID] = { id, suffix = id, enchant = id } }.
function ns.ListGear(key, set)
  local gear = {}
  for _, slot in ipairs(ns.SLOT_ORDER) do
    local id, custom = ns.GetSlotItem(key, set, slot)
    if id and not ns.COSMETIC[slot] then
      gear[slot] = { id, suffix = not custom and set.suffixID and set.suffixID[slot] or nil, enchant = ns.SlotEnchant(key, set, slot, id, custom) }
    end
  end
  return gear
end

-- Everything the UI needs to draw a set, in slot order.
function ns.BuildEntries(key, set)
  local entries, copies, enchants, have, total = {}, {}, {}, 0, 0
  for _, slot in ipairs(ns.SLOT_ORDER) do
    local cosmetic = ns.COSMETIC[slot]
    if not cosmetic or TomzopoToolsGearCharDB.showCosmetic then
    local id, custom = ns.GetSlotItem(key, set, slot)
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

function ns.InitDB()
  TomzopoToolsGearDB = TomzopoToolsGearDB or {}
  if TomzopoToolsGearDB.compactGear == nil then TomzopoToolsGearDB.compactGear = true end
  TomzopoToolsGearDB.custom = TomzopoToolsGearDB.custom or {}
  local new = not TomzopoToolsGearDB.added
  for _, name in ipairs({ "added", "enchants" }) do TomzopoToolsGearDB[name] = TomzopoToolsGearDB[name] or {} end
  TomzopoToolsGearCharDB = TomzopoToolsGearCharDB or {}
  local char = TomzopoToolsGearCharDB
  for _, key in ipairs({ "seen", "manual", "cosmetic", "enchanted", "list", "added", "hidden", "hiddenWeapons" }) do char[key] = char[key] or {} end
  if char.showCosmetic == nil then char.showCosmetic = true end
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
  for _, bySlot in pairs(TomzopoToolsGearDB.added) do
    for _, ids in pairs(bySlot) do
      for _, id in ipairs(ids) do ns.GetStatus(ForFaction(id)) end
    end
  end
end
