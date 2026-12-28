local _, ns = ...
local core = TomzopoTools

local LEFT, RIGHT, BOTTOM = { 1, 2, 3, 15, 5, 4, 19, 9 }, { 10, 6, 7, 8, 11, 12, 13, 14 }, { 16, 17, 18 }
local CHECK, CROSS, ROW_INSET = core.CHECK, core.CROSS, core.ROW_INSET
local PICK_W, PICK_H, PICK_ROWS = 300, core.TALL_ROW_H, 9 -- the picker: its width beside the model, a row, and how many before it scrolls
local TIER_W, BUDGET_W = 88, 72 -- the tier and budget dropdowns
local REP_W, REP_BESIDE_W = 138, 102 -- the reputation dropdown, and on the sheet, where its label is shorter
local EDGE = core.EDGE
-- the item list's columns in the full window: the width of the names, where the sources start, and from the right,
-- where they end and where the enchants' text starts and ends
local NAME_W, SOURCE_X, SOURCE_END, EFFECT_X, EFFECT_END = 185, 235, 166, 122, 36
local SLOT_INSET = 2 -- like ROW_INSET, for the bigger slots

local module = { id = "gear", name = "Gear", icon = "Interface\\Icons\\INV_Chest_Plate16", order = 1, credit = "Gear sets", Init = ns.InitDB, Scan = ns.ScanAll }
module.saved = {
  ["TomzopoToolsGearDB.custom"] = "lists", ["TomzopoToolsGearCharDB.cosmetic"] = "lists",
  ["TomzopoToolsGearCharDB.seen"] = "collected", ["TomzopoToolsGearCharDB.manual"] = "collected",
  ["TomzopoToolsGearCharDB.enchanted"] = "collected",
}
local f                                    -- main window, the core's
local class, spec, version, set, key       -- current selection; spec and version are the ones in ns.Classes here
local listed                               -- the list picked; set is this, or its tier, cheap or reputation version
local entries = {}
local hidden = {}                          -- slots taken off the model
local slotButtons = {}
local redress                              -- an item the model needs has loaded
local CloseFlyout, OpenFlyout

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
      if ns.HasLook(e.id) then
        root:CreateButton(hidden[e.slot] and "Show on model" or "Hide on model", function() ToggleOnModel(e.slot) end)
      end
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

---------------------------------------------------------------- the item list's rows
-- A row shows a slot (row.entry) and ends with its enchant.
-- Ticks and crosses sit on the icon they are about. The arrow says that a row opens: its slot's options take the list's place.
local function RowClick(self, button)
  local e = self.entry
  if not e or ReceiveCursor(self) or core.LinkClicked(e.id) then return end
  if button == "RightButton" then return OpenMenu(self, e) end
  OpenFlyout(e)
end

local function RowEnter(self)
  local e = self.entry
  if e and e.id then ItemTooltip(self, e.id, e.status, "Click for alternatives. Right-click for options.", e.suffix, e.enchant) end
end

local function EnchantTooltip(owner, e)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetText(e.enchant[2])
  GameTooltip:AddLine(e.enchant[1], 0.12, 0.9, 0.12, true)
  if e.enchanted then GameTooltip:AddLine("Your " .. ns.ItemText(e.id) .. " has it", 0.1, 1, 0.1)
  else GameTooltip:AddLine("Not on your " .. ns.ItemText(e.id) .. " yet", 1, 0.25, 0.25) end
  GameTooltip:Show()
end
local function EnchantEnter(self)
  local row = self:GetParent()
  if not (row.entry and row.entry.enchant) then return end
  row:Light(true) -- the mouse has left the row for this
  EnchantTooltip(self, row.entry)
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
  b:SetScript("OnEnter", EnchantEnter)
  b:SetScript("OnLeave", function() GameTooltip:Hide(); row:Light(false) end)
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
  -- what it does, in the full window: two lines for the few that do two things
  b.effect = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.effect2 = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  for _, text in ipairs({ b.effect, b.effect2 }) do
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    text:SetWidth(EFFECT_X - EFFECT_END)
  end
  b.effect2:SetPoint("BOTTOMLEFT", b, "BOTTOMRIGHT", 10, 0)
  return b
