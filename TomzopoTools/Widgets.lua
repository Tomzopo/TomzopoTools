-- Pieces the window and the modules' tabs are built from.
local _, ns = ...

ns.CHECK, ns.CROSS = "Interface\\RaidFrame\\ReadyCheck-Ready", "Interface\\RaidFrame\\ReadyCheck-NotReady"
ns.ROW_H = 28
ns.ROW_INSET = 1.25 -- the border's line runs just inside its texture and cuts the corners, so icons sit this far in
local ROW_H, INSET = ns.ROW_H, ns.ROW_INSET

function ns.HasAtlas(name) return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil end
function ns.ClassName(c) return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c] or c end
function ns.QualityColor(q)
  local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
  if c then return c.r, c.g, c.b end
  return 1, 1, 1
end
function ns.PlayerClass()
  local _, c = UnitClass("player")
  return ns.Classes[c] and c or "DRUID"
end

---------------------------------------------------------------- links
function ns.PopupEditBox(dialog) return dialog.GetEditBox and dialog:GetEditBox() or dialog.editBox or dialog.EditBox end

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
    local box = ns.PopupEditBox(self)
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
function ns.ShowLink(title, url)
  StaticPopup_Hide("TOMZOPOTOOLS_LINK") -- so a second link replaces the first
  local dialog = StaticPopup_Show("TOMZOPOTOOLS_LINK", title, nil, url)
  if dialog and ns.PopupEditBox(dialog):GetText() ~= url then
    FillLink(ns.PopupEditBox(dialog), url)
  end
end

function ns.LinkClicked(id)
  if not id or not IsModifiedClick() then return false end
  local _, link = C_Item.GetItemInfo(id)
  if link then HandleModifiedItemClick(link) end
  return true
end

---------------------------------------------------------------- rows
function ns.CornerMark(parent, icon)
  local mark = parent:CreateTexture(nil, "OVERLAY", nil, 7)
  mark:SetSize(14, 14)
  mark:SetPoint("BOTTOMRIGHT", icon, 5, -2)
  return mark
end

-- An icon with a tick or cross, two lines of text, and a plus or minus (row.arrow) that shows on hover or while open.
function ns.CreateRow(parent, i)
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
  r.border:SetPoint("TOPLEFT", r.icon, -INSET, INSET)
  r.border:SetPoint("BOTTOMRIGHT", r.icon, INSET, -INSET)
  r.mark = ns.CornerMark(r, r.border)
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
  r:SetScript("OnLeave", function()
    GameTooltip:Hide()
    if r.canExpand then r.arrow:SetShown(r.open) end
  end)
  return r
end

-- nested: under the slot it belongs to.
function ns.PlaceRowIcon(r, nested)
  r.icon:ClearAllPoints()
  r.icon:SetPoint("LEFT", (nested and 24 or 4) + INSET, 0)
  r.icon:SetSize(24 - 2 * INSET, 24 - 2 * INSET)
end

function ns.SetRowOpen(r, canExpand, open)
  r.canExpand, r.open = canExpand or false, open or false
  r.arrow:SetShown(r.canExpand and (r.open or r:IsMouseOver()) or false)
  if r.canExpand then
    r.arrow:SetTexture(r.open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
  end
end

-- A scrolling column of rows: list:SetLines({ line, ... }). create(parent, i) makes a row, fill(row, line) draws a line on it.
function ns.CreateRowList(parent, create, fill)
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
        r = create(self.child, i)
        self.rows[i] = r
      end
      fill(r, line)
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

---------------------------------------------------------------- buttons and dropdowns
function ns.TextButton(parent, width, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width, 20)
  b:SetScript("OnClick", onClick)
  return b
end

function ns.CreateDropdown(parent, width)
  local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
  if width then dropdown:SetWidth(width) end
  return dropdown
end
function ns.SetDropdownText(dropdown, text)
  if dropdown.OverrideText then dropdown:OverrideText(text) else dropdown:SetText(text) end
end

-- A small grey icon that lights up under the mouse, like the gear in the game's quest log.
-- draw puts the art on a texture; it is laid over itself on hover, which doubles its brightness.
function ns.IconButton(parent, tooltip, draw, onClick)
  local b = CreateFrame("Button", nil, parent)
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

-- A tab like the character sheet's own, or a plain icon button if the client lacks the template.
function ns.MakeSideTab(name, parent, onClick)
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
