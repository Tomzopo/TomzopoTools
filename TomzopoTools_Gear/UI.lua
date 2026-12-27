local _, ns = ...
local core = TomzopoTools

local LEFT, RIGHT, BOTTOM = { 1, 2, 3, 15, 5, 4, 19, 9 }, { 10, 6, 7, 8, 11, 12, 13, 14 }, { 16, 17, 18 }
local CHECK, CROSS, ROW_H, ROW_INSET = core.CHECK, core.CROSS, core.ROW_H, core.ROW_INSET
local FLYOUT_ROWS = 11
local TIER_W, BUDGET_W = 88, 72 -- the tier and budget dropdowns
local REP_W, REP_BESIDE_W = 138, 102 -- the reputation dropdown, and on the sheet, where its label is shorter
local SLOT_INSET = 2 -- like ROW_INSET, for the bigger slots

local module = { id = "gear", name = "Gear", icon = "Interface\\Icons\\INV_Chest_Plate16", order = 1, credit = "Gear sets", Init = ns.InitDB, Scan = ns.ScanAll }
local f                                    -- main window, the core's
local class, spec, version, set, key       -- current selection; spec and version are the ones in ns.Classes here
local listed                               -- the list picked; set is this, or its tier, cheap or reputation version
local entries = {}
local hidden = {}                          -- slots taken off the model
local expanded = {}                        -- slots opened in the item list
local slotButtons = {}
local redress                              -- an item the model needs has loaded

local function CosmeticKey()
  local k = ""
  for _, e in ipairs(entries) do if e.cosmetic then k = k .. e.slot .. ":" .. (e.id or 0) .. " " end end
  return k
end

---------------------------------------------------------------- model
-- keep: leave the character turned as it is. pSlot, pID: an item to preview.
local function Dress(keep, pSlot, pID)
  f.cosmeticKey = CosmeticKey()
  local m = f.model
  if not keep then m:SetUnit("player") end
  m:Undress()
  for _, e in ipairs(entries) do
    local id, show = e.id, not hidden[e.slot]
    if pSlot then
      if e.slot == pSlot then id, show = pID, true
      elseif pSlot == 18 and (e.slot == 16 or e.slot == 17) then show = false
      elseif (pSlot == 16 or pSlot == 17) and e.slot == 18 then show = false end
    end
    if id then
      core.LoadItem(id, function() redress = true end)
      if show then
        m:TryOn("item:" .. id, e.slot == 16 and "MAINHANDSLOT" or e.slot == 17 and "SECONDARYHANDSLOT" or nil)
      end
    end
  end
end

local function ResetHidden()
  wipe(hidden)
  if class == "HUNTER" then hidden[16], hidden[17] = true, true else hidden[18] = true end
end

local function ToggleOnModel(slot)
  hidden[slot] = not hidden[slot] or nil
  if not hidden[slot] then -- melee and ranged weapons can't be shown together
    if slot == 18 then hidden[16], hidden[17] = true, true
    elseif slot == 16 or slot == 17 then hidden[18] = true end
  end
  Dress(true)
  core.Refresh()
end

---------------------------------------------------------------- editing slots
local function SetSlot(slot, id) -- 0 empties the slot, nil restores the original
  ns.SetSlotItem(key, set, slot, id)
  core.Refresh()
  Dress(true)
end

local function AssignItem(slot, id)
  if not id or not C_Item.GetItemInfoInstant(id) then return core.Print("I don't recognise that item.") end
  if not ns.FitsSlot(id, slot) then return core.Print("That item doesn't go in the " .. ns.SLOT_INFO[slot][2]:lower() .. " slot.") end
  SetSlot(slot, id)
end

local function PopupAccept(dialog, slot)
  local text = core.PopupEditBox(dialog):GetText() or ""
  AssignItem(slot, tonumber(text:match("item:(%d+)") or text:match("(%d+)")))
