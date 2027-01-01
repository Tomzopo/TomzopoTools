-- What the modules share: the picked class, spec and version, saved data and the game's events. No UI in here.
local ADDON, ns = ...
TomzopoTools = ns -- modules are addons of their own, so this is how they reach the core

-- Cut from every release, by tools/src/addon.rs and by the CurseForge packager.
--@do-not-package@
ns.dev = true
--@end-do-not-package@

ns.selected = {} -- class, spec and version, the last two from ns.Classes. Only ns.Select changes it.

---------------------------------------------------------------- modules
-- A module is a table with
--   id, name, icon   its tab on the window's right edge, and the name its tab is saved under. None for no tab.
--   order            the lowest is the top tab, and is called first
--   saved            which of its saved data isn't settings, for the dev window's resets: { ["SomeDB.key"] = "lists" }
--                    for the player's changes to lists, or "collected"
-- and any of these functions, called when there's something to do:
--   Init()                          saved data has loaded
--   Settings(Header, Check, Choose) fills its own page of settings, under the core's. Keep them in its own saved data
--   Scan()                          bags, bank or worn gear changed, even with the window closed
--   Create(f)                       builds its part of the window, once
--   Select(opening)                 ns.selected changed, or the window is being opened: then it starts on the favourite or first list again
--   Header(docked, shown)           the core has placed the dropdowns; add to them or move them if its tab is open (shown), and hide its own if not
--   Layout(shown, docked, w, h)     shows, hides and places its part; shown is whether its tab is open
--   Show(), Hide()                  its tab was opened or left, or the window was with it open
--   Refresh()                       draws its tab
--   Expand()                        the panel beside the sheet is about to become the full window: anything saved under
--                                   "sheet" (ns.PlaceKey) should go under "last" too, so it shows the same
--   Credit(), Source()              who its data is from: the text, and a name and link. The list browser has its own, under lists
-- Its tab can have lists, which the core shows in the list dropdown and the list browser. Then it has
--   lists            ns.NewBook's functions for the player's own (Lists.lua), and these. A list is either one of those, which has an id, or provided.
--     title                         the list browser's, on its tab
--     prefix                        what its shared text starts with: TZ and a letter of its own
--     linkable                      whether other modules' lists can be linked to one of these. It then has Choose
--     Shown()                       class, spec and version, as in its own data, the open list, and the version of it in use
--     Provided(version)             the lists that come with the addon
--     Name(list), Icon(list)        as shown
--     Status(list, version)         how much of it there is, for the browser, which has every version's lists
--     Source(list, version)         who a provided one is from: a name and link. Without a version, for the open one
--     CopyName(list)                what to call a copy of a provided one
--     New(class, spec, version, name, from)   makes one of the player's, blank or as a copy of from, which is the spec's
--     Open(list, class, specName, versionName, editing)   opens it. Without a version, the open one
--     Export(list, class, spec, version, as), Read(text), Import(read)   sharing: see Lists.lua, and its PackList for as
--     Choose(class, specName, versionName, link)   makes the linked list the open one, from the next ns.Select
--     Options(root, list, class, spec, version)   optional: adds the module's own entries to a list's menu in the browser
--     Tracks(list, class, spec, version), Track(the same)   optional: whether it's tracked in item tooltips, and to turn that on or off. Its rows in the browser then have a mark for it
ns.saved = { ["TomzopoToolsDB.folded"] = "lists" } -- the core's own, as a module's saved. By the lists' ids, which start again with the lists
ns.modules = {}
ns.pages = {} -- the ones with a tab
function ns.RegisterModule(module)
  table.insert(ns.modules, module)
  if module.id then table.insert(ns.pages, module) end
  local function Earlier(a, b) return a.order < b.order end
  table.sort(ns.modules, Earlier)
  table.sort(ns.pages, Earlier)
end

function ns.CallModules(name, ...)
  for _, module in ipairs(ns.modules) do
    if module[name] then module[name](...) end
  end
end

---------------------------------------------------------------- helpers
-- What the window title starts with: [Dev], or [v0.8.0 Beta] for v0.8.0-beta. Nothing in a full release.
function ns.BuildTag()
  if ns.dev then return "[Dev]" end
  local number, first, rest = (C_AddOns.GetAddOnMetadata(ADDON, "Version") or ""):match("^(v[%d.]+)%-(%a)(%a+)$")
  if not number then return end
  return "[" .. number .. " " .. first:upper() .. rest .. "]"
end

function ns.Print(msg) print("|cffffd100Tomzopo Tools:|r " .. msg) end

-- The one with that name, or the first, and its place in the list.
function ns.Named(list, name)
  for i, item in ipairs(list) do if item.name == name then return item, i end end
  return list[1], 1
end

-- A class's spec by its name, or by one it had when it was several (`was` in Specs.lua): cat and bear are both Feral now. nil if there's none.
function ns.SpecNamed(class, name)
  for _, spec in ipairs(ns.Classes[class] or {}) do
    if spec.name == name then return spec end
    for _, old in ipairs(spec.was or {}) do if old == name then return spec end end
  end
end

-- fn(old, new) for each spec that's part of another now, as "CLASS/Spec", in the order their lists go in.
function ns.EachOldSpec(fn)
  for class, specs in pairs(ns.Classes) do
    for _, spec in ipairs(specs) do
      for _, old in ipairs(spec.was or {}) do fn(class .. "/" .. old, class .. "/" .. spec.name, class, spec.name) end
    end
  end
