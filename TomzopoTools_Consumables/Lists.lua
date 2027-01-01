-- The player's own consumable lists: made from nothing or from another list, and shared as text. No UI in here.
-- The core's Lists.lua has what they share with gear lists. What's in one is list.picks[slot] = { { id = itemID, want = how many } }, without
-- want for the slot's usual amount. A slot has one pick for now, but it's saved as a list so it can have several later.
local _, ns = ...
local core = TomzopoTools

local PICKS_MAX = 10 -- in one slot of a shared list

ns.book = core.NewBook(function() return TomzopoToolsConsumablesDB end)
for name, fn in pairs(ns.book) do ns[name] = fn end -- ns.MyLists and so on

-- What WowSims uses for a version of a spec, as a list. Only for reading and copying.
local recommended = {}
function ns.Recommended(version)
  if not recommended[version] then
    local picks = {}
    for slot, id in pairs(ns.ConsumeSets[version.consumes] or {}) do picks[slot] = { { id = id } } end
    recommended[version] = { name = "Default", picks = picks }
  end
  return recommended[version]
end

local function CopyPicks(list)
  local picks = {}
  for slot, all in pairs(list.picks) do
    picks[slot] = {}
    for i, pick in ipairs(all) do picks[slot][i] = { id = pick.id, want = pick.want } end
  end
  return picks
end

-- Makes a list, blank or as a copy of another, recommended or the player's.
function ns.NewList(class, specName, name, from)
  local list = { picks = from and CopyPicks(from) or {} }
  if from then list.icon, list.tags = from.icon, from.tags and CopyTable(from.tags) end
  return ns.SaveList(class, specName, name, list)
end

---------------------------------------------------------------- which one is open
-- Kept for the character, and for each version of a spec: TomzopoToolsConsumablesCharDB.list[ns.ConsumeKey] is # and an id, or "recommended".
-- Until they choose, it's the list made from what they had before there were lists, or the recommended one.
local function MovedList(class, spec, version)
  for _, list in ipairs(ns.MyLists(class, spec.name)) do if list.moved == version.name then return list end end
end
function ns.OpenedList(class, spec, version)
  local saved = TomzopoToolsConsumablesCharDB.list[ns.ConsumeKey(class, spec, version)]
  local id = saved and tonumber(saved:match("^#(%d+)$"))
  return id and ns.FindList(class, spec.name, id) or not saved and MovedList(class, spec, version) or ns.Recommended(version)
end

-- id: one of the player's, or "recommended".
function ns.ChooseList(class, specName, versionName, id)
  local spec = core.Named(ns.Classes[class], specName)
  local version = core.Named(spec.versions, versionName)
  TomzopoToolsConsumablesCharDB.list[ns.ConsumeKey(class, spec, version)] = id == "recommended" and id or "#" .. id
end

-- Coming from another spec, or opening the window, the player's favourite is opened. Without one it's the first of their own, unless they've chosen one here, the
-- recommended one too. keep: one they've chosen stays, favourite or not.
function ns.OpenFirstList(class, spec, version, keep)
  local chosen = TomzopoToolsConsumablesCharDB.list[ns.ConsumeKey(class, spec, version)] == "recommended" or ns.OpenedList(class, spec, version).id
  local favourite, provided = ns.Favourite(class, spec.name)
  if chosen and (keep or not (favourite or provided)) then return end
  local first = not provided and ns.FirstList(class, spec.name)
  if first or provided then ns.ChooseList(class, spec.name, version.name, first and first.id or "recommended") end
end

---------------------------------------------------------------- sharing
-- As the core's ns.PackList has it, with a part for each slot: cSpell%20Power:13454:5, the slot, its item and how many, 0 for the usual. More
-- than one pick has commas between them.
local FORMAT = "TZC1"

local function Body(list)
  local parts = {}
  for _, section in ipairs(ns.ConsumeSections) do
    for i = 2, #section do
      local slot, picks = section[i][1], {}
      for _, pick in ipairs(list.picks[slot] or {}) do picks[#picks + 1] = pick.id .. ":" .. (pick.want or 0) end
      if picks[1] then parts[#parts + 1] = "c" .. core.Encode(slot) .. ":" .. table.concat(picks, ",") end
    end
  end
  return table.concat(parts, "!")
end

function ns.ExportList(class, specName, list, as) -- as: see the core's PackList
  return core.PackList(FORMAT, class, specName, ns.FullName(class, specName, list), list, Body(list), as)
end

-- Reads a list from text, without saving it. Returns { class, spec, name, list }, or nil and what's wrong, for the player.
function ns.ReadList(text)
  local read, rest = core.UnpackList(FORMAT, text)
  if not read then return nil, rest end
  local list = { picks = {}, icon = read.icon, tags = read.tags }
  for part in rest:gmatch("[^!]+") do
    local slot, values = part:match("^c([^:]+):(.+)$")
    slot = slot and core.Decode(slot)
    local offered = {}
    for _, id in ipairs(slot and ns.ConsumeOptions[slot] or {}) do
      local classes = ns.Consumables[id].classes
      offered[id] = not classes or classes[read.class]
    end
    local picks = {}
    for id, want in (values or ""):gmatch("(%d+):(%d+)") do
      id, want = core.ReadID(id), core.ReadID(want)
      if id and offered[id] and #picks < PICKS_MAX then
        picks[#picks + 1] = { id = id, want = want and math.min(want, ns.WANT_MAX) or nil }
        offered[id] = nil -- once
      end
    end
    if picks[1] then list.picks[slot] = picks end
  end
  read.list = list
  return read
end

-- Saves what ns.ReadList gave as one of the player's lists.
function ns.ImportList(read) return ns.SaveList(read.class, read.spec, read.name, read.list) end

---------------------------------------------------------------- from before there were lists
-- Picks were kept for each version of a spec, the same for every character, and the amounts apart for each of them. They become lists: "My
-- Consumables", with the version where the spec has several. A character whose amounts are others than the list made from the first
-- one's gets a list of their own. Versions that no longer exist stay where they are. Returns how many lists it made.
function ns.MovePicks()
  local db, char, made = TomzopoToolsConsumablesDB, TomzopoToolsConsumablesCharDB, 0
  local picks, wants = db.picks or {}, char.wants or {}
  for class, specs in pairs(ns.Classes) do
    for _, spec in ipairs(specs) do
      for _, version in ipairs(spec.versions) do
        local key = ns.ConsumeKey(class, spec, version)
        if picks[key] or wants[key] then
          local base = MovedList(class, spec, version) or ns.Recommended(version)
          local list = { picks = CopyPicks(base) }
          for _, all in pairs(list.picks) do all[1].want = nil end -- another character's
          for slot, id in pairs(picks[key] or {}) do
            if id == 0 then list.picks[slot] = nil elseif ns.Consumables[id] then list.picks[slot] = { { id = id } } end
          end
          for slot, want in pairs(wants[key] or {}) do if list.picks[slot] then list.picks[slot][1].want = want end end
          if Body(list) ~= Body(base) then
            list.moved = picks[key] and not base.id and version.name or nil
            ns.SaveList(class, spec.name, "My " .. (#spec.versions > 1 and version.name .. " " or "") .. "Consumables", list)
            ns.ChooseList(class, spec.name, version.name, list.id)
            made = made + 1
          end
          picks[key], wants[key] = nil, nil
        end
      end
    end
  end
  db.picks, char.wants = next(picks) and picks or nil, next(wants) and wants or nil
  return made
end
