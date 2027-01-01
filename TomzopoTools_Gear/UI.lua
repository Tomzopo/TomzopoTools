local _, ns = ...
local core = TomzopoTools

local LEFT, RIGHT, BOTTOM = { 1, 2, 3, 15, 5, 4, 19, 9 }, { 10, 6, 7, 8, 11, 12, 13, 14 }, { 16, 17, 18 }
local CHECK, CROSS, ROW_INSET = core.CHECK, core.CROSS, core.ROW_INSET
local COMPLETE = { 0.1, 0.8, 0.2 } -- a row whose item and enchant are both ticked
local UNENCHANTED = { 1, 0.82, 0 } -- the item, but not its enchant: the yellow of Consumables' rows with some in the bank
local PICK_W, PICK_H, PICK_ROWS = 300, core.TALL_ROW_H, 9 -- the picker: its width beside the model, a row, and how many before it scrolls
local TIER_W = 88 -- the tier dropdown
local REP_W, REP_BESIDE_W = 138, 102 -- the reputation dropdown, and on the sheet, where its label is shorter
local EDGE = core.EDGE
-- the item list's columns in the full window: the width of the names, where the sources start, and from the right,
-- where they end and where the enchants' text starts and ends
local NAME_W, SOURCE_X, SOURCE_END, EFFECT_X, EFFECT_END = 185, 235, 166, 122, 36
local HEAD_H = 42 -- the band with the slot's name on its page
local SLOT_INSET = 2 -- like ROW_INSET, for the bigger slots

local module = { id = "gear", name = "Gear", icon = "Interface\\Icons\\INV_Chest_Plate16", order = 1, Scan = ns.ScanAll }
function module.Init()
  ns.InitDB()
  if ns.MoveChanges() > 0 then
    core.Print("The Tier 1 and Pre-Raid lists can no longer be changed. Your changes to them are now lists of your own, in the list dropdown and under Manage lists.")
  end
end
module.saved = {
  ["TomzopoToolsGearDB.custom"] = "lists", ["TomzopoToolsGearCharDB.cosmetic"] = "lists",
  ["TomzopoToolsGearDB.added"] = "lists", ["TomzopoToolsGearCharDB.added"] = "lists",
  ["TomzopoToolsGearDB.situational"] = "lists",
  ["TomzopoToolsGearDB.enchants"] = "lists", ["TomzopoToolsGearDB.owned"] = "lists",
  ["TomzopoToolsGearDB.lists"] = "lists", ["TomzopoToolsGearDB.lastList"] = "lists", ["TomzopoToolsGearDB.headings"] = "lists",
  ["TomzopoToolsGearDB.favourites"] = "lists",
  ["TomzopoToolsGearCharDB.seen"] = "collected", ["TomzopoToolsGearCharDB.enchanted"] = "collected",
}
local TRANSMOG_ICON = "Interface\\Minimap\\Tracking\\Transmogrifier"
local f                                    -- main window, the core's
local class, spec, version, set, key       -- current selection; spec and version are the ones in ns.Classes here
local listed                               -- the list picked; set is this, or its tier or reputation version
local entries = {}
local hidden = {}                          -- slots taken off the model
local slotButtons = {}
local redress                              -- an item the model needs has loaded
local CloseFlyout, OpenFlyout

-- The preset in use: nil for the plain BiS. Editing is of the list itself, so that's always on the BiS, and so is the sheet, which has
-- no dropdown for it.
local function Preset()
  if core.Docked() or f.flyout.editing then return end
  return ns.Preset(key, set)
end

-- The game's picture of an empty slot.
local function SlotArt(slot)
  local ok, _, art = pcall(GetInventorySlotInfo, ns.SLOT_INFO[slot][1])
  return ok and art or "Interface\\PaperDoll\\UI-Backpack-EmptySlot"
end

-- What can change without a new list: the shirt and tabard, and the side in view. The model is dressed again when it does.
local function CosmeticKey()
  local k = (core.Faction() or "") .. " "
  for _, e in ipairs(entries) do if e.cosmetic then k = k .. e.slot .. ":" .. (e.id or 0) .. " " end end
  return k
end

---------------------------------------------------------------- model
local HANDS = { [16] = "MAINHANDSLOT", [17] = "SECONDARYHANDSLOT" }
-- keep: leave the character turned as it is. pSlot, pID: an item to preview, with pEnchant or the enchant it would have.
local function Dress(keep, pSlot, pID, pEnchant)
  f.cosmeticKey = CosmeticKey()
  local m = f.model
  if not keep then m:SetUnit("player") end
  m:Undress()
  for _, e in ipairs(entries) do
    local id, show, enchant = e.id, not hidden[e.slot], e.enchantID
    if pSlot then
      if e.slot == pSlot then
        id, show = pID, true
        if HANDS[pSlot] then enchant = pEnchant or ns.SlotEnchant(key, set, pSlot, pID, pID ~= set.items[pSlot]) end
      elseif pSlot == 18 and (e.slot == 16 or e.slot == 17) then show = false
      elseif (pSlot == 16 or pSlot == 17) and e.slot == 18 then show = false end
    end
    if id then
      core.LoadItem(id, function() redress = true end)
      if show then
        local hand = HANDS[e.slot]
        if hand and enchant then m:TryOn("item:" .. id .. ":" .. enchant, hand, enchant) -- with its glow, if it has one
        else m:TryOn("item:" .. id, hand) end
      end
    end
  end
end

-- What's hidden is saved for the character, whatever list is open. Weapons are for each class, since hunters start with the
-- ranged one in view and the others with melee.
local WEAPONS = { [16] = true, [17] = true, [18] = true }
local function LoadHidden()
  wipe(hidden)
  for slot in pairs(TomzopoToolsGearCharDB.hidden) do hidden[slot] = true end
  local weapons = TomzopoToolsGearCharDB.hiddenWeapons[class] or class == "HUNTER" and { [16] = true, [17] = true } or { [18] = true }
  for slot in pairs(weapons) do hidden[slot] = true end
end

local function SaveHidden()
  local saved, weapons = {}, {}
  for slot in pairs(hidden) do (WEAPONS[slot] and weapons or saved)[slot] = true end
  TomzopoToolsGearCharDB.hidden, TomzopoToolsGearCharDB.hiddenWeapons[class] = saved, weapons
end

local function ToggleOnModel(slot)
  hidden[slot] = not hidden[slot] or nil
  if not hidden[slot] then -- melee and ranged weapons can't be shown together
    if slot == 18 then hidden[16], hidden[17] = true, true
    elseif slot == 16 or slot == 17 then hidden[18] = true end
  end
  SaveHidden()
  Dress(true)
  core.Refresh()
end

---------------------------------------------------------------- editing slots
local function SetSlot(slot, id) -- 0 empties the slot, nil restores the original
  ns.SetSlotItem(key, set, slot, id)
  core.Refresh()
  Dress(true)
end

-- Makes an item the slot's BiS, the one in use; the one it replaces takes its place. nil: the list's own.
local function UseItem(slot, id)
  if ns.COSMETIC[slot] then return SetSlot(slot, id) end
  ns.Promote(key, set, slot, id or set.items[slot])
  core.Refresh()
  Dress(true)
end

-- Empties the slot. What was in it stays on offer, as an alternative.
local function ClearSlot(slot)
  local id = ns.GetSlotItem(key, set, slot)
  if id and not ns.COSMETIC[slot] then
    ns.TakeOver(key, set, slot)
    ns.AddItem(key, slot, id, "alternatives")
  end
  SetSlot(slot, 0)
end

-- section: the one it was added to. Without one, or to BiS, it goes in the slot.
local function AssignItem(slot, id, section)
  if not id or not C_Item.GetItemInfoInstant(id) then return core.Print("I don't recognise that item.") end
  if not ns.FitsSlot(id, slot) then return core.Print("That item doesn't go in the " .. ns.SLOT_INFO[slot][2]:lower() .. " slot.") end
  if ns.COSMETIC[slot] then
    ns.AddItem(key, slot, id)
    return SetSlot(slot, id)
  end
  if section and section ~= "bis" then
    ns.TakeOver(key, set, slot)
    ns.AddItem(key, slot, id, section)
    return core.Refresh()
  end
  UseItem(slot, id)
end

-- One item, for the slot itself. The sections and the whole list take any number, below.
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
local function AskForItem(slot)
  StaticPopup_Show("TOMZOPOTOOLS_SET_ITEM", ns.SLOT_INFO[slot][2], nil, slot)
end

