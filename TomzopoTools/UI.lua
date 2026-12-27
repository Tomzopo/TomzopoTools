local _, ns = ...

local CLASS_ORDER = { "DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }
local LEFT, RIGHT, BOTTOM = { 1, 2, 3, 15, 5, 4, 19, 9 }, { 10, 6, 7, 8, 11, 12, 13, 14 }, { 16, 17, 18 }
local CHECK, CROSS = "Interface\\RaidFrame\\ReadyCheck-Ready", "Interface\\RaidFrame\\ReadyCheck-NotReady"
local ROW_H, FLYOUT_ROWS = 28, 11
local FULL_W, FULL_H, BESIDE_W, BESIDE_MIN_H = 780, 612, 410, 464
local TIER_W, BUDGET_W = 88, 72 -- the tier and budget dropdowns
local REP_W, REP_BESIDE_W = 138, 102 -- the reputation dropdown, and on the sheet, where its label is shorter
-- The border's line runs just inside its texture and cuts the corners, so icons sit this far in.
local ROW_INSET, SLOT_INSET = 1.25, 2
local TOP, FOOT = 90, 28 -- heights of the header and footer around the panels

local f                                    -- main window
local class, spec, version, set, key       -- current selection
local listed                               -- the list picked; set is this, or its tier, cheap or reputation version
local page = "gear"                        -- or "consumes": the tab on the right of the window
local entries = {}
local hidden = {}                          -- slots taken off the model
local expanded = {}                        -- slots opened in the item list, and in the consumables
local slotButtons = {}
-- "float": the full window. "beside": next to the character sheet, own class only.
local mode = "float"
local function Docked() return mode ~= "float" end
local CreateConsumes, DrawConsumes         -- further down, with the consumables

local function HasAtlas(name) return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil end
local function ClassName(c) return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c] or c end
local function QualityColor(q)
  local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
  if c then return c.r, c.g, c.b end
  return 1, 1, 1
end
local function PlayerClass()
  local _, c = UnitClass("player")
  return ns.Classes[c] and c or "DRUID"
end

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
  ns.waiting = {}
  for _, e in ipairs(entries) do
    local id, show = e.id, not hidden[e.slot]
    if pSlot then
      if e.slot == pSlot then id, show = pID, true
      elseif pSlot == 18 and (e.slot == 16 or e.slot == 17) then show = false
      elseif (pSlot == 16 or pSlot == 17) and e.slot == 18 then show = false end
    end
    if id then
      if not C_Item.IsItemDataCachedByID(id) then
        ns.waiting[id] = true
        C_Item.RequestLoadItemDataByID(id)
      end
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
  ns.Refresh()
end

---------------------------------------------------------------- editing slots
local function SetSlot(slot, id) -- 0 empties the slot, nil restores the original
  ns.SetSlotItem(key, set, slot, id)
  ns.Refresh()
  Dress(true)
end

local function AssignItem(slot, id)
  if not id or not C_Item.GetItemInfoInstant(id) then return ns.Print("I don't recognise that item.") end
  if not ns.FitsSlot(id, slot) then return ns.Print("That item doesn't go in the " .. ns.SLOT_INFO[slot][2]:lower() .. " slot.") end
  SetSlot(slot, id)
end

local function PopupEditBox(dialog) return dialog.GetEditBox and dialog:GetEditBox() or dialog.editBox or dialog.EditBox end
local function PopupAccept(dialog, slot)
  local text = PopupEditBox(dialog):GetText() or ""
  AssignItem(slot, tonumber(text:match("item:(%d+)") or text:match("(%d+)")))
end
StaticPopupDialogs["TOMZOPOTOOLS_SET_ITEM"] = {
  text = "Item for %s:\nshift-click an item, or type its ID.",
  button1 = ACCEPT, button2 = CANCEL, hasEditBox = true, editBoxWidth = 260, maxLetters = 0,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  OnShow = function(self) PopupEditBox(self):SetText(""); PopupEditBox(self):SetFocus() end,
  OnAccept = function(self, slot) PopupAccept(self, slot) end,
  EditBoxOnEnterPressed = function(self)
    local dialog = self:GetParent()
    PopupAccept(dialog, dialog.data)
    dialog:Hide()
  end,
  EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
}
local function AskForItem(slot) StaticPopup_Show("TOMZOPOTOOLS_SET_ITEM", ns.SLOT_INFO[slot][2], nil, slot) end

-- Addons can't open a browser or reach the clipboard, so links are shown ready to copy.
local function FillLink(box, url)
  box:SetText(url)
  box:SetCursorPosition(0) -- so the box shows the start of a long link
  box:HighlightText()
end
StaticPopupDialogs["TOMZOPOTOOLS_LINK"] = {
  text = "%s\n\nPress " .. (IsMacClient and IsMacClient() and "Cmd" or "Ctrl") .. "+C to copy the link, then paste it into your browser.",
  button1 = CLOSE or "Close", hasEditBox = true, editBoxWidth = 320, maxLetters = 0,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  OnShow = function(self, url)
    local box = PopupEditBox(self)
    box:SetFocus()
    FillLink(box, url or self.data or "")
  end,
  EditBoxOnTextChanged = function(self) -- typing over it puts the link back
    local url = self:GetParent().data
    if url and self:GetText() ~= url then FillLink(self, url) end
  end,
  EditBoxOnEnterPressed = function(self) self:GetParent():Hide() end,
  EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
}
local function ShowLink(title, url)
  StaticPopup_Hide("TOMZOPOTOOLS_LINK") -- so a second link replaces the first
  local dialog = StaticPopup_Show("TOMZOPOTOOLS_LINK", title, nil, url)
  if dialog and PopupEditBox(dialog):GetText() ~= url then
    FillLink(PopupEditBox(dialog), url)
  end
end

local function SourceName() return page == "gear" and (version.credit or "WowSims"):match("from (.-) by ") or "WowSims" end
local function ShowSource() ShowLink(SourceName(), page == "gear" and set.url or ns.SimPage(spec)) end

local function ExportGear(what, gear, settings)
  local url = ns.SimLink(spec, gear, settings)
  if not url then return ns.Print("There are no items to export.") end
  ShowLink("WowSims: " .. what, url)
end
local function OpenExportMenu(owner)
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle("Export to WowSims")
    root:CreateButton("This list", function()
      ExportGear(spec.name .. ", " .. (version.name == "Standard" and "" or version.name .. ", ") .. ns.ListName(set), ns.ListGear(key, set), set.settings)
    end)
    if class == PlayerClass() then
      root:CreateButton("What I'm wearing", function() ExportGear("your gear as " .. spec.name, ns.WornGear()) end)
    end
    root:CreateTitle("Where this list is from")
    root:CreateButton(SourceName(), ShowSource)
  end)
