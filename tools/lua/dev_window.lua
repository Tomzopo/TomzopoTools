---- dev window
local f=TomzopoToolsFrame; local dev=f.dev
assert(dev.__parent==f and dev.version.__text=="v1.2.3-4-gabc" and dev.checkout.__text=="topaz-lake, on dev-window" and dev.asOf.__text:find("2026%-12%-27 19:00"))
local reloads=0; ReloadUI=function() reloads=reloads+1 end; dev.reload.__s.OnClick(dev.reload); assert(reloads==1)
local function enter(login,reload) f:Hide(); for _,x in ipairs(frames) do if x.__ev and x.__ev.PLAYER_ENTERING_WORLD then x.__s.OnEvent(x,"PLAYER_ENTERING_WORLD",login,reload) end end; flush(); return f:IsShown() end
local function tick(v) dev.reopen:SetChecked(v); dev.reopen.__s.OnClick(dev.reopen) end
assert(dev.reopen:GetChecked()==false and not enter(false,true),"opened without being asked to")
tick(true); assert(TomzopoToolsDB.devReopen==true and enter(false,true) and f.__w==980,"not opened after a reload")
assert(not enter(true,false),"opened on login"); assert(not enter(false,false),"opened after a loading screen")
tick(false); assert(TomzopoToolsDB.devReopen==nil and not enter(false,true))
-- memory, time and errors: counted when it opens, then all but the memory once a second
dev.__s.OnShow(dev); assert(dev.usage.__text=="2.0 MB when opened, 0.50 ms a frame",dev.usage.__text)
assert(dev.errors.__text=="Errors" and dev.errors.__en==false and dev.showErrors:GetChecked()==false)
local before=counted; errors,measuring,cvars.scriptErrors=3,false,"1"; dev.__s.OnUpdate(dev,0.5); assert(dev.errors.__text=="Errors")
dev.__s.OnUpdate(dev,0.6); assert(dev.errors.__text=="Errors (3)" and dev.errors.__en and dev.showErrors:GetChecked() and dev.usage.__text=="2.0 MB when opened" and counted==before)
dev.showErrors:SetChecked(false); dev.showErrors.__s.OnClick(dev.showErrors); assert(cvars.scriptErrors=="0")
dev.showErrors:SetChecked(true); dev.showErrors.__s.OnClick(dev.showErrors); assert(cvars.scriptErrors=="1")
dev.errors.__s.OnClick(dev.errors); assert(ScriptErrorsFrame:IsShown()); dev.errors.__s.OnClick(dev.errors); assert(not ScriptErrorsFrame:IsShown())
-- the game's tools, which it loads only when asked
local stack,inspected=0,nil
DebugTools_LoadUI=function() FrameStackTooltip_ToggleDefaults=function() stack=stack+1 end; DisplayTableInspectorWindow=function(t) inspected=t end end
EventTrace_LoadUI=function() if not EventTrace then EventTrace=new("f"); EventTrace:Hide() end end
dev.frameStack.__s.OnClick(dev.frameStack); assert(stack==1)
dev.eventTrace.__s.OnClick(dev.eventTrace); assert(EventTrace:IsShown()); dev.eventTrace.__s.OnClick(dev.eventTrace); assert(not EventTrace:IsShown())
dev.inspect.__s.OnClick(dev.inspect); assert(inspected.TomzopoTools==core and inspected.TomzopoToolsDB==TomzopoToolsDB and inspected.TomzopoToolsGearDB and not inspected.UIParent)
-- the other side's gear, on the model too, and back
do local ally,horde=dev.sides.Alliance,dev.sides.Horde; local function lit(b) return b.icon.__alpha==1 end; f:Show(); local function helm() for _,x in ipairs(frames) do if x.empty and x.entry and x.entry.slot==1 then return x.entry.id end end end
 local function wears(id) for _,l in ipairs(tried) do if l=="item:"..id then return true end end end
 edit(true); local db=TomzopoToolsGearDB; local custom,added=CopyTable(db.custom),CopyTable(db.added)
 for _,x in ipairs(frames) do if x.empty and x.entry and x.entry.slot==1 then cursor=272515; x.__s.OnReceiveDrag(x); break end end
 assert(lit(horde) and not lit(ally) and ally.icon.__tex:find("Alliance") and helm()==272515,helm()); ally.__s.OnClick(ally); assert(lit(ally) and not lit(horde) and core.Faction()=="Alliance" and helm()==272760 and wears(272760),"not the other side's")
 assert(select(3,ns.ItemText(13965)):find("Drakkisath")); horde.__s.OnClick(horde); assert(lit(horde) and not lit(ally) and core.otherFaction==nil and helm()==272515 and wears(272515)); db.custom,db.added=custom,added; core.Refresh(); f:Hide() end