end

local SHORT_STAT = { ["Spell Power"] = "SP", Stamina = "Sta", Intellect = "Int", Spirit = "Spi", Defense = "Def" }
-- An enchant's effect short enough for its column, and the second one if it has two. The tooltip has it in full.
local function ShortEffect(effect, compact)
  effect = effect:gsub("Critical Strike Chance", "Crit"):gsub("Healing and Spell Damage", "Heal & Damage"):gsub("Resistances?", "Resist")
    :gsub("Weapon Damage", "Damage"):gsub("^Scope %((.+)%)$", "%1"):gsub(" %(.+%)$", "")
  local first, second = effect:match("^(.+) and (%+.+)$")
  if not first then return effect end
  if not compact then return first, second end
  local function Short(s) return (s:gsub("(%d+%%?) (.+)", function(n, stat) return n .. " " .. (SHORT_STAT[stat] or stat) end)) end
  return Short(first) .. ", " .. Short(second)
end

local function FillEnchant(b, e, compact)
  local columns = not core.Docked()
  b:SetShown(e.enchant ~= nil)
  b:SetPoint("RIGHT", columns and -EFFECT_X - 10 or -34, 0) -- left of its text, or of the arrow
  b:SetHitRectInsets(0, columns and EFFECT_END - EFFECT_X - 10 or 0, 0, 0) -- the text has the tooltip too
  if not e.enchant then return end
  b.icon:SetTexture(EnchantIcon(e.enchant))
  b.icon:SetDesaturated(not e.enchanted)
  b.mark:SetTexture(e.enchanted and CHECK or CROSS)
  local first, second = ShortEffect(e.enchant[1], compact)
  b.effect:SetText(first)
  b.effect2:SetText(second or "")
  b.effect:SetShown(columns)
  b.effect2:SetShown(columns and second ~= nil)
  b.effect:ClearAllPoints()
  if second then b.effect:SetPoint("TOPLEFT", b, "TOPRIGHT", 10, 0) else b.effect:SetPoint("LEFT", b, "RIGHT", 10, 0) end
  for _, text in ipairs({ b.effect, b.effect2 }) do
    if e.enchanted then text:SetTextColor(0.12, 0.9, 0.12) else text:SetTextColor(0.6, 0.6, 0.6) end
  end
end

local function CreateRow(parent)
  local r = core.CreateRow(parent)
  r.enchant = CreateEnchant(r)
  r.sourceIcon = r:CreateTexture(nil, "ARTWORK")
  r.sourceIcon:SetSize(16, 16)
  r.sourceIcon:SetPoint("LEFT", SOURCE_X, 0)
  r.place = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.place:SetJustifyH("LEFT")
  r.place:SetWordWrap(false)
  r.place:SetPoint("BOTTOMLEFT", r, "LEFT", SOURCE_X + 22, -12) -- level with the foot of the item's icon
  r.place:SetPoint("RIGHT", -SOURCE_END, 0)
  r.arrowButton = core.ArrowButton(r, "Next")
  r.arrowButton.texture:SetPoint("RIGHT", -5, 0)
  r:SetScript("OnClick", RowClick)
  r:SetScript("OnReceiveDrag", ReceiveCursor)
  r:SetScript("OnEnter", RowEnter)
  core.MakeRowButton(r)
  return r
end

-- An item's icon, name and source, or an empty slot. fallback: said when the source isn't known.
local function FillItem(r, id, suffix, fallback)
  r.icon:SetShown(id ~= nil)
  r.border:SetShown(id ~= nil)
  if not id then
    r.name:SetText(ns.SLOT_INFO[r.entry.slot][2])
    r.name:SetTextColor(0.5, 0.5, 0.5)
    r.source:SetText("Empty")
    return
  end
  local name, quality, src = ns.ItemText(id)
  r.icon:SetTexture(C_Item.GetItemIconByID(id))
  r.border:SetVertexColor(core.QualityColor(quality))
  r.name:SetText(suffix and (name .. " " .. suffix) or name)
  r.name:SetTextColor(core.QualityColor(quality))
  r.source:SetText(src ~= "" and src or fallback)
