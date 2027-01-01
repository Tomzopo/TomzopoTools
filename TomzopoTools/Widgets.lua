-- Pieces the window and the modules' tabs are built from.
local _, ns = ...

ns.CHECK, ns.CROSS = "Interface\\RaidFrame\\ReadyCheck-Ready", "Interface\\RaidFrame\\ReadyCheck-NotReady"
ns.ROW_H, ns.TALL_ROW_H, ns.HEADING_H = 28, 36, 20 -- a row with one line of text, one with two, and a slim heading
ns.EDGE = 3 -- from the window's edge to the panes: its border covers the join
ns.ROW_INSET = 1.25 -- the border's line runs just inside its texture and cuts the corners, so icons sit this far in
local INSET = ns.ROW_INSET

-- Our text's font: one of the game's own font objects (size, colour, shadow), in ns.FONT. Gives the name of a copy,
-- made the first time; without ns.FONT, the game's own. The game's controls, like the dropdowns, keep the game's font.
-- 2002 comes with every client but the Chinese ones (see LibSharedMedia's list).
local locale = GetLocale and GetLocale() or "enUS"
ns.FONT = locale ~= "zhCN" and locale ~= "zhTW" and "Fonts\\2002.TTF" or nil
local fonts = {}
function ns.Font(base)
  if not ns.FONT then return base end
  local name = "TomzopoTools" .. base
  if not fonts[base] then
    local font = CreateFont(name)
    font:CopyFontObject(base)
    local _, size, flags = font:GetFont()
    font:SetFont(ns.FONT, size, flags or "")
    fonts[base] = font
  end
  return name
end

function ns.HasAtlas(name) return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil end

-- A menu entry's text with its icon in front: an atlas, or a texture on clients without it.
local MENU_ICONS = {
  swap = { nil, "Interface\\Buttons\\UI-RefreshButton" },
  add = { "UI-Character-Info-Icon-Add", "Interface\\PaperDollInfoFrame\\Character-Plus" },
  blank = { nil, "Interface\\Icons\\INV_Misc_Note_01" },
  remove = { "common-icon-redx", ns.CROSS },
  edit = { nil, "Interface\\Buttons\\UI-GuildButton-PublicNote-Up" },
  copy = { nil, "Interface\\Buttons\\UI-GuildButton-OfficerNote-Up" },
  move = { "common-icon-forwardarrow", "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up" },
  share = { nil, "Interface\\Icons\\INV_Letter_15" },
  source = { nil, "Interface\\FriendsFrame\\InformationIcon" },
  lists = { "questlog-storylineicon", "Interface\\Icons\\INV_Misc_Book_09" },
  settings = { "QuestLog-icon-setting", "Interface\\Icons\\INV_Misc_Gear_01" },
  expand = { "RedButton-Expand", "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up" },
  none = { nil, "Interface\\PaperDollInfoFrame\\UI-GearManager-LeaveItem-Transparent" }, -- the "no" sign of the game's equipment sets
  track = { "Waypoint-MapPin-Tracked", "Interface\\Minimap\\Tracking\\None" }, -- a map pin
  bis = { nil, "Interface\\GroupFrame\\UI-Group-LeaderIcon" }, -- a crown and a skull, as in the item tooltips
  preset = { nil, "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8" },
  restore = { "common-icon-undo", "Interface\\Buttons\\UI-RotationLeft-Button-Up" },
}
function ns.MenuText(icon, text)
  local atlas, texture = MENU_ICONS[icon][1], MENU_ICONS[icon][2]
  if atlas and ns.HasAtlas(atlas) then return "|A:" .. atlas .. ":16:16|a " .. text end
  return "|T" .. texture .. ":16:16|t " .. text
end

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
  text = "%s\n\nPress " .. (IsMacClient and IsMacClient() and "Cmd" or "Ctrl") .. "+C to copy %s",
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
-- what: the end of the sentence about copying it, for text that isn't a link.
function ns.ShowLink(title, url, what)
  StaticPopup_Hide("TOMZOPOTOOLS_LINK") -- so a second link replaces the first
  local dialog = StaticPopup_Show("TOMZOPOTOOLS_LINK", title, what or "the link, then paste it into your browser.", url)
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

local STRIPE_ART = "UI-Character-Info-Line-Bounce" -- the band behind every other stat on the character sheet
local STRIPE_ALPHA = 0.6 -- softer than on the sheet: at full strength it stood out too much against the rows between
local STATUS_ART, STATUS_ALPHA = "common-stat-bar-white", 0.5 -- the fill of the game's stat bars, for ns.RowStatus
local TEXT_X, TEXT_GAP = 10, 10 -- from the icon to the text, and between the two on one line
-- An icon with a tick or cross, and a name and a source: on two lines, or in a compact row on one, with the source at the right.
-- row:EndText(x) says how far from the right the text ends. The list it's in calls row:Place and row:Fit.
-- row.columns: the text is in columns (ns.AddSourceColumn), until row:PlaceText is called.
function ns.CreateRow(parent)
  local r = CreateFrame("Button", nil, parent)
  r.tint = r:CreateTexture(nil, "BACKGROUND")
  r.tint:SetAllPoints()
  -- Every other row has the band of the character sheet's stats over its button art (under it, the art hid it): the list it's in shows it
  r.stripe = r:CreateTexture(nil, "BACKGROUND", nil, 1)
  r.stripe:SetAllPoints(r.tint)
  if ns.HasAtlas(STRIPE_ART) then r.stripe:SetAtlas(STRIPE_ART) else r.stripe:SetColorTexture(1, 0.82, 0.4, 0.06) end
  r.stripe:SetAlpha(STRIPE_ALPHA)
  r.stripe:Hide()
  r.status = r:CreateTexture(nil, "BACKGROUND", nil, 2) -- the fill of the game's stat bars, coloured by ns.RowStatus
  r.status:SetAllPoints(r.tint)
  if ns.HasAtlas(STATUS_ART) then r.status:SetAtlas(STATUS_ART) else r.status:SetColorTexture(1, 1, 1, 0.25) end
  r.status:Hide()
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  r.icon:SetPoint("LEFT", 4 + INSET, 0)
  r.icon:SetSize(24 - 2 * INSET, 24 - 2 * INSET)
  r.border = r:CreateTexture(nil, "OVERLAY")
  r.border:SetTexture("Interface\\Common\\WhiteIconFrame")
  r.border:SetPoint("TOPLEFT", r.icon, -INSET, INSET)
  r.border:SetPoint("BOTTOMRIGHT", r.icon, INSET, -INSET)
  r.mark = ns.CornerMark(r, r.border)
  r.name = r:CreateFontString(nil, "OVERLAY", ns.Font("GameFontHighlightSmall"))
  r.name:SetJustifyH("LEFT")
  r.name:SetWordWrap(false)
  r.source = r:CreateFontString(nil, "OVERLAY", ns.Font("GameFontDisableSmall"))
  r.source:SetWordWrap(false)
  r.textEnd = 18
  function r:EndText(x)
    self.textEnd = x
    if self.columns then return end
    if not self.compact then self.name:SetPoint("RIGHT", -x, 0) end
    self.source:SetPoint("RIGHT", -x, 0)
  end
  function r:Place(y, height, compact)
    self.compact = compact
    self:SetHeight(height)
    self:ClearAllPoints()
    self:SetPoint("TOPLEFT", 0, -y)
    self:SetPoint("RIGHT")
    self:PlaceText()
  end
  function r:PlaceText()
    local compact = self.compact
    self.columns = false
    self.name:ClearAllPoints()
    self.source:ClearAllPoints()
    self.name:SetWidth(0) -- as wide as its text or its points make it
    self.source:SetAlpha(1)
    if compact then
      self.name:SetPoint("LEFT", self.border, "RIGHT", TEXT_X, 0)
      self.source:SetPoint("LEFT", self.name, "RIGHT", TEXT_GAP, 0)
    else
      self.name:SetPoint("TOPLEFT", self.border, "TOPRIGHT", TEXT_X, 0)
      self.source:SetPoint("BOTTOMLEFT", self.border, "BOTTOMRIGHT", TEXT_X, 0)
    end
    self.source:SetJustifyH(compact and "RIGHT" or "LEFT")
    self:EndText(self.textEnd)
  end
  -- On one line the name comes first: the source gets what's left, and goes if that's next to nothing.
  function r:Fit()
    if self.columns or not self.compact then return end
    local room = (self:GetWidth() or 0) - 28 - (self.indent or 0) - TEXT_X - self.textEnd -- the icon ends at 28
    if room <= 0 then return end -- not laid out yet
    self.name:SetWidth(0)
    local width = self.name:GetStringWidth() or 0
    if width > room then self.name:SetWidth(room) end
    self.source:SetAlpha(room - width - TEXT_GAP >= 30 and 1 or 0)
  end
  r:SetScript("OnSizeChanged", r.Fit)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return r
end

-- Colours a row for how it stands, { r, g, b } or nil for none: the stat bars' fill, in that colour.
-- A gradient, and the stats' band in grey and tinted, were disliked.
function ns.RowStatus(r, color)
  r.status:SetShown(color ~= nil)
  if color then r.status:SetVertexColor(color[1], color[2], color[3], STATUS_ALPHA) end
end

---------------------------------------------------------------- where things come from
local PROFESSION_ICON = {
  Alchemy = "Trade_Alchemy", Blacksmithing = "Trade_BlackSmithing", Enchanting = "Trade_Engraving", Engineering = "Trade_Engineering",
  Leatherworking = "INV_Misc_ArmorKit_17", Tailoring = "Trade_Tailoring", Cooking = "INV_Misc_Food_15",
}
-- Splits the first of an item's sources, "Vendor: Mokvar, Orgrimmar; Vendor: Deliana, Ironforge", into
-- who (with +1 for the others), place, kind ("Vendor") and an icon. The tooltip has all of it.
function ns.SplitSource(src)
  local first, rest = src:match("^([^;]+)(.*)$")
  local _, more = rest:gsub(";", "")
  more = more + (tonumber(src:match("%(%+(%d+) more%)$")) or 0)
  local set, seller = first:match("^(Tier 0%.5): (.+)$") -- the set says more than who sells it
  if set then return more > 0 and set .. " +" .. more or set, seller, nil, "Interface\\Icons\\INV_Shoulder_30" end -- the Spaulders of Heroism
  local kind, who = first:match("^(%a+): (.+)$")
  if kind ~= "Vendor" and kind ~= "Quest" and kind ~= "Crafted" and kind ~= "Conjured" then kind, who = nil, first end
  local place
  if kind ~= "Quest" and who:find(", ") then who, place = who:match("^(.*), ([^,]+)$") end -- a quest's name can have a comma
  local icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8" -- a skull, for bosses
  if kind == "Vendor" then icon = "Interface\\GossipFrame\\VendorGossipIcon"
  elseif kind == "Quest" then icon = "Interface\\GossipFrame\\AvailableQuestIcon"
  elseif kind == "Crafted" then icon = "Interface\\Icons\\" .. (PROFESSION_ICON[who] or "Trade_BlackSmithing")
  elseif kind == "Conjured" then icon = "Interface\\Icons\\ClassIcon_" .. who
  elseif who == "World Drop" then icon = "Interface\\Buttons\\UI-GroupLoot-Dice-Up"
  elseif who == "PvP reward" then icon = "Interface\\Minimap\\Tracking\\BattleMaster"
  elseif who:find("%(%a+%)$") then icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01" end -- a reputation
  if kind == "Crafted" then kind = nil end -- the profession says it
  return more > 0 and who .. " +" .. more or who, place, kind, icon
end

-- Gives a row a column with an icon and who it's from, starting x from the left and ending stop from the right.
-- Compact rows have just that; the others have where, or what kind of source it is, under it.
function ns.AddSourceColumn(r, x, stop)
  r.sourceIcon = r:CreateTexture(nil, "ARTWORK")
  r.sourceIcon:SetSize(16, 16)
  r.sourceIcon:SetPoint("LEFT", x, 0)
  r.place = r:CreateFontString(nil, "OVERLAY", ns.Font("GameFontDisableSmall"))
  r.place:SetJustifyH("LEFT")
  r.place:SetWordWrap(false)
  r.place:SetPoint("BOTTOMLEFT", r, "LEFT", x + 22, -12) -- level with the foot of the item's icon
  -- src: "" leaves the text that's there, without an icon. The name gets nameWidth. to: where the column ends instead of stop.
  function r:ShowSource(src, nameWidth, to)
    local who, place, kind, icon
    if src ~= "" then who, place, kind, icon = ns.SplitSource(src) end
    self.columns = true
    self.source:SetText(who or self.source:GetText())
    self.place:SetText(place or kind or "")
    self.name:ClearAllPoints()
    self.name:SetPoint("LEFT", self.border, "RIGHT", 10, 0)
    self.name:SetWidth(nameWidth)
    self.source:ClearAllPoints()
    self.source:SetJustifyH("LEFT")
    self.source:SetAlpha(1)
    if self.compact or not (place or kind) then self.source:SetPoint("LEFT", x + 22, 0)
    else self.source:SetPoint("TOPLEFT", self, "LEFT", x + 22, 12) end
    self.source:SetPoint("RIGHT", -(to or stop), 0)
    self.place:SetPoint("RIGHT", -(to or stop), 0)
    if icon then
      self.sourceIcon:SetTexture(icon)
      if icon:find("\\Icons\\") then self.sourceIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93) else self.sourceIcon:SetTexCoord(0, 1, 0, 1) end
    end
    self.sourceIcon:SetShown(icon ~= nil)
    self.place:SetShown(not self.compact)
  end
  -- Just the name, ending x from the right, without a source.
  function r:ShowNameOnly(x)
    self.columns = true
    self.name:ClearAllPoints()
    self.name:SetWidth(0)
    self.name:SetPoint("LEFT", self.border, "RIGHT", 10, 0)
    self.name:SetPoint("RIGHT", -x, 0)
    self.source:SetAlpha(0)
    self.sourceIcon:Hide()
    self.place:Hide()
  end
  -- Back to the name and source on one or two lines.
  function r:HideSource()
    if self.columns then self:PlaceText() end
    self.sourceIcon:Hide()
    self.place:Hide()
  end
