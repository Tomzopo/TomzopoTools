-- A list's name, icon and tags, in the game's own icon selector: the window for macros and equipment sets, with our tags at its foot.
-- Also a build's name and icon, without the tags, which are the list's.
local _, ns = ...

local p -- the window

local function Save()
  local name = ns.CleanName(p.BorderBox.IconSelectorEditBox:GetText())
  if not name then return end
  local icon, tags = p.BorderBox.SelectedIconArea.SelectedIconButton:GetIconTexture(), nil -- the game's file number
  for _, tag in ipairs(ns.TAGS) do
    if p.tags[tag.id].on then
      tags = tags or {}
      tags[tag.id] = true
    end
  end
  if p.build then
    p.lists.NameBuild(p.class, p.specName, p.list, name)
    if icon ~= p.iconBefore then p.lists.SetBuildIcon(p.list, icon) end -- without a pick it goes by the build's name, which may have changed
  else
    local list = p.lists.MainList(p.class, p.specName, p.list) -- another build may have been put first since
    p.lists.RenameList(p.class, p.specName, list, name)
    list.icon, list.tags = icon, tags
  end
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
  local name = p.build and p.lists.BuildName(p.list) or p.list.name
  selected:SetIconTexture(p.build and ns.BuildIcon(name, p.list) or p.lists.Icon(p.list))
  p.iconBefore = selected:GetIconTexture()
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
  box:SetText(name)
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
  ns.ShowTabs(true)
end

-- Over the main window, should they overlap. This alone didn't keep the tabs from showing over it, so they're hidden too
-- (ns.ShowTabs). The browser's strata is set again whenever it's placed, and that sets its children's, so this has to follow it each time.
function ns.LiftListEditor()
  if not p then return end
  p:SetFrameStrata("DIALOG")
  p.IconSelector:SetFrameStrata("DIALOG") -- the template gives it one of its own
  p:Raise()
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
  p:SetToplevel(true)
  p:EnableMouse(true)
  p:SetClampedToScreen(true)
  tinsert(UISpecialFrames, "TomzopoToolsListEditor")
  p.OkayButton_OnClick = Save -- its buttons, Enter and Escape call these
  p.CancelButton_OnClick = function() p:Hide() end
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

-- browser: the list browser, which it goes beside. lists: the module's that it's one of. build: it's for the list as a build, which the first
-- of its builds is too.
function ns.EditList(browser, lists, class, specName, list, build)
  if not p then Create(browser) end
  p:Hide() -- it may be open for another list
  p.lists, p.class, p.specName, p.list = lists, class, specName, list
  p.build = build
  p.BorderBox.EditBoxHeaderText:SetText(build and "Build name:" or "List name:")
  p:ClearAllPoints()
  p:SetPoint("TOPLEFT", browser, "TOPRIGHT", 4, 0)
  for id, check in pairs(p.tags) do
    check.on = list.tags ~= nil and list.tags[id] == true
    check.box:SetChecked(check.on)
    check:SetShown(not build)
  end
  p:Show()
  ns.ShowTabs(false)
  ns.LiftListEditor()
end