-- Any number of items at once, for the list that was open when asked. Add(id) puts one in its place and returns whether it did, and if not,
-- whether it's there already. where and wrong: for what's said after.
local function AddEach(text, askedKey, Add, where, wrong)
  local ids, added, have, odd = ns.ItemIDs(text), 0, 0, {}
  if askedKey ~= key or not f.flyout.editing then return core.Print("Nothing was added, as that list isn't being edited any more.") end
  for _, id in ipairs(ids) do
    local done, already = Add(id)
    if done then added = added + 1 elseif already then have = have + 1 else odd[#odd + 1] = id end
  end
  local function Items(n) return n == 1 and "1 item" or n .. " items" end
  if #ids == 0 then return core.Print("There's no item in that. Shift-click items, or type their IDs.") end
  if added > 0 then core.Print("Added " .. Items(added) .. where) end
  if have > 0 then core.Print(Items(have) .. " already there.") end
  if odd[1] then core.Print(wrong .. ": " .. table.concat(odd, ", ") .. ".") end
  core.Refresh()
  Dress(true)
end

-- Each to the slot it goes in.
local function AddItems(text, askedKey)
  AddEach(text, askedKey, function(id) return ns.AddAnywhere(key, set, id) end,
    ": with the slot's alternatives, or equipped where it was empty.", "Not something you can wear")
end

-- All to one section of a slot. One in another section moves, but what's in use stays in use. asked: { key, slot, section }.
local function AddToSection(text, asked)
  local slot, section = asked.slot, asked.section
  AddEach(text, asked.key, function(id)
    if not C_Item.GetItemInfoInstant(id) or not ns.FitsSlot(id, slot) then return false end
    ns.TakeOver(key, set, slot)
    local other = ns.PAIRED[slot]
    local inUse = id == ns.GetSlotItem(key, set, slot) or other and id == ns.GetSlotItem(key, set, other)
    if inUse or ns.AddedTo(key, slot, id) == section then return false, true end
    ns.AddItem(key, slot, id, section)
    return true
  end, " to " .. (section == "situational" and "Situational" or "Alternatives") .. ".", "Doesn't go in the " .. ns.SLOT_INFO[slot][2]:lower() .. " slot")
end

local function ManyItemsDialog(text, Accept)
  local function AcceptItems(dialog, asked) Accept(core.PopupEditBox(dialog):GetText(), asked) end
  return {
    text = text .. ":\nshift-click them, or type their IDs with spaces or commas between.",
    button1 = ADD or "Add", button2 = CANCEL, hasEditBox = true, editBoxWidth = 320, maxLetters = 0,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    OnShow = function(self) core.PopupEditBox(self):SetText(""); core.PopupEditBox(self):SetFocus() end,
    OnAccept = AcceptItems,
    EditBoxOnEnterPressed = function(self)
      local dialog = self:GetParent()
      AcceptItems(dialog, dialog.data)
      dialog:Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
  }
end
StaticPopupDialogs["TOMZOPOTOOLS_ADD_ITEMS"] = ManyItemsDialog("Add items for any slot", AddItems)
StaticPopupDialogs["TOMZOPOTOOLS_ADD_TO_SECTION"] = ManyItemsDialog("Add %s items for %s", AddToSection)
local function AskForItems(slot, section)
  StaticPopup_Show("TOMZOPOTOOLS_ADD_TO_SECTION", section == "situational" and section or "alternative", ns.SLOT_INFO[slot][2], { key = key, slot = slot, section = section })
end

-- list and its version: the open one if they're left out.
local function Source(list, of)
  of = of or version
  return (of.credit or "WowSims"):match("from (.-) by ") or "WowSims", (list or set).url or core.SimPage(of)
end

local function OnLinkInserted(link)
  local _, many = StaticPopup_Visible("TOMZOPOTOOLS_ADD_ITEMS")
  if not many then _, many = StaticPopup_Visible("TOMZOPOTOOLS_ADD_TO_SECTION") end
  if many and type(link) == "string" and link:find("item:") then -- after those there already
    local box = core.PopupEditBox(many)
    local text = (box:GetText() or ""):gsub("[%s,]+$", "")
    return box:SetText((text ~= "" and text .. ", " or "") .. link:match("item:(%d+)") .. ", ")
  end
  local _, dialog = StaticPopup_Visible("TOMZOPOTOOLS_SET_ITEM")
  if dialog and type(link) == "string" and link:find("item:") then
    core.PopupEditBox(dialog):SetText(link:match("item:(%d+)") or "")
  end
end
if HandleModifiedItemClick then hooksecurefunc("HandleModifiedItemClick", OnLinkInserted) end

local function OptionsFor(e)
  if e.cosmetic then return ns.GetCosmeticOptions(e.slot, e.id) end
  return ns.GetOptions(key, set, e.slot, Preset())
end

-- Whether the slot's items can be changed: in edit mode, and always for the shirt and tabard, which no list has.
local function CanEdit(slot)
  return f.flyout.editing or ns.COSMETIC[slot] ~= nil
end

-- What a hint says about Edit, where there is one: lists are only changed in the full window, and only the player's own.
local function EditHint(text) return not core.Docked() and ns.CanChange(set) and text or "" end

-- Without edit mode a slot's menu only has Show on model, so for a ring and such there's none.
local function HasMenu(e) return CanEdit(e.slot) or e.id ~= nil and ns.HasLook(e.id) end
local function MenuHint(e) return HasMenu(e) and " Right-click for options." or "" end

-- Opens a slot's page. swapping: to choose the item to use, by clicking one.
local function OpenPage(e, swapping)
  local p = f.flyout
  p.slot, p.choosing, p.swapping = e.slot, nil, swapping
  p.list:SetVerticalScroll(0)
  PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  core.Refresh()
end

-- A new item goes with the alternatives, on the slot's page where it can be seen. An empty slot, a shirt or a tabard takes it right away.
local function AddNewItem(e)
  if not e.id or e.cosmetic then return AskForItem(e.slot) end
  OpenPage(e)
  AskForItems(e.slot, "alternatives")
end

local function OpenMenu(owner, e)
  if not HasMenu(e) then return end
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle(ns.SLOT_INFO[e.slot][2])
    if e.id then
      if ns.HasLook(e.id) then
        root:CreateCheckbox("|T" .. TRANSMOG_ICON .. ":16:16|t Show on model", function() return not hidden[e.slot] end,
          function() ToggleOnModel(e.slot) end)
      end
    end
    if CanEdit(e.slot) then
      if #OptionsFor(e) > 0 then
        root:CreateButton(core.MenuText("swap", e.id and "Choose another item..." or "Choose an item..."),
          function() OpenPage(e, not e.cosmetic or nil) end) -- a click always picks a shirt or tabard
      end
      root:CreateButton(core.MenuText("add", "Add new item..."), function() AddNewItem(e) end)
    end
    if e.id and CanEdit(e.slot) then root:CreateButton(core.MenuText("remove", "Clear slot"), function() ClearSlot(e.slot) end) end
    if not CanEdit(e.slot) then
    elseif e.cosmetic and e.custom then
      root:CreateButton(core.MenuText("restore", "Use what I'm wearing"), function() SetSlot(e.slot, nil) end)
    elseif e.custom and set.items[e.slot] then
      root:CreateButton(core.MenuText("restore", "Restore original item"), function() UseItem(e.slot, nil) end)
    end
  end)
end