end

-- Moves what's saved under those specs, in a table with keys like "CLASS/Spec" or "CLASS/Spec/...". What the new one has already stays. It's done
-- on each login, as every character has data of its own, and an older version may have been used in between.
function ns.MoveSpecKeys(saved)
  ns.EachOldSpec(function(old, new)
    local found = {}
    for key in pairs(saved or {}) do if key == old or key:sub(1, #old + 1) == old .. "/" then found[#found + 1] = key end end
    for _, key in ipairs(found) do
      local now = new .. key:sub(#old + 1)
      if saved[now] == nil then saved[now] = saved[key] end
      saved[key] = nil
    end
  end)
end

-- The spec of a class last looked at, beside the sheet or in the full window, or nil.
function ns.LastSpec(class)
  for _, key in ipairs({ "sheet", "last" }) do
    local place = TomzopoToolsCharDB[key]
    if place and place.class == class then return (ns.Named(ns.Classes[class], place.spec)) end
  end
end

-- Points spent in each talent tree, left to right, or nil if the game can't say yet. The game's own GetSpecialization
-- is 1 for everybody on this client.
function ns.TalentPoints()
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

-- The player's spec: the talent tree with the most points. With none spent or a tie, the one last looked at in the window,
-- or the first.
function ns.PlayerSpec()
  local class = ns.PlayerClass()
  local specs, last = ns.Classes[class], ns.LastSpec(class)
  local ok, points = pcall(ns.TalentPoints)
  local best, most, tie = nil, 0, false
  for i, n in ipairs(ok and points or {}) do
    if n > most then best, most, tie = i, n, false elseif n == most then tie = true end
  end
  if not best or tie then return last or specs[1] end
  return specs[best] or last or specs[1]
end

-- The open spec's page on WowSims, for one of its versions, the core's or a module's. Cats and bears have a page each.
function ns.SimPage(version)
  local spec = ns.selected.spec
  return "https://www.wowsims.com/forever/" .. (ns.Named(spec.versions, version.name).sim or spec.sim) .. "/"
end

-- The game's name and quality for an item, or the ones given until it has loaded.
function ns.ItemName(id, name, quality)
  local loaded, _, loadedQuality = C_Item.GetItemInfo(id)
  return loaded or name or ("Item " .. id), loadedQuality or quality or 1
end

-- The side whose gear and sources are shown. The dev window can flip it.
function ns.Faction() return ns.otherFaction or UnitFactionGroup("player") end

-- Where the player's side gets an item: the source given, or the Alliance's where that's another.
function ns.SideSource(source, alliance)
  return alliance and ns.Faction() == "Alliance" and alliance or source
end

-- Loads an item the game doesn't have ready, then calls onLoaded, if given, and redraws.
local waiting = {}
function ns.LoadItem(id, onLoaded)
  if C_Item.IsItemDataCachedByID(id) then return end
  waiting[id] = onLoaded or true
  C_Item.RequestLoadItemDataByID(id)
end

---------------------------------------------------------------- saved data and events
local function InitDB()
  TomzopoToolsDB = TomzopoToolsDB or {}
  TomzopoToolsCharDB = TomzopoToolsCharDB or {}
  for _, key in ipairs({ "dock", "sheetTab", "besideWindows", "minimap" }) do
    if TomzopoToolsDB[key] == nil then TomzopoToolsDB[key] = true end
  end
  for _, folded in pairs(TomzopoToolsDB.folded or {}) do ns.MoveSpecKeys(folded) end
  for _, key in ipairs({ "sheet", "last" }) do
    local place = TomzopoToolsCharDB[key]
    local spec = place and ns.SpecNamed(place.class, place.spec)
    if spec then place.spec = spec.name end
  end
  TomzopoToolsCharDB.feral = nil -- cat or bear, from when those were specs
end

local pending, needScan
local function QueueRefresh(scan)
  needScan = needScan or scan
  if pending then return end
  pending = true
  C_Timer.After(0.3, function()
    pending = false
    if needScan then needScan = false; ns.CallModules("Scan") end
    ns.Refresh()
  end)
end

-- The game's description of a spell, or "" until it has loaded, which redraws.
local describing = {}
function ns.SpellText(id)
  local text = C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(id) or ""
  if text == "" and not describing[id] and Spell and Spell.CreateFromSpellID then
    describing[id] = true
    Spell:CreateFromSpellID(id):ContinueOnSpellLoad(function() QueueRefresh(false) end)
  end
  return text
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN") -- the modules, and everyone's saved data, have loaded by now
ev:SetScript("OnEvent", function(self, event, arg1)
  if event == "PLAYER_LOGIN" then
    InitDB()
    ns.CallModules("Init")
    ns.RegisterSettings()
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "BANKFRAME_OPENED", "PLAYERBANKSLOTS_CHANGED" }) do
      pcall(self.RegisterEvent, self, e)
    end
    pcall(self.RegisterUnitEvent, self, "UNIT_INVENTORY_CHANGED", "player") -- enchanting something worn
    self:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    local onLoaded = waiting[arg1]
    if onLoaded then
      waiting[arg1] = nil
      if onLoaded ~= true then onLoaded() end
      QueueRefresh(false)
    end
  else
    QueueRefresh(true)
  end
end)