end
StaticPopupDialogs["TOMZOPOTOOLS_SET_ITEM"] = {
  text = "Item for %s:\nshift-click an item, or type its ID.",
  button1 = ACCEPT, button2 = CANCEL, hasEditBox = true, editBoxWidth = 260, maxLetters = 0,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  OnShow = function(self) core.PopupEditBox(self):SetText(""); core.PopupEditBox(self):SetFocus() end,
  OnAccept = function(self, slot) PopupAccept(self, slot) end,
  EditBoxOnEnterPressed = function(self)
    local dialog = self:GetParent()
    PopupAccept(dialog, dialog.data)
    dialog:Hide()
  end,
  EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
}
local function AskForItem(slot) StaticPopup_Show("TOMZOPOTOOLS_SET_ITEM", ns.SLOT_INFO[slot][2], nil, slot) end

local function Source()
  return (version.credit or "WowSims"):match("from (.-) by ") or "WowSims", set.url or core.SimPage(core.selected.spec)
end

local function ExportGear(what, gear, settings)
  local url = ns.SimLink(core.selected.spec, gear, settings)
  if not url then return core.Print("There are no items to export.") end
  core.ShowLink("WowSims: " .. what, url)
end
local function OpenExportMenu(owner)
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle("Export to WowSims")
    root:CreateButton("This list", function()
      ExportGear(spec.name .. ", " .. (version.name == "Standard" and "" or version.name .. ", ") .. ns.ListName(set), ns.ListGear(key, set), set.settings)
    end)
    if class == core.PlayerClass() then
      root:CreateButton("What I'm wearing", function() ExportGear("your gear as " .. spec.name, ns.WornGear()) end)
    end
    root:CreateTitle("Where this list is from")
    root:CreateButton((Source()), function() core.ShowLink(Source()) end)
  end)
end

local function OnLinkInserted(link)
  local _, dialog = StaticPopup_Visible("TOMZOPOTOOLS_SET_ITEM")
  if dialog and type(link) == "string" and link:find("item:") then
    core.PopupEditBox(dialog):SetText(link:match("item:(%d+)") or "")
  end
end
if HandleModifiedItemClick then hooksecurefunc("HandleModifiedItemClick", OnLinkInserted) end

local function OptionsFor(e)
  if e.cosmetic then return ns.GetCosmeticOptions(e.slot, e.id) end
  return ns.GetAlternatives(spec, set, e.slot, e.id)
end

local function OpenMenu(owner, e)
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(ns.SLOT_INFO[e.slot][2])
    if e.id then
      root:CreateButton(hidden[e.slot] and "Show on model" or "Hide on model", function() ToggleOnModel(e.slot) end)
      if e.status ~= "owned" then
        if e.status then
          root:CreateButton("Mark as not collected", function() ns.SetManual(e.id, false); core.Refresh() end)
        else
          root:CreateButton("Mark as collected", function() ns.SetManual(e.id, true); core.Refresh() end)
        end
      end
    end
    root:CreateButton("Choose another item...", function() AskForItem(e.slot) end)
    if e.id then root:CreateButton("Clear slot", function() SetSlot(e.slot, 0) end) end
    if e.cosmetic and e.custom then
      root:CreateButton("Use what I'm wearing", function() SetSlot(e.slot, nil) end)
    elseif e.custom and set.items[e.slot] then
      root:CreateButton("Restore original item", function() SetSlot(e.slot, nil) end)
    end
  end)
end