end

local PROFESSION_ICON = {
  Alchemy = "Trade_Alchemy", Blacksmithing = "Trade_BlackSmithing", Enchanting = "Trade_Engraving", Engineering = "Trade_Engineering",
  Leatherworking = "INV_Misc_ArmorKit_17", Tailoring = "Trade_Tailoring",
}
-- Splits the first of an item's sources, "Vendor: Mokvar, Orgrimmar; Vendor: Deliana, Ironforge", into
-- who (with +1 for the others), place, kind ("Vendor") and an icon. The tooltip has all of it.
local function SplitSource(src)
  local first, rest = src:match("^([^;]+)(.*)$")
  local _, more = rest:gsub(";", "")
  more = more + (tonumber(src:match("%(%+(%d+) more%)$")) or 0)
  local kind, who = first:match("^(%a+): (.+)$")
  if kind ~= "Vendor" and kind ~= "Quest" and kind ~= "Crafted" then kind, who = nil, first end
  local place
  if kind ~= "Quest" and who:find(", ") then who, place = who:match("^(.*), ([^,]+)$") end -- a quest's name can have a comma
  local icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8" -- a skull, for bosses
  if kind == "Vendor" then icon = "Interface\\GossipFrame\\VendorGossipIcon"
  elseif kind == "Quest" then icon = "Interface\\GossipFrame\\AvailableQuestIcon"
  elseif kind == "Crafted" then icon = "Interface\\Icons\\" .. (PROFESSION_ICON[who] or "Trade_BlackSmithing")
  elseif who == "World Drop" then icon = "Interface\\Buttons\\UI-GroupLoot-Dice-Up"
  elseif who == "PvP reward" then icon = "Interface\\Minimap\\Tracking\\BattleMaster"
  elseif who:find("%(%a+%)$") then icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01" end -- a reputation
  return more > 0 and who .. " +" .. more or who, place, kind, icon
end

-- The full window's rows are item, source, enchant and arrow, each at the same place on every row. Compact rows have who
-- it's from; the others have where, or what kind of source it is, under that. On the sheet there's no room, so the source
-- goes after or under the name, in words.
local function FillSource(r, id)
  local columns, src = not core.Docked(), id and select(3, ns.ItemText(id)) or ""
  local who, place, kind, icon
  if src ~= "" then who, place, kind, icon = SplitSource(src) end
  if not columns then
    if r.columns then r:PlaceText() end
    if who and r.compact then r.source:SetText((kind and kind .. ": " or "") .. who) end
  else
    r.columns = true
    r.source:SetText(who or r.source:GetText())
    r.place:SetText(place or kind or "")
    r.name:ClearAllPoints()
    r.name:SetPoint("LEFT", r.border, "RIGHT", 10, 0)
    r.name:SetWidth(NAME_W)
    r.source:ClearAllPoints()
    r.source:SetJustifyH("LEFT")
    r.source:SetAlpha(1)
    if r.compact or not (place or kind) then r.source:SetPoint("LEFT", SOURCE_X + 22, 0)
    else r.source:SetPoint("TOPLEFT", r, "LEFT", SOURCE_X + 22, 12) end
    r.source:SetPoint("RIGHT", -SOURCE_END, 0)
    if icon then
      r.sourceIcon:SetTexture(icon)
      if icon:find("\\Icons\\") then r.sourceIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93) else r.sourceIcon:SetTexCoord(0, 1, 0, 1) end
    end
  end
  r.sourceIcon:SetShown(columns and icon ~= nil)
  r.place:SetShown(columns and not r.compact)
end

