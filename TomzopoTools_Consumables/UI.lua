local _, ns = ...
local core = TomzopoTools

local CHECK, CROSS, EDGE = core.CHECK, core.CROSS, core.EDGE
local module = { id = "consumes", name = "Consumables", icon = "Interface\\Icons\\INV_Potion_41", order = 2 }
function module.Init()
  ns.InitDB()
  if ns.MovePicks() > 0 then
    core.Print("Consumables now come in lists, and the recommended ones can't be changed. Your picks and amounts are now lists of your own, in the list dropdown of the Consumables tab.")
  end
end
module.saved = {
  ["TomzopoToolsConsumablesDB.lists"] = "lists", ["TomzopoToolsConsumablesDB.lastList"] = "lists", ["TomzopoToolsConsumablesDB.headings"] = "lists",
  ["TomzopoToolsConsumablesDB.favourites"] = "lists",
  ["TomzopoToolsConsumablesCharDB.list"] = "lists",
  ["TomzopoToolsConsumablesDB.picks"] = "lists", ["TomzopoToolsConsumablesCharDB.wants"] = "lists", -- from before there were lists
}
local f                    -- main window, the core's
local class, spec, version -- current selection; spec and version are the ones in ns.Classes here
local listed               -- the open list
local open                 -- the slot whose page has taken the list's place
-- the full window: the width of the picks, with the shopping list beside them. Then their columns: the width of the names,
-- where the slots (in compact rows) and the effects start and where the effects end, and for alternatives, which have no
-- amounts, where the sources start. Last, the shopping list's names and sources.
local PICKS_W = 610
local NAME_W, SLOT_X, EFFECT_X, TALL_EFFECT_X, EFFECT_END, SOURCE_X = 180, 228, 321, 228, 458, 466
local SHOP_NAME_W, SHOP_SOURCE_X = 152, 194

-- Rows are section headings (row.heading), slots, or the one at the end that shows the empty slots (row.toggle).
-- A slot opens to a page with what's in use and its other options (row.alt). Slots with nothing in them are hidden until then.
local showEmpty = false
local consumes = {} -- what ns.BuildConsumes gave last
local asked = {}    -- items the game has been asked about, once each
-- enough in the bags, enough with the bank, not enough
local STATUS_COLOR = { ready = { 0.1, 0.8, 0.2 }, bank = { 1, 0.82, 0 }, short = { 1, 0.2, 0.15 } }

local function ClosePage()
  open = nil
  f.consumes.page:Hide()
  f.consumes.main:Show()
end
-- Changes the open list, or if it's the recommended one, a copy the player is asked to name.
local function Change(change)
  if not listed.id then return core.AskForCopy(ns.book, change) end
  change(listed)
  ClosePage()
  core.Refresh()
end
local function PickConsume(slot, id) Change(function(list) ns.SetPick(list, slot, id) end) end -- no id empties it
local function RestoreConsume(slot) PickConsume(slot, ns.RecommendedPick(version, slot)) end