-- without DevInfo.lua, or on no branch
core.devInfo.branch=""; core.CreateDevWindow(f); assert(f.dev.checkout.__text=="topaz-lake, no branch")
core.devInfo=nil; core.CreateDevWindow(f); assert(f.dev.checkout.__text:find("cargo addon dev",1,true))
-- advanced: opens and closes, wide or beside the sheet, and is remembered
dev=f.dev; local adv=dev.advanced; local docked,isDocked=core.Docked,false; core.Docked=function() return isDocked end
assert(not adv:IsShown() and dev.__h==90 and dev.toggle.__text=="Show Advanced")
dev.toggle.__s.OnClick(dev.toggle); assert(adv:IsShown() and TomzopoToolsDB.devAdvanced and dev.toggle.__text=="Hide Advanced")
local wide=dev.__h; assert(588+2+wide<=768,"too tall for the screen: "..wide)
isDocked=true; f.__s.OnSizeChanged(f); assert(dev.__h>wide); isDocked=false; f.__s.OnSizeChanged(f); assert(dev.__h==wide)
dev.toggle.__s.OnClick(dev.toggle); assert(not adv:IsShown() and TomzopoToolsDB.devAdvanced==nil and dev.__h==90)
dev.toggle.__s.OnClick(dev.toggle); core.Docked=docked
-- its switches are the settings page's, without its dropdowns, and do the same
local n,switch=0,{}; for k,s in pairs(options) do if k~="registered" and not s.choices then n=n+1 end end
for _,c in ipairs(adv.checks) do switch[c.key]=c; assert(option(c.key).db==c.db) end; assert(#adv.checks==n and n>=5)
adv:Update(); local mini=switch.minimap; assert(mini:GetChecked()==TomzopoToolsDB.minimap)
for _,on in ipairs({false,true}) do mini:SetChecked(on); mini.__s.OnClick(mini); assert(TomzopoToolsDB.minimap==on and TomzopoToolsMinimapButton:IsShown()==on) end
-- resets: each asks first, takes only its own part and can be undone
local function press(i) popup=nil; local b=adv.resets[i]; b.__s.OnClick(b); assert(popup and popupTitle:find("reload"),"didn't ask") end
local function accept() local was=reloads; StaticPopupDialogs.TOMZOPOTOOLS_DEV.OnAccept(nil,popup); assert(reloads==was+1) end
local gear,char,cons,mine=TomzopoToolsGearDB,TomzopoToolsGearCharDB,TomzopoToolsConsumablesDB,TomzopoToolsCharDB
gear.custom={k={[1]=5}}; char.seen={[5]=true}; char.tier=true; cons.picks={k={food=7}}; TomzopoToolsDB.minimapAngle=12; TomzopoToolsDB.devReopen=true
local function whole() return gear.custom.k[1]==5 and char.seen[5] and char.tier and cons.picks.k.food==7 and TomzopoToolsDB.minimapAngle==12 end
adv:Update(); assert(adv.undo.__en==false); press(1); assert(whole() and mine.devBackup==nil,"reset without asking")
local function undo() adv:Update(); assert(adv.undo.__en); press(4); accept(); assert(whole() and mine.devBackup==nil and TomzopoToolsDB.devReopen) end
accept(); assert(gear.custom.k[1]==5 and char.seen[5] and cons.picks.k.food==7 and char.tier==nil and TomzopoToolsDB.minimapAngle==nil and mine.last==nil and TomzopoToolsDB.devReopen); undo()
press(2); accept(); assert(gear.custom==nil and cons.picks==nil and char.seen[5] and char.tier and TomzopoToolsDB.minimapAngle==12); undo()
press(3); accept(); assert(next(gear)==nil and next(char)==nil and next(cons)==nil and TomzopoToolsDB.minimap==nil and TomzopoToolsDB.devReopen)
-- a module that's turned off keeps its part of the backup
TomzopoToolsGearDB=nil; press(4); accept(); assert(mine.devBackup.TomzopoToolsGearDB.custom.k[1]==5 and cons.picks.k.food==7); TomzopoToolsGearDB=gear; undo()
print("dev window checked")