end

-- A scrolling column of rows: list:SetLines({ line, ... }). create(parent) makes a row, fill(row, line) draws a line on it.
-- compact: a function that says whether the rows have one line, for a list with a setting for it. Without it they have two.
-- list:RowHeight() is how high they are now. A line with slim is a heading or divider, and lower, and one with short
-- is a row with one line whatever the others have.
-- Every other row is striped (row.stripe), counting again after each heading, divider or add button.
function ns.CreateRowList(parent, create, fill, compact)
  local s = CreateFrame("ScrollFrame", nil, parent)
  s.child = CreateFrame("Frame", nil, s)
  s.child:SetSize(10, 10)
  s:SetScrollChild(s.child)
  s:SetScript("OnSizeChanged", function(_, w) if w and w > 0 then s.child:SetWidth(w) end end)
  s.rows = {}
  function s:RowHeight() return compact and compact() and ns.ROW_H or ns.TALL_ROW_H end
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
  function s:ScrollBy(distance) -- down, or up if it's negative
    s:SetVerticalScroll(math.min(Limit(), math.max(0, (s:GetVerticalScroll() or 0) + distance)))
  end
  s:SetScript("OnMouseWheel", function(_, delta) s:ScrollBy(-delta * s:RowHeight() * 2) end)
  function s:LinesHeight(lines)
    local y = 0
    for _, line in ipairs(lines) do y = y + (line.slim and ns.HEADING_H or line.short and ns.ROW_H or self:RowHeight()) end
    return y
  end
  function s:SetLines(lines)
    local rowHeight, y = self:RowHeight(), 0
    local count = 0 -- rows since the last break
    for i, line in ipairs(lines) do
      local r = self.rows[i]
      if not r then
        r = create(self.child)
        self.rows[i] = r
      end
      local tall = line.slim and ns.HEADING_H or line.short and ns.ROW_H or rowHeight
      local short = line.short or rowHeight == ns.ROW_H
      if r.y ~= y or r.height ~= tall or r.compact ~= short then -- new, or something above it or the setting changed
        r.y, r.height = y, tall
        r:Place(y, tall, short)
      end
      y = y + tall
      fill(r, line)
      r:Fit()
      if line.slim or line.heading or line.divider or line.add then count = 0 else count = count + 1 end
      if r.stripe then r.stripe:SetShown(count > 0 and count % 2 == 0) end
    end
    for i = #lines + 1, #self.rows do
      self.rows[i].entry = nil
      self.rows[i]:Hide()
    end
    self.child:SetHeight(math.max(1, y))
    if (self:GetVerticalScroll() or 0) > Limit() then self:SetVerticalScroll(Limit()) end
  end
  return s
