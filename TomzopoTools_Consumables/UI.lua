local _, ns = ...
local core = TomzopoTools

local CHECK, CROSS, EDGE = core.CHECK, core.CROSS, core.EDGE
local module = { id = "consumes", name = "Consumables", icon = "Interface\\Icons\\INV_Potion_41", order = 2, credit = "Consumables", Init = ns.InitDB }
module.saved = { ["TomzopoToolsConsumablesDB.picks"] = "lists", ["TomzopoToolsConsumablesCharDB.wants"] = "lists" }
local f                    -- main window, the core's
local class, spec, version -- current selection; spec and version are the ones in ns.Classes here
local open                 -- the slot whose page has taken its column's place
local PAGE_H = core.TALL_ROW_H -- a page's rows

-- Rows are section headings (row.heading), slots, or the one at the end that shows the empty slots (row.toggle).
-- A slot opens to a page with what's in use and its other options (row.alt). Slots with nothing in them are hidden until then.
local showEmpty = false
local consumes = {} -- what ns.BuildConsumes gave last
local asked = {}    -- items the game has been asked about, once each
-- enough in the bags, enough with the bank, not enough
local STATUS_COLOR = { ready = { 0.1, 0.8, 0.2 }, bank = { 1, 0.82, 0 }, short = { 1, 0.2, 0.15 } }

local function ConsumeKey() return ns.ConsumeKey(class, spec, version) end
local function ClosePage()
  open = nil
  for _, pane in ipairs(f.consumes) do
    pane.page:Hide()
    pane.main:Show()
  end
end
local function PickConsume(slot, id)
  ClosePage()
  ns.SetConsume(ConsumeKey(), version, slot, id)
  core.Refresh()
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
    return core.Refresh()
  end
  local e = self.entry
  if not e or core.LinkClicked(self.alt or e.id) then return end
  if button == "RightButton" then
    if not self.alt and (e.id or e.custom) then OpenConsumeMenu(self, e) end
  elseif self.alt then
    PickConsume(e.slot, self.alt)
  elseif self.selected then -- already in use
    ClosePage()
    core.Refresh()
  elseif not self.still then
    open = e.slot
    for _, pane in ipairs(f.consumes) do pane.page.list:SetVerticalScroll(0) end
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    core.Refresh()
  end
end