local function FillRow(r, line)
  local e = line.entry
  r.entry = e
  FillItem(r, e.id, e.suffix, e.custom and "Added by you" or "Source unknown")
  FillSource(r, e.id)
  r:EndText(e.enchant and 68 or 38) -- before the enchant, or the arrow. Only used on the sheet
  r.icon:SetDesaturated(not e.status)
  r.mark:SetShown(e.id ~= nil)
  r.mark:SetTexture(e.status and CHECK or CROSS)
  FillEnchant(r.enchant, e, r.compact)
  if e.id and e.status and (not e.enchant or e.enchanted) then r.tint:SetColorTexture(0.1, 0.8, 0.2, 0.18) -- complete
  else r.tint:SetColorTexture(1, 1, 1, 0) end
  r:Show()
end

---------------------------------------------------------------- the picker: a slot's options
-- With the item list in view it takes the list's place, with an arrow back. On the sheet with the dressing room
-- in view there's no list, so it's a menu beside it. It has a section each for the item in use
-- (row.entry), the alternatives (row.alt) and the enchant (row.enchanted), the last two with a button to add one.
function CloseFlyout()
  f.flyout.slot = nil
  f.flyout:Hide()
  f.rowsPane:Show()
end

-- The same slot again closes it.
function OpenFlyout(e)
  local p = f.flyout
  if p.slot == e.slot then
    CloseFlyout()
  elseif not e.id and #OptionsFor(e) == 0 then
    return AskForItem(e.slot)
  else
    p.slot = e.slot
    p.list:SetVerticalScroll(0)
  end
  PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  core.Refresh()
end

local function Pick(slot, id)
  CloseFlyout()
  SetSlot(slot, id)
end

local function OptionClick(self, button)
  local e = self.entry
  if not e or ReceiveCursor(self) or core.LinkClicked(self.alt or e.id) then return end
  if button == "RightButton" then
    if not self.alt then OpenMenu(self, e) end
  elseif self.alt then
    Pick(e.slot, self.alt)
  else -- already in use
    CloseFlyout()
    core.Refresh()
  end
end

local function OptionEnter(self)
  if self.enchanted then return EnchantTooltip(self, self.enchanted) end
  local e = self.entry
  if not e then return end
  if not self.alt then return ItemTooltip(self, e.id, e.status, "In use. Right-click for options.", e.suffix, e.enchant) end
  ItemTooltip(self, self.alt, ns.GetStatus(self.alt), "Click to use this instead.")
  if f.left:IsShown() and ns.HasLook(self.alt) then Dress(true, e.slot, self.alt); self.previewing = true end
end

local function OptionLeave(self)
  if self.previewing then self.previewing = nil; Dress(true) end
end

local function CreateOption(parent)
  local r = core.CreateRow(parent)
  r.band = r:CreateTexture(nil, "BACKGROUND")
  r.band:SetAllPoints()
  core.HeadingArt(r.band)
  r.heading = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  r.heading:SetPoint("CENTER", 0, 1)
  r:SetScript("OnClick", OptionClick)
  r:SetScript("OnReceiveDrag", ReceiveCursor)
  r:SetScript("OnEnter", OptionEnter)
  r:HookScript("OnLeave", OptionLeave)
  core.MakeRowButton(r)
  r.add = core.AddButton(r)
  r.add:SetPoint("CENTER")
  r.add:SetScript("OnReceiveDrag", function(self) if self.onClick then ReceiveCursor(self) end end)
  return r
end

local function AddItem(self)
  if not ReceiveCursor(self) then AskForItem(self.entry.slot) end
end