end

-- The button art of the lists in the game's options. kind: "", "-hover" or "-selected".
local BUTTON_COLOR = { [""] = 0.05, ["-hover"] = 0.12, ["-selected"] = 0.18 } -- without the art
local function ListButtonArt(texture, kind)
  if not ns.HasAtlas("common-button-list-small" .. kind) then return texture:SetColorTexture(1, 0.82, 0.4, BUTTON_COLOR[kind]) end
  texture:SetAtlas("common-button-list-small" .. kind)
  if texture.SetTextureSliceMargins then texture:SetTextureSliceMargins(12, 8, 12, 8) end -- so the corners aren't stretched
end

-- Makes a row look and act like a button: it lights up under the mouse and gives when pressed.
-- Call it after setting the row's scripts. row.selected: draw it as the one in use, in gold, unless it's row.unlit.
-- A gold row stays gold under the mouse, only a little brighter, and doesn't give.
-- row.still: it does nothing when clicked, so it doesn't light up.
function ns.MakeRowButton(r)
  r.box = r:CreateTexture(nil, "BACKGROUND", nil, -1)
  r.box:SetPoint("TOPLEFT", 0, -1)
  r.box:SetPoint("BOTTOMRIGHT", 0, 1)
  r.glow = r:CreateTexture(nil, "BACKGROUND") -- a gold row's under the mouse, over the box: the same art again, added to it
  r.glow:SetAllPoints(r.box)
  ListButtonArt(r.glow, "-selected")
  r.glow:SetBlendMode("ADD")
  r.glow:SetAlpha(0.35)
  r.glow:Hide()
  r.tint:ClearAllPoints()
  r.tint:SetPoint("TOPLEFT", r.box, 2, -2)
  r.tint:SetPoint("BOTTOMRIGHT", r.box, -2, 2)
  local function Gold() return r.selected and not r.unlit or false end
  function r:Light(on)
    on = on and not self.still or false
    self.glow:SetShown(on and Gold())
    ListButtonArt(self.box, Gold() and "-selected" or on and "-hover" or "")
    if self.arrowButton then self.arrowButton:Light(on) end
    if self.grip then self.grip:Light(on) end
  end
  function r:Indent(x) -- for a row that belongs to the one above it
    self.indent = x
    self.box:SetPoint("TOPLEFT", x, -1)
    self.icon:SetPoint("LEFT", 4 + INSET + x, 0)
  end
  function r:Press(down)
    down = down and not self.still and not Gold()
    self.box:SetAlpha(down and 0.6 or 1)
    if self.arrowButton then self.arrowButton:Press(down) end
  end
  r:HookScript("OnEnter", function(self) self:Light(true) end)
  r:HookScript("OnLeave", function(self) self:Light(false); self:Press(false) end)
  r:HookScript("OnMouseDown", function(self) self:Press(true) end)
  r:HookScript("OnMouseUp", function(self) self:Press(false) end)
  r:Light(false)