end

local function OnLinkInserted(link)
  local _, dialog = StaticPopup_Visible("TOMZOPOTOOLS_SET_ITEM")
  if dialog and type(link) == "string" and link:find("item:") then
    PopupEditBox(dialog):SetText(link:match("item:(%d+)") or "")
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
          root:CreateButton("Mark as not collected", function() ns.SetManual(e.id, false); ns.Refresh() end)
        else
          root:CreateButton("Mark as collected", function() ns.SetManual(e.id, true); ns.Refresh() end)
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

local function LinkClicked(id)
  if not id or not IsModifiedClick() then return false end
  local _, link = C_Item.GetItemInfo(id)
  if link then HandleModifiedItemClick(link) end
  return true
end

---------------------------------------------------------------- rows, for the item list and the flyout
-- A row shows a slot (row.entry), one of its other options (row.entry and row.alt),
-- or "choose another item" (row.action). In the item list a slot's row ends with its
-- enchant, and the plus shows on hover. Ticks and crosses sit on the icon they are about.
local function RowClick(self, button)
  local e = self.entry
  if not e or ReceiveCursor(self) or LinkClicked(self.alt or e.id) then return end
  if self.action then return AskForItem(e.slot) end
  if self.alt then
    if button == "LeftButton" then SetSlot(e.slot, self.alt) end
    return
  end
  if button == "RightButton" then return OpenMenu(self, e) end
  if self.inFlyout then return end
  expanded[e.slot] = not expanded[e.slot] or nil
  ns.Refresh()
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
  GameTooltip:Hide()
  if self.canExpand and self.entry then self.arrow:SetShown(expanded[self.entry.slot] or false) end
  if self.previewing then self.previewing = nil; Dress(true) end
end

local function CornerMark(parent, icon)
  local mark = parent:CreateTexture(nil, "OVERLAY", nil, 7)
  mark:SetSize(14, 14)
  mark:SetPoint("BOTTOMRIGHT", icon, 5, -2)
  return mark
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
  b.mark = CornerMark(b, b.border)
  return b
end

local function CreateRow(parent, i)
  local r = CreateFrame("Button", nil, parent)
  r:SetHeight(ROW_H)
  r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
  r:SetPoint("RIGHT")
  r.tint = r:CreateTexture(nil, "BACKGROUND")
  r.tint:SetAllPoints()
  r.line = r:CreateTexture(nil, "BORDER") -- between slots
  r.line:SetPoint("TOPLEFT")
  r.line:SetPoint("TOPRIGHT")
  r.line:SetHeight(1)
  r.line:SetColorTexture(1, 1, 1, 0.08)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  r.border = r:CreateTexture(nil, "OVERLAY")
  r.border:SetTexture("Interface\\Common\\WhiteIconFrame")
  r.border:SetPoint("TOPLEFT", r.icon, -ROW_INSET, ROW_INSET)
  r.border:SetPoint("BOTTOMRIGHT", r.icon, ROW_INSET, -ROW_INSET)
  r.mark = CornerMark(r, r.border)
  r.enchant = CreateEnchant(r)
  r.arrow = r:CreateTexture(nil, "OVERLAY")
  r.arrow:SetSize(14, 14)
  r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.name:SetPoint("TOPLEFT", r.border, "TOPRIGHT", 10, 0)
  r.name:SetPoint("RIGHT", r.arrow, "LEFT", -4, 0)
  r.name:SetJustifyH("LEFT")
  r.name:SetWordWrap(false)
  r.source = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.source:SetPoint("BOTTOMLEFT", r.border, "BOTTOMRIGHT", 10, 0)
  r.source:SetPoint("RIGHT", r.arrow, "LEFT", -4, 0)
  r.source:SetJustifyH("LEFT")
  r.source:SetWordWrap(false)
  r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnClick", RowClick)
  r:SetScript("OnReceiveDrag", ReceiveCursor)
  r:SetScript("OnEnter", RowEnter)
  r:SetScript("OnLeave", RowLeave)
  return r
end