local function ConsumeEnter(self)
  local e = self.entry
  if not e then return end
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
  GameTooltip:AddLine(self.alt and "Click to use this instead."
    or (self.selected and "In use. " or self.still and "" or "Click for alternatives. ") .. "Right-click for options.", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

-- How many the player wants. Saved as it's typed, since clicking elsewhere doesn't end the typing.
local function CreateWant(row)
  local box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
  box:SetSize(30, 18)
  box:SetAutoFocus(false)
  box:SetNumeric(true)
  box:SetMaxLetters(3)
  box:SetJustifyH("CENTER")
  box:SetFontObject("GameFontHighlightSmall")
  box:SetScript("OnTextChanged", function(self, typed)
    if not typed or not self.slot then return end
    ns.SetWant(self.key, self.slot, tonumber(self:GetText()))
    core.Refresh()
  end)
  box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
  box:SetScript("OnEditFocusLost", function(self)
    self:HighlightText(0, 0)
    if self.slot then self:SetText(tostring(ns.GetWant(self.key, self.slot))) end -- blank and 0 are 1
  end)
  box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  box:SetScript("OnEnter", function(self)
    row:Light(true) -- it's still on the row
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("How many you want")
    GameTooltip:Show()
  end)
  box:SetScript("OnLeave", function() GameTooltip:Hide(); row:Light(false) end)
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

local function CreateConsumeRow(parent)
  local r = core.CreateRow(parent)
  r.band = r:CreateTexture(nil, "BACKGROUND")
  r.band:SetAllPoints()
  core.HeadingArt(r.band)
  r.heading = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  r.heading:SetPoint("CENTER", 0, 1)
  r.count = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  r.want = CreateWant(r)
  r.bank = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.bank:SetPoint("RIGHT", r.want, "LEFT", -10, -7)
  r:SetScript("OnClick", ConsumeClick)
  r:SetScript("OnEnter", ConsumeEnter)
  r.arrowButton = core.ArrowButton(r, "Next")
  r.arrowButton.texture:SetPoint("RIGHT", -5, 0)
  core.MakeRowButton(r)
  return r
end

-- line: { heading }, { toggle }, { entry, opens = it has options }, or on a page { entry, current } and { entry, alt }.
local function FillConsume(r, line)
  local e, alt = line.entry, line.alt
  local id = alt or e and e.id
  r.entry, r.alt, r.toggle, r.covered = e, alt, line.toggle, nil
  r.selected = line.current or false
  r.still = e ~= nil and not (alt or line.opens or line.current)
  r:EnableMouse(line.heading == nil)
  r.band:SetShown(line.heading ~= nil)
  r.box:SetShown(line.heading == nil)
  r.arrowButton:SetShown(line.opens or false)
  r:Light(line.heading == nil and r:IsMouseOver() or false)
  r.heading:SetText(line.heading or "")
  r.icon:SetShown(id ~= nil)
  r.border:SetShown(id ~= nil)
  r.mark:SetShown(id ~= nil and not alt)
  local mine = e ~= nil and not alt and id ~= nil
  local right = line.current and 10 or 36 -- the amounts line up, with an arrow after them or not
  r.want:SetPoint("RIGHT", -right, 0)
  r:EndText(mine and right + (e.bank > 0 and 90 or 70) or right)
  -- what's in the bank goes under what's in the bags, or in a compact row after it
  local banked = mine and e.bank > 0
  r.count:SetText(mine and (banked and r.compact and e.bags .. " |cff808080+" .. e.bank .. "|r" or e.bags) or "")
  r.count:SetPoint("RIGHT", r.want, "LEFT", -10, banked and not r.compact and 6 or 0)
  r.bank:SetText(banked and not r.compact and "+" .. e.bank .. " bank" or "")
  if mine then FillWant(r.want, e) elseif r.want:HasFocus() then r.want:ClearFocus() end
  r.want:SetShown(mine)
  r.tint:SetColorTexture(1, 1, 1, 0)
  r.name:SetTextColor(0.5, 0.5, 0.5)
  if not id then
    r.name:SetText(e and e.label or line.toggle or "")
    r.source:SetText(e and "Empty" or line.toggle and not r.compact and "Slots with nothing recommended" or "")
    r:Show()
    return
  end

  local name, quality = ns.ItemText(id)
  if not asked[id] then -- redrawn once its name colour is known
    asked[id] = true
    core.LoadItem(id)
  end
  local nothing
  if alt then r.covered, nothing = ns.Overlap(consumes, e.slot, id) else r.covered, nothing = e.covered, e.nothing end
  r.icon:SetTexture(C_Item.GetItemIconByID(id))
  r.icon:SetDesaturated(not alt and e.status == "short")
  r.border:SetVertexColor(core.QualityColor(quality))
  r.name:SetText(name)
  r.name:SetTextColor(core.QualityColor(quality))
  local text = ConsumeText(id, r.covered)
  if nothing then
    local _, by = next(r.covered)
    text = "|cffff8020Adds nothing with " .. ns.ItemText(by) .. "|r"
  end
  if alt then
    if line.recommended then text = "|cffffd100Recommended|r" .. (text ~= "" and "  " .. text or "") end
  else
    if r.compact then text = nothing and "|cffff8020" .. e.label .. "|r" or e.label -- the tooltip has the rest
    else text = e.label .. (text ~= "" and ": " .. text or "") end
    local c = STATUS_COLOR[e.status]
    r.mark:SetTexture(e.status == "short" and CROSS or CHECK)
    r.tint:SetColorTexture(c[1], c[2], c[3], 0.18)
  end
  r.source:SetText(text)
  r:Show()
end

local function CreatePage(pane)
  local p = CreateFrame("Frame", nil, pane)
  p:SetAllPoints()
  p:Hide()
  p.back = core.BackButton(p, function() ClosePage(); core.Refresh() end)
  p.list = core.CreateRowList(p, CreateConsumeRow, FillConsume, PAGE_H)
  p.list:SetPoint("TOPLEFT", 12, -34)
  p.reset = core.MenuLine(p, "Restore recommended", function() if open then PickConsume(open, nil) end end)
  p.reset:SetPoint("BOTTOMLEFT", 12, 10)
  p.reset:SetPoint("RIGHT", -12, 0)
  return p
end

-- Two columns in the full window, one on the sheet.
function module.Create(window)
  f = window
  f.consumes = {}
  for i = 1, 2 do
    local pane = core.SidePane(f)
    pane.main = CreateFrame("Frame", nil, pane) -- the slots and their scroll bar, hidden while one is open
    pane.main:SetAllPoints()
    pane.rows = core.CreateRowList(pane.main, CreateConsumeRow, FillConsume)
    pane.rows:SetPoint("TOPLEFT", 10, -9)
    pane.page = CreatePage(pane)
    f.consumes[i] = pane
  end
  f.consumes[1]:SetPoint("TOPLEFT", EDGE, -core.TOP)
  f.consumes[2]:SetPoint("TOPLEFT", f.consumes[1], "TOPRIGHT")
  f.consumes[2]:SetPoint("BOTTOMRIGHT", -EDGE, EDGE) -- only in the full window, which has no footer
  f.consumeEdges = core.PaneEdges(f, f.consumes[1])
  f.consumeEdges:SetPoint("TOPLEFT", EDGE, -core.TOP)
end

function module.Layout(shown, docked, w)
  local foot, width, edges = docked and core.FOOT or EDGE, w - 2 * EDGE, f.consumeEdges
  f.consumes[1]:SetShown(shown)
  f.consumes[1]:SetPoint("BOTTOMLEFT", EDGE, foot)
  f.consumes[1]:SetWidth(docked and width or width / 2)
  f.consumes[2]:SetShown(shown and not docked)
  edges:SetShown(shown)
  edges:SetPoint("BOTTOMRIGHT", -EDGE, foot)
  edges.divider:SetShown(not docked)
  edges.bottom:SetShown(docked) -- above the progress bar
  edges:Fit(width)
end

function module.Select()
  class = core.selected.class
  spec = core.Named(ns.Classes[class], core.selected.spec.name)
  version = core.Named(spec.versions, core.selected.version.name)
  ClosePage()
end

-- Draws a list that ends side from the right and foot from the bottom, with room for the scroll bar only when there is one.
local function DrawList(list, lines, height, side, foot)
  list:SetPoint("BOTTOMRIGHT", -side, foot)
  if #lines * height > list:GetHeight() then list:SetPoint("BOTTOMRIGHT", -side - 12, foot) end
  list:SetLines(lines)
end

local function DrawPage(pane, e, options)
  local p, lines = pane.page, {}
  if e.id then
    lines[1] = { heading = "In use" }
    lines[2] = { entry = e, current = true }
  end
  if #options > 0 then lines[#lines + 1] = { heading = "Alternatives" } end
  local first = (ns.ConsumeSets[version.consumes] or {})[e.slot]
  for _, id in ipairs(options) do lines[#lines + 1] = { entry = e, alt = id, recommended = id == first } end
  p.back.title:SetText(e.label)
  p.reset:SetShown(e.custom or false)
  pane.main:Hide()
  p:Show()
  DrawList(p.list, lines, PAGE_H, 12, e.custom and 34 or 12)
end

local RIGHT_COLUMN = 4 -- the first section in it: weapons
function module.Refresh()
  local ready, bank, total
  consumes, ready, bank, total = ns.BuildConsumes(ConsumeKey(), version)
  local columns, section, empty = { {}, {} }, nil, 0
  for _, e in ipairs(consumes) do
    local column = (core.Docked() or e.section < RIGHT_COLUMN) and 1 or 2
    local lines = columns[column]
    local options = ns.GetConsumeOptions(class, spec, version, e.slot, e.id)
    -- a slot the player cleared stays in view, so it can be filled again
    local hide = not e.id and not e.custom
    if hide and #options > 0 then empty = empty + 1 end
    if not hide or (showEmpty and #options > 0) then
      if section ~= e.section then
        section = e.section
        lines[#lines + 1] = { heading = ns.ConsumeSections[section][1] }
      end
      lines[#lines + 1] = { entry = e, opens = #options > 0 }
    end
    if open == e.slot then DrawPage(f.consumes[column], e, options) end
  end
  if empty > 0 then
    local lines = columns[core.Docked() and 1 or 2]
    lines[#lines + 1] = { toggle = showEmpty and "Hide empty slots" or "Show " .. empty .. " empty slots" }
  end
  for i, pane in ipairs(f.consumes) do DrawList(pane.rows, columns[i], core.RowHeight(), 10, 8) end
  core.SetProgress(ready, total, ready .. " / " .. total .. " ready" .. (bank > 0 and ", " .. bank .. " in bank" or ""))
end

module.Hide = ClosePage

core.RegisterModule(module)