end

-- The game's square arrow button, as part of a wider button that lights and presses it. way: "Next" or "Prev".
function ns.ArrowButton(parent, way)
  local art = "Interface\\Buttons\\UI-SpellbookIcon-" .. way .. "Page-"
  local a = parent:CreateTexture(nil, "ARTWORK")
  a:SetSize(24, 24)
  a:SetTexture(art .. "Up")
  local glow = parent:CreateTexture(nil, "OVERLAY")
  glow:SetTexture("Interface\\Buttons\\UI-Common-MouseHilight")
  glow:SetBlendMode("ADD")
  glow:SetAllPoints(a)
  glow:Hide()
  local arrow = { texture = a, glow = glow }
  function arrow:Light(on) glow:SetShown(on and a:IsShown()) end
  function arrow:Press(down) a:SetTexture(art .. (down and "Down" or "Up")) end
  function arrow:SetShown(on)
    a:SetShown(on)
    if not on then glow:Hide() end
  end
  return arrow
end

-- Two circling arrows and a word at the right end of a row, in a soft yellow. It's the row's arrowButton, so the row
-- lights and presses it. swap.width is the room it takes.
function ns.SwapMark(row, text)
  local label = row:CreateFontString(nil, "OVERLAY", ns.Font("GameFontNormalSmall"))
  label:SetPoint("RIGHT", -10, 0)
  label:SetText(text)
  local icon = row:CreateTexture(nil, "ARTWORK")
  icon:SetSize(14, 14)
  icon:SetPoint("RIGHT", label, "LEFT", -4, 0)
  icon:SetTexture("Interface\\Buttons\\UI-RefreshButton")
  icon:SetDesaturated(true) -- its own yellow is stronger
  local swap = { text = label, icon = icon, width = label:GetStringWidth() + 36 }
  function swap:Light(on)
    local r, g, b = 0.88, 0.8, 0.58
    if on then r, g, b = 1, 1, 1 end
    label:SetTextColor(r, g, b)
    icon:SetVertexColor(r, g, b)
  end
  function swap:Press(down)
    label:SetAlpha(down and 0.6 or 1)
    icon:SetAlpha(down and 0.6 or 1)
  end
  function swap:SetShown(on)
    label:SetShown(on)
    icon:SetShown(on)
  end
  swap:Light(false)
  return swap
