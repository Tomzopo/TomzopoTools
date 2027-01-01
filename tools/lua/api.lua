banked, frames, owned, tried, timers, menus = {}, {}, {}, {}, {}, {}
local mt = {}
function new(kind,name) local o = setmetatable({__s={},__kind=kind,__shown=true}, mt); frames[#frames+1]=o; if name then _G[name]=o end; return o end
local M = {
 SetScript=function(s,k,v) s.__s[k]=v end, Show=function(s) local w=s.__shown; s.__shown=true; if not w and s.__s.OnShow then s.__s.OnShow(s) end end,
 Hide=function(s) local w=s.__shown; s.__shown=false; if w and s.__s.OnHide then s.__s.OnHide(s) end end, IsShown=function(s) return s.__shown end, SetShown=function(s,v) assert(type(v)=="boolean","SetShown needs boolean"); s.__shown=v end,
 SetText=function(s,t) s.__text=t end, GetText=function(s) return s.__text end, CreateTexture=function() return new("t") end, CreateFontString=function() return new("fs") end, CreateMaskTexture=function() return new("t") end, AddMaskTexture=function(s,m) s.__masks=(s.__masks or 0)+1 end, RemoveMaskTexture=function(s,m) s.__masks=s.__masks-1 end,
 SetColorTexture=function(s,...) s.__col=table.concat({...},",") end,
 SetTitle=function(s,t) s.__title=t end,
 SetID=function(s,i) s.__id=i end, GetID=function(s) return s.__id end, GetChecked=function(s) return s.__checked end, SetTexture=function(s,t) s.__tex=t end,
 Undress=function() tried,glows={},{} end, TryOn=function(s,l,h,e) tried[#tried+1]=l; if h then glows[h]=e end end, SetupMenu=function(s,g) s.__gen=g; local root; root=setmetatable({},{__index=function() return function() return root end end}); g(s,root) end, OverrideText=function(s,t) s.__text=t end,
 RegisterEvent=function(s,e) s.__ev=s.__ev or {}; s.__ev[e]=true end, SetValue=function(s,v) s.__v=v end,
}
local noop=function() end
M.SetVertexColor=function(s,...) s.__color=table.concat({...},',') end; M.SetTexCoord=function(s,...) s.__coords={...} end
M.SetAlpha=function(s,a) s.__alpha=a end; M.SetEnabled=function(s,v) assert(type(v)=='boolean'); s.__en=v end; M.SetHeight=function(s,h) s.__h=h end; M.SetWidth=function(s,w) s.__w=w end; M.SetVerticalScroll=function(s,v) s.__v=v end; M.GetVerticalScroll=function(s) return s.__v or 0 end; M.SetScale=function(s,v) assert(v>0); s.__scale=v end; M.GetScale=function(s) return s.__scale or 1 end; M.GetName=noop; M.GetChildren=function(s) return unpack(s.__children or {}) end
M.HookScript=function(s,k,fn) local old=s.__s[k]; s.__s[k]=function(...) if old then old(...) end; fn(...) end end
M.GetHeight=function(s) return s.__h or 424 end; M.GetEffectiveScale=function() return 1 end
M.SetSize=function(s,w,h) s.__w,s.__h=w,h end; M.IsVisible=M.IsShown; M.GetScript=function(s,n) return s.__s[n] end
M.GetRight=function(s) return s.__r or 500 end; M.GetLeft=function(s) return s.__l or 0 end
M.SetPoint=function(s,...) s.__pt={...} end; M.GetPoint=function() return "CENTER",nil,"CENTER",1,2 end
M.GetStringWidth=function(s) return #(s.__text or "")*6 end; M.GetFrameLevel=function() return 1 end; M.Raise=function() end; M.GetWidth=function(s) return s.__w or 40 end
M.SetChecked=function(s,v) s.__checked=v end
M.SetCustomOnMouseUpHandler=function(s,fn) s.__up=fn end
M.SetDesaturated=function(s,v) s.__desat=v end
mt.__index=function(s,k) if M[k] then return M[k] end; if type(k)=="string" and k:match("^%u%l+%u") then return noop end end
function CreateFrame(k,n,p,t) local o=new(k,n); o.__parent=p; if t=='LargeSideTabButtonTemplate' then o.Icon=new('t'); o.__l,o.__r=500,540 end; if t=='ModelWithControlsTemplate' then local c=new('f'); o.controlFrame=c; c.__children={}; for i=1,6 do c.__children[i]=new('b') end; local b=c.__children; b[1].zoomIn=true; b[2].zoomIn=false; c.panButton=b[3]; b[4].rotateDirection='left'; b[5].rotateDirection='right' end; if t=='PortraitFrameTemplate' then o.CloseButton=new('b') end; return o end
UIParent=new("f"); Minimap=new("f"); Minimap.__w,Minimap.__h=190,190; Minimap.GetCenter=function() return 1000,800 end; GetCursorPosition=function() return unpack(mouse) end
GameTooltip=setmetatable({},{__index=function() return noop end})
wipe=function(t) for k in pairs(t) do t[k]=nil end end; tinsert=table.insert; CopyTable=function(t) local c={}; for k,v in pairs(t) do c[k]=type(v)=="table" and CopyTable(v) or v end; return c end; UISpecialFrames={}; StaticPopupDialogs={}; SlashCmdList={}; SOUNDKIT={}
-- the game's windows, by the place it gives them
panels,UIPanelWindows={},{}; GetUIPanel=function(k) return panels[k] end; ShowUIPanel=noop; HideUIPanel=function(w) for k,v in pairs(panels) do if v==w then panels[k]=nil end end; w:Hide() end; UIParent.__r=1920
hooksecurefunc=function(t,name,fn) if type(t)=="string" then t,name,fn=_G,t,name end; local old=assert(t[name],name); t[name]=function(...) local r={old(...)}; fn(...); return unpack(r) end end
PlaySound=noop; HandleModifiedItemClick=noop; IsModifiedClick=function() return false end
GetCursorInfo=function() if cursor then return "item",cursor end end; ClearCursor=function() cursor=nil end
GetInventorySlotInfo=function(n) return 1,"tex" end; UnitClass=function() return "Druid","DRUID" end; UnitRace=function() return "Troll","Troll",8 end
local function lists(fn) local i=0; TomzopoToolsFrame.lists.__gen(nil,{CreateTitle=noop,CreateDivider=noop,CreateButton=noop,CreateRadio=function(_,name,isSel,pick) i=i+1; fn(i,name,isSel,pick) end}); return i end
function numLists() return lists(noop) end
function curList() local hit; lists(function(i,_,isSel) if isSel() then assert(not hit,"two lists selected"); hit=i end end); return hit end
function pickList(n) local done; lists(function(i,name,isSel,pick) if i==n then pick(); assert(isSel() and TomzopoToolsFrame.lists.__text==name); done=true end end); assert(done) end
-- where a list is in the dropdown, by its name on screen: WowSims adds lists, so its place can change
function listAt(name) local hit; lists(function(i,label) if label:match("|t (.+)$")==name then hit=i end end); return hit end
StaticPopup_Show=function(n,t,_,data) popup=data; popupTitle=t end; StaticPopup_Hide=function() popup=nil end; wornLinks={}; GetInventoryItemLink=function(_,s) return wornLinks[s] end; StaticPopup_Visible=noop
addonVersion='v0.0.0'; C_AddOns={GetAddOnMetadata=function(name,field) assert(name=='TomzopoTools' and field=='Version'); return addonVersion end}
C_Spell={GetSpellTexture=function(i) return 'spell'..i end,GetSpellDescription=function(i) return spellTexts[i] or '' end}; spellTexts={}; Spell={CreateFromSpellID=function(_,i) return {ContinueOnSpellLoad=function(_,fn) spellAsked=i; spellLoaded=fn end} end}
-- addon messages: what was sent, as "channel version"
sent,clock,inGuild,group={},1000000,false,nil; time=function() return clock end; LE_PARTY_CATEGORY_HOME,LE_PARTY_CATEGORY_INSTANCE=1,2
C_ChatInfo={RegisterAddonMessagePrefix=function(p) assert(#p<=16); prefix=p end,SendAddonMessage=function(p,text,channel) assert(p==prefix and channel); sent[#sent+1]=channel.." "..text end}
IsInGuild=function() return inGuild end
IsInGroup=function(c) assert(c); if c==2 then return group=="INSTANCE_CHAT" end; return group=="PARTY" or group=="RAID" end; IsInRaid=function(c) assert(c==1); return group=="RAID" end
C_Timer={After=function(_,fn) timers[#timers+1]=fn end}
equip={}
faction='Horde'; UnitFactionGroup=function() return faction end
worn={}; GetInventoryItemID=function(_,s) return worn[s] end
C_Item={GetItemCount=function(i,all) return (owned[i] or 0)+(all and banked[i] or 0) end, IsEquippedItem=function() return false end, GetItemSpell=function(i) return "Use",i+1000000 end, GetItemInfo=noop,
 GetItemInfoInstant=function(i) return i,"","",equip[i] or "INVTYPE_HEAD" end, IsItemDataCachedByID=function() return false end, RequestLoadItemDataByID=noop, GetItemIconByID=function(i) return i end}
MenuUtil={CreateContextMenu=function(_,g) menu={}; menuChecked={}; g(nil,{CreateTitle=noop,CreateDivider=noop,CreateCheckbox=function(_,t,isSel,fn) t=t:gsub("^|T.-|t ",""); menu[t]=fn; menuChecked[t]=isSel() end,CreateRadio=function(_,t,_,fn) menu[t]=fn end,CreateButton=function(_,t,fn) t=t:gsub("^|%a.-|[ta] ",""); menu[t]=fn or true; return {CreateButton=function(_,t2,fn2) menu.alts=menu.alts or {}; menu.alts[#menu.alts+1]={t2,fn2} end} end}) end}
-- the game's options: like the real ones, a setting reads and writes the addon's own table
options,optionsPage={},nil; InCombatLockdown=function() return combat end; CreateSettingsListSectionHeaderInitializer=function(t) return t end
optionPages={}; local function page(n) local p={GetID=function() return n end}; optionPages[#optionPages+1]=n; return p,{AddInitializer=function(_,i) assert(i); if type(i)=="table" then i.data.setting.row=i end end} end
Settings={VarType={Boolean="boolean",String="string"},RegisterVerticalLayoutCategory=page,RegisterVerticalLayoutSubcategory=function(parent,n) assert(parent:GetID()=="Tomzopo Tools"); return page(n) end,
 RegisterAddOnSetting=function(p,var,key,db,kind,name,default) assert(type(db)=="table" and type(db[key])==kind and type(default)==kind and not options[var]); options[var]={db=db,key=key,default=default,page=p:GetID(),watch={},GetVariable=function() return var end,GetValue=function() return db[key] end}; return options[var] end,
 SetOnValueChangedCallback=function(var,fn) options[var].changed=fn end, CreateCheckbox=function(p,s,tip) assert(tip and p:GetID()==s.page); s.row=true end,
 CreateSettingInitializerData=function(s,o,tip) assert(tip); return {setting=s,options=o or {},tooltip=tip} end, CreateSettingInitializer=function(t,data) assert(t=="TomzopoToolsSubCheckTemplate"); return {template=t,data=data} end,
 CreateDropdown=function(p,s,choices,tip) assert(tip and p:GetID()==s.page); s.row,s.choices=true,choices end,
 CreateControlTextContainer=function() local d={}; return {Add=function(_,v,t) d[#d+1]={value=v,text=t} end,GetData=function() return d end} end,
 RegisterAddOnCategory=function(c) options.registered=c:GetID() end, OpenToCategory=function(id) optionsPage=id end}
function option(key,db) for var,s in pairs(options) do if var~="registered" and s.key==key and (not db or s.db==db) then return s end end end
function setOption(key,v,db) local s=option(key,db); assert(s.row); s.db[s.key]=v; s.changed(nil,s,v); for _,w in ipairs(s.watch) do w[1](w[2],s,v) end end
-- a row of ours in the options, as the game makes one: its own mixin's functions with ours over them
C_XMLUtil={GetTemplateInfo=function(t) return t=="TomzopoToolsSubCheckTemplate" and {} or nil end}
SettingsCheckboxControlMixin={GetSetting=function(r) return r.data.setting end,IsEnabled=function() return true end,EvaluateState=function(r) r.Checkbox:SetEnabled(r:IsEnabled()) end,
 OnSettingValueChanged=function(r,_,v) r.Checkbox:SetChecked(v) end,Init=function(r,i) r.data=i.data; r.cbrHandles:SetOnValueChangedCallback(r:GetSetting():GetVariable(),r.OnSettingValueChanged,r); r.Checkbox:SetChecked(r:GetSetting():GetValue()); r:EvaluateState() end}
function optionRow(s) local r={Checkbox=new("f"),cbrHandles={SetOnValueChangedCallback=function(_,var,fn,owner) table.insert(options[var].watch,{fn,owner}) end}}
 for _,m in ipairs({SettingsCheckboxControlMixin,TomzopoToolsSubCheckMixin}) do for k,v in pairs(m) do r[k]=v end end; r:Init(s.row); return r end
function flush() local t=timers; timers={}; for _,fn in ipairs(t) do fn() end end
-- what only the dev window uses
M.GetFontString=function(s) s.__fs=s.__fs or new("fs"); return s.__fs end
M.CopyFontObject=function(s,base) assert(type(base)=="string" and base:match("^GameFont"),"copies one of the game's fonts") s.__base=base end; M.GetFont=function(s) return "Fonts\\FRIZQT__.TTF",12,"" end; M.SetFont=function(s,file,size,flags) s.__font=file end
function CreateFont(name) local o=new("font",name); o.__name=name; return o end
cvars={scriptErrors="0"}; SetCVar=function(k,v) assert(type(v)=="string"); cvars[k]=v end; GetCVarBool=function(k) return cvars[k]=="1" end
ScriptErrorsFrame=new("f"); ScriptErrorsFrame:Hide(); errors=0; ScriptErrorsFrame.GetCount=function() return errors end
installed={{"Questie",true},{"TomzopoTools",true},{"TomzopoTools_Gear",true},{"TomzopoTools_Consumables",false}}
C_AddOns.GetNumAddOns=function() return #installed end; C_AddOns.GetAddOnInfo=function(i) return installed[i][1] end
C_AddOns.IsAddOnLoaded=function(n) for _,a in ipairs(installed) do if a[1]==n then return a[2] end end end
counted=0; UpdateAddOnMemoryUsage=function() counted=counted+1 end; GetAddOnMemoryUsage=function() return 1024 end
Enum=Enum or {}; Enum.AddOnProfilerMetric={RecentAverageTime=1}; measuring=true
C_AddOnProfiler={IsEnabled=function() return measuring end,GetAddOnMetric=function(n,m) assert(m==1 and C_AddOns.IsAddOnLoaded(n)); return 0.25 end}
-- who the open list is from, now only in the data: the module's Credit() text, and Source()'s name and link
function credit() for _,m in ipairs(TomzopoTools.modules) do if m.Credit then return m.Credit() or "WowSims" end end end
function source() for _,m in ipairs(TomzopoTools.modules) do if m.Source then return m.Source() end end end
-- the class and spec menu, as { name, isSel, pick }: in the full window the classes, each with its specs in it, and on the sheet just the specs
function specMenu(dropdown)
  local Entries; function Entries(list) return { CreateRadio=function(_,name,isSel,pick) local x={name=name,isSel=isSel,pick=pick}; list[#list+1]=x; return Entries(x) end } end
  local list={}; (dropdown or TomzopoToolsFrame.specDropdown).__gen(nil,Entries(list)); return list
end
-- the specs of the class in view
function ownSpecs() local m=specMenu(); if m[1].pick then return m end; for _,x in ipairs(m) do if x.isSel() then return x end end end
-- item tooltips: the game calls these after filling one in. Returns the lines added with a right side, each { left, right, its place, its band }, and the
-- plain ones before them
local itemCalls={}; Enum.TooltipDataType={Item=0}; TooltipDataProcessor={AllTypes="ALL",AddTooltipPostCall=function(kind,fn) assert(kind=="ALL","other addons' lines would be above ours"); itemCalls[#itemCalls+1]=fn end}
local tip,bands,count,added,plain={},{},0,nil,nil; for i=1,30 do _G["FakeTipTextLeft"..i]={line=i} end
function tip:IsForbidden() return false end; function tip:GetName() return "FakeTip" end; function tip:NumLines() return count end
function tip:HookScript(event,fn) assert(event=="OnTooltipCleared"); tip.cleared=fn end
function tip:AddLine(t) count=count+1; plain[#plain+1]=t end
function tip:AddDoubleLine(l,r) count=count+1; added[#added+1]={l,r,count} end
function tip:CreateTexture() local t={}; bands[#bands+1]=t; function t:SetColorTexture(...) t.color={...} end; function t:ClearAllPoints() end; function t:SetPoint(_,to) if to.line then t.line=to.line end end; function t:Show() t.shown=true end; function t:Hide() t.shown=false end; return t end
function itemTooltip(id,kind) if tip.cleared then tip.cleared() end; for _,t in ipairs(bands) do assert(not t.shown,"a band left from the last item") end
  count,added,plain=4,{},{}
  for _,fn in ipairs(itemCalls) do fn(tip,{type=kind or 0,id=id}) end; for _,l in ipairs(added) do for _,t in ipairs(bands) do if t.shown and t.line==l[3] then l[4]=t end end end; return added,plain end
-- a label without the icon in front
function words(text) return (text:gsub("^|T.-|t ","")) end
