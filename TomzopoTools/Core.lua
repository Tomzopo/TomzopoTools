-- What the modules share: the picked class, spec and version, saved data and the game's events. No UI in here.
local ADDON, ns = ...
TomzopoTools = ns -- modules are addons of their own, so this is how they reach the core

-- Cut from every release, by addon.sh and by the CurseForge packager.
--@do-not-package@
ns.dev = true
--@end-do-not-package@

ns.selected = {} -- class, spec and version, the last two from ns.Classes. Only ns.Select changes it.

---------------------------------------------------------------- modules
-- A module is a table with
--   id, name, icon   its tab on the window's right edge, and the name its tab is saved under. None for no tab.
--   order            the lowest is the top tab, and is called first
--   credit           what its data is, for "<credit> from WowSims" at the foot of the window
-- and any of these functions, called when there's something to do:
--   Init()                          saved data has loaded
--   Settings(Header, Check)         adds to the settings page
--   Scan()                          bags, bank or worn gear changed, even with the window closed
--   Create(f)                       builds its part of the window, once
--   Select()                        ns.selected changed
--   Header(docked)                  the core has placed the dropdowns; add to them or move them
--   Layout(shown, docked, w, h)     shows, hides and places its part; shown is whether its tab is open
--   Show(), Hide()                  its tab was opened or left, or the window was with it open
--   Refresh()                       draws its tab
--   Credit(), Source()              for data that isn't from WowSims: the text, and a name and link
--   GearSet()                       the gear set it shows, to export: its name, { [slotID] = { id, suffix, enchant } }
--                                   and the sim settings that go with it, if any
--   VersionMenu(root, version)      splits versions further, in the one dropdown there is on the sheet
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

-- Modules don't know each other: this is how one gets the gear another shows.
local function GearModule()
  for _, module in ipairs(ns.modules) do if module.GearSet then return module end end
end
function ns.HasGearSet() return GearModule() ~= nil end
function ns.GearSet() return GearModule().GearSet() end

---------------------------------------------------------------- helpers
-- What the window title starts with: [Dev], or [v0.8.0 Beta 1] for v0.8.0-beta1. Nothing in a full release.
function ns.BuildTag()
  if ns.dev then return "[Dev]" end
  local number, kind, n = (C_AddOns.GetAddOnMetadata(ADDON, "Version") or ""):match("^(v[%d.]+)%-(%a)(%a+%d+)$")
  if not number then return end
  return "[" .. number .. " " .. kind:upper() .. n:gsub("(%d+)", " %1") .. "]"
end

function ns.Print(msg) print("|cffffd100Tomzopo Tools:|r " .. msg) end

-- The one with that name, or the first, and its place in the list.
function ns.Named(list, name)
  for i, item in ipairs(list) do if item.name == name then return item, i end end
  return list[1], 1
end

-- The spec of a class last looked at, beside the sheet or in the full window, or nil.
function ns.LastSpec(class)
  for _, key in ipairs({ "sheet", "last" }) do
    local place = TomzopoToolsCharDB[key]
    if place and place.class == class then return (ns.Named(ns.Classes[class], place.spec)) end
  end
end

-- The spec's page on WowSims.
function ns.SimPage(spec) return "https://www.wowsims.com/forever/" .. spec.sim .. "/" end

-- The game's name and quality for an item, or the ones given until it has loaded.
function ns.ItemName(id, name, quality)
  local loaded, _, loadedQuality = C_Item.GetItemInfo(id)
  return loaded or name or ("Item " .. id), loadedQuality or quality or 1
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
