-- What to eat, drink and coat weapons with, one pick per slot of a list. No UI in here; Lists.lua has the lists.
-- A slot holds consumables that replace one another. Elixirs and scrolls in different slots can still
-- share a stat, which then counts once, at the larger amount.
local _, ns = ...
local core = TomzopoTools

-- What the character has now, in the bags and in the bank. Unlike gear, one that's gone is used up.
-- The bank is the game's own count from when it was last open.
local function CountNow(id)
  local bags, all = 0, 0
  local function Add(i)
    bags = bags + (C_Item.GetItemCount(i) or 0)
    all = all + (C_Item.GetItemCount(i, true, false, true, true) or 0)
  end
  Add(id)
  for _, twin in ipairs(ns.Consumables[id].same or {}) do Add(twin) end
  return bags, math.max(0, all - bags)
end

function ns.InitDB()
  TomzopoToolsConsumablesDB = TomzopoToolsConsumablesDB or {}
  if TomzopoToolsConsumablesDB.compactConsumes == nil then TomzopoToolsConsumablesDB.compactConsumes = true end
  TomzopoToolsConsumablesCharDB = TomzopoToolsConsumablesCharDB or {}
  TomzopoToolsConsumablesCharDB.list = TomzopoToolsConsumablesCharDB.list or {}
  -- what was saved for specs that are part of another now
  ns.MoveSpecs()
  for _, saved in ipairs({ TomzopoToolsConsumablesCharDB.list, TomzopoToolsConsumablesDB.picks or {}, TomzopoToolsConsumablesCharDB.wants or {} }) do core.MoveSpecKeys(saved) end
end

function ns.ItemText(id) return core.ItemName(id, ns.Consumables[id][1]) end
function ns.ItemSource(id) return core.SideSource(ns.Consumables[id][2], ns.Consumables[id].alliance) end

-- What it does, in the game's own words, or nil until those have loaded. Food starts with how much it heals, which
-- is left out where the game is in English.
function ns.ItemEffect(id)
  local _, spell = C_Item.GetItemSpell(id)
  local text = spell and core.SpellText(spell) or ""
  if text == "" then return end
  text = text:gsub("%s*[\r\n]+%s*", " "):gsub("^Restores .-Must remain seated[^.]*%. ", ""):gsub("^If you spend .-well fed and ", "")
  return text:sub(1, 1):upper() .. text:sub(2)
end

-- A version of a spec, as saved.
function ns.ConsumeKey(class, spec, version) return table.concat({ class, spec.name, version.name }, "/") end

-- The pick for a slot of a list: { id, want }, or nil.
local function Pick(list, slot)
  local pick = (list.picks[slot] or {})[1]
  return pick and ns.Consumables[pick.id] and pick or nil
end
-- What's recommended for a slot, or nil.
function ns.RecommendedPick(version, slot)
  local pick = Pick(ns.Recommended(version), slot)
  return pick and pick.id
end

-- How many until the player says otherwise: one, but plenty of ammo for a hunter, and a stack for those who only pull with it.
ns.WANT_MAX = 9999
function ns.DefaultWant(class, slot) return slot ~= "ammo" and 1 or class == "HUNTER" and 1000 or 200 end
function ns.GetWant(class, list, slot)
  local pick = Pick(list, slot)
  return pick and pick.want or ns.DefaultWant(class, slot)
end
function ns.SetWant(class, list, slot, n) -- nothing or 0 goes back to the default
  local pick = Pick(list, slot)
  if pick then pick.want = n and n > 0 and n ~= ns.DefaultWant(class, slot) and n or nil end
end

-- Puts another in a slot, as many as of the one before, or with no id empties it.
function ns.SetPick(list, slot, id)
  local before = Pick(list, slot)
  list.picks[slot] = id and { { id = id, want = before and before.want } } or nil
end

-- Usable by the class, and for something the spec wants.
local function Suits(class, spec, id)
  local c = ns.Consumables[id]
  if c.classes and not c.classes[class] then return false end
  if c.mana and (class == "WARRIOR" or class == "ROGUE") then return false end
  if c.melee and not spec.stats["Attack Power"] then return false end
  if not c.stats then return true end
  for _, s in ipairs(c.stats) do if spec.stats[s[1]] then return true end end
  return false
