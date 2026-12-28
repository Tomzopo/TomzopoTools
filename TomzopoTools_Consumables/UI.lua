local _, ns = ...
local core = TomzopoTools

local CHECK, CROSS, TOP, FOOT = core.CHECK, core.CROSS, core.TOP, core.FOOT
local module = { id = "consumes", name = "Consumables", icon = "Interface\\Icons\\INV_Potion_41", order = 2, credit = "Consumables", Init = ns.InitDB }
local f                    -- main window, the core's
local class, spec, version -- current selection; spec and version are the ones in ns.Classes here
local expanded = {}        -- slots opened to their options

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
  else
    expanded[e.slot] = not expanded[e.slot] or nil
    core.Refresh()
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
  local r = core.CreateRow(parent, i)
  r.heading = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  r.heading:SetPoint("LEFT", 6, 0)
  r.count = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  r.want = CreateWant(r)
  r.bank = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.bank:SetPoint("RIGHT", r.want, "LEFT", -10, -7)
  r:SetScript("OnClick", ConsumeClick)
  r:SetScript("OnEnter", ConsumeEnter)
  return r
end

local function FillConsume(r, line)
  local e, alt = line.entry, line.alt
  local id = alt or e and e.id
  r.entry, r.alt, r.toggle, r.covered = e, alt, line.toggle, nil
  r:EnableMouse(line.heading == nil)
  r.heading:SetText(line.heading or "")
  core.PlaceRowIcon(r, alt ~= nil)
  r.icon:SetShown(id ~= nil)
  r.border:SetShown(id ~= nil)
  r.mark:SetShown(id ~= nil and not alt)
  r.arrow:SetPoint("RIGHT", alt and -16 or -100, 0) -- the text ends here, before the amounts
  core.SetRowOpen(r, line.canExpand, e and expanded[e.slot])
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
function module.Create(window)
  f = window
  f.consumes = {}
  for i = 1, 2 do
    local inset = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
    if i == 1 then
      inset:SetPoint("TOPLEFT", 10, -TOP)
      inset:SetPoint("BOTTOMLEFT", 10, FOOT)
    else
      inset:SetPoint("TOPLEFT", f.consumes[1], "TOPRIGHT", 6, 0)
      inset:SetPoint("BOTTOMRIGHT", -10, 10) -- only in the full window, which has no footer
    end
    inset.rows = core.CreateRowList(inset, CreateConsumeRow, FillConsume)
    inset.rows:SetPoint("TOPLEFT", 6, -6)
    inset.rows:SetPoint("BOTTOMRIGHT", -20, 6)
    f.consumes[i] = inset
  end
end

function module.Layout(shown, docked, w)
  f.consumes[1]:SetShown(shown)
  f.consumes[1]:SetPoint("BOTTOMLEFT", 10, docked and FOOT or 10)
  f.consumes[1]:SetWidth(docked and w - 20 or (w - 26) / 2)
  f.consumes[2]:SetShown(shown and not docked)
end

function module.Select()
  class = core.selected.class
  spec = core.Named(ns.Classes[class], core.selected.spec.name)
  version = core.Named(spec.versions, core.selected.version.name)
  wipe(expanded)
end

local RIGHT_COLUMN = 4 -- the first section in it: weapons
function module.Refresh()
  local ready, bank, total
  consumes, ready, bank, total = ns.BuildConsumes(ConsumeKey(), version)
  local columns, section, empty = { {}, {} }, nil, 0
  for _, e in ipairs(consumes) do
    local lines = columns[(core.Docked() or e.section < RIGHT_COLUMN) and 1 or 2]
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
    local lines = columns[core.Docked() and 1 or 2]
    lines[#lines + 1] = { toggle = showEmpty and "Hide empty slots" or "Show " .. empty .. " empty slots" }
  end
  f.consumes[1].rows:SetLines(columns[1])
  f.consumes[2].rows:SetLines(columns[2])
  core.SetProgress(ready, total, ready .. " / " .. total .. " ready" .. (bank > 0 and ", " .. bank .. " in bank" or ""))
end

core.RegisterModule(module)