local function FillRow(r, e, alt, action, canExpand)
  r.entry, r.alt, r.action, r.canExpand = e, alt, action, canExpand
  local id = not action and (alt or e.id) or nil
  local status = id and (alt and ns.GetStatus(alt) or not alt and e.status) or nil
  local nested = (alt or action) and not r.inFlyout
  r.icon:ClearAllPoints()
  r.icon:SetPoint("LEFT", (nested and 24 or 4) + ROW_INSET, 0)
  r.icon:SetSize(24 - 2 * ROW_INSET, 24 - 2 * ROW_INSET)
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
  r.arrow:SetShown(canExpand and (expanded[e.slot] or r:IsMouseOver()) or false)
  if canExpand then
    r.arrow:SetTexture(expanded[e.slot] and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
  end
  if id then
    local name, quality, src = ns.ItemText(id)
    r.icon:SetTexture(C_Item.GetItemIconByID(id))
    r.icon:SetDesaturated(not status)
    r.name:SetText(not alt and e.suffix and (name .. " " .. e.suffix) or name)
    r.name:SetTextColor(QualityColor(quality))
    r.border:SetVertexColor(QualityColor(quality))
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

-- A scrolling column of rows. lines: list of { entry, alt, action, canExpand }.
-- Consumables bring their own create and fill.
local function CreateRowList(parent, inFlyout, create, fill)
  local s = CreateFrame("ScrollFrame", nil, parent)
  s.child = CreateFrame("Frame", nil, s)
  s.child:SetSize(10, 10)
  s:SetScrollChild(s.child)
  s:SetScript("OnSizeChanged", function(_, w) if w and w > 0 then s.child:SetWidth(w) end end)
  s.rows = {}
  local function Limit() return math.max(0, (s.child:GetHeight() or 0) - (s:GetHeight() or 0)) end
  local ok, bar = pcall(CreateFrame, "EventFrame", nil, parent, "MinimalScrollBar")
  if ok and ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar then
    bar:SetPoint("TOPLEFT", s, "TOPRIGHT", 4, -2)
    bar:SetPoint("BOTTOMLEFT", s, "BOTTOMRIGHT", 4, 2)
    ScrollUtil.InitScrollFrameWithScrollBar(s, bar)
    if bar.SetHideIfUnscrollable then bar:SetHideIfUnscrollable(true) end
  elseif ok then
    bar:Hide()
  end
  s:EnableMouseWheel(true)
  s:SetScript("OnMouseWheel", function(_, delta)
    s:SetVerticalScroll(math.min(Limit(), math.max(0, (s:GetVerticalScroll() or 0) - delta * ROW_H * 2)))
  end)
  function s:SetLines(lines)
    for i, line in ipairs(lines) do
      local r = self.rows[i]
      if not r then
        r = (create or CreateRow)(self.child, i)
        r.inFlyout = inFlyout
        self.rows[i] = r
      end
      if fill then fill(r, line) else FillRow(r, line.entry, line.alt, line.action, line.canExpand) end
    end
    for i = #lines + 1, #self.rows do
      self.rows[i].entry = nil
      self.rows[i]:Hide()
    end
    self.child:SetHeight(math.max(1, #lines * ROW_H))
    if (self:GetVerticalScroll() or 0) > Limit() then self:SetVerticalScroll(Limit()) end
  end
  return s
end

---------------------------------------------------------------- flyout: a slot's options, beside the dressing room
local function CloseFlyout()
  if f.flyout then f.flyout.slot = nil; f.flyout:Hide() end
end

local function TextButton(parent, width, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width, 20)
  b:SetScript("OnClick", onClick)
  return b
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
  p.close:SetScript("OnClick", function() CloseFlyout(); ns.Refresh() end)
  p.list = CreateRowList(p, true)
  p.list:SetPoint("TOPLEFT", 6, -28)
  p.list:SetPoint("BOTTOMRIGHT", -20, 34)
  p.show = TextButton(p, 130, function() if p.slot then ToggleOnModel(p.slot) end end)
  p.show:SetPoint("BOTTOMLEFT", 8, 8)
  p.reset = TextButton(p, 130, function() if p.slot then SetSlot(p.slot, nil) end end)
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
  if not e or ReceiveCursor(self) or LinkClicked(e.id) then return end
  if button == "RightButton" then return OpenMenu(self, e) end
  if f.flyout.slot == e.slot then
    CloseFlyout()
  elseif not e.id and #OptionsFor(e) == 0 then
    return AskForItem(e.slot)
  else
    f.flyout.slot = e.slot
    f.flyout.list:SetVerticalScroll(0)
  end
  ns.Refresh()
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

---------------------------------------------------------------- selecting: class > spec > version > list
-- Names with their icon in front, for the dropdowns and their menus.
local function ClassLabel(c)
  local atlas = "classicon-" .. c:lower()
  local icon = HasAtlas(atlas) and "|A:" .. atlas .. ":18:18|a " or "|TInterface\\Icons\\ClassIcon_" .. c .. ":18:18|t "
  local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c]
  return icon .. (color and color:WrapTextInColorCode(ClassName(c)) or ClassName(c))
end
local function SpecLabel(s) return "|TInterface\\Icons\\" .. s.icon .. ":18:18:0:0:64:64:5:59:5:59|t " .. s.name end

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

local function SetDropdownText(dropdown, text)
  if dropdown.OverrideText then dropdown:OverrideText(text) else dropdown:SetText(text) end
end

local function RepName(darkspear)
  if not darkspear then return "Alterac Valley" end
  return UnitFactionGroup("player") == "Alliance" and "Theramore" or "Darkspear"
end

-- Full window: list, version, then tier, budget and reputation, the first two under class and spec. On
-- the sheet one dropdown picks version and list, and gives up room for tier or reputation; budget goes
-- beside the spec. Those three show only on lists that have such versions, and reputation not on cheap ones.
local function PlaceDropdowns()
  local docked = Docked()
  local tier = listed ~= nil and listed.tier ~= nil
  local cheap, cheapName
  if listed then cheap, cheapName = ns.CheapList(version, listed) end
  local isCheap = cheap ~= nil and TomzopoToolsCharDB.cheap == true
  local rep = listed ~= nil and not isCheap and ns.RepList(version, listed) ~= nil
  f.specDropdown:ClearAllPoints()
  f.specDropdown:SetPoint("TOPLEFT", docked and 68 or 246, -29)
  f.specDropdown:SetWidth(docked and BESIDE_W - 190 - (cheap and BUDGET_W or 0) or 190)
  f.budget:SetShown(cheap ~= nil)
  SetDropdownText(f.budget, isCheap and cheapName or "Max")
  f.rep:SetShown(rep)
  local repW = docked and REP_BESIDE_W or REP_W
  f.rep:SetWidth(repW)
  SetDropdownText(f.rep, docked and not TomzopoToolsCharDB.darkspear and "Alterac" or RepName(TomzopoToolsCharDB.darkspear))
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
  SetDropdownText(f.tier, TomzopoToolsCharDB.tier and "Tier set" or "No tier")
  f.lists:SetShown(not docked)
  f.dropdown:ClearAllPoints()
  f.dropdown:SetPoint("TOPLEFT", docked and 68 or 246, -58)
  f.dropdown:SetWidth(docked and BESIDE_W - 138 - (tier and TIER_W + 6 or 0) - (rep and repW + 6 or 0) or 190)
end

-- i: its place in ns.BaseLists. keep: another version of the same list, so leave the model and open slots as they are.
local function SelectSet(i, keep)
  local lists = ns.BaseLists(version)
  listed = lists[i] or lists[1]
  set = TomzopoToolsCharDB.tier and listed.tier or TomzopoToolsCharDB.cheap and ns.CheapList(version, listed)
    or TomzopoToolsCharDB.darkspear and ns.RepList(version, listed) or listed
  key = ns.SetKey(class, spec, version, set)
  -- the sheet and the full window each remember their own place
  TomzopoToolsCharDB[Docked() and "sheet" or "last"] = { class = class, spec = spec.name, version = version.name, set = listed.name }
  if not keep then
    ResetHidden()
    wipe(expanded)
    CloseFlyout()
  end
  PlaceDropdowns()
  local label = version.name == "Standard" and ns.ListName(listed) or version.name .. ": " .. ns.ListName(listed)
  if not Docked() then label = version.name end
  SetDropdownText(f.dropdown, label)
  SetDropdownText(f.lists, ListLabel(listed))
  entries = ns.BuildEntries(key, set)
  Dress(keep)
  ns.Refresh()
end

local function Named(list, name)
  for i, item in ipairs(list) do if item.name == name then return item, i end end
  return list[1], 1
end

local function DrawCredit()
  local wowsims = (page == "gear" and "Gear sets" or "Consumables") .. " from WowSims, " .. ns.DataVersion:match("%S+$")
  f.credit:SetText(page == "gear" and version.credit or wowsims)
end

-- Unknown or missing names fall back to the first of each.
local function Select(c, specName, versionName, setName)
  class = c
  spec = Named(ns.Classes[c], specName)
  version = Named(spec.versions, versionName)
  local tag = ns.BuildTag()
  if f.SetTitle then f:SetTitle((tag and "|cffff8000" .. tag .. "|r " or "") .. "Tomzopo Tools: " .. spec.name .. " " .. ClassName(c)) end
  local atlas = "dressingroom-background-" .. c:lower()
  if HasAtlas(atlas) then f.modelBG:SetAtlas(atlas) else f.modelBG:SetColorTexture(0.05, 0.05, 0.07, 1) end

  f.classDropdown:SetShown(not Docked()) -- on the sheet it's always your own class
  SetDropdownText(f.classDropdown, ClassLabel(c))
  SetDropdownText(f.specDropdown, SpecLabel(spec))
  DrawCredit()
  local dropdown = Docked() or #spec.versions > 1
  f.dropdown:SetShown(dropdown)
  f.heading:SetShown(not dropdown)
  f.heading:SetText(version.name == "Standard" and "" or version.name)
  -- a variant saved by an older version opens its list
  local _, index = Named(ns.BaseLists(version), setName and setName:gsub(" %(.*", ""))
  SelectSet(index)
end

-- A tab like the character sheet's own, or a plain icon button if the client lacks the template.
local function MakeSideTab(name, parent, onClick)
  local ok, t = pcall(CreateFrame, "Frame", name, parent, "LargeSideTabButtonTemplate")
  if ok and t.SetCustomOnMouseUpHandler and t.Icon then
    if t.SetFillToInterior then t:SetFillToInterior(true) end
    t:SetCustomOnMouseUpHandler(function(_, button, upInside)
      if upInside then onClick(button) end
    end)
    return t
  end
  if ok then t:Hide() end
  t = CreateFrame("Button", nil, parent)
  t:SetSize(36, 36)
  t.Icon = t:CreateTexture(nil, "ARTWORK")
  t.Icon:SetAllPoints()
  t:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  t.SetChecked = function(self, checked) self.Icon:SetDesaturated(not checked) end
  t:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  t:SetScript("OnClick", function(_, button) onClick(button) end)
  t:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.tooltipText or "")
    GameTooltip:Show()
  end)
  t:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return t
