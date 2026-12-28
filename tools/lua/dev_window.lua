---- dev window
local f=TomzopoToolsFrame; local dev=f.dev
assert(dev.__parent==f and dev.version.__text=="v1.2.3-4-gabc" and dev.checkout.__text=="topaz-lake, on dev-window" and dev.asOf.__text:find("2026%-12%-27 19:00"))
local reloads=0; ReloadUI=function() reloads=reloads+1 end; dev.reload.__s.OnClick(dev.reload); assert(reloads==1)
local function enter(login,reload) f:Hide(); for _,x in ipairs(frames) do if x.__ev and x.__ev.PLAYER_ENTERING_WORLD then x.__s.OnEvent(x,"PLAYER_ENTERING_WORLD",login,reload) end end; flush(); return f:IsShown() end
local function tick(v) dev.reopen:SetChecked(v); dev.reopen.__s.OnClick(dev.reopen) end
assert(dev.reopen:GetChecked()==false and not enter(false,true),"opened without being asked to")
tick(true); assert(TomzopoToolsDB.devReopen==true and enter(false,true) and f.__w==780,"not opened after a reload")
assert(not enter(true,false),"opened on login"); assert(not enter(false,false),"opened after a loading screen")
tick(false); assert(TomzopoToolsDB.devReopen==nil and not enter(false,true))
-- without DevInfo.lua, or on no branch
core.devInfo.branch=""; core.CreateDevWindow(f); assert(f.dev.checkout.__text=="topaz-lake, no branch")
core.devInfo=nil; core.CreateDevWindow(f); assert(f.dev.checkout.__text:find("addon.sh dev",1,true))
print("dev window checked")
