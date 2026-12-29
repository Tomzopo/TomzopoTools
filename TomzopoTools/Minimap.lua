-- The button on the edge of the minimap.
local _, ns = ...

local DEFAULT_ANGLE = 200 -- degrees anticlockwise from the right; most addons start at 225, so not on top of those
local button

-- Sizes, distance and the square shape are LibDBIcon's, so it lines up with other addons' buttons.
local function Place()
  local angle = math.rad(TomzopoToolsDB.minimapAngle or DEFAULT_ANGLE)
  local x, y = math.cos(angle), math.sin(angle)
  local w, h = Minimap:GetWidth() / 2 + 5, Minimap:GetHeight() / 2 + 5
  if GetMinimapShape and GetMinimapShape() == "SQUARE" then -- set by addons that reshape the minimap
    x = math.max(-w, math.min(x * (math.sqrt(2) * w - 10), w))
    y = math.max(-h, math.min(y * (math.sqrt(2) * h - 10), h))
  else
    x, y = x * w, y * h
  end
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function FollowCursor()
  local mx, my = Minimap:GetCenter()
  local x, y = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale()
  TomzopoToolsDB.minimapAngle = math.deg(math.atan2(y / scale - my, x / scale - mx)) % 360
  Place()
end

local function Create()
  button = CreateFrame("Button", "TomzopoToolsMinimapButton", Minimap)
  button:SetSize(31, 31)
  button:SetFrameStrata("MEDIUM")
  button:SetFrameLevel(8)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local back = button:CreateTexture(nil, "BACKGROUND")
  back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  back:SetSize(24, 24)
  back:SetPoint("CENTER")
  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetTexture("Interface\\AddOns\\TomzopoTools\\Media\\Minimap") -- the logo, cut round to fit the ring
  icon:SetSize(18, 18)
  icon:SetPoint("CENTER")
  local border = button:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetSize(50, 50)
  border:SetPoint("TOPLEFT")

  button:SetScript("OnClick", function(_, mouse)
    if mouse == "RightButton" then ns.OpenSettings() else TomzopoTools_Toggle() end
  end)
  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Tomzopo Tools", 1, 1, 1)
    GameTooltip:AddLine("Click to open or close")
    GameTooltip:AddLine("Right-click for settings")
    GameTooltip:AddLine("Drag to move")
    if ns.update then GameTooltip:AddLine(ns.update .. " is available", 0.25, 1, 0.35) end
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  button:SetScript("OnDragStart", function(self)
    GameTooltip:Hide()
    self:LockHighlight()
    self:SetScript("OnUpdate", FollowCursor)
  end)
  button:SetScript("OnDragStop", function(self)
    self:UnlockHighlight()
    self:SetScript("OnUpdate", nil)
  end)
end

function ns.ApplyMinimapSetting()
  if TomzopoToolsDB.minimap then
    if not button then Create() end
    Place()
    button:Show()
  elseif button then
    button:Hide()
  end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_ENTERING_WORLD") -- by now addons that reshape the minimap have loaded
loader:SetScript("OnEvent", ns.ApplyMinimapSetting)