---------------------------------------------------------------- tooltip
local STATUS_TEXT = {
  owned = { "Collected", 0.1, 1, 0.1 },
  seen = { "Collected earlier (not in your bags or bank now)", 0.1, 1, 0.1 },
  manual = { "Marked as collected", 0.1, 1, 0.1 },
}
local function ItemTooltip(owner, id, status, hint, suffix, enchant)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetItemByID(id)
  GameTooltip:AddLine(" ")
  if suffix then GameTooltip:AddLine("WowSims uses the version " .. suffix, 1, 0.82, 0) end
  if enchant then GameTooltip:AddLine(enchant[2] .. ": " .. enchant[1], 0.12, 0.9, 0.12, true) end
  local _, _, src = ns.ItemText(id)
  if src ~= "" then GameTooltip:AddLine(src, 1, 0.82, 0, true) end
  local s = STATUS_TEXT[status] or { "Not collected", 1, 0.25, 0.25 }
  GameTooltip:AddLine(s[1], s[2], s[3], s[4])
  GameTooltip:AddLine(hint, 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

local function ReceiveCursor(self)
  local kind, id = GetCursorInfo()
  if kind ~= "item" or not self.entry then return false end
  ClearCursor()
  AssignItem(self.entry.slot, id)
  return true
end

---------------------------------------------------------------- rows, for the item list and the flyout
-- A row shows a slot (row.entry), one of its other options (row.entry and row.alt),
-- or "choose another item" (row.action). In the item list a slot's row ends with its
-- enchant, and the plus shows on hover. Ticks and crosses sit on the icon they are about.
local function RowClick(self, button)
  local e = self.entry
  if not e or ReceiveCursor(self) or core.LinkClicked(self.alt or e.id) then return end
  if self.action then return AskForItem(e.slot) end
  if self.alt then
    if button == "LeftButton" then SetSlot(e.slot, self.alt) end
    return
  end
  if button == "RightButton" then return OpenMenu(self, e) end
  if self.inFlyout then return end
  expanded[e.slot] = not expanded[e.slot] or nil
  core.Refresh()
end

local function RowEnter(self)
  local e = self.entry
  if self.canExpand then self.arrow:Show() end
  if not e or self.action then return end
  if self.alt then
    ItemTooltip(self, self.alt, ns.GetStatus(self.alt), "Click to use this instead.")
    if f.left:IsShown() then Dress(true, e.slot, self.alt); self.previewing = true end
  elseif e.id then
    ItemTooltip(self, e.id, e.status, self.inFlyout and "Right-click for options." or "Click for alternatives. Right-click for options.", e.suffix, e.enchant)
  end
end

local function RowLeave(self)
  if self.previewing then self.previewing = nil; Dress(true) end
end

local function EnchantEnter(self)
  local e = self:GetParent().entry
  if not (e and e.enchant) then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText(e.enchant[2])
  GameTooltip:AddLine(e.enchant[1], 0.12, 0.9, 0.12, true)
  if e.enchanted then GameTooltip:AddLine("Your " .. ns.ItemText(e.id) .. " has it", 0.1, 1, 0.1)
  else GameTooltip:AddLine("Not on your " .. ns.ItemText(e.id) .. " yet", 1, 0.25, 0.25) end
  GameTooltip:Show()
end

-- The game's own icon, which is the same for most enchanting spells.
local function EnchantIcon(enchant)
  if enchant.item then return C_Item.GetItemIconByID(enchant.item) end
  return (C_Spell.GetSpellTexture(enchant.spell)) or "Interface\\Icons\\Spell_Holy_GreaterHeal"
end

-- The enchant at the end of a slot's row. Clicks go through to the row.
local function CreateEnchant(row)
  local b = CreateFrame("Frame", nil, row)
  b:SetSize(24, 24)
  b:SetPoint("RIGHT", -8, 0)
  b:SetScript("OnEnter", EnchantEnter)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetMouseClickEnabled(false)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", ROW_INSET, -ROW_INSET)
  b.icon:SetPoint("BOTTOMRIGHT", -ROW_INSET, ROW_INSET)
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.border = b:CreateTexture(nil, "OVERLAY")
  b.border:SetTexture("Interface\\Common\\WhiteIconFrame")
  b.border:SetAllPoints()
  b.border:SetVertexColor(0.5, 0.5, 0.5)
  b.mark = core.CornerMark(b, b.border)
  return b
end

local function CreateRow(parent, i)
  local r = core.CreateRow(parent, i)
  r.enchant = CreateEnchant(r)
  r:SetScript("OnClick", RowClick)
  r:SetScript("OnReceiveDrag", ReceiveCursor)
  r:SetScript("OnEnter", RowEnter)
  r:HookScript("OnLeave", RowLeave)
  return r
end
local function CreateFlyoutRow(parent, i)
  local r = CreateRow(parent, i)
  r.inFlyout = true
  return r
end

-- line: { entry, alt, action, canExpand }.
local function FillRow(r, line)
  local e, alt, action = line.entry, line.alt, line.action
  r.entry, r.alt, r.action = e, alt, action
  local id = not action and (alt or e.id) or nil
  local status = id and (alt and ns.GetStatus(alt) or not alt and e.status) or nil
  local nested = (alt or action) and not r.inFlyout
  core.PlaceRowIcon(r, nested)
  local slotRow = not r.inFlyout and not nested
  local enchant = slotRow and e.enchant or nil
  r.enchant:SetShown(enchant ~= nil)
  if enchant then
    r.enchant.icon:SetTexture(EnchantIcon(enchant))
    r.enchant.icon:SetDesaturated(not e.enchanted)
    r.enchant.mark:SetTexture(e.enchanted and CHECK or CROSS)
  end
  r.arrow:SetPoint("RIGHT", slotRow and -40 or 10, 0) -- text ends at the plus; rows without one get the room
  r.line:SetShown(slotRow and e.slot ~= ns.SLOT_ORDER[1])
  if nested then r.tint:SetColorTexture(0.35, 0.6, 1, 0.08)
  elseif slotRow and status and (not enchant or e.enchanted) then r.tint:SetColorTexture(0.1, 0.8, 0.2, 0.18) -- complete
  elseif r.inFlyout and not alt and not action then r.tint:SetColorTexture(1, 0.82, 0, 0.12)
  else r.tint:SetColorTexture(1, 1, 1, r.inFlyout and 0.03 or 0) end
  r.icon:SetShown(id ~= nil or action ~= nil)
  r.border:SetShown(id ~= nil)
  r.mark:SetShown(id ~= nil)
  core.SetRowOpen(r, line.canExpand, expanded[e.slot])
  if id then
    local name, quality, src = ns.ItemText(id)
    r.icon:SetTexture(C_Item.GetItemIconByID(id))
    r.icon:SetDesaturated(not status)
    r.name:SetText(not alt and e.suffix and (name .. " " .. e.suffix) or name)
    r.name:SetTextColor(core.QualityColor(quality))
    r.border:SetVertexColor(core.QualityColor(quality))
    if src == "" then
      src = e.cosmetic and (status and "Collected" or "Not collected") or not alt and e.custom and "Added by you" or "Source unknown"
    end
    r.source:SetText(src)
    r.mark:SetTexture(status and CHECK or CROSS)
  elseif action then
    r.icon:SetTexture("Interface\\PaperDollInfoFrame\\Character-Plus")
    r.icon:SetDesaturated(false)
    r.name:SetText("Choose another item...")
    r.name:SetTextColor(0.4, 0.75, 1)
    r.source:SetText("By link or item ID")
  else
    r.name:SetText(ns.SLOT_INFO[e.slot][2])
    r.name:SetTextColor(0.5, 0.5, 0.5)
    r.source:SetText("Empty")
  end
  r:Show()
end

---------------------------------------------------------------- flyout: a slot's options, beside the dressing room
local function CloseFlyout()
  if f.flyout then f.flyout.slot = nil; f.flyout:Hide() end
end

local function CreateFlyout()
  local p = CreateFrame("Frame", nil, f)
  p:Hide()
  p:SetWidth(290)
  p:SetFrameStrata("DIALOG")
  p:EnableMouse(true)
  p:SetClampedToScreen(true)
  local edge = p:CreateTexture(nil, "BACKGROUND", nil, -2)
  edge:SetPoint("TOPLEFT", -1, 1)
  edge:SetPoint("BOTTOMRIGHT", 1, -1)
  edge:SetColorTexture(0.55, 0.45, 0.2, 1)
  local bg = p:CreateTexture(nil, "BACKGROUND", nil, -1)
  bg:SetAllPoints()
  bg:SetColorTexture(0.06, 0.06, 0.08, 1)
  p.title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  p.title:SetPoint("TOPLEFT", 10, -9)
  p.close = CreateFrame("Button", nil, p, "UIPanelCloseButton")
  p.close:SetPoint("TOPRIGHT", 0, 0)
  p.close:SetScript("OnClick", function() CloseFlyout(); core.Refresh() end)
  p.list = core.CreateRowList(p, CreateFlyoutRow, FillRow)
  p.list:SetPoint("TOPLEFT", 6, -28)
  p.list:SetPoint("BOTTOMRIGHT", -20, 34)
  p.show = core.TextButton(p, 130, function() if p.slot then ToggleOnModel(p.slot) end end)
  p.show:SetPoint("BOTTOMLEFT", 8, 8)
  p.reset = core.TextButton(p, 130, function() if p.slot then SetSlot(p.slot, nil) end end)
  p.reset:SetPoint("BOTTOMRIGHT", -8, 8)
  f.flyout = p
end

local function DrawFlyout()
  local p = f.flyout
  local e
  for _, entry in ipairs(entries) do if entry.slot == p.slot then e = entry end end
  if not e or not f.left:IsShown() then return CloseFlyout() end
  local lines = { { entry = e } }
  for _, id in ipairs(OptionsFor(e)) do lines[#lines + 1] = { entry = e, alt = id } end
  lines[#lines + 1] = { entry = e, action = true }
  p.title:SetText(ns.SLOT_INFO[e.slot][2] .. (#lines > 2 and "  |cff808080" .. (#lines - 2) .. (e.cosmetic and " others" or " alternatives") .. "|r" or ""))
  p.show:SetText(hidden[e.slot] and "Show on model" or "Hide on model")
  p.show:SetEnabled(e.id ~= nil)
  p.reset:SetText(e.cosmetic and "Use worn" or "Restore original")
  p.reset:SetEnabled(e.custom and (e.cosmetic or set.items[e.slot] ~= nil) and true or false)
  p:SetHeight(math.min(#lines, FLYOUT_ROWS) * ROW_H + 64)
  p:ClearAllPoints()
  -- clear of the model, so previews stay visible
  p:SetPoint("TOPLEFT", f.left, "TOPRIGHT", 16, 0)
  p.list:SetLines(lines)
  p:Show()
end

---------------------------------------------------------------- dressing room slots
local function SlotClick(self, button)
  local e = self.entry
  if not e or ReceiveCursor(self) or core.LinkClicked(e.id) then return end
  if button == "RightButton" then return OpenMenu(self, e) end
  if f.flyout.slot == e.slot then
    CloseFlyout()
  elseif not e.id and #OptionsFor(e) == 0 then
    return AskForItem(e.slot)
  else
    f.flyout.slot = e.slot
    f.flyout.list:SetVerticalScroll(0)
  end
  core.Refresh()
end

local function SlotEnter(self)
  local e = self.entry
  if not e then return end
  if e.id then
    return ItemTooltip(self, e.id, e.status, "Click for " .. (e.cosmetic and "more choices" or "alternatives") .. ". Right-click for options.", e.suffix, e.enchant)
  end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText(ns.SLOT_INFO[e.slot][2])
  GameTooltip:AddLine("Empty. Click to choose an item.", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

local function CreateSlot(parent, slot)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(38, 38)
  b.empty = b:CreateTexture(nil, "BACKGROUND")
  b.empty:SetAllPoints()
  local ok, _, tex = pcall(GetInventorySlotInfo, ns.SLOT_INFO[slot][1])
  b.empty:SetTexture(ok and tex or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", SLOT_INSET, -SLOT_INSET)
  b.icon:SetPoint("BOTTOMRIGHT", -SLOT_INSET, SLOT_INSET)
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.border = b:CreateTexture(nil, "OVERLAY")
  b.border:SetTexture("Interface\\Common\\WhiteIconFrame")
  b.border:SetAllPoints()
  b.open = b:CreateTexture(nil, "OVERLAY", nil, 6) -- glow while its flyout is open
  b.open:SetTexture("Interface\\Buttons\\CheckButtonHilight")
  b.open:SetBlendMode("ADD")
  b.open:SetAllPoints()
  b.mark = b:CreateTexture(nil, "OVERLAY", nil, 7)
  b.mark:SetSize(18, 18)
  b.mark:SetPoint("BOTTOMRIGHT", 5, -5)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", SlotClick)
  b:SetScript("OnReceiveDrag", ReceiveCursor)
  b:SetScript("OnEnter", SlotEnter)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  slotButtons[slot] = b
  return b
end

---------------------------------------------------------------- the lists: which one, and which version of it
-- Magtheridon for raid gear, standing in for Umbrinoth of the Barrow Deeps, who has no icon; General
-- Drakkisath for gear from before the raids; and a coin for the cheap versions.
local RAIDS = { "Hyjal Summit", "Barrow Deeps", "Onyxia's Lair" }
local function HasRaidGear(list)
  for _, id in pairs(list.items) do
    for _, raid in ipairs(RAIDS) do if ns.Items[id][3]:find(raid, 1, true) then return true end end
  end
  return next(list.items) == nil -- a blank list is the player's to fill
end
local function ListLabel(list)
  local icon = "Interface\\Icons\\Achievement_Boss_GeneralDrakkisath"
  if list.name == "BiS" and HasRaidGear(list) then icon = "Interface\\Icons\\Achievement_Boss_Magtheridon" end
  return "|T" .. icon .. ":18:18:0:0:64:64:5:59:5:59|t " .. ns.ListName(list)
end

local function RepName(darkspear)
  if not darkspear then return "Alterac Valley" end
  return UnitFactionGroup("player") == "Alliance" and "Theramore" or "Darkspear"
end

-- Full window: list, version, then tier, budget and reputation, the first two under class and spec. On
-- the sheet one dropdown picks version and list, and gives up room for tier or reputation; budget goes
-- beside the spec. Those three show only on lists that have such versions, and reputation not on cheap ones.
function module.Header(docked)
  if not listed then return end
  local tier = listed.tier ~= nil
  local cheap, cheapName = ns.CheapList(version, listed)
  local isCheap = cheap ~= nil and TomzopoToolsGearCharDB.cheap == true
  local rep = not isCheap and ns.RepList(version, listed) ~= nil
  if docked then -- beside the view button
    f.specDropdown:SetWidth(core.BESIDE_W - 190 - (cheap and BUDGET_W or 0))
  else -- the list goes left of the version
    f.dropdown:SetPoint("TOPLEFT", 246, -58)
    f.heading:SetPoint("TOPLEFT", 250, -64)
  end
  f.budget:SetShown(cheap ~= nil)
  core.SetDropdownText(f.budget, isCheap and cheapName or "Max")
  f.rep:SetShown(rep)
  local repW = docked and REP_BESIDE_W or REP_W
  f.rep:SetWidth(repW)
  core.SetDropdownText(f.rep, docked and not TomzopoToolsGearCharDB.darkspear and "Alterac" or RepName(TomzopoToolsGearCharDB.darkspear))
  local after = f.dropdown -- each goes right of the one before
  local function Place(dropdown)
    dropdown:ClearAllPoints()
    if after:IsShown() then dropdown:SetPoint("LEFT", after, "RIGHT", 6, 0) else dropdown:SetPoint("TOPLEFT", 246, -58) end
    after = dropdown
  end
  if tier then Place(f.tier) end
  if docked then
    f.budget:ClearAllPoints()
    f.budget:SetPoint("LEFT", f.specDropdown, "RIGHT", 4, 0)
  elseif cheap then Place(f.budget) end
  if rep then Place(f.rep) end
  f.tier:SetShown(tier)
  core.SetDropdownText(f.tier, TomzopoToolsGearCharDB.tier and "Tier set" or "No tier")
  f.lists:SetShown(not docked)
  core.SetDropdownText(f.lists, ListLabel(listed))
  if docked then
    f.dropdown:SetWidth(core.BESIDE_W - 138 - (tier and TIER_W + 6 or 0) - (rep and repW + 6 or 0))
    core.SetDropdownText(f.dropdown, version.name == "Standard" and ns.ListName(listed) or version.name .. ": " .. ns.ListName(listed))
  end
end

-- i: its place in ns.BaseLists. keep: another version of the same list, so leave the model and open slots as they are.
local function UseList(i, keep)
  local lists = ns.BaseLists(version)
  listed = lists[i] or lists[1]
  set = TomzopoToolsGearCharDB.tier and listed.tier or TomzopoToolsGearCharDB.cheap and ns.CheapList(version, listed)
    or TomzopoToolsGearCharDB.darkspear and ns.RepList(version, listed) or listed
  key = ns.SetKey(class, spec, version, set)
  TomzopoToolsGearCharDB.list[core.PlaceKey()] = listed.name
  if not keep then
    ResetHidden()
    wipe(expanded)
    CloseFlyout()
  end
  entries = ns.BuildEntries(key, set)
  Dress(keep)
end
local function PickList(i, keep)
  UseList(i, keep)
  core.PlaceHeader()
  core.Refresh()
end

-- The list stays the same across classes, specs and versions, where they have it.
function module.Select()
  class = core.selected.class
  spec = core.Named(ns.Classes[class], core.selected.spec.name)
  version = core.Named(spec.versions, core.selected.version.name)
  local atlas = "dressingroom-background-" .. class:lower()
  if core.HasAtlas(atlas) then f.modelBG:SetAtlas(atlas) else f.modelBG:SetColorTexture(0.05, 0.05, 0.07, 1) end
  UseList(select(2, core.Named(ns.BaseLists(version), TomzopoToolsGearCharDB.list[core.PlaceKey()])))
end

-- There's no list dropdown on the sheet: the version's menu picks the list too.
function module.VersionMenu(root, v)
  for _, s in ipairs(ns.BaseLists(core.Named(spec.versions, v.name))) do
    root:CreateRadio(ListLabel(s), function() return listed == s end, function()
      TomzopoToolsGearCharDB.list[core.PlaceKey()] = s.name
      core.Select(class, spec.name, v.name)
    end)
  end
end

function module.Credit() return version.credit end
module.Source = Source

local function CreateSelectors()
  f.lists = core.CreateDropdown(f, 170)
  f.lists:SetPoint("TOPLEFT", 68, -58)
  f.lists:SetupMenu(function(_, root)
    for i, s in ipairs(version and ns.BaseLists(version) or {}) do
      root:CreateRadio(ListLabel(s), function() return listed == s end, function() PickList(i) end)
    end
  end)
  -- A choice between versions of a list, kept for the character under a key: off (nil) or on.
  local function VariantDropdown(key, width, names)
    local dropdown = core.CreateDropdown(f, width)
    dropdown:SetupMenu(function(_, root)
      local off, on = names()
      for _, choice in ipairs({ { off }, { on, true } }) do
        root:CreateRadio(choice[1], function() return TomzopoToolsGearCharDB[key] == choice[2] end, function()
          TomzopoToolsGearCharDB[key] = choice[2]
          local _, index = core.Named(ns.BaseLists(version), listed.name)
          PickList(index, true)
        end)
      end
    end)
    return dropdown
  end
  f.tier = VariantDropdown("tier", TIER_W, function() return "No tier", "Tier set" end)
  f.budget = VariantDropdown("cheap", BUDGET_W, function()
    return "Max", listed and select(2, ns.CheapList(version, listed)) or "Cheap"
  end)
  f.rep = VariantDropdown("darkspear", REP_W, function() return RepName(false), RepName(true) end)
end

---------------------------------------------------------------- the tab
function module.Create(window)
  f = window
  CreateSelectors()
  f.viewButton = core.TextButton(f, 104, function()
    TomzopoToolsGearDB.dockView = TomzopoToolsGearDB.dockView ~= "list" and "list" or nil
    CloseFlyout()
    core.ApplyLayout()
    Dress()
    core.Refresh()
  end)
  f.viewButton:SetPoint("TOPRIGHT", -10, -30)
  f.export = core.IconButton(f, "Export", function(t)
    t:SetTexture("Interface\\AddOns\\TomzopoTools_Gear\\Media\\Export")
    t:SetVertexColor(0.45, 0.45, 0.45) -- white art, brought down to the gear's own grey
  end, function(self) OpenExportMenu(self) end)
  f.export:SetPoint("RIGHT", f.settings, "LEFT", -4, 0)

  local left = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
  f.left = left
  left:SetPoint("TOPLEFT", 10, -core.TOP)
  left:SetPoint("BOTTOMLEFT", 10, core.FOOT)
  f.modelBG = left:CreateTexture(nil, "BACKGROUND", nil, 2)
  f.modelBG:SetPoint("TOPLEFT", 4, -4)
  f.modelBG:SetPoint("BOTTOMRIGHT", -4, 4)
  f.model = CreateFrame("DressUpModel", nil, left, "ModelWithControlsTemplate")
  f.model:SetPoint("TOPLEFT", 54, -8)
  f.model:SetPoint("BOTTOMRIGHT", -54, 58)
  for _, column in ipairs({ LEFT, RIGHT, BOTTOM }) do
    for _, slot in ipairs(column) do CreateSlot(left, slot) end
  end
  CreateFlyout()

  local list = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
  f.list = list
  f.rows = core.CreateRowList(list, CreateRow, FillRow)
  f.rows:SetPoint("TOPLEFT", 6, -6)
  f.rows:SetPoint("BOTTOMRIGHT", -20, 6)
end

-- Full window: dressing room and list side by side. On the sheet: one at a time.
function module.Layout(shown, docked, w, h)
  local listOnly = docked and TomzopoToolsGearDB.dockView == "list"
  f.left:SetWidth(docked and w - 20 or 390)
  f.viewButton:SetShown(docked and shown)
  f.viewButton:SetText(listOnly and "Dressing room" or "Item list")
  f.left:SetShown(shown and not listOnly)
  f.list:SetShown(shown and (listOnly or not docked))
  f.list:ClearAllPoints()
  if docked then f.list:SetPoint("TOPLEFT", 10, -core.TOP) else f.list:SetPoint("TOPLEFT", f.left, "TOPRIGHT", 6, 0) end
  f.list:SetPoint("BOTTOMRIGHT", -10, core.FOOT)

  local step = math.min(50, math.floor((h - core.TOP - core.FOOT - 14) / 8))
  local size, top = math.min(38, step - 3), step < 50 and -8 or -14
  local n = 0
  for _, slot in ipairs(LEFT) do
    local b = slotButtons[slot]
    local show = not ns.COSMETIC[slot] or TomzopoToolsGearCharDB.showCosmetic
    b:SetShown(show)
    b:SetSize(size, size)
    b:ClearAllPoints()
    if show then
      b:SetPoint("TOPLEFT", 12, top - n * step)
      n = n + 1
    end
  end
  for i, slot in ipairs(RIGHT) do
    local b = slotButtons[slot]
    b:SetSize(size, size)
    b:ClearAllPoints()
    b:SetPoint("TOPRIGHT", -12, top - (i - 1) * step)
  end
  for i, slot in ipairs(BOTTOM) do
    local b = slotButtons[slot]
    b:SetSize(size, size)
    b:ClearAllPoints()
    b:SetPoint("BOTTOM", (i - 2) * (size + 12), 12)
  end
end

---------------------------------------------------------------- drawing
function module.Refresh()
  local have, total
  entries, have, total = ns.BuildEntries(key, set)
  if redress or CosmeticKey() ~= f.cosmeticKey then redress = false; Dress(true) end

  local lines = {}
  for _, e in ipairs(entries) do
    local b = slotButtons[e.slot]
    b.entry = e
    b.empty:SetShown(e.id == nil) -- it would show around the icon
    b.icon:SetShown(e.id ~= nil)
    b.border:SetShown(e.id ~= nil)
    b.mark:SetShown(e.id ~= nil and not e.cosmetic)
    b.open:SetShown(f.flyout.slot == e.slot)
    if e.id then
      local _, quality = ns.ItemText(e.id)
      b.icon:SetTexture(C_Item.GetItemIconByID(e.id))
      b.icon:SetDesaturated(not e.status)
      b.icon:SetAlpha(hidden[e.slot] and 0.45 or 1)
      b.border:SetVertexColor(core.QualityColor(quality))
      b.mark:SetTexture(e.status and CHECK or CROSS)
    end
    if not e.cosmetic then
      local options = OptionsFor(e)
      lines[#lines + 1] = { entry = e, canExpand = true }
      if expanded[e.slot] then
        for _, id in ipairs(options) do lines[#lines + 1] = { entry = e, alt = id } end
        lines[#lines + 1] = { entry = e, action = true }
      end
    end
  end
  f.rows:SetLines(lines)
  if f.flyout.slot then DrawFlyout() end

  core.SetProgress(have, total, total > 0 and (have .. " / " .. total .. " collected") or "Blank: click a slot to add items")
end

function module.Show() Dress() end
module.Hide = CloseFlyout

function module.Settings(Header, Check)
  Header("Dressing room")
  Check(TomzopoToolsGearCharDB, "showCosmetic", "Shirt and tabard slots",
    "Adds your shirt and tabard to the dressing room. To hide just one of them for now, right-click its slot. "
    .. "Saved for this character only.", function() core.ApplyLayout(); core.Refresh() end)
end

core.RegisterModule(module)
