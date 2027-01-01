-- Tracked lists: the tooltip of an item on one says which list, and which part of it. A module of its own, without a tab.
-- Tracked lists are saved by their ns.SetKey in TomzopoToolsGearCharDB.tooltipLists: each character tracks its own. Not to be
-- confused with trackSituational and trackAlternatives, which are about the progress.
local _, ns = ...
local core = TomzopoTools

-- A mark for each part of a list, in the styles the player can choose between in the settings.
local RANK = { bis = 1, situational = 2, alternatives = 3 }
local WORDS = { bis = "BiS", situational = "Situational", alternatives = "Alternative" }
local COLORS = { bis = { 1, 0.82, 0 }, situational = { 0.78, 0.45, 1 }, alternatives = { 0.3, 0.9, 0.3 } } -- the word's
local RAID_ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"
local STYLES = {
  pictures = { -- a crown, a skull and a green circling arrow
    bis = "|TInterface\\GroupFrame\\UI-Group-LeaderIcon:18:18|t",
    situational = "|T" .. RAID_ICON .. "8:18:18|t",
    alternatives = "|TInterface\\Buttons\\UI-RefreshButton:16:16:0:0:64:64:0:64:0:64:90:255:90|t",
  },
  shapes = { -- a yellow star, a purple diamond and a green triangle
    bis = "|T" .. RAID_ICON .. "1:18:18|t",
    situational = "|T" .. RAID_ICON .. "3:18:18|t",
    alternatives = "|T" .. RAID_ICON .. "4:18:18|t",
  },
}
local function Marks() return STYLES[TomzopoToolsGearDB.tooltipMarks] end

---------------------------------------------------------------- lists
-- A tracked list: what's drawn for it, and its place among the others: its spec's, and its section's, list's and build's there.
-- The name always has the build's in it, also a list's first or only one. The icons are the class's, the spec's and the list's. A build without one of its own has its list's.
local function Icon(icon) return "|T" .. icon .. ":18:18:0:0:64:64:5:59:5:59|t " end
local function Tracked(key, class, spec, set, name, specPlace, section, place, build)
  local icons = Icon("Interface\\Icons\\ClassIcon_" .. class) .. Icon("Interface\\Icons\\" .. core.Named(core.Classes[class], spec.name).icon)
    .. Icon(ns.ListIcon(set.icon and set or ns.MainList(class, spec.name, set)))
  local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  local own = class == core.PlayerClass()
  local who = spec.name .. " " .. core.ClassName(class)
  return {
    key = key, set = set, color = color and { color.r, color.g, color.b }, -- the class's, for the band behind the line
    label = icons .. (color and color:WrapTextInColorCode(name) or name) .. "  |cffc0c0c0" .. who .. "|r",
    order = ("%d %s %02d %04d %04d %04d %s"):format(own and 0 or 1, class, specPlace, section, place, build, key),
  }
end

