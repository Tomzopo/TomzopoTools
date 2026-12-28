-- The two export buttons: the open list's in the window, and the worn gear's on the character sheet. No tab of its own.
local _, ns = ...
local core = TomzopoTools

local function ShowExport(what, spec, gear, settings, talents)
  local url = ns.SimLink(spec, gear, settings, talents)
  if not url then return core.Print("There are no items to export.") end
  core.ShowLink("WowSims: " .. what, url)
end

function ns.ExportShown()
  local what, gear, settings = core.GearSet()
  ShowExport(what, core.selected.spec, gear, settings)
end

function ns.ExportWorn()
  local spec, talents = core.PlayerSpec(), ns.WornTalents()
  local what = (talents and "your gear and talents as " or "your gear as ") .. spec.name
  local mine = table.concat(ns.RaceAndProfessions(), ", ")
  if mine ~= "" then what = what .. "\n\nThe link can't set these, so choose them on the site: |cffffffff" .. mine .. "|r" end
  ShowExport(what, spec, ns.WornGear(), nil, talents)
end

local function Draw(t)
  t:SetTexture("Interface\\AddOns\\TomzopoTools_Export\\Media\\Export")
  t:SetVertexColor(0.45, 0.45, 0.45) -- white art, brought down to the settings gear's grey
end

local module = { order = 3 }

function module.Create(f)
  if not core.HasGearSet() then return end
  f.export = core.IconButton(f, "Export this list to WowSims", Draw, ns.ExportShown)
  f.export:SetPoint("RIGHT", f.settings, "LEFT", -4, 0)
end

core.RegisterModule(module)

-- On the page with the character's gear only, in the strip above it, level with the window's own icons.
local button
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_ENTERING_WORLD")
loader:SetScript("OnEvent", function()
  if button or not CharacterFrame then return end
  button = core.IconButton(PaperDollFrame or CharacterFrame, "Export your gear and talents to WowSims", Draw, ns.ExportWorn)
  button:SetPoint("TOPRIGHT", CharacterFrame, "TOPRIGHT", -10, -31)
  button:SetFrameLevel(CharacterFrame:GetFrameLevel() + 10)
  ns.wornButton = button
end)