-- line: { heading }, { enchanted = entry }, { entry, alt }, or { add = "item" or "enchant", to = entry }.
local function FillOption(r, line)
  local e, alt, enchanted = line.entry, line.alt, line.enchanted
  r.entry, r.alt, r.enchanted = e, alt, enchanted
  r.selected, r.still = e ~= nil and not alt, e == nil
  local plain = line.heading == nil and line.add == nil
  r:EnableMouse(plain)
  r.heading:SetText(line.heading or "")
  r.band:SetShown(line.heading ~= nil)
  r.add:SetShown(line.add ~= nil)
  for _, part in ipairs({ r.box, r.icon, r.border, r.mark, r.name, r.source }) do part:SetShown(plain) end
  if line.add then
    r.add.entry = line.to -- for an item dropped on it
    if line.add == "item" then r.add:Setup("Add another item", "Drop an item here, or click to enter its link or ID.", AddItem)
    else r.add:Setup("Add another enchant", "Not available yet.") end
  end
  if not plain then return r:Show() end
  local status
  if enchanted then
    status = enchanted.enchanted
    r.icon:SetTexture(EnchantIcon(enchanted.enchant))
    r.border:SetVertexColor(0.5, 0.5, 0.5)
    r.name:SetText(enchanted.enchant[2])
    r.name:SetTextColor(1, 1, 1)
    r.source:SetText(enchanted.enchant[1])
  else
    status = e.status
    if alt then status = ns.GetStatus(alt) end
    FillItem(r, alt or e.id, not alt and e.suffix or nil,
      e.cosmetic and (status and "Collected" or "Not collected") or not alt and e.custom and "Added by you" or "Source unknown")
  end
  r:Light(r:IsMouseOver() or false)
  r.icon:SetDesaturated(not status)
  r.mark:SetTexture(status and CHECK or CROSS)
  r:Show()
end

local function CreateFlyout()
  local p = CreateFrame("Frame", nil, f)
  p:Hide()
  p:EnableMouse(true)
  p.background = core.MenuBackground(p)
  p.title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  p.back = core.BackButton(p, function() CloseFlyout(); core.Refresh() end)
  p.close = CreateFrame("Button", nil, p, "UIPanelCloseButtonNoScripts")
  p.close:SetSize(18, 18)
  p.close:SetPoint("TOPRIGHT", -8, -7)
  p.close:SetScript("OnClick", function() CloseFlyout(); core.Refresh() end)
  p.list = core.CreateRowList(p, CreateOption, FillOption, PICK_H)
  p.show = core.IconCheck(p, "Interface\\Minimap\\Tracking\\Transmogrifier", "Show on model",
    function() if p.slot then ToggleOnModel(p.slot) end end)
  p.reset = core.MenuLine(p, "", function() if p.slot then Pick(p.slot, nil) end end)
  f.flyout = p
end

-- pane: in the item list's place.
local function PlaceFlyout(pane, height)
  local p = f.flyout
  for _, part in ipairs(p.background) do part:SetShown(not pane) end
  p.back:SetShown(pane)
  p.close:SetShown(not pane)
  p.show:SetPoint("TOPRIGHT", pane and -12 or -30, -6)
  p.title:SetPoint("TOPLEFT", pane and 40 or 14, -11)
  p:SetClampedToScreen(not pane)
  p:SetFrameStrata(pane and f:GetFrameStrata() or "DIALOG")
  p:SetFrameLevel(f.list:GetFrameLevel() + 10)
  p:ClearAllPoints()
  if pane then return p:SetAllPoints(f.list) end
  -- clear of the model, so previews stay visible, and of the tabs; level with its slot if it fits
  p:SetSize(PICK_W, height)
  local x, y = EDGE + 6 + core.TabsWidth(), slotButtons[p.slot].y
  if y and height - y <= f.left:GetHeight() then p:SetPoint("TOPLEFT", f.left, "TOPRIGHT", x, y)
  else p:SetPoint("BOTTOMLEFT", f.left, "BOTTOMRIGHT", x, 4) end
end