-- The list saved under a key, or nil if there's no such list any more. The only place here that knows where lists are kept. Their places are
-- the list browser's: the player's own by section, list and build, then the recommended ones by list and version.
local function ListByKey(key)
  local class = key:match("^(%u+)/")
  for i, spec in ipairs(ns.Classes[class] or {}) do
    local headings = ns.Headings(class, spec.name)
    for h, heading in ipairs(headings) do
      for j, main in ipairs(ns.ListsUnder(class, spec.name, heading)) do
        local builds = ns.Builds(class, spec.name, main)
        table.insert(builds, 1, main)
        for k, set in ipairs(builds) do
          if ns.SetKey(class, spec, nil, set) == key then return Tracked(key, class, spec, set, main.name .. ": " .. ns.book.BuildName(set), i, h, j, k) end
        end
      end
    end
    local places = {}
    for place, one in ipairs(core.ProvidedLists({ Provided = ns.BaseLists }, spec)) do places[one.list.name] = place end
    for j, version in ipairs(spec.versions) do
      for _, listed in ipairs(version.sets) do
        for _, set in ipairs({ listed, listed.tier }) do
          if ns.SetKey(class, spec, version, set) == key then
            local base = listed.name:gsub(" %(.*$", "") -- a reputation's variant goes with its list
            local name = version.name .. ": " .. ns.ListName(set)
            return Tracked(key, class, spec, set, name, i, #headings + 1, places[base] or 0, j)
          end
        end
      end
    end
  end
end

-- The tracked lists that exist, the player's own class first, and each spec's in the list browser's order.
local function TrackedLists()
  local lists = {}
  for key in pairs(TomzopoToolsGearCharDB.tooltipLists) do lists[#lists + 1] = ListByKey(key) end
  table.sort(lists, function(a, b) return a.order < b.order end)
  return lists
end

---------------------------------------------------------------- which items are on them
-- index[itemID] = { { label, part, class colour }, ... }, a line each. Tooltips are drawn all the time, so it's only made again after something changed.
local index

-- To call after a list or what's tracked changes.
function ns.ListsChanged() index = nil end
-- The list editor sets the icon right after renaming, so that is covered too. ns has copies of the book's functions, and both are called.
for _, name in ipairs({ "SetSlotItem", "MoveItem", "RemoveItem", "TakeOver" }) do hooksecurefunc(ns, name, ns.ListsChanged) end
for _, name in ipairs({ "SaveList", "RenameList", "DeleteList", "PlaceBuild", "NameBuild", "MakeBuild", "MoveBuild", "DeleteBuild", "PlaceList",
  "PlaceHeading", "RenameHeading" }) do
  hooksecurefunc(ns, name, ns.ListsChanged)
  hooksecurefunc(ns.book, name, ns.ListsChanged)
end

-- part[itemID] for everything on a list as the player has it, each item in its best part.
local function ListParts(list)
  local parts = {}
  local function Add(id, part) if not parts[id] or RANK[part] < RANK[parts[id]] then parts[id] = part end end
  for _, slot in ipairs(ns.SLOT_ORDER) do
    if not ns.COSMETIC[slot] then
      local _, _, sections, all = ns.GetAlternatives(list.set, slot, ns.GetSlotItem(list.key, list.set, slot), list.key)
      for _, id in ipairs(all) do Add(id, sections[id]) end
    end
  end
  return parts
end

local function BuildIndex()
  index = {}
  local twins = {} -- the other side's version of an item counts as the same one
  for horde, alliance in pairs(ns.FactionTwins) do twins[horde], twins[alliance] = alliance, horde end
  for _, list in ipairs(TrackedLists()) do
    local parts = ListParts(list)
    for id, part in pairs(parts) do
      local twin = twins[id]
      for _, i in ipairs({ id, not parts[twin or 0] and twin or nil }) do
        index[i] = index[i] or {}
        table.insert(index[i], { list.label, part, list.color })
      end
    end
  end
end

-- A band of colour behind a line, so it stands out. They belong to the tooltip, and are hidden when it's cleared.
local bands = {}
local function AddBand(tooltip, color)
  local own = bands[tooltip]
  if not own then
    own = { used = 0 }
    bands[tooltip] = own
    tooltip:HookScript("OnTooltipCleared", function()
      for _, band in ipairs(own) do band:Hide() end
      own.used = 0
    end)
  end
  local text = _G[(tooltip:GetName() or "") .. "TextLeft" .. tooltip:NumLines()]
  if not text then return end
  own.used = own.used + 1
  local band = own[own.used] or tooltip:CreateTexture(nil, "BORDER", nil, 7) -- over the tooltip's background and under its text
  own[own.used] = band
  band:SetColorTexture(color[1], color[2], color[3], 0.28)
  band:ClearAllPoints()
  band:SetPoint("TOPLEFT", text, -6, 1)
  band:SetPoint("BOTTOMLEFT", text, -6, -1)
  band:SetPoint("RIGHT", tooltip, -4, 0)
  band:Show()
end

-- After the game's own lines and an empty one: a line for each list. What the game keeps secret is left alone. It's called for
-- every kind of tooltip, see module.Init.
local function OnItemTooltip(tooltip, data)
  if not data or issecretvalue and (issecretvalue(data.type) or issecretvalue(data.id)) or data.type ~= Enum.TooltipDataType.Item then return end
  local id = data.id
  if not id or tooltip:IsForbidden() or not TomzopoToolsGearDB then return end
  if not index then BuildIndex() end
  local lines = index[id]
  if not lines then return end
  tooltip:AddLine(" ")
  for _, line in ipairs(lines) do
    local part = line[2]
    local color = COLORS[part]
    tooltip:AddDoubleLine(line[1], WORDS[part] .. " " .. Marks()[part], 1, 1, 1, color[1], color[2], color[3])
    AddBand(tooltip, line[3] or color)
  end
end

---------------------------------------------------------------- picking lists
-- In the list browser: a mark on each list's row, and an entry in its menu.
function ns.IsTracked(class, spec, version, list) return TomzopoToolsGearCharDB.tooltipLists[ns.SetKey(class, spec, version, list)] == true end

function ns.ToggleTracked(class, spec, version, list)
  local key, tracked = ns.SetKey(class, spec, version, list), TomzopoToolsGearCharDB.tooltipLists
  tracked[key] = not tracked[key] or nil
  ns.ListsChanged()
end

function ns.TrackOption(root, class, spec, version, list)
  root:CreateCheckbox(core.MenuText("track", "Track in item tooltips"), function() return ns.IsTracked(class, spec, version, list) end, function()
    ns.ToggleTracked(class, spec, version, list)
    core.DrawBrowser()
  end)
end

function ns.TooltipSettings(Header, Choose)
  local choices = {}
  for i, style in ipairs({ { "pictures", "Pictures" }, { "shapes", "Shapes" } }) do
    local mark = STYLES[style[1]]
    choices[i] = { style[1], mark.bis .. mark.situational .. mark.alternatives .. "  " .. style[2] }
  end
  Header("Item tooltips")
  Choose(TomzopoToolsGearDB, "tooltipMarks", "Icons for gear lists",
    "What marks an item as BiS, Situational or Alternative, in that order, in the tooltips of items on your lists. "
    .. "Track a list with the pin beside its star in the list browser, or in its menu.", choices, function() end)
end

local module = { name = "Gear tooltips", order = 1.5, saved = {
  ["TomzopoToolsGearCharDB.tooltipLists"] = "lists", ["TomzopoToolsGearDB.tooltipLists"] = "lists", -- the second is from before, see below
} }

-- They used to be for the whole account. Each character takes the ones for its class from there, once. They're left there, for the
-- characters that haven't logged in since.
function ns.InitTracked()
  local char = TomzopoToolsGearCharDB
  if char.tooltipLists then return end
  char.tooltipLists = {}
  for key in pairs(TomzopoToolsGearDB.tooltipLists or {}) do
    if key:match("^(%u+)/") == core.PlayerClass() then char.tooltipLists[key] = true end
  end
end

function module.Init()
  ns.InitTracked()
  if not STYLES[TomzopoToolsGearDB.tooltipMarks] then TomzopoToolsGearDB.tooltipMarks = "pictures" end
  -- The game calls those for all types before those for items, which is what other addons use, so our lines are above theirs.
  if TooltipDataProcessor and Enum.TooltipDataType then TooltipDataProcessor.AddTooltipPostCall(TooltipDataProcessor.AllTypes, OnItemTooltip) end
end

core.RegisterModule(module)
