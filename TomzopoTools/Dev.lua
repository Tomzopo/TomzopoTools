-- The dev window: a strip under the main window. Left out of every release, with its lines in the .toc.
local _, ns = ...

local HEIGHT = 74

-- Called by Window.lua once the main window f exists. A child of it, so the two show and hide together.
function ns.CreateDevWindow(f)
  local dev = CreateFrame("Frame", "TomzopoToolsDevFrame", f, "TooltipBackdropTemplate")
  f.dev = dev
  dev:SetSize(400, HEIGHT)
  dev:SetPoint("TOP", f, "BOTTOM", 0, -2)
  dev:EnableMouse(true)
  f:SetClampRectInsets(0, ns.TabsWidth(), 0, -HEIGHT - 2) -- on screen with the main window and its tabs

  local function Line(y, font, text)
    local line = dev:CreateFontString(nil, "OVERLAY", font)
    line:SetPoint("TOPLEFT", 12, y)
    line:SetWidth(225)
    line:SetJustifyH("LEFT")
    line:SetWordWrap(false)
    line:SetText(text)
    return line
  end
  -- Addons can't run Git: ./addon.sh dev writes DevInfo.lua.
  local info = ns.devInfo
  dev.version = Line(-11, "GameFontHighlight", info and info.version or "Version not known")
  dev.checkout = Line(-29, "GameFontNormalSmall", info and (info.worktree .. ", " .. (info.branch ~= "" and "on " .. info.branch or "no branch"))
    or "Run ./addon.sh dev, then restart the game")
  dev.asOf = Line(-47, "GameFontDisableSmall", info and "As of the last switch, " .. info.date or "")

  dev.reload = CreateFrame("Button", nil, dev, "UIPanelButtonTemplate")
  dev.reload:SetSize(130, 22)
  dev.reload:SetPoint("TOPRIGHT", -12, -11)
  dev.reload:SetText("Reload UI")
  dev.reload:SetScript("OnClick", function() ReloadUI() end)

  dev.reopen = CreateFrame("CheckButton", nil, dev, "UICheckButtonTemplate")
  dev.reopen:SetSize(24, 24)
  dev.reopen:SetPoint("TOPLEFT", dev.reload, "BOTTOMLEFT", -2, -4)
  dev.reopen:SetChecked(TomzopoToolsDB.devReopen == true)
  dev.reopen:SetScript("OnClick", function(self) TomzopoToolsDB.devReopen = self:GetChecked() and true or nil end)
  local label = dev:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  label:SetPoint("LEFT", dev.reopen, "RIGHT", 1, 0)
  label:SetText("Open after reload")
end

-- After a /reload only: not on login, nor on a loading screen.
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function(_, _, _, isReload)
  if not (isReload and TomzopoToolsDB.devReopen) then return end
  C_Timer.After(0, function()
    if not (TomzopoToolsFrame and TomzopoToolsFrame:IsShown()) then TomzopoTools_Toggle() end
  end)
end)
