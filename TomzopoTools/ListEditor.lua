-- A list's name, icon and tags, in the game's own icon selector: the window for macros and equipment sets, with our tags at its foot.
local _, ns = ...

local p -- the window

local function Save()
  local name = ns.CleanName(p.BorderBox.IconSelectorEditBox:GetText())
  if not name then return end
  local tags
  for _, tag in ipairs(ns.TAGS) do
    if p.tags[tag.id].on then
      tags = tags or {}
      tags[tag.id] = true
    end
  end
  p.lists.RenameList(p.class, p.specName, p.list, name)
  p.list.icon, p.list.tags = p.BorderBox.SelectedIconArea.SelectedIconButton:GetIconTexture(), tags -- the game's file number
  p:Hide()
  ns.PlaceHeader() -- the dropdown has its name and icon
  ns.Refresh()
end

-- What the game's own do when they open (GearManagerPopupFrameMixin), but for the template's OnShow: see Create.
local function OnShow()
  local box, selected = p.BorderBox.IconSelectorEditBox, p.BorderBox.SelectedIconArea.SelectedIconButton
  p:RegisterEvent("CURSOR_CHANGED") -- an item or spell can be dropped on it for its icon
  p:RegisterEvent("GLOBAL_MOUSE_UP")
  selected:SetIconSelector(p)
  box:SetIconSelector(p)
  p:UpdateStateFromCursorType()
  p.iconDataProvider = CreateAndInitFromMixin(IconDataProviderMixin, IconDataProviderExtraType.Equipment)
  p:SetIconFilter(IconSelectorPopupFrameIconFilterTypes.All)
  selected:SetIconTexture(p.lists.Icon(p.list))
  p.IconSelector:SetSelectedIndex(p:GetIndexOfIcon(selected:GetIconTexture()))
  p.IconSelector:SetSelectionsDataProvider(function(i) return p:GetIconByIndex(i) end, function() return p:GetNumIcons() end)
  p.IconSelector:ScrollToSelectedIndex()
  p:SetSelectedIconText()
  p.IconSelector:SetSelectedCallback(function(_, icon)
    selected:SetIconTexture(icon)
    local text = p.BorderBox.SelectedIconArea.SelectedIconText.SelectedIconDescription
    text:SetText(ICON_SELECTION_CLICK)
    text:SetFontObject(GameFontHighlightSmall)
  end)
  box:SetText(p.list.name)
  box:HighlightText()
  box:SetFocus()
end

local function OnHide()
  p:UnregisterEvent("CURSOR_CHANGED")
  p:UnregisterEvent("GLOBAL_MOUSE_UP")
  if p.iconDataProvider then
    p.iconDataProvider:Release()
    p.iconDataProvider = nil
  end
  p:Hide() -- also when the browser it belongs to has closed
end

local function Create(browser)
  -- The template's OnShow and OnHide count the open selectors, and the action buttons look at that count: changed by an addon, it would
  -- taint them. So it's made out of sight, where OnShow doesn't run, and both are replaced before it's ever shown.
  local unseen = CreateFrame("Frame")
  unseen:Hide()
  p = CreateFrame("Frame", "TomzopoToolsListEditor", unseen, "IconSelectorPopupFrameTemplate")
  p:SetScript("OnShow", nil)
  p:SetScript("OnHide", nil)
  p:Hide()
  p:SetParent(browser)
  p:SetScript("OnShow", OnShow)
  p:SetScript("OnHide", OnHide)
  p:SetFrameStrata("DIALOG")
  p.IconSelector:SetFrameStrata("DIALOG") -- the template gives it one of its own
  p:SetToplevel(true)
  p:EnableMouse(true)
  p:SetClampedToScreen(true)
  tinsert(UISpecialFrames, "TomzopoToolsListEditor")
  p.OkayButton_OnClick = Save -- its buttons, Enter and Escape call these
  p.CancelButton_OnClick = function() p:Hide() end
  p.BorderBox.EditBoxHeaderText:SetText("List name:")
  p.BorderBox.IconSelectorEditBox:SetMaxLetters(40)
  p.tags = {}
  for i, tag in ipairs(ns.TAGS) do
    local check = ns.IconCheck(p.BorderBox, "Interface\\Icons\\INV_Misc_QuestionMark", tag.name, function(self)
      self.on = not self.on
      self.box:SetChecked(self.on)
    end)
    if ns.HasAtlas(ns.TAG_ICONS[tag.id]) then check.icon:SetAtlas(ns.TAG_ICONS[tag.id]) end
    check:SetPoint("BOTTOMLEFT", 20 + (i - 1) * 52, 12)
    p.tags[tag.id] = check
  end
end

-- browser: the list browser, which it goes beside. lists: the module's that it's one of.
function ns.EditList(browser, lists, class, specName, list)
  if not p then Create(browser) end
  p:Hide() -- it may be open for another list
  p.lists, p.class, p.specName, p.list = lists, class, specName, list
  p:ClearAllPoints()
  p:SetPoint("TOPLEFT", browser, "TOPRIGHT", 4, 0)
  for id, check in pairs(p.tags) do
    check.on = list.tags ~= nil and list.tags[id] == true
    check.box:SetChecked(check.on)
  end
  p:Show()
end