end

-- Everything else for a slot, the recommended one first.
function ns.GetConsumeOptions(class, spec, version, slot, current)
  local options, first = {}, ns.RecommendedPick(version, slot)
  if first and first ~= current then options[1] = first end
  for _, id in ipairs(ns.ConsumeOptions[slot]) do
    if id ~= current and id ~= first and Suits(class, spec, id) then options[#options + 1] = id end
  end
  return options
end

-- The stats of an elixir or scroll that another pick already gives: { [stat] = that pick's ID }, and
-- whether that leaves it adding nothing. Of two that give the same, the first in the list counts.
function ns.Overlap(entries, slot, id)
  local c, at = ns.Consumables[id], nil
  if not (c.elixir and c.stats) then return nil, false end
  for i, e in ipairs(entries) do if e.slot == slot then at = i end end
  local covered, left = {}, #c.stats
  for _, s in ipairs(c.stats) do
    local most, by = s[2], nil
    for i, e in ipairs(entries) do
      local other = e.slot ~= slot and e.id and ns.Consumables[e.id]
      for _, o in ipairs(other and other.elixir and other.stats or {}) do
        if o[1] == s[1] and (o[2] > most or (o[2] == most and not by and i < at)) then most, by = o[2], e.id end
      end
    end
    if by then covered[s[1]] = by; left = left - 1 end
  end
  return next(covered) and covered or nil, left == 0
end

-- Every slot in order, filled or not, and how many of the filled ones are ready, or would be with what's
-- in the bank. status: "ready", "bank" (enough, but not all in the bags) or "short". changed: on the player's own lists, that the slot
-- doesn't have what's recommended for the version.
function ns.BuildConsumes(class, version, list)
  local entries, needed, ready, bank, total = {}, {}, 0, 0, 0
  for n, section in ipairs(ns.ConsumeSections) do
    for i = 2, #section do
      local slot = section[i][1]
      local pick, first = Pick(list, slot), ns.RecommendedPick(version, slot)
      local id = pick and pick.id
      local e = { slot = slot, label = section[i][2], section = n, id = id, changed = list.id ~= nil and first ~= nil and id ~= first }
      if id then
        e.want = ns.GetWant(class, list, slot)
        needed[id] = (needed[id] or 0) + e.want -- a stone on each hand takes both amounts
        e.needed = needed[id]
        e.bags, e.bank = CountNow(id)
        total = total + 1
        if e.bags >= e.needed then e.status, ready = "ready", ready + 1
        elseif e.bags + e.bank >= e.needed then e.status, bank = "bank", bank + 1
        else e.status = "short" end
      end
      entries[#entries + 1] = e
    end
  end
  for _, e in ipairs(entries) do
    if e.id then e.covered, e.nothing = ns.Overlap(entries, e.slot, e.id) end
  end
  return entries, ready, bank, total
end

-- What's still missing for the picks, an item once however many slots use it: what to get, by where it comes from, and
-- what to take from the bank. Both are lists of { entry = the first slot with it, id, n }.
function ns.ShoppingList(entries)
  local last, order = {}, {}
  for _, e in ipairs(entries) do
    if e.id then
      if not last[e.id] then order[#order + 1] = { entry = e, id = e.id } end
      last[e.id] = e -- its needed counts the slots before it too
    end
  end
  local get, fetch = {}, {}
  for i, item in ipairs(order) do
    local e = last[item.id]
    local short = e.needed - e.bags
    local banked = math.min(math.max(short, 0), e.bank)
    if short > banked then get[#get + 1] = { entry = item.entry, id = item.id, n = short - banked, order = i } end
    if banked > 0 then fetch[#fetch + 1] = { entry = item.entry, id = item.id, n = banked } end
  end
  table.sort(get, function(a, b)
    local from, other = ns.ItemSource(a.id), ns.ItemSource(b.id)
    if from == other then return a.order < b.order end
    if from == "" or other == "" then return other == "" end -- unknown ones last
    return from < other
  end)
  return get, fetch
end
