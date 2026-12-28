local _, ns = ...
local core = TomzopoTools

-- Links that open a gear set on wowsims.com. A sim link's hash is an IndividualSimSettings
-- protobuf, zlib-wrapped and base64-encoded. Lists with settings make a link with
-- everything: talents, rotation, consumables, buffs and boss. The rest carry only gear, and "i=g" makes
-- the site leave its other settings alone.
local SIM_SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
local char, floor = string.char, math.floor

local function Varint(n)
  local out = ""
  while n >= 128 do
    out = out .. char(n % 128 + 128)
    n = floor(n / 128)
  end
  return out .. char(n)
end
local function Int(field, n) return n and n > 0 and Varint(field * 8) .. Varint(n) or "" end
local function Message(field, body) return Varint(field * 8 + 2) .. Varint(#body) .. body end

-- The end of a zlib stream: one block, not compressed, and the checksum, carried on from a and b.
-- A set is far below a block's 65535 byte limit.
local function Finish(data, a, b)
  for i = 1, #data do
    a = (a + data:byte(i)) % 65521
    b = (b + a) % 65521
  end
  local n = #data
  local function Low(x) return char(x % 256, floor(x / 256)) end
  local function High(x) return char(floor(x / 256), x % 256) end
  return "\1" .. Low(n) .. Low(65535 - n) .. data .. High(b) .. High(a)
end

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function Base64(data)
  local out = {}
  for i = 1, #data, 3 do
    local a, b, c = data:byte(i, i + 2)
    local n = a * 65536 + (b or 0) * 256 + (c or 0)
    for k = 3, 0, -1 do
      local d = floor(n / 64 ^ k) % 64 + 1
      local pad = (k == 1 and not b) or (k == 0 and not c)
      out[#out + 1] = pad and "=" or B64:sub(d, d)
    end
  end
  return table.concat(out)
end

-- spec: one of the core's, which know their page. gear: { [slotID] = { id, suffix = id, enchant = id } }. nil when there is nothing in it.
-- settings: { start of the link, its checksum in two halves }, for lists that have them. The gear follows as a second player message, which
-- protobuf merges into the first. talents: from ns.WornTalents, sent only without settings, which have their own.
function ns.SimLink(spec, gear, start, talents)
  local items = ""
  for _, slot in ipairs(SIM_SLOTS) do
    local g = gear[slot]
    if g then items = items .. Message(1, Int(1, g[1]) .. Int(2, g.suffix) .. Int(3, g.enchant)) end
  end
  if items == "" then return nil end
  local data = Message(3, Message(3, items) .. (not start and talents and Message(39, talents) or ""))
  if start then return core.SimPage(spec) .. "#" .. start[1] .. Base64(Finish(data, start[2], start[3])) end
  return core.SimPage(spec) .. (talents and "?i=gt#" or "?i=g#") .. Base64("\120\1" .. Finish(data, 1, 0))
end

function ns.WornGear()
  local gear = {}
  for _, slot in ipairs(SIM_SLOTS) do
    local link = GetInventoryItemLink("player", slot)
    local item = link and link:match("item:([%-%d:]+)")
    if item then
      local f = {}
      for part in (item .. ":"):gmatch("([^:]*):") do f[#f + 1] = tonumber(part) or 0 end
      gear[slot] = { f[1], enchant = f[2], suffix = f[7] } -- 3 to 6 are gems
    end
  end
  return gear
end

-- Points spent in each talent tree, left to right, or nil if the game can't say yet. The game's own GetSpecialization
-- is 1 for everybody on this client.
local function TreePoints()
  if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetGroupDisplayInfoByTreeID and C_Traits.GetGroupCurrencyInfo) then return end
  local config = C_ClassTalents.GetActiveConfigID()
  local info = config and C_Traits.GetConfigInfo(config)
  local tree = info and info.treeIDs and info.treeIDs[1]
  local groups = tree and C_Traits.GetGroupDisplayInfoByTreeID(tree)
  if not groups then return end
  local ids, at, points = {}, {}, {}
  for i, group in ipairs(groups) do ids[i], at[group.groupID], points[i] = group.groupID, i, 0 end
  for _, group in ipairs(C_Traits.GetGroupCurrencyInfo(config, ids) or {}) do
    local currency = group.currencyInfos and group.currencyInfos[1]
    local i = at[group.traitNodeGroupID]
    if i and currency then points[i] = currency.spent or 0 end
  end
  return points
end

-- The rank of every talent the player has points in: { [definitionID] = rank }.
local function TalentRanks()
  if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo and C_Traits.GetEntryInfo) then return end
  local config = C_ClassTalents.GetActiveConfigID()
  local info = config and C_Traits.GetConfigInfo(config)
  if not (info and info.treeIDs) then return end
  local ranks = {}
  for _, tree in ipairs(info.treeIDs) do
    for _, id in ipairs(C_Traits.GetTreeNodes(tree) or {}) do
      local node = C_Traits.GetNodeInfo(config, id)
      local rank = node and (node.currentRank or node.ranksPurchased) or 0
      local entry = rank > 0 and node.activeEntry and C_Traits.GetEntryInfo(config, node.activeEntry.entryID)
      if entry and entry.definitionID then ranks[entry.definitionID] = rank end
    end
  end
  return ranks
end

-- The player's talents as the sim writes them, "0500032-05-3": a digit for each talent in ns.Talents' order, without the
-- zeroes and dashes at the end. nil with no points spent, or if some of them are in talents the data doesn't know:
-- better none than a wrong build.
function ns.WornTalents()
  local trees = ns.Talents[core.PlayerClass()]
  local ok, ranks = pcall(TalentRanks)
  if not (ok and ranks and trees) then return nil end
  local read, points = pcall(TreePoints)
  local out = {}
  for i, tree in ipairs(trees) do
    local digits, sum = {}, 0
    for k, id in ipairs(tree) do
      digits[k] = ranks[id] or 0
      sum = sum + digits[k]
    end
    if read and points and (points[i] or 0) > sum then return nil end
    out[i] = table.concat(digits):gsub("0+$", "")
  end
  local talents = table.concat(out, "-"):gsub("%-+$", "")
  return talents ~= "" and talents or nil
end

-- What a link can't set without resetting other things on the site (reaction time, distance, class options): the
-- player's race and professions, by the game's names.
function ns.RaceAndProfessions()
  local list = { (UnitRace("player")) }
  if GetProfessions then
    local first, second = GetProfessions()
    for _, index in pairs({ first, second }) do list[#list + 1] = (GetProfessionInfo(index)) end
  end
  return list
end

-- The spec with the most talent points. With none spent or a tie, the one last looked at in the window, or the first.
-- Cats and bears share a tree, so for those it's the one last looked at too.
function ns.PlayerSpec()
  local class = core.PlayerClass()
  local specs, last = core.Classes[class], core.LastSpec(class)
  local ok, points = pcall(TreePoints)
  local best, most, tie = nil, 0, false
  for i, n in ipairs(ok and points or {}) do
    if n > most then best, most, tie = i, n, false elseif n == most then tie = true end
  end
  if not best or tie then return last or specs[1] end
  if class == "DRUID" then
    if best == 2 and last == specs[3] then return last end
    if best == 3 then best = 4 end
  end
  return specs[best] or last or specs[1]
end