local function StatText(s) return ("+%s%s %s%s"):format(s[2], s[3] and "%" or "", s[1], s[4] and " " .. s[4] or "") end
-- What it gives, with what another pick already covers in grey.
local function ConsumeText(id, covered)
  local c, parts = ns.Consumables[id], {}
  for _, s in ipairs(c.stats or {}) do
    parts[#parts + 1] = covered and covered[s[1]] and "|cff808080" .. StatText(s) .. "|r" or StatText(s)
  end
  if c.ammo then parts[#parts + 1] = ("+%s DPS (%s)"):format(c.ammo[2], c.ammo[1]) end
  if c.prof then parts[#parts + 1] = "Needs " .. c.prof end
  return table.concat(parts, ", ")
end

local function OpenSlot(slot)
  open = slot
  f.consumes.page.list:SetVerticalScroll(0)
  PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  core.Refresh()
end

local function OpenConsumeMenu(owner, e)
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(e.label)
    if e.id then root:CreateButton(core.MenuText("remove", "Clear slot"), function() PickConsume(e.slot, nil) end) end
    if e.changed then root:CreateButton(core.MenuText("restore", "Restore recommended"), function() RestoreConsume(e.slot) end) end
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
    if not self.alt and (e.id or e.changed) then OpenConsumeMenu(self, e) end
  elseif self.alt then
    PickConsume(e.slot, self.alt)
  elseif self.selected then -- already in use
    ClosePage()
    core.Refresh()
  elseif not self.still then
    OpenSlot(e.slot)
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
  GameTooltip:AddLine(ns.ConsumeSections[e.section][1], 0.6, 0.6, 0.6)
  local src = ns.ItemSource(id)
  if src ~= "" then GameTooltip:AddLine(src, 1, 0.82, 0, true) end
  for stat, by in pairs(self.covered or {}) do
    GameTooltip:AddLine(stat .. " doesn't add to your " .. ns.ItemText(by), 1, 0.5, 0.1, true)
  end
  if not self.alt then
    local c = STATUS_COLOR[e.status]
    local where = e.bags .. " in your bags" .. (e.bank > 0 and ", " .. e.bank .. " in the bank" or "")
    GameTooltip:AddLine(where .. ". You want " .. e.needed .. (e.needed > e.want and " for both weapons." or "."), c[1], c[2], c[3])
  end
  GameTooltip:AddLine(self.want == nil and (self.still and "" or "Click for alternatives.") or self.alt and "Click to use this instead."
    or (self.selected and "In use. " or self.still and "" or "Click for alternatives. ") .. "Right-click for options.", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

-- How many the player wants. Saved as it's typed, since clicking elsewhere doesn't end the typing. Clicking it on the recommended list
-- offers a copy, where it can be changed.
local function CreateWant(row)
  local box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
  box:SetSize(34, 18)
  box:SetAutoFocus(false)
  box:SetNumeric(true)
  box:SetMaxLetters(4) -- ammo goes in thousands
  box:SetJustifyH("CENTER")
  box:SetFontObject(core.Font("GameFontHighlightSmall"))
  box:SetScript("OnTextChanged", function(self, typed)
    if not typed or not self.slot or not self.list.id then return end
    ns.SetWant(class, self.list, self.slot, tonumber(self:GetText()))
    core.Refresh()
  end)
  box:SetScript("OnEditFocusGained", function(self)
    if self.list and not self.list.id then
      self:ClearFocus()
      return core.AskForCopy(ns.book)
    end
    self:HighlightText()
  end)
  box:SetScript("OnEditFocusLost", function(self)
    self:HighlightText(0, 0)
    if self.slot then self:SetText(tostring(ns.GetWant(class, self.list, self.slot))) end -- blank and 0 are the default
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
  if box:HasFocus() then
    if box.slot == e.slot and box.list == listed then return end
    box:ClearFocus()
  end
  box.slot, box.list = e.slot, listed
  box:SetText(tostring(e.want))
end

local function CreateConsumeRow(parent)
  local r = core.CreateRow(parent)
  r.band = r:CreateTexture(nil, "BACKGROUND")
  r.band:SetAllPoints()
  core.HeadingArt(r.band)
  r.heading = r:CreateFontString(nil, "OVERLAY", core.Font("GameFontNormal"))
  r.heading:SetPoint("CENTER", 0, 1)
  r.count = r:CreateFontString(nil, "OVERLAY", core.Font("GameFontHighlight"))
  r.want = CreateWant(r)
  r.bank = r:CreateFontString(nil, "OVERLAY", core.Font("GameFontDisableSmall"))
  r.bank:SetPoint("RIGHT", r.want, "LEFT", -10, -7)
  r:SetScript("OnClick", ConsumeClick)
  r:SetScript("OnEnter", ConsumeEnter)
  core.AddSourceColumn(r, SOURCE_X, 8)
  r.under = r:CreateFontString(nil, "OVERLAY", core.Font("GameFontDisableSmall")) -- the slot, or that it's recommended
  r.under:SetJustifyH("LEFT")
  r.under:SetWordWrap(false)
  r.effect = r:CreateFontString(nil, "OVERLAY", core.Font("GameFontHighlightSmall"))
  r.effect:SetJustifyH("LEFT")
  r.arrowButton = core.ArrowButton(r, "Next")
  r.arrowButton.texture:SetPoint("RIGHT", -5, 0)
  core.MakeRowButton(r)
  return r
end

-- What takes the text's place when other picks already give all of it.
local function NothingText(covered)
  local _, by = next(covered)
  return "|cffff8020Adds nothing with " .. ns.ItemText(by) .. "|r"
end

-- The full window's columns: item, slot, what it does, amounts and arrow. Taller rows have the slot under the item, and
-- two lines for what it does. src: where an alternative comes from, or nil.
local function FillColumns(r, under, effect, src)
  local compact = r.compact
  r.source:SetText(src and "Source unknown" or "")
  r:ShowSource(src or "", NAME_W)
  r.under:SetText(under)
  r.under:ClearAllPoints()
  if compact then
    r.under:SetPoint("LEFT", SLOT_X, 0)
    r.under:SetWidth(EFFECT_X - SLOT_X - 8)
  else
    if under ~= "" then
      r.name:ClearAllPoints()
      r.name:SetPoint("TOPLEFT", r.border, "TOPRIGHT", 10, 0)
    end
    r.under:SetPoint("BOTTOMLEFT", r.border, "BOTTOMRIGHT", 10, 0)
    r.under:SetWidth(NAME_W)
  end
  local x = compact and EFFECT_X or TALL_EFFECT_X
  r.effect:SetText(effect)
  r.effect:ClearAllPoints()
  r.effect:SetPoint("LEFT", x, 0)
  r.effect:SetWidth(EFFECT_END - x)
  r.effect:SetWordWrap(not compact)
  r.effect:SetMaxLines(compact and 1 or 2)
end

-- line: { heading }, { toggle }, { entry, opens = it has options }, or on a page { entry, current } and { entry, alt }.
local function FillConsume(r, line)
  local e, alt = line.entry, line.alt
  local id = alt or e and e.id
  local columns = not core.Docked()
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
  r.under:SetShown(columns)
  r.effect:SetShown(columns)
  if not columns then r:HideSource() end
  local mine = e ~= nil and not alt and id ~= nil
  local right = line.current and 10 or 36 -- the amounts line up, with an arrow after them or not
  r.want:SetPoint("RIGHT", -right, 0)
  local counts = mine and (e.bank > 0 and 94 or 74) + (e.bags + e.bank > 999 and 30 or 0) or 0 -- more room for ammo
  r:EndText(right + counts)
  -- what's in the bank goes under what's in the bags, or in a compact row after it
  local banked = mine and e.bank > 0
  r.count:SetText(mine and (banked and r.compact and e.bags .. " |cff808080+" .. e.bank .. "|r" or e.bags) or "")
  r.count:SetPoint("RIGHT", r.want, "LEFT", -10, banked and not r.compact and 6 or 0)
  r.bank:SetText(banked and not r.compact and "+" .. e.bank .. " bank" or "")
  if mine then FillWant(r.want, e) elseif r.want:HasFocus() then r.want:ClearFocus() end
  r.want:SetShown(mine)
  core.RowStatus(r, nil)
  r.name:SetTextColor(0.5, 0.5, 0.5)
  if not id then
    local text = e and "Empty" or line.toggle and not r.compact and "Slots with nothing recommended" or ""
    r.name:SetText(e and e.label or line.toggle or "")
    r.source:SetText(text)
    if columns then FillColumns(r, r.compact and "" or text, r.compact and text or "") end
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
  if not alt then
    r.mark:SetTexture(e.status == "short" and CROSS or CHECK)
    core.RowStatus(r, STATUS_COLOR[e.status])
  end
  local recommended = line.recommended and "|cffffd100Recommended|r" or ""
  local text = nothing and NothingText(r.covered) or ConsumeText(id, r.covered)
  if columns then
    -- Compact rows have room for the stats. The others have the game's words for what it does, unless another pick
    -- covers some of it: the stats can show which.
    local effect = text
    if text == "" or not (r.compact or r.covered) then effect = ns.ItemEffect(id) or text end
    local label = r.compact and e.label:gsub(" stone or oil$", "") or e.label
    FillColumns(r, alt and recommended or label, effect, alt and ns.ItemSource(id))
  elseif alt then
    r.source:SetText(recommended .. (recommended ~= "" and text ~= "" and "  " or "") .. text)
  elseif r.compact then
    r.source:SetText(nothing and "|cffff8020" .. e.label .. "|r" or e.label) -- the tooltip has the rest
  else
    r.source:SetText(e.label .. (text ~= "" and ": " .. text or ""))
  end
  r:Show()
end

---------------------------------------------------------------- the shopping list
local function CreateShopRow(parent)
  local r = core.CreateRow(parent)
  r.band = r:CreateTexture(nil, "BACKGROUND")
  r.band:SetAllPoints()
  core.HeadingArt(r.band)
  r.heading = r:CreateFontString(nil, "OVERLAY", core.Font("GameFontNormal"))
  r.heading:SetPoint("CENTER", 0, 1)
  r.message = r:CreateFontString(nil, "OVERLAY", core.Font("GameFontDisableSmall"))
  r.message:SetPoint("CENTER")
  r.count = r:CreateFontString(nil, "OVERLAY", core.Font("GameFontHighlight"))
  r.count:SetPoint("RIGHT", -8, 0)
  r.mark:Hide()
  core.AddSourceColumn(r, SHOP_SOURCE_X, 38)
  r:SetScript("OnClick", function(self, button)
    if not self.entry or core.LinkClicked(self.entry.id) or button ~= "LeftButton" or self.still then return end
    OpenSlot(self.entry.slot)
  end)
  r:SetScript("OnEnter", ConsumeEnter)
  core.MakeRowButton(r)
  return r
end

-- line: { heading }, { message }, or { item = one from ns.ShoppingList, opens = its slot has options, banked }.
local function FillShopRow(r, line)
  local item = line.item
  r.entry = item and item.entry
  r.still = not line.opens
  r:EnableMouse(item ~= nil)
  r.band:SetShown(line.heading ~= nil)
  r.heading:SetText(line.heading or "")
  r.message:SetText(line.message or "")
  for _, part in ipairs({ r.box, r.icon, r.border, r.name, r.source, r.count }) do part:SetShown(item ~= nil) end
  r.source:SetText(line.banked and "Bank" or "Source unknown")
  r:ShowSource(item and not line.banked and ns.ItemSource(item.id) or "", SHOP_NAME_W)
  r:Light(item ~= nil and r:IsMouseOver() or false)
  if item then
    local name, quality = ns.ItemText(item.id)
    r.icon:SetTexture(C_Item.GetItemIconByID(item.id))
    r.border:SetVertexColor(core.QualityColor(quality))
    r.name:SetText(name)
    r.name:SetTextColor(core.QualityColor(quality))
    r.count:SetText(item.n)
  end
  r:Show()
end

---------------------------------------------------------------- the tab
local function CreatePage(pane)
  local p = CreateFrame("Frame", nil, pane)
  p:SetAllPoints()
  p:Hide()
  p.back = core.BackButton(p, function() ClosePage(); core.Refresh() end)
  p.list = core.CreateRowList(p, CreateConsumeRow, FillConsume)
  p.list:SetPoint("TOPLEFT", 12, -34)
  p.reset = core.MenuLine(p, "Restore recommended", function() if open then RestoreConsume(open) end end)
  p.reset:SetPoint("BOTTOMLEFT", 12, 10)
  p.reset:SetPoint("RIGHT", -12, 0)
  return p
end

local function Compact() return TomzopoToolsConsumablesDB.compactConsumes end
-- The picks, and in the full window the shopping list beside them.
function module.Create(window)
  f = window
  local pane = core.SidePane(f)
  pane.main = CreateFrame("Frame", nil, pane) -- the slots and their scroll bar, hidden while one is open
  pane.main:SetAllPoints()
  pane.rows = core.CreateRowList(pane.main, CreateConsumeRow, FillConsume, Compact)
  pane.rows:SetPoint("TOPLEFT", 10, -9)
  pane.page = CreatePage(pane)
  pane:SetPoint("TOPLEFT", EDGE, -core.TOP)
  f.consumes = pane
  f.consumeEdges = core.PaneEdges(f, pane)
  f.consumeEdges:SetPoint("TOPLEFT", EDGE, -core.TOP)
  local shop = core.SidePane(f)
  shop.rows = core.CreateRowList(shop, CreateShopRow, FillShopRow, Compact)
  shop.rows:SetPoint("TOPLEFT", 10, -9)
  shop:SetPoint("TOPLEFT", pane, "TOPRIGHT")
  f.shopping = shop
end

function module.Layout(shown, docked, w)
  local foot, edges = core.Foot(), f.consumeEdges -- the progress on the sheet; the full window has no footer
  f.consumes:SetShown(shown)
  f.shopping:SetPoint("BOTTOMRIGHT", -EDGE, foot) -- only in the full window
  f.consumes:SetPoint("BOTTOMLEFT", EDGE, foot)
  f.consumes:SetWidth(docked and w - 2 * EDGE or PICKS_W)
  f.shopping:SetShown(shown and not docked)
  edges:SetShown(shown)
  edges.divider:SetShown(not docked)
  edges:SetPoint("BOTTOMRIGHT", -EDGE, foot)
  edges.bottom:SetShown(docked) -- above the progress bar
  edges:Fit(w - 2 * EDGE)
end

local picked -- a list was just opened, here or by a link to it, so the favourite doesn't take its place
function module.Select(opening)
  local was = class and class .. "/" .. spec.name
  class = core.selected.class
  spec = core.Named(ns.Classes[class], core.selected.spec.name)
  version = core.Named(spec.versions, core.selected.version.name)
  if opening or was ~= class .. "/" .. spec.name then ns.OpenFirstList(class, spec, version, picked) end
  picked = nil
  listed = ns.OpenedList(class, spec, version)
  ClosePage()
end

-- What the core asks of its lists: see the top of its Core.lua.
local lists = ns.book
module.lists = lists
lists.title, lists.prefix, lists.linkable = "Consumable Lists", "TZC", true
function lists.Shown() return class, spec, version, listed, listed end
function lists.Provided(v) return { ns.Recommended(v) } end
function lists.Name(list) return list.name end
function lists.Icon(list) return list.icon or module.icon end
function lists.Source(_, of) return "WowSims", core.SimPage(of or version) end
function lists.CopyName() return "My Consumables" end
function lists.Status(list, v)
  local _, ready, _, total = ns.BuildConsumes(class, v, list)
  return total > 0 and ready .. " / " .. total .. " ready" or "Blank"
end
function lists.New(c, s, _, name, from) return ns.NewList(c, s.name, name, from) end
function lists.Open(list, newClass, newSpec, newVersion)
  lists.Choose(newClass, newSpec, newVersion or version.name, list.id or "recommended")
  core.Select(newClass, newSpec, newVersion or version.name)
end
function lists.Export(list, c, s, _, as) return ns.ExportList(c, s.name, list, as) end
function lists.Choose(...)
  ns.ChooseList(...)
  picked = true
end
lists.Read, lists.Import = ns.ReadList, ns.ImportList

-- Draws a list that ends side from the right and foot from the bottom, with room for the scroll bar only when there is one.
local function DrawList(list, lines, side, foot)
  list:SetPoint("BOTTOMRIGHT", -side, foot)
  if list:LinesHeight(lines) > list:GetHeight() then list:SetPoint("BOTTOMRIGHT", -side - 12, foot) end
  list:SetLines(lines)
end

local function DrawPage(e, options)
  local pane, lines = f.consumes, {}
  local p = pane.page
  if e.id then
    lines[1] = { heading = "In use" }
    lines[2] = { entry = e, current = true }
  end
  if #options > 0 then lines[#lines + 1] = { heading = "Alternatives" } end
  local first = ns.RecommendedPick(version, e.slot)
  for _, id in ipairs(options) do lines[#lines + 1] = { entry = e, alt = id, recommended = id == first } end
  p.back.title:SetText(e.label)
  p.reset:SetShown(e.changed or false)
  pane.main:Hide()
  p:Show()
  DrawList(p.list, lines, 12, e.changed and 34 or 12)
end

local function DrawShopping(options)
  local lines = { { heading = "Shopping list", slim = true } }
  local get, fetch = ns.ShoppingList(consumes)
  for _, item in ipairs(get) do lines[#lines + 1] = { item = item, opens = options[item.entry.slot] } end
  if #get == 0 then lines[2] = { message = #fetch > 0 and "Nothing to buy or make." or "You have everything." } end
  if #fetch > 0 then lines[#lines + 1] = { heading = "Take from your bank", slim = true } end
  for _, item in ipairs(fetch) do lines[#lines + 1] = { item = item, opens = options[item.entry.slot], banked = true } end
  DrawList(f.shopping.rows, lines, 10, 8)
end

function module.Refresh()
  local docked, hasOptions = core.Docked(), {}
  local ready, bank, total
  consumes, ready, bank, total = ns.BuildConsumes(class, version, listed)
  local lines, section, empty = {}, nil, 0
  for _, e in ipairs(consumes) do
    local options = ns.GetConsumeOptions(class, spec, version, e.slot, e.id)
    hasOptions[e.slot] = #options > 0
    -- a slot the player left empty stays in view if something is recommended for it, and so does ammo, which WowSims only picks for hunters
    local hide = not e.id and not e.changed and not (e.slot == "ammo" and #options > 0)
    if hide and #options > 0 then empty = empty + 1 end
    if not hide or (showEmpty and #options > 0) then
      if section ~= e.section then
        section = e.section
        lines[#lines + 1] = { heading = ns.ConsumeSections[section][1], slim = true }
      end
      lines[#lines + 1] = { entry = e, opens = #options > 0 }
    end
    if open == e.slot then DrawPage(e, options) end
  end
  if empty > 0 then lines[#lines + 1] = { toggle = showEmpty and "Hide empty slots" or "Show " .. empty .. " empty slots" } end
  DrawList(f.consumes.rows, lines, 10, 8)
  if not docked then DrawShopping(hasOptions) end
  core.SetProgress(ready, total, total == 0 and "Blank: nothing picked yet" or ready .. " / " .. total .. " ready" .. (bank > 0 and ", " .. bank .. " in bank" or ""))
end

function module.Settings(Header, Check)
  Header("Lists")
  Check(TomzopoToolsConsumablesDB, "compactConsumes", "Compact consumables lists",
    "One line for each consumable, in your picks and the shopping list, so more fit without scrolling. Turn this off for taller rows, "
    .. "with more room for what each one does.", core.Refresh)
  ns.book.RecommendedSettings(Header, Check)
end

module.Hide = ClosePage

core.RegisterModule(module)