end

-- The top of a page that has taken a list's place: an arrow and the page's name (back.title), both going back.
function ns.BackButton(parent, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetPoint("TOPLEFT", 10, -5)
  b:SetPoint("RIGHT", -10, 0)
  b:SetHeight(24)
  local hover = b:CreateTexture(nil, "HIGHLIGHT")
  hover:SetAllPoints()
  ns.ListHighlight(hover, "Hover")
  local arrow = ns.ArrowButton(b, "Prev")
  arrow.texture:SetPoint("LEFT", 2, 0)
  b.title = b:CreateFontString(nil, "OVERLAY", ns.Font("GameFontNormal"))
  b.title:SetPoint("LEFT", 30, 0)
  b:SetScript("OnEnter", function() arrow:Light(true) end)
  b:SetScript("OnLeave", function() arrow:Light(false); arrow:Press(false) end)
  b:SetScript("OnMouseDown", function() arrow:Press(true) end)
  b:SetScript("OnMouseUp", function() arrow:Press(false) end)
  b:SetScript("OnClick", onClick)
  return b
end

-- The sheet's metal divider lying down, without the flared ends it has standing up: across, they never sat right
-- against a border. Set its width; its height is the divider's thickness.
local CUT = 0.25 -- of the art's length, from each end: the flares are in it, and the rest is the same all along
function ns.LyingDivider(frame, layer, sublayer)
  local line = frame:CreateTexture(nil, layer, nil, sublayer)
  local art = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("common-framedivider")
  local file = art and (art.file or art.filename)
  if file and art.leftTexCoord then
    line:SetTexture(file)
    local l, r, t, b = art.leftTexCoord, art.rightTexCoord, art.topTexCoord, art.bottomTexCoord
    t, b = t + (b - t) * CUT, b - (b - t) * CUT
    line:SetTexCoord(r, t, l, t, r, b, l, b) -- the art stands up: turned a quarter to the left, so its top is at the left
    line:SetHeight(11)
  else
    line:SetColorTexture(0.45, 0.35, 0.2, 1)
    line:SetHeight(3)
  end
  return line
end

-- That lying across a frame, y above its top. Call line:Fit(width) when that changes: the frame's whole width, up to the
-- border or the upright divider.
function ns.CrossDivider(frame, y)
  local line = ns.LyingDivider(frame, "ARTWORK")
  line:SetPoint("CENTER", frame, "TOP", 0, y)
  return { Fit = function(_, width) line:SetWidth(width) end }
end

-- An up and down arrow at the right end of a row that can be dragged: two of the arrows of the game's sorted columns, end to end. grip:Light(on) when the mouse is on the row.
function ns.Grip(row)
  local grip = { arrows = {}, width = 30 }
  for i, edge in ipairs({ "BOTTOM", "TOP" }) do
    local arrow = row:CreateTexture(nil, "ARTWORK")
    arrow:SetTexture("Interface\\Buttons\\UI-SortArrow") -- points down, in the left 9 of its 16 by 8
    arrow:SetTexCoord(0, 0.5625, i == 1 and 1 or 0, i == 1 and 0 or 1)
    arrow:SetSize(9, 8)
    arrow:SetPoint(edge, row, "RIGHT", -15, 0)
    grip.arrows[i] = arrow
  end
  function grip:Light(on) -- gold, or grey like the icons beside it
    for _, arrow in ipairs(self.arrows) do
      arrow:SetDesaturated(not on)
      arrow:SetAlpha(on and 1 or 0.58) -- as dark as the gear
    end
  end
  function grip:SetShown(on) for _, arrow in ipairs(self.arrows) do arrow:SetShown(on) end end
  grip:Light(false)
  return grip
end

-- Dragging a list's rows: an icon under the mouse, a gold line where it would go, and the list scrolls near its ends. target() is called
-- all the while: it returns the row the line goes over, and true for under it instead, or nil for no line.
-- drag:Begin(row, icon, what) starts; drag.what is there until drag:End().
function ns.RowDrag(list, target)
  local drag = CreateFrame("Frame", nil, UIParent)
  drag:Hide()
  drag:SetSize(30, 30)
  drag:SetFrameStrata("TOOLTIP")
  drag.icon = drag:CreateTexture(nil, "ARTWORK")
  drag.icon:SetAllPoints()
  drag.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local line = CreateFrame("Frame", nil, list.child)
  line:SetHeight(3)
  line:Hide()
  local color = line:CreateTexture(nil, "OVERLAY")
  color:SetAllPoints()
  color:SetColorTexture(1, 0.82, 0, 0.9)
  drag.line = line
  local function Update(self, elapsed)
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    self:ClearAllPoints()
    self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    local row, under = target()
    line:SetShown(row ~= nil)
    if row then
      local edge = under and "BOTTOM" or "TOP"
      line:SetFrameLevel(row:GetFrameLevel() + 5)
      line:ClearAllPoints()
      line:SetPoint("LEFT", row, edge .. "LEFT")
      line:SetPoint("RIGHT", row, edge .. "RIGHT")
    end
    local top, bottom = list:GetTop(), list:GetBottom()
    if not (top and bottom) then return end
    y = y / list:GetEffectiveScale()
    if y > top - 14 then list:ScrollBy(-200 * elapsed) elseif y < bottom + 14 then list:ScrollBy(200 * elapsed) end
  end
  drag:SetScript("OnUpdate", Update)
  function drag:Begin(row, icon, what)
    self.what = what
    self.icon:SetTexture(icon)
    GameTooltip:Hide()
    row:Press(false)
    row:SetAlpha(0.4)
    Update(self, 0)
    self:Show()
  end
  function drag:End()
    self.what = nil
    self:Hide()
    line:Hide()
    for _, r in ipairs(list.rows) do r:SetAlpha(1) end
  end
  return drag
end

-- A darker band across the top of a page for its name, ending in the sheet's metal divider. Call band:Fit(width) when that changes.
function ns.PageBand(page, height)
  local ground = page:CreateTexture(nil, "BACKGROUND", nil, 1)
  ground:SetPoint("TOPLEFT", 3, -3)
  ground:SetPoint("TOPRIGHT", -3, -3)
  ground:SetHeight(height - 3)
  ground:SetColorTexture(0, 0, 0, 0.45)
  return ns.CrossDivider(page, -height)
end

-- Gives a slim row a label with a gold line under it, lighter than a heading, as the professions have over the recipes
-- not learned yet. row:ShowDivider(text), or nil for none.
function ns.AddDivider(r)
  local label = r:CreateFontString(nil, "OVERLAY", ns.Font("GameFontNormalSmall"))
  label:SetPoint("BOTTOMLEFT", 4, 5)
  local line = r:CreateTexture(nil, "ARTWORK")
  if ns.HasAtlas("Options_HorizontalDivider") then
    line:SetAtlas("Options_HorizontalDivider")
    line:SetVertexColor(1, 0.82, 0)
  else line:SetColorTexture(1, 0.82, 0, 0.3) end
  line:SetHeight(2)
  line:SetPoint("BOTTOMLEFT", 0, 1)
  line:SetPoint("BOTTOMRIGHT", 0, 1)
  r.divider = label
  function r:ShowDivider(text)
    label:SetText(text or "")
    label:SetShown(text ~= nil)
    line:SetShown(text ~= nil)
  end
end

---------------------------------------------------------------- the character sheet's look
-- A frame like the right side of the game's character sheet: brown, with ornaments in the corners.
-- Keep what's in it about 10 from the edges.
function ns.SidePane(parent)
  local pane = CreateFrame("Frame", nil, parent)
  local back = pane:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  if ns.HasAtlas("UI-Character-Info-Stat-BG") then back:SetAtlas("UI-Character-Info-Stat-BG") else back:SetColorTexture(0.09, 0.06, 0.04, 1) end
  if ns.HasAtlas("common-insideframe") then
    local border = pane:CreateTexture(nil, "BORDER")
    border:SetAllPoints()
    border:SetAtlas("common-insideframe")
  end
  return pane
end

-- The sheet's brown metal divider, over where two panes meet (edges.divider), above them (edges.top) and below (edges.bottom).
-- Call edges:Fit(width) when the width changes.
function ns.PaneEdges(parent, left)
  local edges = CreateFrame("Frame", nil, parent)
  edges:SetFrameLevel(left:GetFrameLevel() + 20) -- over the panes and what's in them
  -- The upright one lies over the line above and the window's border below, its flared ends on them, as on the sheet.
  -- The lines lying down have no flares, and stay under the border, which covers their ends.
  local over = CreateFrame("Frame", nil, edges)
  over:SetAllPoints(parent)
  local border = type(parent.NineSlice) == "table" and parent.NineSlice:GetFrameLevel() or 0
  over:SetFrameLevel(math.max(edges:GetFrameLevel(), border) + 1)
  edges.divider = over:CreateTexture(nil, "OVERLAY")
  if ns.HasAtlas("common-framedivider") then
    edges.divider:SetAtlas("common-framedivider")
    edges.divider:SetWidth(11)
  else
    edges.divider:SetColorTexture(0.45, 0.35, 0.2, 1)
    edges.divider:SetWidth(3)
  end
  edges.divider:SetPoint("TOP", left, "TOPRIGHT")
  edges.divider:SetPoint("BOTTOM", left, "BOTTOMRIGHT")
  edges.top, edges.bottom = ns.LyingDivider(edges, "OVERLAY", 1), ns.LyingDivider(edges, "OVERLAY", 1)
  edges.top:SetPoint("CENTER", edges, "TOP")
  edges.bottom:SetPoint("CENTER", edges, "BOTTOM")
  function edges:Fit(width)
    self.top:SetWidth(width)
    self.bottom:SetWidth(width)
  end
  return edges
end

-- Gives a ModelWithControlsTemplate model's buttons the look of the ones on the character sheet. They stay the game's own
-- buttons and work as before. The one for moving the model goes, as the sheet has none: dragging with the right button does that.
function ns.ModernModelControls(model)
  local bar = model.controlFrame
  if not (bar and ns.HasAtlas("common-button-square-gray-up") and ns.HasAtlas("common-icon-zoomin")) then return end
  local function HideArt(frame)
    for _, region in ipairs({ frame:GetRegions() }) do region:SetAlpha(0) end
  end
  HideArt(bar)
  local x = 0
  for _, b in ipairs({ bar:GetChildren() }) do
    if b == bar.panButton then
      b:Hide()
    else
      local icon = b.zoomIn == true and "zoomin" or b.zoomIn == false and "zoomout"
        or b.rotateDirection and "rotate" .. b.rotateDirection or "undo"
      HideArt(b)
      b:SetSize(32, 32)
      b:SetHitRectInsets(4, 4, 4, 4)
      b:ClearAllPoints()
      b:SetPoint("LEFT", x, 0)
      x = x + 26
      local back = b:CreateTexture(nil, "BACKGROUND", nil, 1)
      back:SetAllPoints()
      back:SetAtlas("common-button-square-gray-up")
      local art = b:CreateTexture(nil, "ARTWORK", nil, 1)
      art:SetSize(16, 16)
      art:SetPoint("CENTER")
      art:SetAtlas("common-icon-" .. icon)
      local glow = b:CreateTexture(nil, "HIGHLIGHT", nil, 1)
      glow:SetAllPoints(art)
      glow:SetAtlas("common-icon-" .. icon)
      glow:SetBlendMode("ADD")
      glow:SetAlpha(0.4)
      b:HookScript("OnMouseDown", function()
        back:SetAtlas("common-button-square-gray-down")
        art:SetPoint("CENTER", 1, -1)
      end)
      b:HookScript("OnMouseUp", function()
        back:SetAtlas("common-button-square-gray-up")
        art:SetPoint("CENTER")
      end)
    end
  end
  bar:SetSize(x + 6, 32)
  bar:SetPoint("TOP", 0, -4)
end

-- The bar behind the sheet's headings, like the ones over the stats.
function ns.HeadingArt(texture)
  if ns.HasAtlas("UI-Character-Info-Title") then texture:SetAtlas("UI-Character-Info-Title") else texture:SetColorTexture(0.45, 0.3, 0.1, 0.4) end
end

-- A button that adds something: a green plus and green text, as on New Set in the sheet's equipment manager, in the box of the rows.
-- button:Setup(text, tooltip, onClick) says what it adds; without onClick it's greyed out.
-- small: for a band, with everything in it smaller.
function ns.AddButton(parent, small)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(small and 112 or 200, small and 22 or 32)
  b:SetMotionScriptsWhileDisabled(true) -- for the tooltip
  b.art = b:CreateTexture(nil, "BACKGROUND")
  b.art:SetAllPoints()
  local function Draw(state)
    b.art:SetAlpha(state == "pressed" and 0.6 or 1)
    ListButtonArt(b.art, state == "hover" and b.onClick and "-hover" or "")
  end
  local plus = b:CreateTexture(nil, "ARTWORK")
  plus:SetPoint("LEFT", small and 10 or 13, 0)
  if ns.HasAtlas("UI-Character-Info-Icon-Add") then plus:SetAtlas("UI-Character-Info-Icon-Add", true)
  else
    plus:SetTexture("Interface\\PaperDollInfoFrame\\Character-Plus")
    plus:SetSize(16, 16)
  end
  if small then plus:SetSize(13, 13) end
  b.text = b:CreateFontString(nil, "OVERLAY", ns.Font("GameFontGreen"))
  b.text:SetPoint("LEFT", small and 28 or 35, 0)
  function b:Setup(text, tooltip, onClick)
    self.label, self.tooltip, self.onClick = text, tooltip, onClick
    self.text:SetText(text)
    self.text:SetFontObject(onClick and ns.Font("GameFontGreen") or ns.Font("GameFontDisable"))
    plus:SetDesaturated(not onClick)
    plus:SetAlpha(onClick and 1 or 0.5)
    self:SetEnabled(onClick ~= nil)
    Draw(self:IsMouseOver() and "hover" or "normal")
  end
  b:SetScript("OnClick", function(self) if self.onClick then self.onClick(self) end end)
  b:SetScript("OnMouseDown", function() Draw("pressed") end)
  b:SetScript("OnMouseUp", function(self) Draw(self:IsMouseOver() and "hover" or "normal") end)
  b:SetScript("OnEnter", function(self)
    Draw("hover")
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(self.label)
    GameTooltip:AddLine(self.tooltip, 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() Draw("normal"); GameTooltip:Hide() end)
  return b
end

---------------------------------------------------------------- menus
-- The background of the game's own dropdown menus, on a solid ground so what's under it doesn't show through.
-- Returns its textures.
function ns.MenuBackground(frame)
  local parts = {}
  local ground = frame:CreateTexture(nil, "BACKGROUND", nil, -2)
  ground:SetPoint("TOPLEFT", 2, -2)
  ground:SetPoint("BOTTOMRIGHT", -2, 2)
  ground:SetColorTexture(0.05, 0.05, 0.06, 1)
  parts[1] = ground
  if not ns.HasAtlas("common-dropdown-bg") then return parts end
  local art = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
  art:SetPoint("TOPLEFT", -10, 8) -- the art has a shadow around it
  art:SetPoint("BOTTOMRIGHT", 10, -15)
  art:SetAtlas("common-dropdown-bg")
  parts[2] = art
  return parts
end

-- The highlights of the lists in the game's options: "Hover" or "Active".
function ns.ListHighlight(texture, kind)
  if ns.HasAtlas("Options_List_" .. kind) then return texture:SetAtlas("Options_List_" .. kind) end
  texture:SetColorTexture(1, 0.82, 0, kind == "Active" and 0.18 or 0.1)
end

-- A line of text to click, like one in the game's menus.
function ns.MenuLine(parent, text, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetHeight(20)
  local hover = b:CreateTexture(nil, "HIGHLIGHT")
  hover:SetAllPoints()
  ns.ListHighlight(hover, "Hover")
  b.text = b:CreateFontString(nil, "OVERLAY", ns.Font("GameFontHighlightSmall"))
  b.text:SetPoint("LEFT", 8, 0)
  b.text:SetText(text)
  b:SetScript("OnClick", onClick)
  return b
end

-- A small icon with a tickbox after it: check.box:SetChecked(). Both are what's clicked.
function ns.IconCheck(parent, icon, tooltip, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(46, 22)
  local hover = b:CreateTexture(nil, "HIGHLIGHT")
  hover:SetAllPoints()
  ns.ListHighlight(hover, "Hover")
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(20, 20)
  b.icon:SetPoint("LEFT", 2, 0)
  b.icon:SetTexture(icon)
  b.box = CreateFrame("CheckButton", nil, b, "UICheckButtonTemplate")
  b.box:SetSize(22, 22)
  b.box:SetPoint("RIGHT")
  b.box:EnableMouse(false)
  b:SetScript("OnClick", onClick)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(tooltip)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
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
-- draw puts the art on a texture; it is laid over itself on hover, which doubles its brightness. If what it draws changes, call b:Draw().
-- tooltip: its text, or a function that gives it.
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
  function b:Draw()
    draw(self.icon)
    draw(glow)
  end
  b:SetScript("OnClick", onClick)
  b:SetScript("OnMouseDown", function() b.icon:SetPoint("CENTER", 1, -1) end)
  b:SetScript("OnMouseUp", function() b.icon:SetPoint("CENTER") end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(type(tooltip) == "function" and tooltip() or tooltip)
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