end

local function CreateSelectors()
  f.classDropdown = CreateFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate")
  f.classDropdown:SetPoint("TOPLEFT", 68, -29)
  f.classDropdown:SetWidth(170)
  f.classDropdown:SetupMenu(function(_, root)
    for _, c in ipairs(CLASS_ORDER) do
      root:CreateRadio(ClassLabel(c), function() return class == c end, function() if c ~= class then Select(c, nil, nil, listed and listed.name) end end)
    end
  end)
  f.specDropdown = CreateFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate")
  f.specDropdown:SetupMenu(function(_, root)
    for _, s in ipairs(class and ns.Classes[class] or {}) do
      root:CreateRadio(SpecLabel(s), function() return spec == s end, function() Select(class, s.name, nil, listed and listed.name) end)
    end
  end)

  f.lists = CreateFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate")
  f.lists:SetPoint("TOPLEFT", 68, -58)
  f.lists:SetWidth(170)
  f.lists:SetupMenu(function(_, root)
    for i, s in ipairs(version and ns.BaseLists(version) or {}) do
      root:CreateRadio(ListLabel(s), function() return listed == s end, function() SelectSet(i) end)
    end
  end)
  f.dropdown = CreateFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate")
  f.dropdown:SetupMenu(function(_, root)
    for _, v in ipairs(spec and spec.versions or {}) do
      if Docked() then -- no list dropdown on the sheet: this menu picks the list too
        if #spec.versions > 1 then root:CreateTitle(v.name) end
        for _, s in ipairs(ns.BaseLists(v)) do
          root:CreateRadio(ListLabel(s), function() return listed == s end, function() Select(class, spec.name, v.name, s.name) end)
        end
      else
        root:CreateRadio(v.name, function() return version == v end, function() Select(class, spec.name, v.name, listed and listed.name) end)
      end
    end
  end)
  -- A choice between versions of a list, kept for the character under a key: off (nil) or on.
  local function VariantDropdown(key, width, names)
    local dropdown = CreateFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate")
    dropdown:SetWidth(width)
    dropdown:SetupMenu(function(_, root)
      local off, on = names()
      for _, choice in ipairs({ { off }, { on, true } }) do
        root:CreateRadio(choice[1], function() return TomzopoToolsCharDB[key] == choice[2] end, function()
          TomzopoToolsCharDB[key] = choice[2]
          local _, index = Named(ns.BaseLists(version), listed.name)
          SelectSet(index, true)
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
  f.heading = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.heading:SetPoint("TOPLEFT", 250, -64)
end

---------------------------------------------------------------- consumables
-- Rows are section headings (row.heading), slots, a slot's other options (row.alt), or the one at the
-- end that shows the empty slots (row.toggle). Slots with nothing in them are hidden until then.
local showEmpty = false
local consumes = {} -- what ns.BuildConsumes gave last
local asked = {}    -- items the game has been asked about, once each
-- enough in the bags, enough with the bank, not enough
local STATUS_COLOR = { ready = { 0.1, 0.8, 0.2 }, bank = { 1, 0.82, 0 }, short = { 1, 0.2, 0.15 } }

local function ConsumeKey() return ns.ConsumeKey(class, spec, version) end
local function PickConsume(slot, id)
  ns.SetConsume(ConsumeKey(), version, slot, id)
  ns.Refresh()
end

local function StatText(s) return ("+%s%s %s%s"):format(s[2], s[3] and "%" or "", s[1], s[4] and " " .. s[4] or "") end
-- What it gives, with what another pick already covers in grey.
local function ConsumeText(id, covered)
  local c, parts = ns.Consumables[id], {}
  for _, s in ipairs(c.stats or {}) do
    parts[#parts + 1] = covered and covered[s[1]] and "|cff808080" .. StatText(s) .. "|r" or StatText(s)
  end
  if c.prof then parts[#parts + 1] = "Needs " .. c.prof end
  return table.concat(parts, ", ")
end

local function OpenConsumeMenu(owner, e)
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(e.label)
    if e.id then root:CreateButton("Clear slot", function() PickConsume(e.slot, 0) end) end
    if e.custom then root:CreateButton("Restore recommended", function() PickConsume(e.slot, nil) end) end
  end)
end

local function ConsumeClick(self, button)
  if self.want:HasFocus() then self.want:ClearFocus() end
  if self.toggle then
    showEmpty = not showEmpty
    return ns.Refresh()
  end
  local e = self.entry
  if not e or LinkClicked(self.alt or e.id) then return end
  if button == "RightButton" then
    if not self.alt and (e.id or e.custom) then OpenConsumeMenu(self, e) end
  elseif self.alt then
    PickConsume(e.slot, self.alt)
  else
    expanded[e.slot] = not expanded[e.slot] or nil
    ns.Refresh()
  end
end

local function ConsumeEnter(self)
  local e = self.entry
  if not e then return end
  if self.canExpand then self.arrow:Show() end
  local id = self.alt or e.id
  if not id then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetItemByID(id)
  GameTooltip:AddLine(" ")
  for stat, by in pairs(self.covered or {}) do
    GameTooltip:AddLine(stat .. " doesn't add to your " .. ns.ItemText(by), 1, 0.5, 0.1, true)
  end
  if not self.alt then
    local c = STATUS_COLOR[e.status]
    local where = e.bags .. " in your bags" .. (e.bank > 0 and ", " .. e.bank .. " in the bank" or "")
    GameTooltip:AddLine(where .. ". You want " .. e.needed .. (e.needed > e.want and " for both weapons." or "."), c[1], c[2], c[3])
  end
  GameTooltip:AddLine(self.alt and "Click to use this instead." or "Click for alternatives. Right-click for options.", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

-- How many the player wants. Saved as it's typed, since clicking elsewhere doesn't end the typing.
local function CreateWant(row)
  local box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
  box:SetSize(30, 18)
  box:SetPoint("RIGHT", -8, 0)
  box:SetAutoFocus(false)
  box:SetNumeric(true)
  box:SetMaxLetters(3)
  box:SetJustifyH("CENTER")
  box:SetFontObject("GameFontHighlightSmall")
  box:SetScript("OnTextChanged", function(self, typed)
    if not typed or not self.slot then return end
    ns.SetWant(self.key, self.slot, tonumber(self:GetText()))
    ns.Refresh()
  end)
  box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
  box:SetScript("OnEditFocusLost", function(self)
    self:HighlightText(0, 0)
    if self.slot then self:SetText(tostring(ns.GetWant(self.key, self.slot))) end -- blank and 0 are 1
  end)
  box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  box:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("How many you want")
    GameTooltip:Show()
  end)
  box:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return box
end

-- Leaves the text alone while the player is typing in it.
local function FillWant(box, e)
  local key = ConsumeKey()
  if box:HasFocus() then
    if box.slot == e.slot and box.key == key then return end
    box:ClearFocus()
  end
  box.slot, box.key = e.slot, key
  box:SetText(tostring(e.want))
end

local function CreateConsumeRow(parent, i)
  local r = CreateRow(parent, i)
  r.heading = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  r.heading:SetPoint("LEFT", 6, 0)
  r.count = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  r.want = CreateWant(r)
  r.bank = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.bank:SetPoint("RIGHT", r.want, "LEFT", -10, -7)
  r:SetScript("OnClick", ConsumeClick)
  r:SetScript("OnReceiveDrag", nil)
  r:SetScript("OnEnter", ConsumeEnter)
  return r
end

local function FillConsume(r, line)
  local e, alt = line.entry, line.alt
  local id = alt or e and e.id
  r.entry, r.alt, r.toggle, r.canExpand, r.covered = e, alt, line.toggle, line.canExpand or false, nil
  r:EnableMouse(line.heading == nil)
  r.heading:SetText(line.heading or "")
  r.enchant:Hide()
  r.icon:ClearAllPoints()
  r.icon:SetPoint("LEFT", (alt and 24 or 4) + ROW_INSET, 0)
  r.icon:SetSize(24 - 2 * ROW_INSET, 24 - 2 * ROW_INSET)
  r.icon:SetShown(id ~= nil)
  r.border:SetShown(id ~= nil)
  r.mark:SetShown(id ~= nil and not alt)
  r.arrow:SetPoint("RIGHT", alt and -16 or -100, 0) -- the text ends here, before the amounts
  r.arrow:SetShown(r.canExpand and (expanded[e.slot] or r:IsMouseOver()) or false)
  if r.canExpand then
    r.arrow:SetTexture(expanded[e.slot] and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
  end
  r.line:SetShown(e ~= nil and not alt)
  local mine = e ~= nil and not alt and id ~= nil
  r.count:SetText(mine and e.bags or "")
  r.count:SetPoint("RIGHT", r.want, "LEFT", -10, mine and e.bank > 0 and 6 or 0)
  r.bank:SetText(mine and e.bank > 0 and "+" .. e.bank .. " bank" or "")
  if mine then FillWant(r.want, e) elseif r.want:HasFocus() then r.want:ClearFocus() end
  r.want:SetShown(mine)
  r.tint:SetColorTexture(1, 1, 1, 0)
  r.name:SetTextColor(0.5, 0.5, 0.5)
  if not id then
    r.name:SetText(e and e.label or line.toggle or "")
    r.source:SetText(e and "Empty" or line.toggle and "Slots with nothing recommended" or "")
    r:Show()
    return
  end

  local name, quality = ns.ItemText(id)
  if not asked[id] and not C_Item.IsItemDataCachedByID(id) then -- redrawn once its name colour is known
    asked[id] = true
    ns.waiting = ns.waiting or {}
    ns.waiting[id] = true
    C_Item.RequestLoadItemDataByID(id)
  end
  local nothing
  if alt then r.covered, nothing = ns.Overlap(consumes, e.slot, id) else r.covered, nothing = e.covered, e.nothing end
  r.icon:SetTexture(C_Item.GetItemIconByID(id))
  r.icon:SetDesaturated(not alt and e.status == "short")
  r.border:SetVertexColor(QualityColor(quality))
  r.name:SetText(name)
  r.name:SetTextColor(QualityColor(quality))
  local text = ConsumeText(id, r.covered)
  if nothing then
    local _, by = next(r.covered)
    text = "|cffff8020Adds nothing with " .. ns.ItemText(by) .. "|r"
  end
  if alt then
    r.tint:SetColorTexture(0.35, 0.6, 1, 0.08)
    if line.recommended then text = "|cffffd100Recommended|r" .. (text ~= "" and "  " .. text or "") end
  else
    text = e.label .. (text ~= "" and ": " .. text or "")
    local c = STATUS_COLOR[e.status]
    r.mark:SetTexture(e.status == "short" and CROSS or CHECK)
    r.tint:SetColorTexture(c[1], c[2], c[3], 0.18)
  end
  r.source:SetText(text)
  r:Show()
end

-- Two columns in the full window, one on the sheet.
function CreateConsumes()
  f.consumes = {}
  for i = 1, 2 do
    local inset = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
    if i == 1 then
      inset:SetPoint("TOPLEFT", 10, -TOP)
      inset:SetPoint("BOTTOMLEFT", 10, FOOT)
    else
      inset:SetPoint("TOPLEFT", f.consumes[1], "TOPRIGHT", 6, 0)
      inset:SetPoint("BOTTOMRIGHT", -10, FOOT)
    end
    inset.rows = CreateRowList(inset, false, CreateConsumeRow, FillConsume)
    inset.rows:SetPoint("TOPLEFT", 6, -6)
    inset.rows:SetPoint("BOTTOMRIGHT", -20, 6)
    f.consumes[i] = inset
  end
end

local RIGHT_COLUMN = 4 -- the first section in it: weapons
function DrawConsumes()
  local ready, bank, total
  consumes, ready, bank, total = ns.BuildConsumes(ConsumeKey(), version)
  local columns, section, empty = { {}, {} }, nil, 0
  for _, e in ipairs(consumes) do
    local lines = columns[(Docked() or e.section < RIGHT_COLUMN) and 1 or 2]
    local options = ns.GetConsumeOptions(class, spec, version, e.slot, e.id)
    -- a slot the player cleared stays in view, so it can be filled again
    local hide = not e.id and not e.custom
    if hide and #options > 0 then empty = empty + 1 end
    if not hide or (showEmpty and #options > 0) then
      if section ~= e.section then
        section = e.section
        lines[#lines + 1] = { heading = ns.ConsumeSections[section][1] }
      end
      lines[#lines + 1] = { entry = e, canExpand = #options > 0 }
      if expanded[e.slot] then
        local first = (ns.ConsumeSets[version.consumes] or {})[e.slot]
        for _, id in ipairs(options) do lines[#lines + 1] = { entry = e, alt = id, recommended = id == first } end
      end
    end
  end
  if empty > 0 then
    local lines = columns[Docked() and 1 or 2]
    lines[#lines + 1] = { toggle = showEmpty and "Hide empty slots" or "Show " .. empty .. " empty slots" }
  end
  f.consumes[1].rows:SetLines(columns[1])
  f.consumes[2].rows:SetLines(columns[2])
  f.progress:SetMinMaxValues(0, math.max(total, 1))
  f.progress:SetValue(ready)
  f.progress.text:SetText(ready .. " / " .. total .. " ready" .. (bank > 0 and ", " .. bank .. " in bank" or ""))
end

---------------------------------------------------------------- building the window
-- A small grey icon that lights up under the mouse, like the gear in the game's quest log.
-- draw puts the art on a texture; it is laid over itself on hover, which doubles its brightness.
local function IconButton(tooltip, draw, onClick)
  local b = CreateFrame("Button", nil, f)
  b:SetSize(22, 22)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(16, 16)
  b.icon:SetPoint("CENTER")
  draw(b.icon)
  local glow = b:CreateTexture(nil, "HIGHLIGHT")
  glow:SetAllPoints(b.icon)
  glow:SetBlendMode("ADD")
  draw(glow)
  b:SetScript("OnClick", onClick)
  b:SetScript("OnMouseDown", function() b.icon:SetPoint("CENTER", 1, -1) end)
  b:SetScript("OnMouseUp", function() b.icon:SetPoint("CENTER") end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(tooltip)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

-- A bar like the ones on the reputation and skill pages.
local function ProgressBar()
  local bar = CreateFrame("StatusBar", nil, f)
  bar:SetStatusBarTexture("Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar")
  bar:SetStatusBarColor(0, 0.6, 0.1) -- the game's "Friendly" green
  local bg = bar:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0, 0, 0, 0.6)
  bar.border = bar:CreateTexture(nil, "OVERLAY", nil, -1)
  bar.border:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-Skills-BarBorder")
  bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  bar.text:SetPoint("CENTER")
  return bar
end

-- The border art is 256x32 around a 248x14 opening with cut corners, and scales with the bar.
-- The bar sits a little inside the opening, so its square corners don't stick out.
local function PlaceProgress(point, x, y, w)
  local sx, top = w / 248, 1.5
  local side = 2.5 * sx
  f.progress:ClearAllPoints()
  f.progress:SetPoint(point, x + side, y - (point:find("TOP") and top or 0))
  f.progress:SetSize(w - 2 * side, 14 - top)
  f.progress.border:SetSize(256 * sx, 32)
  f.progress.border:SetPoint("LEFT", -4 * sx - side, top / 2 - 1)
end

-- Gear and consumables, as tabs on the right edge like the character sheet's own.
local function SelectPage(name)
  if name == page then return f.pages[name]:SetChecked(true) end
  page = name
  TomzopoToolsCharDB.page = name
  CloseFlyout()
  ns.ApplyLayout()
  DrawCredit()
  if page == "gear" then Dress() end
  ns.Refresh()
end

local function CreatePages()
  f.pages = {}
  local above
  for _, p in ipairs({ { "gear", "Gear", "INV_Chest_Plate16" }, { "consumes", "Consumables", "INV_Potion_41" } }) do
    local t = MakeSideTab("TomzopoToolsPage" .. p[2], f, function(button) if button == "LeftButton" then SelectPage(p[1]) end end)
    t.Icon:SetTexture("Interface\\Icons\\" .. p[3])
    t.tooltipText = p[2]
    if above then t:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -2) else t:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, -TOP) end
    f.pages[p[1]], above = t, t
  end
  f:SetClampRectInsets(0, 44, 0, 0) -- the tabs stay on screen too
end

local function CreateWindow()
  page = TomzopoToolsCharDB.page or "gear"
  f = CreateFrame("Frame", "TomzopoToolsFrame", UIParent, "PortraitFrameTemplate")
  f:SetPortraitToAsset("Interface\\Icons\\INV_Sword_22") -- Teebu's Blazing Longsword
  f:Hide()
  f:SetSize(FULL_W, FULL_H)
  f:SetPoint("CENTER")
  f:SetFrameStrata("HIGH")
  f:SetToplevel(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function()
    if not (Docked() or TomzopoToolsDB.besideWindows) then f:StartMoving() end -- the game's own windows can't be moved
  end)
  f:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    if Docked() or TomzopoToolsDB.besideWindows then return end
    local point, _, relPoint, x, y = f:GetPoint(1)
    TomzopoToolsDB.pos = { point, relPoint, x, y }
  end)
  if f.CloseButton then -- closing the panel keeps it closed; Escape or closing the sheet doesn't
    f.CloseButton:HookScript("OnClick", function() if Docked() then TomzopoToolsDB.dock = false end end)
  end
  tinsert(UISpecialFrames, "TomzopoToolsFrame")

  CreateSelectors()
  CreatePages()

  f.progress = ProgressBar()
  f.viewButton = TextButton(f, 104, function()
    TomzopoToolsDB.dockView = TomzopoToolsDB.dockView ~= "list" and "list" or nil
    CloseFlyout()
    ns.ApplyLayout()
    Dress()
    ns.Refresh()
  end)
  f.viewButton:SetPoint("TOPRIGHT", -10, -30)
  f.settings = IconButton("Settings", function(t)
    t:SetAtlas("QuestLog-icon-setting")
    t:SetDesaturated(true)
  end, function() ns.OpenSettings() end)
  f.export = IconButton("Export", function(t)
    t:SetTexture("Interface\\AddOns\\TomzopoTools\\Media\\Export")
    t:SetVertexColor(0.45, 0.45, 0.45) -- white art, brought down to the gear's own grey
  end, function(self) OpenExportMenu(self) end)
  f.export:SetPoint("RIGHT", f.settings, "LEFT", -4, 0)

  local left = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
  f.left = left
  left:SetPoint("TOPLEFT", 10, -TOP)
  left:SetPoint("BOTTOMLEFT", 10, FOOT)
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
  f.rows = CreateRowList(list)
  f.rows:SetPoint("TOPLEFT", 6, -6)
  f.rows:SetPoint("BOTTOMRIGHT", -20, 6)

  CreateConsumes()

  f.credit = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.credit:SetPoint("BOTTOMLEFT", 14, 10)
  f.source = CreateFrame("Button", nil, f)
  f.source:SetPoint("TOPLEFT", f.credit, -4, 4)
  f.source:SetPoint("BOTTOMRIGHT", f.credit, 4, -4)
  f.source:SetScript("OnClick", ShowSource)
  f.source:SetScript("OnEnter", function(self)
    f.credit:SetTextColor(1, 1, 1)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Click for a link to " .. SourceName())
    GameTooltip:Show()
  end)
  local function Rest() f.credit:SetTextColor(0.44, 0.84, 1); GameTooltip:Hide() end -- the game's link colour
  f.source:SetScript("OnLeave", Rest)
  Rest()

  f:SetScript("OnShow", function() Dress(); ns.Refresh() end)
  f:HookScript("OnShow", ns.UpdateTab)
  f:HookScript("OnHide", function() CloseFlyout(); ns.UpdateTab() end)
  if ns.CreateDevWindow then ns.CreateDevWindow(f) end -- Dev.lua, which releases leave out
  ns.ApplyLayout()
end

-- Full window: dressing room and list side by side. On the sheet: one at a time.
function ns.ApplyLayout()
  if not f then return end
  local docked = Docked()
  local listOnly = docked and TomzopoToolsDB.dockView == "list"
  local w, h = FULL_W, FULL_H
  if docked then
    w, h = BESIDE_W, math.min(FULL_H, math.max(BESIDE_MIN_H, CharacterFrame:GetHeight()))
  end
  f:SetSize(w, h)
  f.left:SetWidth(docked and w - 20 or 390)
  PlaceDropdowns()
  f.viewButton:SetShown(docked and page == "gear")
  f.viewButton:SetText(listOnly and "Dressing room" or "Item list")
  f.credit:SetShown(not docked)
  f.source:SetShown(not docked)
  f.settings:ClearAllPoints()
  f.settings:SetPoint("TOPRIGHT", -10, docked and -60 or -31)

  if docked then
    PlaceProgress("BOTTOMLEFT", 14, 9, w - 28)
  else
    PlaceProgress("TOPLEFT", 450, -34, 258) -- between the spec dropdown and the export icon
  end

  f.left:SetShown(page == "gear" and not listOnly)
  f.list:SetShown(page == "gear" and (listOnly or not docked))
  f.consumes[1]:SetShown(page == "consumes")
  f.consumes[1]:SetWidth(docked and w - 20 or (w - 26) / 2)
  f.consumes[2]:SetShown(page == "consumes" and not docked)
  for name, t in pairs(f.pages) do t:SetChecked(name == page) end
  f.list:ClearAllPoints()
  if docked then f.list:SetPoint("TOPLEFT", 10, -TOP) else f.list:SetPoint("TOPLEFT", f.left, "TOPRIGHT", 6, 0) end
  f.list:SetPoint("BOTTOMRIGHT", -10, FOOT)

  local step = math.min(50, math.floor((h - TOP - FOOT - 14) / 8))
  local size, top = math.min(38, step - 3), step < 50 and -8 or -14
  local n = 0
  for _, slot in ipairs(LEFT) do
    local b = slotButtons[slot]
    local show = not ns.COSMETIC[slot] or TomzopoToolsCharDB.showCosmetic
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
function ns.Refresh()
  if not f or not f:IsShown() or not set then return end
  if page == "consumes" then return DrawConsumes() end
  local have, total
  entries, have, total = ns.BuildEntries(key, set)
  if ns.redress or CosmeticKey() ~= f.cosmeticKey then ns.redress = false; Dress(true) end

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
      b.border:SetVertexColor(QualityColor(quality))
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

  f.progress:SetMinMaxValues(0, math.max(total, 1))
  f.progress:SetValue(have)
  f.progress.text:SetText(total > 0 and (have .. " / " .. total .. " collected") or "Blank: click a slot to add items")
end

---------------------------------------------------------------- placing the window
local tab           -- on the character sheet
local watched = {}  -- the game's windows that already tell us when they close or change size
local MIN_SCALE = 0.7
local PAGE_TABS_W = 44

-- Where a window ends on the right, in screen pixels, with any tabs or panel attached to that side.
local function RightEdge(window)
  local edge = (window:GetRight() or 0) * window:GetEffectiveScale()
  local right = edge
  local function Add(other)
    if other:IsVisible() and other:GetRight() and other:GetLeft() then
      local s = other:GetEffectiveScale()
      if math.abs(other:GetLeft() * s - edge) < 90 * s then right = math.max(right, other:GetRight() * s) end
    end
  end
  if window == CharacterFrame then
    if tab then Add(tab) end
    if ClassCodexPanel then Add(ClassCodexPanel) end
  else
    for _, child in ipairs({ window:GetChildren() }) do
      -- only tabs: anything wider belongs to the window and says little about its edge
      if not (child.IsForbidden and child:IsForbidden()) and (child:GetWidth() or 0) < 90 then Add(child) end
    end
  end
  return right, edge
end

-- The game window furthest right. Ones the game centres (its menu, for example) don't share the screen.
local function LastGameWindow()
  if not (TomzopoToolsDB.besideWindows and GetUIPanel) then return end
  local last, lastRight
  for _, place in ipairs({ "left", "doublewide", "center", "right" }) do
    local window = GetUIPanel(place)
    local info = window and UIPanelWindows and UIPanelWindows[window:GetName() or ""]
    if window and window:IsVisible() and not (info and info.area == "center") then
      if not watched[window] then
        watched[window] = true
        window:HookScript("OnHide", ns.PlaceLater)
        window:HookScript("OnSizeChanged", ns.PlaceLater)
      end
      local right = RightEdge(window)
      if not last or right > lastRight then last, lastRight = window, right end
    end
  end
  return last
end

-- Right of the game's open windows, smaller if there's too little room. With none open, the panel goes beside the
-- character sheet, and the full window where the game's own windows open, or with besideWindows off, where it was
-- last dragged to.
local function Place()
  if not f then return end
  local window = LastGameWindow()
  local scale = 1
  if window then
    local s = UIParent:GetEffectiveScale()
    local room = (UIParent:GetRight() or 0) - RightEdge(window) / s - 4
    scale = math.max(MIN_SCALE, math.min(1, room / (f:GetWidth() + PAGE_TABS_W)))
  end
  f:SetScale(scale)
  f:ClearAllPoints()
  window = window or Docked() and CharacterFrame
  if window then
    local right, edge = RightEdge(window)
    f:SetPoint("TOPLEFT", window, "TOPRIGHT", (right - edge) / f:GetEffectiveScale() + 4, 0)
  elseif TomzopoToolsDB.besideWindows then
    local at = GetUIPanelLayoutAttribute
    local x, y = at and at("LEFT_OFFSET") or 16, at and at("TOP_OFFSET") or -116
    if ClampUIPanelY then y = ClampUIPanelY(f, y) end -- the game moves tall windows up
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, y)
  else
    local p = TomzopoToolsDB.pos
    if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("CENTER") end
  end
end

-- A moment later, once the game has arranged its windows.
local placing
function ns.PlaceLater()
  if placing or not (f and f:IsShown()) then return end
  placing = true
  C_Timer.After(0, function()
    placing = false
    if f:IsShown() then Place() end
  end)
end
if ShowUIPanel then hooksecurefunc("ShowUIPanel", ns.PlaceLater) end

local function Open(newMode)
  if not f then CreateWindow() end
  mode = newMode
  ns.ApplyLayout()
  Place()
  f:Show()
  local at = TomzopoToolsCharDB[Docked() and "sheet" or "last"] or {}
  local c = not Docked() and ns.Classes[at.class] and at.class or PlayerClass()
  Select(c, at.spec, at.version, at.set)
  ns.UpdateTab()
end

function ns.UpdateTab()
  if tab and tab.SetChecked then tab:SetChecked(f and Docked() and f:IsShown() and true or false) end
end

local function OnTabClick(button)
  if button == "RightButton" then
    return MenuUtil.CreateContextMenu(tab, function(_, root)
      root:CreateTitle("Tomzopo Tools")
      root:CreateButton("Open the full window", function() Open("float") end)
      root:CreateButton("Settings", function() ns.OpenSettings() end)
    end)
  end
  if f and Docked() and f:IsShown() then
    TomzopoToolsDB.dock = false
    f:Hide()
  else
    TomzopoToolsDB.dock = true
    Open("beside")
  end
end

-- Above Class Codex's tab if it has one, otherwise at the foot of the sheet's own tab column.
local function PlaceTab()
  local other = ClassCodexCharacterTab
  tab:ClearAllPoints()
  if other and other:IsShown() then
    tab:SetPoint("BOTTOMLEFT", other, "TOPLEFT", 0, 2)
  else
    tab:SetPoint("BOTTOMLEFT", CharacterFrame, "BOTTOMRIGHT", 0, 30)
  end
end

local function OnSheetShown()
  if not TomzopoToolsDB.sheetTab then return end
  PlaceTab()
  if TomzopoToolsDB.dock and not (f and f:IsShown()) then Open("beside") end
  -- other addons place their tabs and panels a moment after the sheet opens
  C_Timer.After(0.1, function() PlaceTab(); ns.PlaceLater() end)
  C_Timer.After(0.5, ns.PlaceLater)
end

local function CreateTab()
  if tab or not CharacterFrame then return end
  tab = MakeSideTab("TomzopoToolsCharacterTab", CharacterFrame, OnTabClick)
  tab.Icon:SetTexture("Interface\\Icons\\INV_Chest_Plate16")
  tab.tooltipText = "Tomzopo Tools (right-click for options)"
  tab:SetShown(TomzopoToolsDB.sheetTab)
  -- a child of the sheet, so it shows and hides with it
  local eye = CreateFrame("Frame", nil, CharacterFrame)
  eye:SetScript("OnShow", OnSheetShown)
  eye:SetScript("OnHide", function() if f and Docked() then f:Hide() end end)
  CharacterFrame:HookScript("OnSizeChanged", function()
    if f and Docked() and f:IsShown() then ns.ApplyLayout(); Place() end
  end)
  if ClassCodexPanel then
    ClassCodexPanel:HookScript("OnShow", ns.PlaceLater)
    ClassCodexPanel:HookScript("OnHide", ns.PlaceLater)
    ClassCodexPanel:HookScript("OnSizeChanged", ns.PlaceLater)
  end
  if CharacterFrame:IsShown() then OnSheetShown() end
end

---------------------------------------------------------------- changes made on the settings page
function ns.ApplySheetSettings()
  if not tab then return end
  tab:SetShown(TomzopoToolsDB.sheetTab)
  if not (TomzopoToolsDB.sheetTab and TomzopoToolsDB.dock) then
    if f and Docked() then f:Hide() end
  elseif CharacterFrame:IsShown() then
    OnSheetShown()
  end
end

function ns.ApplyWindowSetting()
  if f and f:IsShown() then Place() end
end

function ns.ApplyCosmeticSetting()
  if not f then return end
  ns.ApplyLayout()
  ns.Refresh()
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_ENTERING_WORLD")
loader:SetScript("OnEvent", CreateTab)

-- The full window. Place decides where.
function TomzopoTools_Toggle()
  if f and f:IsShown() and not Docked() then return f:Hide() end
  Open("float")
end

SLASH_TOMZOPOTOOLS1 = "/tzt"
SLASH_TOMZOPOTOOLS2 = "/tomzopotools"
SlashCmdList["TOMZOPOTOOLS"] = function(msg)
  if (msg or ""):lower():find("^%s*settings") then ns.OpenSettings() else TomzopoTools_Toggle() end
end
