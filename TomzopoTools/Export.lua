local _, ns = ...

-- Links that open a gear set on wowsims.com. A sim link's hash is an IndividualSimSettings
-- protobuf, zlib-wrapped and base64-encoded. Lists with settings (ns.SimSettings) make a link with
-- everything: talents, rotation, consumables, buffs and boss. The rest carry only gear, and "i=g" makes
-- the site leave its other settings alone.
local SIM_URL = "https://www.wowsims.com/forever/"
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

function ns.SimPage(spec) return SIM_URL .. spec.sim .. "/" end

-- gear: { [slotID] = { id, suffix = id, enchant = id } }. nil when there is nothing in it.
-- settings: a list's number in ns.SimSettings. The gear follows as a second player message, which
-- protobuf merges into the first.
function ns.SimLink(spec, gear, settings)
  local items = ""
  for _, slot in ipairs(SIM_SLOTS) do
    local g = gear[slot]
    if g then items = items .. Message(1, Int(1, g[1]) .. Int(2, g.suffix) .. Int(3, g.enchant)) end
  end
  if items == "" then return nil end
  local data, start = Message(3, Message(3, items)), ns.SimSettings[settings]
  if start then return ns.SimPage(spec) .. "#" .. start[1] .. Base64(Finish(data, start[2], start[3])) end
  return ns.SimPage(spec) .. "?i=g#" .. Base64("\120\1" .. Finish(data, 1, 0))
end

-- A list with the player's own changes.
function ns.ListGear(key, set)
  local gear = {}
  for _, slot in ipairs(SIM_SLOTS) do
    local id, custom = ns.GetSlotItem(key, set, slot)
    if id then
      gear[slot] = { id, suffix = not custom and set.suffixID and set.suffixID[slot] or nil, enchant = ns.SlotEnchant(set, slot, id, custom) }
    end
  end
  return gear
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