---------------------------------------------------------------- tooltip
local STATUS_TEXT = {
  owned = { "Collected", 0.1, 1, 0.1 },
  seen = { "Collected earlier (not in your bags or bank now)", 0.1, 1, 0.1 },
}
local function ItemTooltip(owner, id, status, hint, suffix, enchant)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetItemByID(id)
  GameTooltip:AddLine(" ")
  if suffix then GameTooltip:AddLine("WowSims uses the version " .. suffix, 1, 0.82, 0) end
  if enchant then GameTooltip:AddLine(enchant[2] .. ": " .. enchant[1], 0.12, 0.9, 0.12, true) end
  local _, _, src = ns.ItemText(id)
  if src ~= "" then GameTooltip:AddLine(src, 1, 0.82, 0, true) end
  local upgrade = ns.Upgrades[id]
  if upgrade then
    GameTooltip:AddLine("Quest: " .. upgrade[1], 1, 0.82, 0, true)
    GameTooltip:AddLine("Needs " .. upgrade[2] .. ": " .. upgrade[3], 1, 0.82, 0, true)
  end
  local s = STATUS_TEXT[status] or { "Not collected", 1, 0.25, 0.25 }
  GameTooltip:AddLine(s[1], s[2], s[3], s[4])
  GameTooltip:AddLine(hint, 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

local function ReceiveCursor(self)
  local kind, id = GetCursorInfo()
  if kind ~= "item" or not self.entry then return false end
  if not CanEdit(self.entry.slot) then
    core.Print(core.Docked() and "Lists are changed in the full window. The button beside this one's cross opens it." or ns.CanChange(set) and "Click Edit at the top of the window to add items." or "This list can't be changed. Click Edit to make your own copy.")
    return true
  end
  ClearCursor()
  AssignItem(self.entry.slot, id, self.section)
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
  if e and e.id then ItemTooltip(self, e.id, e.status, "Click for alternatives." .. MenuHint(e), e.suffix, e.enchant) end
end

-- The game's own words for what it does say more than the effect for ones like Crusader.
local function EnchantTooltip(owner, id, enchant, on, hint)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetText(enchant[2])
  GameTooltip:AddLine(enchant[1], 0.12, 0.9, 0.12, true)
  local spell = enchant.spell or select(2, C_Item.GetItemSpell(enchant.item))
  local text = spell and core.SpellText(spell) or ""
  if text ~= "" then GameTooltip:AddLine(text, 1, 0.82, 0, true) end
  if on then GameTooltip:AddLine("Your " .. ns.ItemText(id) .. " has it", 0.1, 1, 0.1)
  else GameTooltip:AddLine("Not on your " .. ns.ItemText(id) .. " yet", 1, 0.25, 0.25) end
  if hint then GameTooltip:AddLine(hint, 0.6, 0.6, 0.6) end
  GameTooltip:Show()
end
local function EnchantEnter(self)
  local row = self:GetParent()
  if not (row.entry and row.entry.enchant) then return end
  row:Light(true) -- the mouse has left the row for this
  EnchantTooltip(self, row.entry.id, row.entry.enchant, row.entry.enchanted)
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
  b.effect = b:CreateFontString(nil, "OVERLAY", core.Font("GameFontHighlightSmall"))
  b.effect2 = b:CreateFontString(nil, "OVERLAY", core.Font("GameFontHighlightSmall"))
  for _, text in ipairs({ b.effect, b.effect2 }) do
    text:SetJustifyH("LEFT")
    text:SetWordWrap(false)
    text:SetWidth(EFFECT_X - EFFECT_END)
  end
  b.effect2:SetPoint("BOTTOMLEFT", b, "BOTTOMRIGHT", 10, 0)
  return b
end

local SHORT_STAT = { ["Attack Power"] = "AP", ["Spell Power"] = "SP", Stamina = "Sta", Intellect = "Int", Spirit = "Spi", Defense = "Def" }
-- An enchant's effect short enough for its column, and the second one if it has two. The tooltip has it in full.
local function ShortEffect(effect, compact)
  effect = effect:gsub("Critical Strike Chance", "Crit"):gsub("Healing and Spell Damage", "Heal & Damage"):gsub("Resistances?", "Resist")
    :gsub("Weapon Damage", "Damage"):gsub("^Scope %((.+)%)$", "%1"):gsub(" %(.+%)$", ""):gsub("(%a+) Spells", "%1")
    :gsub(" Increase$", ""):gsub("Elemental Slayer", "Elem. Slayer"):gsub("^Mana Regen (%d+) per 5 sec%.$", "+%1 Mana / 5 sec")
  local first, second = effect:match("^(.+) and (%+.+)$")
  if not first then first, second = effect:match("^(.-), (%+.+)$") end
  if not first then return effect end
  if not compact then return first, second end
  local function Short(s) return (s:gsub("(%d+%%?) (.+)", function(n, stat) return n .. " " .. (SHORT_STAT[stat] or stat) end)) end
  local both = Short(first) .. ", " .. Short(second)
  return #both <= 17 and both or first -- no room for the second
end

local function FillEnchant(b, e, compact)
  local columns = not core.Docked()
  b:SetShown(e.enchant ~= nil and TomzopoToolsGearDB.listEnchants)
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
  core.AddSourceColumn(r, SOURCE_X, SOURCE_END)
  r.arrowButton = core.ArrowButton(r, "Next")
  r.arrowButton.texture:SetPoint("RIGHT", -5, 0)
  r:SetScript("OnClick", RowClick)
  r:SetScript("OnReceiveDrag", ReceiveCursor)
  r:SetScript("OnEnter", RowEnter)
  core.MakeRowButton(r)
  return r
end

-- Who drops the dungeon set's piece that a Tier 0.5 one takes, and in the second text where too: "Gyth", "Gyth, Blackrock Spire".
local function UpgradeDrop(upgrade)
  local who, place = core.SplitSource(upgrade[3])
  local others = who:match("^Trash(.*)$")
  if others then return place .. " trash" .. others, place .. " trash" .. others end
  return who, who .. ", " .. place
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
  local upgrade = ns.Upgrades[id]
  if upgrade then src = "Quest: " .. upgrade[1] .. "; " .. upgrade[2] .. " from " .. select(2, UpgradeDrop(upgrade)) end
  r.source:SetText(src ~= "" and src or fallback)
end

-- The full window's rows are item, source, enchant and arrow, each at the same place on every row. On the sheet there's no
-- room, so the source goes after or under the name, in words. The settings can hide the sources and the enchants: what's left
-- of them gets the room.
local function FillSource(r, id, textEnd)
  local columns, enchants = not core.Docked(), TomzopoToolsGearDB.listEnchants
  if not TomzopoToolsGearDB.listSources then return r:ShowNameOnly(columns and enchants and SOURCE_END or textEnd) end
  local src = id and select(3, ns.ItemText(id)) or ""
  local upgrade = ns.Upgrades[id]
  local tier = upgrade and "Tier 0.5: " .. UpgradeDrop(upgrade)
  if columns then
    r:ShowSource(src, NAME_W, not enchants and textEnd or nil)
    if tier then
      r.source:SetText(tier)
      r.place:SetText("Quest: " .. upgrade[1])
    end
    return
  end
  r:HideSource()
  if upgrade then
    if r.compact then r.source:SetText(tier) end -- otherwise it has the quest and piece already
    return
  end
  if src == "" then return end
  local who, _, kind = core.SplitSource(src)
  if r.compact then r.source:SetText((kind and kind .. ": " or "") .. who) else r.source:SetText((src:gsub("Crafted: ", ""))) end
end

local function FillRow(r, line)
  local e = line.entry
  r.entry = e
  FillItem(r, e.id, e.suffix, e.custom and "Added by you" or "Source unknown")
  local enchant = TomzopoToolsGearDB.listEnchants and e.enchant
  local textEnd = enchant and 68 or 38 -- before the enchant on the sheet, or the arrow
  FillSource(r, e.id, textEnd)
  r:EndText(textEnd)
  r.icon:SetDesaturated(not e.status)
  r.mark:SetShown(e.id ~= nil)
  r.mark:SetTexture(e.status and CHECK or CROSS)
  FillEnchant(r.enchant, e, r.compact)
  local color
  if e.id and e.status then color = (not enchant or e.enchanted) and COMPLETE or UNENCHANTED end
  core.RowStatus(r, color)
  r:Show()
end

---------------------------------------------------------------- the picker: a slot's options
-- With the item list in view it takes the list's place, with an arrow back. On the sheet with the dressing room
-- in view there's no list, so it's a menu beside it. It has a heading for the gear and one for the enchant (row.enchanted). Under Gear are
-- three sections, each with a divider: Equipped ("bis"), Situational and Alternatives. The item in use (row.entry) is lit in the first, the others are
-- row.alt. Each ends in a button to add an item to it. While editing they all have a grip, and can be dragged to another place or section.
-- The enchant has a panel of its own (flyout.panel) under the gear so it's in view however far that scrolls.
-- The enchant's row swaps it, and without one there's a button to add it. Both open a list of all there are (flyout.choosing), with an arrow back to the slot.
-- "Choose another item" in a slot's menu opens its page with just the items to click (flyout.swapping), and goes back to the page after.
function CloseFlyout()
  f.flyout.slot, f.flyout.choosing, f.flyout.swapping = nil, nil, nil
  f.flyout:Hide()
  f.rowsPane:Show()
end

-- The same slot again closes it.
function OpenFlyout(e)
  if f.flyout.slot == e.slot then
    CloseFlyout()
  elseif CanEdit(e.slot) and not e.id and #OptionsFor(e) == 0 then
    return AskForItem(e.slot)
  else
    return OpenPage(e)
  end
  PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  core.Refresh()
end

local function OpenAddedMenu(self)
  local slot, id = self.entry.slot, self.alt
  MenuUtil.CreateContextMenu(self, function(_, root)
    root:CreateTitle((ns.ItemText(id)))
    if not ns.COSMETIC[slot] then root:CreateButton(core.MenuText("swap", "Equip"), function() UseItem(slot, id) end) end -- a click picks those
    root:CreateButton(core.MenuText("remove", "Remove item"), function() ns.TakeOver(key, set, slot); ns.RemoveItem(key, slot, id); core.Refresh() end)
  end)
end

local function ShowEnchants(choosing) -- all there are for the slot, or back to the slot
  f.flyout.choosing, f.flyout.swapping = choosing, nil
  f.flyout.list:SetVerticalScroll(0)
  PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  core.Refresh()
end

local function SetEnchant(slot, enchant) -- 0 for none, nil restores the list's
  ns.SetSlotEnchant(key, set, slot, enchant)
  core.Refresh()
  Dress(true)
end

local function OpenEnchantMenu(self)
  local e = self.enchanted
  if not self.selected or not f.flyout.editing then return end
  MenuUtil.CreateContextMenu(self, function(_, root)
    root:CreateTitle(e.enchant[2])
    root:CreateButton(core.MenuText("remove", "Remove enchant"), function() SetEnchant(e.slot, 0) end)
    if e.pickedEnchant then root:CreateButton(core.MenuText("restore", "Restore original enchant"), function() SetEnchant(e.slot, nil) end) end
  end)
end

-- The one on the slot's page opens the list of them all, and picking one there replaces it.
local function EnchantClick(self, button)
  if button == "RightButton" then return OpenEnchantMenu(self) end
  if not f.flyout.editing then return end
  if not f.flyout.choosing then return ShowEnchants(true) end
  if not self.selected then SetEnchant(self.enchanted.slot, self.enchantID) end
  ShowEnchants(nil)
end

local function OptionClick(self, button)
  if self.enchanted then return EnchantClick(self, button) end
  local e = self.entry
  if not e or ReceiveCursor(self) or core.LinkClicked(self.alt or e.id) then return end
  if button == "RightButton" then
    if not self.alt then OpenMenu(self, e) elseif self.removable then OpenAddedMenu(self) end
  elseif self.alt and CanEdit(e.slot) then
    if f.flyout.swapping then
      f.flyout.swapping = nil
      f.flyout.list:SetVerticalScroll(0)
    end
    UseItem(e.slot, self.alt)
  end
end

---- dragging an item to another place, or another section (row.section). Onto Equipped it swaps with the one there, and the one in use
---- dragged out of it leaves the slot empty.
local drag -- its icon under the mouse, with drag.what, the item, while there is one

-- The section under the mouse, what the item goes in front of (nil: last), and the row to draw the line over.
local function DragTarget()
  local list = f.flyout.list
  if not list:IsMouseOver() then return end -- rows scrolled out of view are still there
  local at
  for i, r in ipairs(list.rows) do if r:IsShown() and r.section and r:IsMouseOver() then at = i end end
  if not at then return end
  local over = list.rows[at]
  local _, middle = over:GetCenter()
  local _, y = GetCursorPosition()
  if over.divider:IsShown() or middle and y / over:GetEffectiveScale() < middle then at = at + 1 end -- after this one
  for i = at, #list.rows do
    local r = list.rows[i]
    if not r:IsShown() or r.section ~= over.section then break end
    if r.movable and (r.alt or r.entry.id) ~= drag.what then return over.section, r.alt or r.entry.id, r end -- the list's own come first
    if r.add:IsShown() then return over.section, nil, r end
  end
  return over.section, nil, over
end

local function LightSection(section)
  for _, r in ipairs(f.flyout.list.rows) do
    r.tint:SetColorTexture(1, 0.82, 0, section and r.section == section and 0.1 or 0)
  end
end

local function EndDrag()
  if not (drag and drag.what) then return end
  drag:End()
  LightSection(nil)
end

local function OptionDragStart(self)
  if not self.movable then return end
  drag = drag or core.RowDrag(f.flyout.list, function()
    local section, _, row = DragTarget()
    LightSection(section)
    return row
  end)
  local id = self.alt or self.entry.id
  drag.slot = self.entry.slot
  if self.previewing then self.previewing = nil; Dress(true) end
  drag:Begin(self, C_Item.GetItemIconByID(id), id)
end

local function OptionDragStop()
  if not (drag and drag.what) then return end
  local id, slot, section, before = drag.what, drag.slot, DragTarget()
  EndDrag()
  if not section or slot ~= f.flyout.slot then return end
  if section == "bis" then return UseItem(slot, id) end -- the one there takes its place
  ns.TakeOver(key, set, slot)
  local inUse = id == ns.GetSlotItem(key, set, slot)
  ns.MoveItem(key, slot, id, section, before)
  if inUse then return SetSlot(slot, 0) end
  core.Refresh()
end

local function OptionEnter(self)
  if drag and drag.what then return end
  if self.enchanted then
    local slot = self.enchanted.slot
    if HANDS[slot] and not self.selected and f.left:IsShown() then Dress(true, slot, self.enchanted.id, self.enchantID); self.previewing = true end
    return EnchantTooltip(self, self.enchanted.id, ns.Enchants[self.enchanted.slot][self.enchantID], self.has,
      not f.flyout.editing and EditHint("Click Edit to swap it.") or not f.flyout.choosing and "Click to swap it. Right-click for options." or self.selected and "In use. Right-click for options." or "Click to use this instead.")
  end
  local e = self.entry
  if not e then return end
  if not self.alt then return ItemTooltip(self, e.id, e.status, "In use." .. (self.movable and " Drag it to another section to empty the slot." or "") .. MenuHint(e), e.suffix, e.enchant) end
  local hint
  if e.cosmetic or f.flyout.swapping then hint = "Click to use this instead."
  else hint = f.flyout.editing and "Click to use this instead. Drag it to move it." or EditHint("Click Edit to use it or move it.") end
  ItemTooltip(self, self.alt, ns.GetStatus(self.alt), hint .. (self.removable and (e.cosmetic and " Right-click to remove it." or " Right-click to equip or remove it.") or ""))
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
  r.heading = r:CreateFontString(nil, "OVERLAY", core.Font("GameFontNormal"))
  r.heading:SetPoint("CENTER", 0, 1)
  core.AddDivider(r)
  r:SetScript("OnClick", OptionClick)
  r:SetScript("OnReceiveDrag", ReceiveCursor)
  r:SetScript("OnEnter", OptionEnter)
  r:HookScript("OnLeave", OptionLeave)
  r:SetScript("OnDragStart", OptionDragStart)
  r:SetScript("OnDragStop", OptionDragStop)
  r.arrowButton = core.SwapMark(r, "Swap")
  r.grip = core.Grip(r)
  r.count = r:CreateFontString(nil, "OVERLAY", core.Font("GameFontNormalSmall")) -- a section's collected items
  r.count:SetPoint("BOTTOMRIGHT", -4, 5)
  core.MakeRowButton(r)
  r.add = core.AddButton(r)
  r.add:SetPoint("LEFT")
  r.add:SetPoint("RIGHT")
  r.add:SetScript("OnReceiveDrag", function(self) if self.onClick then ReceiveCursor(self) end end)
  return r
end

local function AddItem(self)
  if ReceiveCursor(self) then return end
  if self.section and self.section ~= "bis" then return AskForItems(self.entry.slot, self.section) end
  AskForItem(self.entry.slot) -- Equipped holds one
end

local ADD_TEXT = { bis = "Add equipped item", situational = "Add situational item", alternatives = "Add alternative" }
-- line: { heading }, { divider }, { enchanted = entry, id = its enchant or another, swap = says a click swaps it }, { entry, alt, mine = added by the player,
-- movable = can be dragged, removable }, or { add = "item" or "enchant", to = entry }. section: the one of the three it's in, if any,
-- and a divider's count = { have, total }.
local function FillOption(r, line)
  local e, alt, enchanted = line.entry, line.alt, line.enchanted
  r.entry, r.alt, r.enchanted, r.mine = e, alt, enchanted, line.mine
  r.enchantID, r.section, r.movable, r.removable = line.id, line.section, line.movable or false, line.removable or false
  r.grip:SetShown(r.movable)
  if r.movable then r:RegisterForDrag("LeftButton") else r:RegisterForDrag() end -- registered, a click that slips a little is lost
  r.selected, r.still = e ~= nil and not alt or enchanted ~= nil and line.id == enchanted.enchantID, e == nil and not enchanted
  local plain = line.heading == nil and line.divider == nil and line.add == nil
  r:EnableMouse(plain)
  r.heading:SetText(line.heading or "")
  r.band:SetShown(line.heading ~= nil)
  r.arrowButton:SetShown(line.swap or false)
  r.unlit = enchanted ~= nil -- an enchant in use isn't lit up
  r:EndText(line.swap and r.arrowButton.width or r.movable and r.grip.width or 18)
  r:ShowDivider(line.divider)
  local count = line.count
  r.count:SetShown(count ~= nil and count[2] > 0)
  if count then
    r.count:SetText(count[1] .. " / " .. count[2])
    if count[1] == count[2] then r.count:SetTextColor(0.1, 1, 0.1) else r.count:SetTextColor(0.6, 0.6, 0.6) end
  end
  r.add:SetShown(line.add ~= nil)
  for _, part in ipairs({ r.box, r.icon, r.border, r.mark, r.name, r.source }) do part:SetShown(plain) end
  if line.add then
    r.add.entry, r.add.section = line.to, line.section -- for an item dropped on it
    if line.add == "item" then r.add:Setup(ADD_TEXT[line.section] or "Add another item", line.section and line.section ~= "bis" and "Drop an item here, or click to enter any number of links or IDs." or "Drop an item here, or click to enter its link or ID.", AddItem)
    else r.add:Setup("Add enchant", "Choose from every enchant for this slot.", function() ShowEnchants(true) end) end
  end
  if not plain then return r:Show() end
  local status
  if enchanted then
    local enchant = ns.Enchants[enchanted.slot][line.id]
    if r.selected then status = enchanted.enchanted else status = ns.HasEnchant(enchanted.id, line.id) end
    r.has = status
    r.icon:SetTexture(EnchantIcon(enchant))
    r.border:SetVertexColor(0.5, 0.5, 0.5)
    r.name:SetText(enchant[2])
    r.name:SetTextColor(1, 1, 1)
    r.source:SetText(enchant[1])
  else
    status = e.status
    if alt then status = ns.GetStatus(alt) end
    FillItem(r, alt or e.id, not alt and e.suffix or nil,
      e.cosmetic and (status and "Collected" or "Not collected") or (line.mine or not alt and e.custom) and "Added by you" or "Source unknown")
  end
  r:Light(r:IsMouseOver() or false)
  r.icon:SetDesaturated(not status)
  r.mark:SetTexture(status and CHECK or CROSS)
  r:Show()
end

local DrawPreset -- below
local function ToggleEditing()
  if not ns.CanChange(set) then return core.AskForCopy(ns.book) end
  local preset = Preset()
  f.flyout.editing = not f.flyout.editing
  PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  EndDrag()
  DrawPreset()
  core.Refresh()
  if preset or Preset() then Dress(true) end -- to the BiS for editing, or back
end

-- While editing, a band across the top of the item list, and of a slot's page, says so: the header's button alone is easy
-- to miss. Place it with bar:Place(parent's left, top, right).
local EDIT_BAR_H = 34
local function EditBar(parent, hint)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(EDIT_BAR_H - 4)
  bar.back = bar:CreateTexture(nil, "BACKGROUND")
  bar.back:SetAllPoints()
  bar.back:SetColorTexture(1, 0.82, 0, 0.12)
  bar.line = bar:CreateTexture(nil, "ARTWORK")
  bar.line:SetPoint("BOTTOMLEFT")
  bar.line:SetPoint("BOTTOMRIGHT")
  bar.line:SetHeight(1)
  bar.line:SetColorTexture(1, 0.82, 0, 0.6)
  bar.title = bar:CreateFontString(nil, "OVERLAY", core.Font("GameFontNormal"))
  bar.title:SetPoint("LEFT", 8, 0)
  bar.title:SetText("Edit Mode")
  bar.hint = bar:CreateFontString(nil, "OVERLAY", core.Font("GameFontDisableSmall"))
  bar.hint:SetPoint("LEFT", bar.title, "RIGHT", 8, 0)
  bar.hint:SetPoint("RIGHT", -8, 0)
  bar.hint:SetJustifyH("LEFT")
  bar.hint:SetWordWrap(false)
  bar.hint:SetText(hint)
  bar:Hide()
  function bar:Place(left, top, right)
    self:ClearAllPoints()
    self:SetPoint("TOPLEFT", left, -top)
    self:SetPoint("TOPRIGHT", -right, -top)
  end
  return bar
end

local PAGE_HINT = "Click an item to equip it, or drag it to another section."
local function CreateFlyout()
  local p = CreateFrame("Frame", nil, f)
  p:Hide()
  p:EnableMouse(true)
  p.background = core.MenuBackground(p)
  -- The band with the slot's name, and what's on it, go together: under the Edit Mode band while that shows.
  p.head = CreateFrame("Frame", nil, p)
  p.head:SetHeight(HEAD_H)
  p.band = core.PageBand(p.head, HEAD_H)
  p.icon = p.head:CreateTexture(nil, "ARTWORK")
  p.icon:SetSize(28, 28)
  local border = p.head:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Common\\WhiteIconFrame")
  border:SetAllPoints(p.icon)
  border:SetVertexColor(0.5, 0.5, 0.5)
  p.title = p.head:CreateFontString(nil, "OVERLAY", core.Font("GameFontNormalLarge"))
  p.title:SetPoint("LEFT", p.icon, "RIGHT", 9, 0)
  p.back = core.BackButton(p.head, function()
    if p.choosing or p.swapping then return ShowEnchants(nil) end
    CloseFlyout()
    core.Refresh()
  end)
  p.back:SetPoint("TOPLEFT", 10, -7)
  p.back:SetHeight(30)
  p.close = CreateFrame("Button", nil, p.head, "UIPanelCloseButtonNoScripts")
  p.close:SetSize(18, 18)
  p.close:SetPoint("TOPRIGHT", -8, -13)
  p.close:SetScript("OnClick", function() CloseFlyout(); core.Refresh() end)
  p.list = core.CreateRowList(p, CreateOption, FillOption)
  p.panel = core.SidePane(p)
  p.panel:EnableMouse(true)
  p.panel.edge = core.CrossDivider(p.panel, 0)
  p.enchant = core.CreateRowList(p.panel, CreateOption, FillOption)
  p.enchant:SetPoint("TOPLEFT", 9, -12)
  p.enchant:SetPoint("BOTTOMRIGHT", -9, 10)
  p:SetScript("OnHide", EndDrag)
  p.show = core.IconCheck(p.head, TRANSMOG_ICON, "Show on model",
    function() if p.slot then ToggleOnModel(p.slot) end end)
  -- Off until Edit in the header is clicked: nothing on the page can change by accident, not even which item or enchant is in use.
  p.editing = false
  p.editBar = EditBar(p, PAGE_HINT)
  p.reset = core.MenuLine(p, "", function() if p.slot and CanEdit(p.slot) then UseItem(p.slot, nil) end end)
  f.flyout = p
end

-- pane: in the item list's place.
local function PlaceFlyout(pane, height)
  local p = f.flyout
  for _, part in ipairs(p.background) do part:SetShown(not pane) end
  local back = pane or p.choosing ~= nil or p.swapping ~= nil
  p.back:SetShown(back)
  p.close:SetShown(not pane)
  local right = pane and -14 or -30
  p.show:SetPoint("TOPRIGHT", right, -11)
  p.icon:SetPoint("LEFT", p.head, "TOPLEFT", back and 42 or 12, -HEAD_H / 2 - 1)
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

local SECTION_NAMES = { bis = "Equipped", situational = "Situational", alternatives = "Alternatives" }
local SHOWN_SECTIONS = { "bis", "situational", "alternatives" }
-- The sections the progress can count as well as the BiS, each with its setting.
local TRACKED = {
  { setting = "trackSituational", section = "situational", name = "Situational", short = "Sit." },
  { setting = "trackAlternatives", section = "alternatives", name = "Alternatives", short = "Alt." },
}
-- What's on a slot's page, and on the one with every enchant for it.
local function SlotLines(e)
  local lines = {}
  local options, mine, sections, all = OptionsFor(e)
  local swapping = f.flyout.swapping
  local editing = f.flyout.editing and not swapping
  lines[1] = { heading = "Gear" }
  if e.cosmetic then
    if e.id then
      lines[2] = { entry = e }
      if #options > 0 then lines[3] = { divider = "Other choices", slim = true } end
    end
    lines[#lines + 1] = { add = "item", to = e } -- above the many shirts and tabards, which can always be changed
    for _, id in ipairs(options) do lines[#lines + 1] = { entry = e, alt = id, mine = mine[id], removable = mine[id] } end
    return lines
  end
  for _, at in ipairs(SHOWN_SECTIONS) do
    local top = #lines + 1
    lines[top] = { divider = SECTION_NAMES[at], slim = true, section = at, count = { ns.SectionCount(sections, all, at) } }
    for _, id in ipairs(all) do -- Equipped is the one in use, lit
      if sections[id] == at then
        local other = id ~= e.id
        lines[#lines + 1] = { entry = e, alt = other and id or nil, mine = mine[id], section = at, movable = editing, removable = editing and other,
          swap = swapping and other }
      end
    end
    if editing and (at ~= "bis" or not e.id) then lines[#lines + 1] = { add = "item", to = e, section = at } -- Equipped holds one
    elseif #lines == top then lines[top] = nil end -- an empty section only shows while editing
  end
  if #lines == 1 then lines[2] = { divider = "Nothing here yet." .. EditHint(" Click Edit to add items."), slim = true } end
  return lines
end

-- What's in the panel under them.
local function PinnedLines(e, common, rest)
  if e.cosmetic or not e.enchant and (#common + #rest == 0 or not f.flyout.editing) then return {} end
  return { { heading = "Enchant" }, e.enchant and { enchanted = e, id = e.enchantID, swap = f.flyout.editing } or { add = "enchant", to = e } }
end

local function EnchantLines(e, common, rest)
  local lines = {}
  local function Section(heading, ids)
    if #ids == 0 then return end
    lines[#lines + 1] = { heading = heading }
    for _, id in ipairs(ids) do lines[#lines + 1] = { enchanted = e, id = id } end
  end
  Section("Used in this spec's lists", common)
  Section(#common > 0 and "All others" or "All enchants", rest)
  return lines
end

local function DrawFlyout()
  local p = f.flyout
  local e
  for _, entry in ipairs(entries) do if entry.slot == p.slot then e = entry end end
  if not e then return CloseFlyout() end
  local pane = f.list:IsShown()
  local common, rest = ns.AllEnchants(class, spec, e)
  if #common + #rest == 0 or not p.editing then p.choosing = nil end -- the slot was emptied, or another list has something else in it
  if not p.editing or e.cosmetic or #OptionsFor(e) == 0 then p.swapping = nil end
  local lines = p.choosing and EnchantLines(e, common, rest) or SlotLines(e)
  local pinned = (p.choosing or p.swapping) and {} or PinnedLines(e, common, rest)
  p.icon:SetTexture(SlotArt(e.slot))
  p.title:SetText(ns.SLOT_INFO[e.slot][2] .. (p.choosing and ": enchants" or p.swapping and ": choose an item" or ""))
  p.show.box:SetChecked(not hidden[e.slot])
  p.reset.text:SetText(e.cosmetic and "Use what I'm wearing" or "Restore original item")
  p.show:SetShown(not p.choosing and not p.swapping and e.id ~= nil and ns.HasLook(e.id) and f.left:IsShown())
  p.back:SetPoint("RIGHT", (pane and -14 or -30) - (p.show:IsShown() and 52 or 0), 0) -- clear of the button or the cross
  p.reset:SetShown(CanEdit(e.slot) and not p.choosing and not p.swapping and e.custom and (e.cosmetic or set.items[e.slot] ~= nil) and true or false)

  -- from the bottom: the enchant's panel, the line that restores the item, and the list in what's left
  local side = pane and 12 or 8
  local editBar = p.editing and not e.cosmetic -- at the very top; shirts and tabards need no edit mode
  p.editBar:SetShown(editBar)
  p.editBar.hint:SetText(p.swapping and "Click an item to use it." or PAGE_HINT)
  p.editBar:Place(side, 6, side)
  local headTop = editBar and EDIT_BAR_H + 4 or 0
  p.head:ClearAllPoints()
  p.head:SetPoint("TOPLEFT", 0, -headTop)
  p.head:SetPoint("TOPRIGHT", 0, -headTop)
  local top = headTop + HEAD_H + 8
  local enchant = p.enchant:LinesHeight(pinned)
  local panel = enchant > 0 and enchant + 22 or 0
  local edge = pane and 0 or 3 -- inside the menu's border
  local under = panel + edge + 10
  local foot = under + (p.reset:IsShown() and 24 or 2)
  local want = p.list:LinesHeight(lines)
  local room = pane and f.list:GetHeight() - top - foot or PICK_ROWS * PICK_H - enchant
  local rows = math.max(1, math.min(want, room))
  p.list:SetPoint("TOPLEFT", side, -top)
  p.list:SetPoint("RIGHT", want > room and -24 or -side, 0) -- room for the scroll bar
  p.list:SetHeight(rows)
  p.reset:SetPoint("BOTTOMLEFT", side, under)
  p.panel:SetPoint("BOTTOMLEFT", edge, edge)
  p.panel:SetPoint("BOTTOMRIGHT", -edge, edge)
  p.panel:SetHeight(math.max(1, panel))
  p.panel:SetShown(enchant > 0)
  local across = pane and f.list:GetWidth() or PICK_W -- as a menu, up to the menu's border
  p.panel.edge:Fit(across)
  p.reset:SetPoint("RIGHT", -side, 0)
  PlaceFlyout(pane, top + rows + foot)
  p.band:Fit(across)
  f.rowsPane:SetShown(not pane)
  p.list:SetLines(lines)
  p.enchant:SetLines(pinned)
  p:Show()
end

---------------------------------------------------------------- dressing room slots
-- A slot's enchant, small, on the side of the model. A click opens the list of enchants.
local function SlotEnchantClick(e)
  if f.flyout.slot ~= e.slot then OpenFlyout(e) end
  if f.flyout.editing then ShowEnchants(true) end
end

local function CreateSlotEnchant(slotButton)
  local b = CreateFrame("Button", nil, slotButton)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 1, -1)
  b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.border = b:CreateTexture(nil, "OVERLAY")
  b.border:SetTexture("Interface\\Common\\WhiteIconFrame")
  b.border:SetAllPoints()
  b.border:SetVertexColor(0.5, 0.5, 0.5)
  b.mark = core.CornerMark(b, b.border)
  b.mark:SetSize(11, 11)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b:SetScript("OnClick", function() SlotEnchantClick(slotButton.entry) end)
  b:SetScript("OnEnter", function(self)
    local e = slotButton.entry
    EnchantTooltip(self, e.id, e.enchant, e.enchanted, f.flyout.editing and "Click to swap it." or "Click for the slot's page.")
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

-- Level with the slot's bottom, or centred above a weapon. The tick or cross in a slot's bottom right
-- corner sticks out 5 to the side, so on the left column the enchant sits a little further out.
local function PlaceSlotEnchant(slotButton, size, point, meets, x, y)
  local b = slotButton.enchant
  b:SetSize(size, size)
  b:ClearAllPoints()
  b:SetPoint(point, slotButton, meets, x, y)
end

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
    return ItemTooltip(self, e.id, e.status, "Click for " .. (e.cosmetic and "more choices" or "alternatives") .. "." .. MenuHint(e), e.suffix, e.enchant)
  end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText(ns.SLOT_INFO[e.slot][2])
  GameTooltip:AddLine(CanEdit(e.slot) and "Empty. Click to choose an item." or "Empty.", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

local function CreateSlot(parent, slot)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(38, 38)
  b.empty = b:CreateTexture(nil, "BACKGROUND")
  b.empty:SetAllPoints()
  b.empty:SetTexture(SlotArt(slot))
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
  b.enchant = CreateSlotEnchant(b)
  slotButtons[slot] = b
  return b
end

---------------------------------------------------------------- the lists: which one, and which version of it
-- Magtheridon for raid gear, standing in for Umbrinoth of the Barrow Deeps, who has no icon; General
-- Drakkisath for gear from before the raids.
local RAIDS = { "Hyjal Summit", "Barrow Deeps", "Onyxia's Lair" }
local function HasRaidGear(list)
  for _, id in pairs(list.items) do
    for _, raid in ipairs(RAIDS) do if ns.Items[id][3]:find(raid, 1, true) then return true end end
  end
  return next(list.items) == nil -- a blank list is the player's to fill
end
function ns.ListIcon(list)
  if list.id then return list.icon or "Interface\\Icons\\INV_Misc_Book_09" end -- the player's own
  local icon = "Interface\\Icons\\Achievement_Boss_GeneralDrakkisath"
  if (list.name == "BiS" or list.name:find("^Tier 1")) and HasRaidGear(list) then icon = "Interface\\Icons\\Achievement_Boss_Magtheridon" end
  return icon
end

local function RepName(darkspear)
  if not darkspear then return "Alterac Valley" end
  return core.Faction() == "Alliance" and "Theramore" or "Darkspear"
end

local function PresetLabel(preset) return core.MenuText(preset and "preset" or "bis", preset and preset.name or "BiS") end
-- What the preset dropdown says.
function DrawPreset()
  if not set then return end
  local preset = Preset()
  core.SetDropdownText(f.preset, PresetLabel(preset))
  f.preset:SetEnabled(set.presets ~= nil and #set.presets > 0) -- grey without any to pick
end

-- Full window: the preset under the list, then tier and reputation. On the sheet the dropdown that picks version and list gives up room
-- for tier or reputation, and there are no presets: it always has the BiS. Tier and reputation show only on lists that have such versions.
function module.Header(docked, shown)
  if not (listed and shown) then
    for _, dropdown in ipairs({ f.preset, f.tier, f.rep }) do dropdown:Hide() end
    return
  end
  local tier = listed.tier ~= nil
  local rep = ns.RepList(version, listed) ~= nil
  if docked then f.specDropdown:SetWidth(core.BESIDE_W - 190) end -- beside the view button
  f.preset:SetShown(not docked)
  DrawPreset()
  f.tier:SetShown(tier)
  f.rep:SetShown(rep)
  local repW = docked and REP_BESIDE_W or REP_W
  f.rep:SetWidth(repW)
  core.SetDropdownText(f.rep, docked and not TomzopoToolsGearCharDB.darkspear and "Alterac" or RepName(TomzopoToolsGearCharDB.darkspear))
  local after = docked and f.dropdown or f.preset -- each goes right of the one before
  local function Place(dropdown)
    dropdown:ClearAllPoints()
    dropdown:SetPoint("LEFT", after, "RIGHT", 6, 0)
    after = dropdown
  end
  if tier then Place(f.tier) end
  if rep then Place(f.rep) end
  f.headerEnd = after
  core.SetDropdownText(f.tier, TomzopoToolsGearCharDB.tier and "Tier set" or "No tier")
  if docked then
    f.dropdown:SetWidth(f.dropdown:GetWidth() - (tier and TIER_W + 6 or 0) - (rep and repW + 6 or 0)) -- the core has just set it
  end
end

-- The list saved for the sheet or the full window: a provided one's name, or # and the id of one of the player's. listSpec has the spec it was
-- picked on: on another it's the first of the player's own, and without any the provided one by that name, or the first.
-- opening: as if nothing was picked. Also says whether it's one of the player's that they didn't pick.
local function SavedList(opening)
  local place = core.PlaceKey()
  local saved, savedSpec = TomzopoToolsGearCharDB.list[place] or "", TomzopoToolsGearCharDB.listSpec[place]
  for _, list in ipairs(opening and {} or ns.MyLists(class, spec.name)) do if saved == "#" .. list.id then return list end end
  local picked = not opening and (savedSpec == class .. "/" .. spec.name or not savedSpec and saved:find("^[^#]")) -- older versions saved no spec
  if not picked then
    local first, starred = ns.FirstList(class, spec.name)
    if first then return first, true end
    if starred then saved = starred.list end -- a provided one, for the version the core has just picked
  end
  return (core.Named(ns.BaseLists(version), saved))
end
local function SaveList(list, class, specName)
  local place = core.PlaceKey()
  TomzopoToolsGearCharDB.list[place] = list.id and "#" .. list.id or list.name
  TomzopoToolsGearCharDB.listSpec[place] = class .. "/" .. specName
end

-- keep: another version of the same list, so leave the model and an open picker as they are.
local function UseList(list, keep)
  listed = list
  set = TomzopoToolsGearCharDB.tier and listed.tier or TomzopoToolsGearCharDB.darkspear and ns.RepList(version, listed) or listed
  key = ns.SetKey(class, spec, version, set)
  SaveList(listed, class, spec.name)
  if not ns.CanChange(set) then f.flyout.editing = false end
  if not keep then
    LoadHidden()
    CloseFlyout()
  end
  entries = ns.BuildEntries(key, set, Preset())
  Dress(keep)
end
local function PickList(list, keep)
  UseList(list, keep)
  core.PlaceHeader()
  core.Refresh()
end

-- What the core asks of its lists: see the top of its Core.lua.
local lists = ns.book
module.lists = lists
lists.title, lists.prefix = "Gear Lists", "TZT"
function lists.Shown() return class, spec, version, listed, set end
lists.Provided, lists.Name, lists.Icon, lists.Source = ns.BaseLists, ns.ListName, ns.ListIcon, Source
function lists.CopyName(list) return "My " .. ns.ListName(list) end
function lists.Options(root, list, class, spec, version) ns.TrackOption(root, class, spec, version, list) end -- in Tooltip.lua
function lists.Tracks(list, class, spec, version) return ns.IsTracked(class, spec, version, list) end
function lists.Track(list, class, spec, version) ns.ToggleTracked(class, spec, version, list) end
function lists.Status(list, v)
  local _, have, total = ns.BuildEntries(ns.SetKey(class, spec, v, list), list)
  return total > 0 and have .. " / " .. total .. " collected" or "Blank"
end
function lists.New(c, s, v, name, from) return ns.NewList(c, s.name, name, from, from and ns.SetKey(c, s, v, from)) end
function lists.Open(list, newClass, newSpec, newVersion, editing)
  SaveList(list, newClass, newSpec)
  core.FollowLink(lists, newClass, newSpec, newVersion or version.name, list)
  core.Select(newClass, newSpec, newVersion or version.name)
  if editing and not core.Docked() and not f.flyout.editing then ToggleEditing() end
end
function lists.Export(list, c, s, v, as) return ns.ExportList(c, s.name, list, ns.SetKey(c, s, v, list), as) end
lists.Read, lists.Import = ns.ReadList, ns.ImportList

-- Another spec opens on the first of the player's own lists for it. Without any, the list stays the same across classes, specs and versions,
-- where they have it. The same goes for opening the window. Its linked consumables open with it, but not when it's just
-- shown again, as the player may have picked others since.
function module.Select(opening)
  local was, wasVersion = listed, version
  class = core.selected.class
  spec = core.Named(ns.Classes[class], core.selected.spec.name)
  version = core.Named(spec.versions, core.selected.version.name)
  local atlas = "dressingroom-background-" .. class:lower()
  if core.HasAtlas(atlas) then f.modelBG:SetAtlas(atlas) else f.modelBG:SetColorTexture(0.05, 0.05, 0.07, 1) end
  local list, first = SavedList(opening)
  UseList(list)
  if first or was and (was ~= listed or wasVersion ~= version) then core.FollowLink(lists, class, spec.name, version.name, listed) end
end

function module.Expand()
  local db = TomzopoToolsGearCharDB
  db.list.last, db.listSpec.last = db.list.sheet, db.listSpec.sheet
end
function module.Credit() return not listed.id and version.credit or nil end
module.Source = Source

local function CreateSelectors()
  f.preset = core.CreateDropdown(f, core.COLUMN2_W)
  f.preset:SetPoint("TOPLEFT", core.COLUMN2_X, -58) -- always under the lists, even with no version left of it
  f.preset:SetupMenu(function(_, root)
    if not set then return end
    local function Add(preset)
      root:CreateRadio(PresetLabel(preset), function() return Preset() == preset end, function()
        ns.PickPreset(key, preset)
        if preset and f.flyout.editing then ToggleEditing() end
        DrawPreset()
        core.Refresh()
        entries = ns.BuildEntries(key, set, Preset()) -- on another tab Refresh draws that one
        Dress(true)
      end)
    end
    Add(nil)
    for _, preset in ipairs(set.presets or {}) do Add(preset) end
  end)
  -- A choice between versions of a list, kept for the character under a key: off (nil) or on.
  local function VariantDropdown(key, width, names)
    local dropdown = core.CreateDropdown(f, width)
    dropdown:SetupMenu(function(_, root)
      local off, on = names()
      for _, choice in ipairs({ { off }, { on, true } }) do
        root:CreateRadio(choice[1], function() return TomzopoToolsGearCharDB[key] == choice[2] end, function()
          TomzopoToolsGearCharDB[key] = choice[2]
          PickList(listed, true)
        end)
      end
    end)
    return dropdown
  end
  f.tier = VariantDropdown("tier", TIER_W, function() return "No tier", "Tier set" end)
  f.rep = VariantDropdown("darkspear", REP_W, function() return RepName(false), RepName(true) end)
end

---------------------------------------------------------------- the tab
-- Edit mode, for every slot's page, in the full window only: a button that says Edit with a pencil, and Done with a tick while editing. It ends when the window closes.
local PENCIL = "Interface\\Buttons\\UI-GuildButton-PublicNote-Up"
local function EditTooltip(self)
  GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
  if f.flyout.editing then
    GameTooltip:SetText("Editing lists")
    GameTooltip:AddLine("Click when you're done. Closing the window does it too.", 1, 1, 1, true)
  elseif not ns.CanChange(set) then
    GameTooltip:SetText("Recommended list")
    GameTooltip:AddLine("It can't be changed. Click to make your own copy, which can.", 1, 1, 1, true)
  else
    GameTooltip:SetText("Edit lists")
    GameTooltip:AddLine("Add, move and remove items, and change what's equipped and its enchants, on each slot's page.", 1, 1, 1, true)
  end
  GameTooltip:Show()
end

local function CreateEditButton()
  local b = core.TextButton(f, core.ButtonWidth(), function(self)
    ToggleEditing()
    if GameTooltip:IsOwned(self) then EditTooltip(self) end
  end)
  b:SetScript("OnEnter", EditTooltip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- The icon is part of the text, so the game centres them together. It moves a button's text itself when pressed, so anchoring
  -- the text here made it jump.
  function b:Draw()
    local editing = f.flyout.editing
    self:SetText(("|T%s:14:14|t %s"):format(editing and core.CHECK or PENCIL, editing and "Done" or "Edit"))
  end
  f.editButton = b
end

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
  CreateEditButton()

  local list = core.SidePane(f)
  f.list = list
  f.edges = core.PaneEdges(f, left)
  f.edges:SetPoint("TOPLEFT", EDGE, -core.TOP)
  f.rowsPane = CreateFrame("Frame", nil, list) -- the rows and their scroll bar, hidden while a slot is open
  f.rowsPane:SetAllPoints()
  f.rows = core.CreateRowList(f.rowsPane, CreateRow, FillRow, function() return TomzopoToolsGearDB.compactGear end)
  f.rows:SetPoint("TOPLEFT", 10, -9)
  f.rows:SetPoint("BOTTOMRIGHT", -22, 8)
  f.editBar = EditBar(f.rowsPane, "Open a slot to change it.")
  local add = core.AddButton(f.editBar, true)
  f.editBar.add = add
  add:SetPoint("RIGHT", -4, 0)
  local function Drop() -- an item held by the mouse, as on a slot page's buttons
    local kind, id = GetCursorInfo()
    if kind ~= "item" then return false end
    ClearCursor()
    AddItems(tostring(id), key)
    return true
  end
  add:Setup("Add items", "Drop an item here, or click to enter links or IDs. Each goes to the slot it fits.", function()
    if not Drop() then StaticPopup_Show("TOMZOPOTOOLS_ADD_ITEMS", nil, nil, key) end
  end)
  add:SetScript("OnReceiveDrag", Drop)
  f.editBar.hint:SetPoint("RIGHT", f.editBar.add, "LEFT", -8, 0)
end

-- Full window: dressing room and list side by side. On the sheet: one at a time, and only to look at.
function module.Layout(shown, docked, w, h)
  local listOnly = docked and TomzopoToolsGearDB.dockView == "list"
  local foot = core.Foot() -- the progress on the sheet; the full window has no footer
  f.left:SetPoint("BOTTOMLEFT", EDGE, foot)
  f.edges:SetPoint("BOTTOMRIGHT", -EDGE, foot)
  f.left:SetWidth(docked and w - 2 * EDGE or 397)
  f.edges:SetShown(shown)
  f.edges.divider:SetShown(not docked)
  f.edges.bottom:SetShown(docked) -- above the progress bar; the full window ends there
  f.edges:Fit(w - 2 * EDGE)
  f.viewButton:SetShown(docked and shown)
  if docked then f.flyout.editing = false end -- straight from the full window, without closing it
  f.editButton:SetShown(shown and not docked)
  f.editButton:SetPoint("TOPRIGHT", -10, -60) -- under Manage lists, level with the second row
  f.editButton:SetWidth(core.ButtonWidth())
  f.editButton:Draw()
  f.viewButton:SetText(listOnly and "Dressing room" or "Item list")
  f.left:SetShown(shown and not listOnly)
  f.list:SetShown(shown and (listOnly or not docked))
  f.list:ClearAllPoints()
  if docked then f.list:SetPoint("TOPLEFT", EDGE, -core.TOP) else f.list:SetPoint("TOPLEFT", f.left, "TOPRIGHT") end
  f.list:SetPoint("BOTTOMRIGHT", -EDGE, foot)

  local step = math.min(50, math.floor((h - core.TOP - foot - 14) / 8))
  local size, top = math.min(38, step - 3), step < 50 and -8 or -14
  local small = math.floor(size * 0.55) -- the enchants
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
      PlaceSlotEnchant(b, small, "BOTTOMLEFT", "BOTTOMRIGHT", 8, 0)
      n = n + 1
    end
  end
  for i, slot in ipairs(RIGHT) do
    local b = slotButtons[slot]
    b:SetSize(size, size)
    b:ClearAllPoints()
    b.y = top - (i - 1) * step
    b:SetPoint("TOPRIGHT", -12, b.y)
    PlaceSlotEnchant(b, small, "BOTTOMRIGHT", "BOTTOMLEFT", -5, 0)
  end
  for i, slot in ipairs(BOTTOM) do
    local b = slotButtons[slot]
    b:SetSize(size, size)
    b:ClearAllPoints()
    b:SetPoint("BOTTOM", (i - 2) * (size + 12), 12)
    PlaceSlotEnchant(b, small, "BOTTOM", "TOP", 0, 5)
  end
end

---------------------------------------------------------------- drawing
function module.Refresh()
  entries = ns.BuildEntries(key, set, Preset())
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
    b.enchant:SetShown(e.enchant ~= nil and TomzopoToolsGearDB.showEnchants)
    if e.enchant then
      b.enchant.icon:SetTexture(EnchantIcon(e.enchant))
      b.enchant.icon:SetDesaturated(not e.enchanted)
      b.enchant.mark:SetTexture(e.enchanted and CHECK or CROSS)
    end
    if not e.cosmetic then lines[#lines + 1] = { entry = e } end
  end
  -- the room for the scroll bar only when there is one
  local editing = f.flyout.editing
  f.editBar:SetShown(editing)
  f.rows:SetPoint("TOPLEFT", 10, editing and -9 - EDIT_BAR_H or -9) -- under the band that says so
  local right = #lines * f.rows:RowHeight() > f.rows:GetHeight() and 22 or 10
  f.rows:SetPoint("BOTTOMRIGHT", -right, 8)
  f.editBar:Place(10, 9, right) -- as wide as the rows
  f.rows:SetLines(lines)
  if f.flyout.slot then DrawFlyout() end

  -- The progress is the list's, so a preset doesn't change it. By the settings the situational items and the alternatives count too. Then the
  -- bar has them all, and under it a bar each for the BiS and those tracked. A section with nothing in it has none.
  local own, have, total = ns.BuildEntries(key, set)
  local inUse = {}
  for _, e in ipairs(own) do if e.id and not e.cosmetic then inUse[e.id] = true end end
  local sections, parts = ns.SectionTotals(key, set, inUse), {}
  for _, track in ipairs(TRACKED) do
    local count = sections[track.section]
    if TomzopoToolsGearDB[track.setting] and count[2] > 0 then
      parts[#parts + 1] = { count[1], count[2], track.name .. " " .. count[1] .. " / " .. count[2], track.short .. " " .. count[1] .. "/" .. count[2] }
    end
  end
  if parts[1] then
    table.insert(parts, 1, { have, total, "BiS " .. have .. " / " .. total, "BiS " .. have .. "/" .. total })
    for i = 2, #parts do have, total = have + parts[i][1], total + parts[i][2] end
  end
  core.SetProgress(have, total, total > 0 and (have .. " / " .. total .. " collected") or core.Docked() and "Blank: add items in the full window" or ns.CanChange(set) and "Blank: click Edit to add items" or "Blank: click Edit to make your own", parts[1] and parts)
  f.editButton:Draw()
end

function module.Show() Dress() end
function module.Hide()
  CloseFlyout()
  f.flyout.editing = false
  DrawPreset()
end

function module.Settings(Header, Check, Choose)
  Header("Item list")
  Check(TomzopoToolsGearDB, "compactGear", "Compact gear list",
    "One line for each item, so the whole list fits without scrolling. Turn this off for taller rows, "
    .. "which also say where each boss or vendor is.", core.Refresh)
  Check(TomzopoToolsGearDB, "listSources", "Show item sources",
    "Where each item comes from, beside or under its name. Without it, hover over an item to see its source.", core.Refresh)
  Check(TomzopoToolsGearDB, "listEnchants", "Show enchants",
    "Each item's enchant, at the end of its row. Without it, a row turns green once you have the item, enchanted or not. "
    .. "Enchants in the dressing room have their own setting.", core.Refresh)
  ns.book.RecommendedSettings(Header, Check)
  Header("Progress")
  Check(TomzopoToolsGearDB, "trackSituational", "Track situational collection",
    "Counts the slots' situational items in the progress too, with bars under it for the BiS and for these.", core.Refresh)
  Check(TomzopoToolsGearDB, "trackAlternatives", "Track alternative collection",
    "Counts the slots' alternatives in the progress too, with bars under it for the BiS and for these.", core.Refresh, true)
  Header("Dressing room")
  Check(TomzopoToolsGearDB, "showEnchants", "Enchants in the dressing room",
    "A small icon beside each slot that has an enchant. Click it to swap the enchant.", core.Refresh)
  Check(TomzopoToolsGearCharDB, "showCosmetic", "Shirt and tabard slots",
    "Adds your shirt and tabard to the dressing room. To hide just one of them for now, right-click its slot. "
    .. "Saved for this character only.", function() core.ApplyLayout(); core.Refresh() end)
  ns.TooltipSettings(Header, Choose) -- in Tooltip.lua
end

core.RegisterModule(module)