local function DrawFlyout()
  local p = f.flyout
  local e
  for _, entry in ipairs(entries) do if entry.slot == p.slot then e = entry end end
  if not e then return CloseFlyout() end
  local pane = f.list:IsShown()
  local lines = {}
  if e.id then
    lines[1] = { heading = "In use" }
    lines[2] = { entry = e }
  end
  lines[#lines + 1] = { heading = e.cosmetic and "Other choices" or "Alternatives" }
  local add = { add = "item", to = e }
  if e.cosmetic then lines[#lines + 1] = add end -- above the many shirts and tabards
  for _, id in ipairs(OptionsFor(e)) do lines[#lines + 1] = { entry = e, alt = id } end
  if not e.cosmetic then lines[#lines + 1] = add end
  if ns.Enchants[e.slot] then
    lines[#lines + 1] = { heading = "Enchant" }
    if e.enchant then lines[#lines + 1] = { enchanted = e } end
    lines[#lines + 1] = { add = "enchant", to = e }
  end
  p.title:SetText(ns.SLOT_INFO[e.slot][2])
  p.show.box:SetChecked(not hidden[e.slot])
  p.reset.text:SetText(e.cosmetic and "Use what I'm wearing" or "Restore original item")
  p.show:SetShown(e.id ~= nil and ns.HasLook(e.id) and f.left:IsShown())
  p.back:SetPoint("RIGHT", p.show:IsShown() and -64 or -10, 0)
  p.reset:SetShown(e.custom and (e.cosmetic or set.items[e.slot] ~= nil) and true or false)

  local side, top, foot = pane and 12 or 8, 34, p.reset:IsShown() and 34 or 12
  local want = #lines * PICK_H
  local room = pane and f.list:GetHeight() - top - foot or PICK_ROWS * PICK_H
  local rows = math.max(1, math.min(want, room))
  p.list:SetPoint("TOPLEFT", side, -top)
  p.list:SetPoint("RIGHT", want > room and -24 or -side, 0) -- room for the scroll bar
  p.list:SetHeight(rows)
  p.reset:SetPoint("BOTTOMLEFT", side, 10)
  p.reset:SetPoint("RIGHT", -side, 0)
  PlaceFlyout(pane, top + rows + foot)
  f.rowsPane:SetShown(not pane)
  p.list:SetLines(lines)
  p:Show()
end

---------------------------------------------------------------- dressing room slots
local function SlotClick(self, button)
  local e = self.entry
  if not e or ReceiveCursor(self) or core.LinkClicked(e.id) then return end
  if button == "RightButton" then return OpenMenu(self, e) end
  OpenFlyout(e)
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
  b.open = b:CreateTexture(nil, "OVERLAY", nil, 6) -- glow while its picker is open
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
  f.tier:SetShown(tier) -- before placing them, since each looks at whether the one before is shown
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
  if after:IsShown() then f.headerEnd = after end
  core.SetDropdownText(f.tier, TomzopoToolsGearCharDB.tier and "Tier set" or "No tier")
  f.lists:SetShown(not docked)
  core.SetDropdownText(f.lists, ListLabel(listed))
  if docked then
    f.dropdown:SetWidth(core.BESIDE_W - 138 - (tier and TIER_W + 6 or 0) - (rep and repW + 6 or 0))
    core.SetDropdownText(f.dropdown, version.name == "Standard" and ns.ListName(listed) or version.name .. ": " .. ns.ListName(listed))
  end
end

-- i: its place in ns.BaseLists. keep: another version of the same list, so leave the model and an open picker as they are.
local function UseList(i, keep)
  local lists = ns.BaseLists(version)
  listed = lists[i] or lists[1]
  set = TomzopoToolsGearCharDB.tier and listed.tier or TomzopoToolsGearCharDB.cheap and ns.CheapList(version, listed)
    or TomzopoToolsGearCharDB.darkspear and ns.RepList(version, listed) or listed
  key = ns.SetKey(class, spec, version, set)
  TomzopoToolsGearCharDB.list[core.PlaceKey()] = listed.name
  if not keep then
    ResetHidden()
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

function module.Expand() TomzopoToolsGearCharDB.list.last = TomzopoToolsGearCharDB.list.sheet end
function module.Credit() return version.credit end
module.Source = Source

-- For the export module.
function module.GearSet()
  local name = spec.name .. ", " .. (version.name == "Standard" and "" or version.name .. ", ") .. ns.ListName(set)
  return name, ns.ListGear(key, set), ns.SimSettings[set.settings]
end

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
  local left = CreateFrame("Frame", nil, f)
  f.left = left
  left:SetPoint("TOPLEFT", EDGE, -core.TOP)
  f.modelBG = left:CreateTexture(nil, "BACKGROUND", nil, 2)
  f.modelBG:SetAllPoints()
  f.model = CreateFrame("DressUpModel", nil, left, "ModelWithControlsTemplate")
  f.model:SetPoint("TOPLEFT", 54, -8)
  f.model:SetPoint("BOTTOMRIGHT", -54, 58)
  core.ModernModelControls(f.model)
  for _, column in ipairs({ LEFT, RIGHT, BOTTOM }) do
    for _, slot in ipairs(column) do CreateSlot(left, slot) end
  end
  CreateFlyout()

  local list = core.SidePane(f)
  f.list = list
  f.edges = core.PaneEdges(f, left)
  f.edges:SetPoint("TOPLEFT", EDGE, -core.TOP)
  f.rowsPane = CreateFrame("Frame", nil, list) -- the rows and their scroll bar, hidden while a slot is open
  f.rowsPane:SetAllPoints()
  f.rows = core.CreateRowList(f.rowsPane, CreateRow, FillRow)
  f.rows:SetPoint("TOPLEFT", 10, -9)
  f.rows:SetPoint("BOTTOMRIGHT", -22, 8)
end

-- Full window: dressing room and list side by side. On the sheet: one at a time.
function module.Layout(shown, docked, w, h)
  local listOnly = docked and TomzopoToolsGearDB.dockView == "list"
  local foot = docked and core.FOOT or EDGE -- the full window has no footer
  f.left:SetPoint("BOTTOMLEFT", EDGE, foot)
  f.edges:SetPoint("BOTTOMRIGHT", -EDGE, foot)
  f.left:SetWidth(docked and w - 2 * EDGE or 397)
  f.edges:SetShown(shown)
  f.edges.divider:SetShown(not docked)
  f.edges.bottom:SetShown(docked) -- above the progress bar; the full window ends there
  f.edges:Fit(w - 2 * EDGE)
  f.viewButton:SetShown(docked and shown)
  f.viewButton:SetText(listOnly and "Dressing room" or "Item list")
  f.left:SetShown(shown and not listOnly)
  f.list:SetShown(shown and (listOnly or not docked))
  f.list:ClearAllPoints()
  if docked then f.list:SetPoint("TOPLEFT", EDGE, -core.TOP) else f.list:SetPoint("TOPLEFT", f.left, "TOPRIGHT") end
  f.list:SetPoint("BOTTOMRIGHT", -EDGE, foot)

  local step = math.min(50, math.floor((h - core.TOP - foot - 14) / 8))
  local size, top = math.min(38, step - 3), step < 50 and -8 or -14
  local n = 0
  for _, slot in ipairs(LEFT) do
    local b = slotButtons[slot]
    local show = not ns.COSMETIC[slot] or TomzopoToolsGearCharDB.showCosmetic
    b:SetShown(show)
    b:SetSize(size, size)
    b:ClearAllPoints()
    if show then
      b.y = top - n * step -- for the picker
      b:SetPoint("TOPLEFT", 12, b.y)
      n = n + 1
    end
  end
  for i, slot in ipairs(RIGHT) do
    local b = slotButtons[slot]
    b:SetSize(size, size)
    b:ClearAllPoints()
    b.y = top - (i - 1) * step
    b:SetPoint("TOPRIGHT", -12, b.y)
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
      b.icon:SetAlpha(hidden[e.slot] and ns.HasLook(e.id) and 0.45 or 1)
      b.border:SetVertexColor(core.QualityColor(quality))
      b.mark:SetTexture(e.status and CHECK or CROSS)
    end
    if not e.cosmetic then lines[#lines + 1] = { entry = e } end
  end
  -- the room for the scroll bar only when there is one
  f.rows:SetPoint("BOTTOMRIGHT", #lines * core.RowHeight() > f.rows:GetHeight() and -22 or -10, 8)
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
