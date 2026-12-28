"""Loads the addons in Lua 5.1 against a fake WoW API. Checks logic, not how it looks in game.
usage: test_addon.py <folder the addons are in> [--release] [--links]"""
import base64, os, sys, zlib
from lupa.lua51 import LuaRuntime
d = sys.argv[1]
API = r'''
banked, frames, owned, tried, timers, menus = {}, {}, {}, {}, {}, {}
local mt = {}
function new(kind,name) local o = setmetatable({__s={},__kind=kind,__shown=true}, mt); frames[#frames+1]=o; if name then _G[name]=o end; return o end
local M = {
 SetScript=function(s,k,v) s.__s[k]=v end, Show=function(s) local w=s.__shown; s.__shown=true; if not w and s.__s.OnShow then s.__s.OnShow(s) end end,
 Hide=function(s) local w=s.__shown; s.__shown=false; if w and s.__s.OnHide then s.__s.OnHide(s) end end, IsShown=function(s) return s.__shown end, SetShown=function(s,v) assert(type(v)=="boolean","SetShown needs boolean"); s.__shown=v end,
 SetText=function(s,t) s.__text=t end, GetText=function(s) return s.__text end, CreateTexture=function() return new("t") end, CreateFontString=function() return new("fs") end,
 SetColorTexture=function(s,...) s.__col=table.concat({...},",") end,
 SetTitle=function(s,t) s.__title=t end,
 SetID=function(s,i) s.__id=i end, GetID=function(s) return s.__id end, GetChecked=function(s) return s.__checked end, SetTexture=function(s,t) s.__tex=t end,
 Undress=function() tried={} end, TryOn=function(s,l,h) tried[#tried+1]=l end, SetupMenu=function(s,g) s.__gen=g end, OverrideText=function(s,t) s.__text=t end,
 RegisterEvent=function(s,e) s.__ev=s.__ev or {}; s.__ev[e]=true end, SetValue=function(s,v) s.__v=v end,
}
local noop=function() end
M.SetEnabled=function(s,v) assert(type(v)=='boolean'); s.__en=v end; M.SetHeight=function(s,h) s.__h=h end; M.SetWidth=function(s,w) s.__w=w end; M.SetVerticalScroll=function(s,v) s.__v=v end; M.GetVerticalScroll=function(s) return s.__v or 0 end; M.SetScale=function(s,v) assert(v>0); s.__scale=v end; M.GetScale=function(s) return s.__scale or 1 end; M.GetName=noop; M.GetChildren=function(s) return unpack(s.__children or {}) end
M.HookScript=function(s,k,fn) local old=s.__s[k]; s.__s[k]=function(...) if old then old(...) end; fn(...) end end
M.GetHeight=function(s) return s.__h or 424 end; M.GetEffectiveScale=function() return 1 end
M.SetSize=function(s,w,h) s.__w,s.__h=w,h end; M.IsVisible=M.IsShown
M.GetRight=function(s) return s.__r or 500 end; M.GetLeft=function(s) return s.__l or 0 end
M.SetPoint=function(s,...) s.__pt={...} end; M.GetPoint=function() return "CENTER",nil,"CENTER",1,2 end
M.GetFrameLevel=function() return 1 end; M.GetWidth=function(s) return s.__w or 40 end
M.SetChecked=function(s,v) s.__checked=v end
M.SetCustomOnMouseUpHandler=function(s,fn) s.__up=fn end
mt.__index=function(s,k) if M[k] then return M[k] end; if type(k)=="string" and k:match("^%u%l+%u") then return noop end end
function CreateFrame(k,n,p,t) local o=new(k,n); o.__parent=p; if t=='LargeSideTabButtonTemplate' then o.Icon=new('t'); o.__l,o.__r=500,540 end; if t=='PortraitFrameTemplate' then o.CloseButton=new('b') end; return o end
UIParent=new("f"); Minimap=new("f"); Minimap.__w,Minimap.__h=190,190; Minimap.GetCenter=function() return 1000,800 end; GetCursorPosition=function() return unpack(mouse) end
GameTooltip=setmetatable({},{__index=function() return noop end})
wipe=function(t) for k in pairs(t) do t[k]=nil end end; tinsert=table.insert; UISpecialFrames={}; StaticPopupDialogs={}; SlashCmdList={}; SOUNDKIT={}
-- the game's windows, by the place it gives them
panels,UIPanelWindows={},{}; GetUIPanel=function(k) return panels[k] end; ShowUIPanel=noop; UIParent.__r=1920
hooksecurefunc=function(name,fn) local old=_G[name]; _G[name]=function(...) old(...); fn(...) end end
PlaySound=noop; HandleModifiedItemClick=noop; IsModifiedClick=function() return false end
GetCursorInfo=function() if cursor then return "item",cursor end end; ClearCursor=function() cursor=nil end
GetInventorySlotInfo=function(n) return 1,"tex" end; UnitClass=function() return "Druid","DRUID" end; UnitRace=function() return "Troll","Troll",8 end
local function lists(fn) local i=0; TomzopoToolsFrame.lists.__gen(nil,{CreateRadio=function(_,name,isSel,pick) i=i+1; fn(i,name,isSel,pick) end}); return i end
function numLists() return lists(noop) end
function curList() local hit; lists(function(i,_,isSel) if isSel() then assert(not hit,"two lists selected"); hit=i end end); return hit end
function pickList(n) local done; lists(function(i,name,isSel,pick) if i==n then pick(); assert(isSel() and TomzopoToolsFrame.lists.__text==name); done=true end end); assert(done) end
StaticPopup_Show=function(n,t,_,data) popup=data; popupTitle=t end; StaticPopup_Hide=function() popup=nil end; wornLinks={}; GetInventoryItemLink=function(_,s) return wornLinks[s] end; StaticPopup_Visible=noop
addonVersion='v0.0.0'; C_AddOns={GetAddOnMetadata=function(name,field) assert(name=='TomzopoTools' and field=='Version'); return addonVersion end}
C_Spell={GetSpellTexture=function(i) return 'spell'..i end}
C_Timer={After=function(_,fn) timers[#timers+1]=fn end}
equip={}
faction='Horde'; UnitFactionGroup=function() return faction end
worn={}; GetInventoryItemID=function(_,s) return worn[s] end
C_Item={GetItemCount=function(i,all) return (owned[i] or 0)+(all and banked[i] or 0) end, IsEquippedItem=function() return false end, GetItemInfo=noop,
 GetItemInfoInstant=function(i) return i,"","",equip[i] or "INVTYPE_HEAD" end, IsItemDataCachedByID=function() return false end, RequestLoadItemDataByID=noop, GetItemIconByID=function(i) return i end}
MenuUtil={CreateContextMenu=function(_,g) menu={}; g(nil,{CreateTitle=noop,CreateRadio=function(_,t,_,fn) menu[t]=fn end,CreateButton=function(_,t,fn) menu[t]=fn or true; return {CreateButton=function(_,t2,fn2) menu.alts=menu.alts or {}; menu.alts[#menu.alts+1]={t2,fn2} end} end}) end}
-- the game's options: like the real ones, a setting reads and writes the addon's own table
options,optionsPage={},nil; InCombatLockdown=function() return combat end; CreateSettingsListSectionHeaderInitializer=function(t) return t end
Settings={VarType={Boolean="boolean"},RegisterVerticalLayoutCategory=function(n) return {GetID=function() return n end},{AddInitializer=function(_,i) assert(i) end} end,
 RegisterAddOnSetting=function(_,var,key,db,kind,name,default) assert(type(db)=="table" and type(db[key])==kind and type(default)==kind and not options[var]); options[var]={db=db,key=key}; return options[var] end,
 SetOnValueChangedCallback=function(var,fn) options[var].changed=fn end, CreateCheckbox=function(_,s,tip) assert(tip); s.row=true end,
 RegisterAddOnCategory=function(c) options.registered=c:GetID() end, OpenToCategory=function(id) optionsPage=id end}
function setOption(key,v) local s=options["TomzopoTools_"..key]; assert(s.row); s.db[s.key]=v; s.changed(nil,s,v) end
function flush() local t=timers; timers={}; for _,fn in ipairs(t) do fn() end end
'''
release = "--release" in sys.argv
CORE, GEAR, CONS, EXPORT = "TomzopoTools", "TomzopoTools_Gear", "TomzopoTools_Consumables", "TomzopoTools_Export"
def read(*path): return open(os.path.join(d, *path), encoding="utf-8").read()
FILES = {
    CORE: ["Specs.lua", "Core.lua", "Widgets.lua", "Window.lua", "Minimap.lua", "Settings.lua"] + ([] if release else ["DevInfo.lua", "Dev.lua"]),
    GEAR: ["Data.lua", "Gear.lua", "UI.lua"],
    CONS: ["Data.lua", "Consumables.lua", "UI.lua"],
    EXPORT: ["Data.lua", "Export.lua", "UI.lua"],
}
for addon, want in FILES.items():
    toc = read(addon, addon + ".toc")
    assert [l for l in toc.splitlines() if l and not l.startswith("#")] == want, addon
    assert ("## Version: v0.0.0\n" if release else "## Version: @project-version@\n") in toc, toc
    assert ("## Dependencies: TomzopoTools\n" in toc) == (addon != CORE), toc
    if release: assert not [f for f in os.listdir(os.path.join(d, addon)) if f.startswith("Dev")], "dev files in a release"
# Only WowSims' lists may ship without another author's permission: see "Data sources" in CLAUDE.md.
data = read(GEAR, "Data.lua")
assert "credit = " not in data and "url = " not in data, "lists from another site in Data.lua"

def start(*modules, after={}):
    """A game with the core and these modules, not logged in yet. after: { file: function to call once it's loaded }"""
    L = LuaRuntime(unpack_returned_tuples=True)
    L.execute(API)
    load = L.eval('function(src,file,addon,ns) local fn,e=loadstring(src,file); assert(fn,e); fn(addon,ns) end')
    spaces = {}
    for addon in (CORE, *modules):
        ns = spaces[addon] = L.table()
        if addon == CORE: ns.devInfo = L.table(version="v1.2.3-4-gabc", worktree="topaz-lake", branch="dev-window", date="2026-12-27 19:00")
        for file in FILES[addon]:
            if file == "DevInfo.lua": continue # only there after ./addon.sh dev
            load(read(addon, file), "@" + addon + "/" + file, addon, ns)
            if (addon, file) in after: after[addon, file](L, spaces)
    g = L.globals()
    g.core, g.con = spaces[CORE], spaces.get(CONS)
    # ns finds what's in any of them, the gear's first
    g.ns = L.eval("function(...) local all={...}; return setmetatable({},{__index=function(_,k) for i=1,4 do local v=all[i] and all[i][k]; if v then return v end end end}) end")(
        spaces.get(GEAR, False), spaces.get(CONS, False), spaces.get(EXPORT, False), spaces[CORE])
    L.execute("for _,x in ipairs(frames) do if x.__ev and x.__ev.PLAYER_LOGIN then ev=x end end; function login() ev.__s.OnEvent(ev,'PLAYER_LOGIN') end")
    return L

# Lists from a guide can have ranked alternatives, a tier version, a reputation variant and their own sim settings.
# Which guides are in the data changes, so these are tested on made-up versions, added to three specs.
settings = b"\x08\1\x10\1\x20\1\x40\1\x78\1"  # fields 1, 2, 4, 8 and 15, then a player with 1, 2, 4, 8, 39 and 44
player = b"\x08\1\x10\1\x20\1\x40\1\xb8\2\1\xe0\2\1"
settings += b"\x1a" + bytes([len(player)]) + player
z = zlib.compressobj(9); stream = z.compress(settings) + z.flush(zlib.Z_SYNC_FLUSH)
while len(stream) % 3: stream += b"\0\0\0\xff\xff"
check = zlib.adler32(settings)
MAKE_UP = r'''function(ns, core, stream, low, high)
  local pool={} for slot=1,18 do local seen={}; pool[slot]={}
    for _,specs in pairs(ns.Classes) do for _,sp in ipairs(specs) do for _,v in ipairs(sp.versions) do for _,s in ipairs(v.sets) do
      local id=s.items[slot]; if id and not seen[id] then seen[id]=true; table.insert(pool[slot],id) end end end end end
    table.sort(pool[slot]) end
  ns.SimSettings[#ns.SimSettings+1]={stream,low,high}; local settings=#ns.SimSettings
  local function copy(t) if type(t)~="table" then return t end; local c={}; for k,v in pairs(t) do c[k]=copy(v) end; return c end
  local function list(from,name,url) local s=copy(from); s.name,s.url,s.settings,s.tier,s.alts=name,"https://example.com/"..url,settings,nil,{}
    for slot,id in pairs(s.items) do s.alts[slot]={}; for _,x in ipairs(pool[slot]) do if x~=id and #s.alts[slot]<10 then table.insert(s.alts[slot],x) end end end
    return s end
  local function swap(s,slot) s.items[slot],s.alts[slot][1]=s.alts[slot][1],s.items[slot]; return s end
  local function version(class,i,base) local sp=ns.Classes[class][i]; for _,v in ipairs(sp.versions) do if v.name==base then
    local m={name="Made up",credit="Gear sets from Some Guide by Someone, 2026-01-01",sets={}}; table.insert(sp.versions,m); table.insert(core.Classes[class][i].versions,{name="Made up"}); return m.sets,v.sets end end; error("no "..base) end
  local s,from=version("ROGUE",1,"Mutilate"); s[1]=list(from[1],"BiS","bis"); s[2]=list(from[2],"PreBiS","pre"); s[1].items[13]=19120
  ns.FactionTwins[19120]=270275; for _,id in ipairs({19120,270275}) do ns.Items[id]=ns.Items[id] or {"Trinket "..id,3,"Quest"} end
  s,from=version("PALADIN",3,"Holy Shock"); for i=1,2 do s[i]=list(from[i],from[i].name,"tier"..i); s[i].tier=swap(list(from[i],from[i].name.." (tier)","tier"..i),5); s[i].enchant[16]=1900 end
  s,from=version("HUNTER",3,"Ranged"); s[1]=list(from[1],"BiS","raid"); s[2]=list(from[2],"PreBiS","rep=av"); s[3]=swap(list(from[2],"PreBiS (Darkspear)","rep=darkspear"),3); s[4]=swap(list(from[2],"PreBiS (Cheap)","tier=cheap"),1)
end'''
def make_up(L, spaces): L.eval(MAKE_UP)(spaces[GEAR], spaces[CORE], base64.b64encode(stream).decode(), check & 0xffff, check >> 16)
def make_up_consumes(L, spaces):
    L.eval(r'''function(ns) for class,i in pairs({ROGUE=1,PALADIN=3,HUNTER=3}) do
      local v=ns.Classes[class][i].versions; v[#v+1]={name="Made up",consumes=v[#v].consumes} end end''')(spaces[CONS])
L = start(EXPORT, GEAR, CONS, after={(GEAR, "Data.lua"): make_up, (CONS, "Data.lua"): make_up_consumes})
L.execute(r'''
-- the modules' own specs are the core's, with the same versions
for _,m in ipairs({ns.Classes,con.Classes}) do local n=0; for c in pairs(m) do n=n+1 end; assert(n==9)
  for c,list in pairs(core.Classes) do assert(#m[c]==#list); for i,sp in ipairs(list) do assert(m[c][i].name==sp.name and #m[c][i].versions==#sp.versions)
    for j,v in ipairs(sp.versions) do assert(m[c][i].versions[j].name==v.name) end end end end
login(); ev.__s.OnEvent(ev,"BAG_UPDATE_DELAYED"); flush()
TomzopoTools_Toggle()
local f=TomzopoToolsFrame
assert(f:IsShown() and f.specDropdown.__text:find("Balance") and f.classDropdown:IsShown() and not f.dropdown:IsShown(), f.specDropdown.__text)
assert(f.progress.text.__text=="0 / 16 collected", f.progress.text.__text)
assert(#tried==15, "ranged hidden, got "..#tried)
-- owning an item marks it, and it stays marked after it leaves the bags
owned[278457]=1; ev.__s.OnEvent(ev,"BAG_UPDATE_DELAYED"); flush(); assert(f.progress.__v==1)
owned[278457]=nil; ev.__s.OnEvent(ev,"BAG_UPDATE_DELAYED"); flush(); assert(f.progress.__v==1)
assert(ns.GetStatus(278457)=="seen"); ns.SetManual(278457,false); assert(ns.GetStatus(278457)==nil)
-- the second copy of an item needs two
local s={name="x",items={[11]=5,[12]=5}}; owned[5]=1; local _,h,t=ns.BuildEntries("k",s); assert(h==1 and t==2)
owned[5]=2; _,h=ns.BuildEntries("k",s); assert(h==2)
noop2=function() end
-- walk every class, spec, version and list through the real controls
local n,specs=0,0
local function radios(dd,fn) dd.__gen(nil,{CreateTitle=noop2,CreateRadio=function(_,name,isSel,pick) fn(name,isSel,pick) end}) end
local function pickClass(c) local hit; radios(f.classDropdown,function(name,isSel,pick) if name:lower():find("classicon_"..c:lower()) then hit=true; pick(); assert(isSel()) end end); assert(hit,c) end
local function pickSpec(i) local k=0; radios(f.specDropdown,function(name,isSel,pick) k=k+1; if k==i then pick(); assert(isSel()) end end); assert(k>=i) end
local function versions(fn) f.dropdown.__gen(nil,{CreateTitle=noop2,CreateRadio=function(_,name,isSel,pick) fn(name,isSel,pick) end}) end
local function madeUp(class,i) pickClass(class); pickSpec(i); local hit; versions(function(name,_,pick) if name=="Made up" then hit=true; pick() end end); assert(hit); local v=ns.Classes[class][i].versions; return v[#v].sets end
for c,list in pairs(ns.Classes) do pickClass(c)
  assert(f.classDropdown.__text:lower():find("classicon_"..c:lower()))
  for i,sp in ipairs(list) do pickSpec(i); specs=specs+1; assert(f.specDropdown.__text:find(sp.name,1,true) and f.specDropdown.__text:find(core.Classes[c][i].icon,1,true))
    assert(f.dropdown:IsShown()==(#sp.versions>1))
    local seen=0
    versions(function(name,isSel,pick) seen=seen+1; pick(); assert(isSel(),name)
      for k=1,numLists() do pickList(k); assert(curList()==k); n=n+1
        for _,dd in ipairs({f.tier,f.budget,f.rep}) do if dd:IsShown() then local p={}; radios(dd,function(_,isSel,pick) p[#p+1]={isSel,pick} end)
          assert(#p==2 and p[1][1]()); p[2][2](); assert(p[2][1]() and curList()==k); n=n+1; p[1][2](); assert(p[1][1]()) end end end end)
    assert(seen==#sp.versions) end
  local k=0; radios(f.specDropdown,function() k=k+1 end); assert(k==#list) end
assert(specs==28,"specs "..specs)
-- list dropdown: an icon each, and the raid icon only for lists with raid gear (or blank ones)
local function icon(i) local hit; radios(f.lists,function(name) i=i-1; if i==0 then hit=name:match("|T([^:]+)") end end); return hit end
pickClass("HUNTER"); assert(numLists()==2 and icon(1):find("Magtheridon") and icon(2):find("Drakkisath"))
pickClass("PALADIN"); pickSpec(2); assert(numLists()==1 and icon(1):find("Drakkisath")); pickSpec(1); assert(icon(1):find("Magtheridon"),"blank BiS list")
-- BiS and PreBiS are shown as Tier 1 and Pre-Raid, while the data and saved choices keep the old names
local function shown(i) local hit; radios(f.lists,function(name) i=i-1; if i==0 then hit=name:match("|t (.+)$") end end); return hit end
pickClass("HUNTER"); assert(shown(1)=="Tier 1" and shown(2)=="Pre-Raid")
pickClass("DRUID"); pickSpec(2); assert(shown(1)=="Default")
for _,specs in pairs(ns.Classes) do for _,s in ipairs(specs) do for _,v in ipairs(s.versions) do for _,l in ipairs(v.sets) do assert(not ns.ListName(l):find("BiS"),l.name) end end end end
-- the chosen list carries over when switching class
pickClass("ROGUE"); pickList(2); pickClass("MAGE"); assert(curList()==2)
assert(TomzopoToolsCharDB.last.class=="MAGE" and TomzopoToolsGearCharDB.list.last=="PreBiS")
-- a guide's credit, faction trinket, swapping an alternative in and back
madeUp("ROGUE",1); pickList(1); assert(f.credit.__text:find("Some Guide by Someone"))
local function sl(i) for _,x in ipairs(frames) do if x.empty and x.entry and x.entry.slot==i then return x end end end
local trinket; for _,i in ipairs({13,14}) do if sl(i).entry.id==19120 then trinket=i end; assert(sl(i).entry.id~=270275) end; assert(trinket,"no Horde trinket")
faction="Alliance"; ns.Refresh(); assert(sl(trinket).entry.id==270275); faction="Horde"; ns.Refresh()
-- ranked alternatives: known items, never the one in use
for _,specs in pairs(ns.Classes) do for _,sp in ipairs(specs) do for _,v in ipairs(sp.versions) do for _,base in ipairs(v.sets) do for _,s in ipairs({base,base.tier}) do
  if s.alts then for slot,id in pairs(s.items) do local a=ns.GetAlternatives(sp,s,slot,id); assert(v.name~="Made up" or #a>=1,slot.." has none"); for _,x in ipairs(a) do assert(ns.Items[x] and x~=id) end end end end end end end end
local pre=madeUp("HUNTER",3); pickList(1); f.source.__s.OnClick(f.source); assert(popup=="https://example.com/raid" and popupTitle=="Some Guide",popupTitle)
assert(not f.budget:IsShown() and not f.rep:IsShown(),"raid list with a budget")
-- budget and reputation: dropdowns of their own, on lists that have them, each saving its own changes
local function choose(dd,text) local hit; radios(dd,function(name,isSel,pick) if name==text then hit=true; pick(); assert(isSel()) end end); assert(hit and dd.__text==text,text) end
pickList(2); assert(f.budget:IsShown() and f.rep:IsShown() and f.budget.__text=="Max" and f.rep.__text=="Alterac Valley" and sl(3).entry.id==pre[2].items[3])
assert(f.dropdown:IsShown() and f.budget.__pt[2]==f.dropdown and f.rep.__pt[2]==f.budget)
choose(f.budget,"Cheap"); assert(not f.rep:IsShown() and sl(1).entry.id==pre[4].items[1] and pre[4].items[1]~=pre[2].items[1] and curList()==2 and TomzopoToolsGearCharDB.list.last=="PreBiS"); f.source.__s.OnClick(f.source); assert(popup:find("tier=cheap",1,true))
ns.SetSlotItem("HUNTER/Survival/Made up/PreBiS (Cheap)",pre[4],1,777); ns.Refresh(); pickList(2); assert(sl(1).entry.id==777,"saved change to the cheap list lost")
choose(f.budget,"Max"); assert(f.rep:IsShown() and sl(1).entry.id~=777,"cheap change leaked"); TomzopoToolsGearDB.custom={}
choose(f.rep,"Darkspear"); assert(sl(3).entry.id==pre[3].items[3] and pre[3].items[3]~=pre[2].items[3]); f.source.__s.OnClick(f.source); assert(popup:find("rep=darkspear",1,true))
faction="Alliance"; ns.Refresh(); choose(f.rep,"Theramore"); faction="Horde"; ns.Refresh(); choose(f.rep,"Alterac Valley"); assert(TomzopoToolsGearCharDB.darkspear==nil and TomzopoToolsGearCharDB.cheap==nil)
pickClass("SHAMAN"); pickSpec(1); pickList(2); assert(f.budget:IsShown() and not f.rep:IsShown()); choose(f.budget,"Budget"); choose(f.budget,"Max")
assert(not f.dropdown:IsShown() and f.budget.__pt[1]=="TOPLEFT","gap where the version dropdown would be")
local mut=madeUp("ROGUE",1); pickList(1)
-- flyout: open a slot, preview an option, use it, restore
local h=sl(1); local first=h.entry.id; h.__s.OnEnter(h); h.__s.OnClick(h,"LeftButton")
assert(f.flyout:IsShown() and h.open:IsShown()); local fr=f.flyout.list.rows
assert(fr[1].entry.id==first and not fr[1].alt and fr[2].alt and fr[2].alt~=first)
local function on(id) for _,l in ipairs(tried) do if l=="item:"..id then return true end end end
local alt=fr[2].alt; fr[2].__s.OnEnter(fr[2]); assert(on(alt) and not on(first),"no preview"); fr[2].__s.OnLeave(fr[2]); assert(on(first) and not on(alt),"preview stuck")
fr[2].__s.OnClick(fr[2],"LeftButton"); assert(h.entry.id==alt and on(alt)); local back; for _,r in ipairs(fr) do if r.entry and r.alt==first then back=true end end; assert(back,"original not offered")
f.flyout.reset.__s.OnClick(); assert(h.entry.id==first and next(TomzopoToolsGearDB.custom)==nil)
f.flyout.show.__s.OnClick(); assert(not on(first)); f.flyout.show.__s.OnClick(); assert(on(first))
h.__s.OnClick(h,"LeftButton"); assert(not f.flyout:IsShown() and not h.open:IsShown())
-- item list: a slot opens in place
local function lines() local n=0; for _,r in ipairs(f.rows.rows) do if r:IsShown() then n=n+1 end end; return n end
assert(lines()==17); local r1=f.rows.rows[1]; r1.__s.OnClick(r1,"LeftButton"); assert(lines()>18 and f.rows.rows[2].alt)
-- enchants on slot rows only, the plus only on hover or while open
assert(r1.enchant:IsShown() and r1.enchant.icon.__tex==(r1.entry.enchant.item or "spell"..r1.entry.enchant.spell) and not f.rows.rows[2].enchant:IsShown() and not fr[1].enchant:IsShown())
r1.enchant.GetParent=function() return r1 end; r1.enchant.__s.OnEnter(r1.enchant)
r1.__s.OnLeave(r1); assert(r1.arrow:IsShown(),"open slot lost its minus")
r1.__s.OnClick(r1,"LeftButton"); assert(lines()==17)
assert(not r1.arrow:IsShown()); r1.__s.OnEnter(r1); assert(r1.arrow:IsShown()); r1.__s.OnLeave(r1); assert(not r1.arrow:IsShown())
-- enchants: ticked while on the item, worn or in the bags; kept while it's out of sight; dropped when replaced
local hid,want=r1.entry.id; want=mut[1].enchant[1]
local function scan() ev.__s.OnEvent(ev,"BAG_UPDATE_DELAYED"); flush(); return r1.entry.enchanted, r1.enchant.mark.__tex:find("NotReady")==nil end
local function check(v,why) local a,b=scan(); assert(a==v and b==v,why); assert((r1.tint.__col=="0.1,0.8,0.2,0.18")==(v and r1.entry.status~=nil),"green row: "..why) end
local function link(id,e) return "|cffa335ee|Hitem:"..id..":"..e.."::::::60|h[x]|h|r" end
check(false,"enchant ticked without the item")
local r3=f.rows.rows[3]; assert(not r3.entry.enchant and r3.tint.__col=="1,1,1,0"); owned[r3.entry.id]=1; scan(); assert(r3.tint.__col=="0.1,0.8,0.2,0.18","no enchant needed"); owned[r3.entry.id]=nil; ns.SetManual(r3.entry.id,false)
 owned[hid]=1; wornLinks[1]=link(hid,""); check(false,"ticked without an enchant")
wornLinks[1]=link(hid,want); check(true,"worn enchant missed"); wornLinks[1]=nil; check(true,"forgotten while out of sight")
local bags={link(hid,1)}; C_Container={GetContainerNumSlots=function(b) return b==0 and 1 or 0 end,GetContainerItemLink=function(_,i) return bags[i] end,GetContainerItemID=noop2}
check(false,"replaced enchant still ticked"); bags[1]=link(hid,want); check(true,"enchant in the bags missed")
local two={name="x",items={[16]=hid,[17]=hid},enchant={[16]=1900,[17]=1900}}; TomzopoToolsGearCharDB.enchanted[hid]={[1900]=1}
for _,e in ipairs((ns.BuildEntries("k",two))) do if e.slot>15 and e.id then assert(e.enchanted==(e.slot==16),"one enchant counted twice") end end
C_Container=nil; owned[hid]=nil; TomzopoToolsGearCharDB.enchanted={}; ns.SetManual(hid,false); ns.Refresh()
-- WowSims lists offer what the spec's other lists use
pickClass("WARRIOR"); pickSpec(2); local a=ns.GetAlternatives(ns.Classes.WARRIOR[2],ns.Classes.WARRIOR[2].versions[1].sets[1],16,sl(16).entry.id); assert(#a>=1)
pickClass("MAGE"); assert(f.credit.__text:find("WowSims"))
local uw,ret=madeUp("PALADIN",3),ns.Classes.PALADIN[3]; assert(ret.name=="Retribution")
versions(function(name,isSel,pick) if name=="Holy Shock" then pick() end end); assert(f.credit.__text:find("WowSims") and not f.tier:IsShown(),"tier dropdown on a list without one")
-- the tier dropdown swaps the list in place, stays on across lists, and saves its own changes
madeUp("PALADIN",3); pickList(1); assert(f.tier:IsShown() and f.tier.__text=="No tier" and f.dropdown.__w==190 and sl(5).entry.id==uw[1].items[5])
local function tier(v) local hit; radios(f.tier,function(name,isSel,pick) if name==(v and "Tier set" or "No tier") then hit=true; pick(); assert(isSel()) else assert(name) end end); assert(hit and f.tier.__text==(v and "Tier set" or "No tier")) end
sl(5).__s.OnClick(sl(5),"LeftButton")
tier(true); assert(uw[1].tier.items[5]~=uw[1].items[5] and sl(5).entry.id==uw[1].tier.items[5] and on(uw[1].tier.items[5]) and curList()==1)
assert(f.flyout:IsShown() and f.flyout.list.rows[1].entry.id==uw[1].tier.items[5],"flyout not updated")
local o=f.flyout.list.rows[2]; local swapped=o.alt; o.__s.OnClick(o,"LeftButton"); assert(sl(5).entry.id==swapped)
tier(false); assert(sl(5).entry.id==uw[1].items[5],"tier change leaked"); tier(true); assert(sl(5).entry.id==swapped)
f.flyout.reset.__s.OnClick(); assert(next(TomzopoToolsGearDB.custom)==nil)
pickList(2); assert(curList()==2 and sl(5).entry.id==uw[2].tier.items[5] and TomzopoToolsGearCharDB.list.last=="PreBiS")
pickClass("MAGE"); assert(curList()==2 and not f.tier:IsShown() and f.dropdown.__w==190)
madeUp("PALADIN",3); assert(curList()==2 and f.tier:IsShown() and f.tier.__text=="Tier set" and sl(5).entry.id==uw[2].tier.items[5])
tier(false); assert(TomzopoToolsGearCharDB.tier==nil and sl(5).entry.id==uw[2].items[5])
-- blank healer list: drop an item in, wrong slot refused, clear again
pickClass("DRUID"); pickSpec(4)
assert(f.progress.text.__text:find("Blank"))
local head for _,x in ipairs(frames) do if x.empty and x.entry and x.entry.slot==1 then head=x end end
cursor=777; head.__s.OnReceiveDrag(head); assert(f.progress.text.__text=="0 / 1 collected",f.progress.text.__text)
equip[888]="INVTYPE_FEET"; cursor=888; head.__s.OnReceiveDrag(head); assert(head.entry.id==777)
head.__s.OnClick(head,"RightButton"); menu["Mark as collected"](); assert(f.progress.__v==1)
head.__s.OnEnter(head)
head.__s.OnClick(head,"RightButton"); menu["Clear slot"](); assert(f.progress.text.__text:find("Blank")); assert(next(TomzopoToolsGearDB.custom)==nil)
pickList(1)
---- shirt and tabard: worn ones shown, chosen ones shared by every set, never counted
pickSpec(1)
local function slot(i) for _,x in ipairs(frames) do if x.empty and x.entry and x.entry.slot==i then return x end end end
local before=f.progress.text.__text
worn[4]=1000; worn[19]=1001; ns.Refresh(); assert(slot(4).entry.id==1000 and slot(19).entry.id==1001)
local on={} for _,l in ipairs(tried) do on[l]=true end; assert(on["item:1000"] and on["item:1001"],"model not redressed")
assert(f.progress.text.__text==before,"cosmetics counted")
for _,r in ipairs(f.rows.rows) do assert(not (r.entry and r.entry.cosmetic),"cosmetic in list") end
for id in pairs(ns.CosmeticNames) do equip[id]=ns.CosmeticNames[id]:lower():find("tabard") and "INVTYPE_TABARD" or "INVTYPE_BODY" end; equip[1000]="INVTYPE_BODY"; equip[1001]="INVTYPE_TABARD"
owned[23705]=1; local s19=slot(19); s19.__s.OnClick(s19,"LeftButton"); local pick=f.flyout.list.rows[2]; assert(pick.alt==23705,"collected tabard not first")
pick.__s.OnClick(pick,"LeftButton"); assert(s19.entry.id==23705); pickList(2); assert(slot(19).entry.id==23705)
s19.__s.OnClick(s19,"RightButton"); menu["Clear slot"](); assert(s19.entry.id==nil)
s19.__s.OnClick(s19,"RightButton"); menu["Use what I'm wearing"](); assert(s19.entry.id==1001)
setOption("showCosmetic",false); assert(not s19:IsShown())
on={} for _,l in ipairs(tried) do on[l]=true end; assert(not on["item:1001"],"tabard still on model")
setOption("showCosmetic",true); assert(s19:IsShown())
---- character sheet
f:Hide(); CharacterFrame=new("f"); page=new("p"); CharacterFrame.ModeTabs={Tabs={page}}; CharacterFrame.__shown=false; ClassCodexPanel=new("f"); ClassCodexPanel.__shown=false; ClassCodexPanel.__l,ClassCodexPanel.__r=505,800
for _,x in ipairs(frames) do if x.__ev and x.__ev.PLAYER_ENTERING_WORLD and x~=ev then x.__s.OnEvent(x) end end
local eye for _,x in ipairs(frames) do if x.__parent==CharacterFrame and x.__s.OnHide then eye=x end end
local tab=TomzopoToolsCharacterTab
local function sheet(open) CharacterFrame.__shown=open; if open then eye.__s.OnShow() else eye.__s.OnHide() end; flush() end
CharacterFrame.__w=540
pickClass("MAGE"); f:Hide()
sheet(true); tab.__up(tab,"LeftButton",true); if not f:IsShown() then tab.__up(tab,"LeftButton",true) end
assert(f:IsShown() and f.__w==410 and f.__h==464 and f.__pt[4]==44 and tab.__checked==true and f.dropdown:IsShown())
assert(f.specDropdown:IsShown() and not f.classDropdown:IsShown() and not f.lists:IsShown())
assert(TomzopoToolsCharDB.sheet.class=="DRUID" and TomzopoToolsCharDB.last.class=="MAGE","sheet must use own class")
pickSpec(2); local n2=0; versions(function(name,isSel,pick) n2=n2+1; pick(); assert(isSel()) end); assert(n2==2)
f.viewButton.__s.OnClick(); assert(f.list:IsShown() and not f.left:IsShown()); f.viewButton.__s.OnClick(); assert(f.left:IsShown() and not f.list:IsShown())
tab.__up(tab,"LeftButton",true); assert(not f:IsShown() and tab.__checked==false)
tab.__up(tab,"LeftButton",true); assert(f:IsShown())
tab.__up(tab,"RightButton",true); menu["Open the full window"](); assert(f.__w==780); f:Hide(); tab.__up(tab,"LeftButton",true); assert(f.__w==410)
ClassCodexPanel:Show(); flush(); assert(f.__pt[4]==304,"not moved past Class Codex"); ClassCodexPanel:Hide(); flush(); assert(f.__pt[4]==44)
sheet(false); assert(not f:IsShown()); sheet(true); assert(f:IsShown())
tab.__up(tab,"LeftButton",true); sheet(false); sheet(true); assert(not f:IsShown(),"closed panel came back"); tab.__up(tab,"LeftButton",true)
-- a hunter's panel: budget beside the spec, reputation beside the list, and room left for both
local druid=UnitClass; UnitClass=function() return "Hunter","HUNTER" end; local kept=TomzopoToolsCharDB.sheet; TomzopoToolsCharDB.sheet={class="HUNTER",spec="Survival",version="Made up"}; TomzopoToolsGearCharDB.list.sheet="PreBiS"
tab.__up(tab,"LeftButton",true); tab.__up(tab,"LeftButton",true); assert(f:IsShown() and f.__w==410 and f.budget:IsShown() and f.rep:IsShown())
assert(f.budget.__pt[2]==f.specDropdown and 68+f.specDropdown.__w+4+f.budget.__w<=410-10-104,"budget under the view button")
assert(f.rep.__pt[2]==f.dropdown and 68+f.dropdown.__w+6+f.rep.__w<=410-10-22-4-22,"reputation under the icons"); assert(f.rep.__text=="Alterac")
UnitClass=druid; TomzopoToolsCharDB.sheet=kept; tab.__up(tab,"LeftButton",true); tab.__up(tab,"LeftButton",true)
TomzopoTools_Toggle(); assert(f:IsShown() and f.__w==780 and f.list:IsShown() and f.left:IsShown() and f.classDropdown:IsShown() and f.classDropdown.__text:find("MAGE")); sheet(false); assert(f:IsShown(),"floating window closed with sheet")
TomzopoTools_Toggle(); assert(not f:IsShown())
assert(f.settings and f.export.icon.__tex:find("Export"))
---- beside the game's windows: follows them, shrinks to fit, and can be dragged only with the setting off
local function gameWindow(place,right,name) local w=new("f"); w.__r=right; w.GetName=function() return name end; panels[place]=w; ShowUIPanel(w); flush(); return w end
local function close(place) local w=panels[place]; panels[place]=nil; w:Hide(); flush() end
local function at(w,x) return f.__pt[1]=="TOPLEFT" and f.__pt[2]==w and f.__pt[4]==x end
local home=function() return at(UIParent,20) and f.__pt[5]==-50 and f.__scale==1 end
GetUIPanelLayoutAttribute=function(k) return ({LEFT_OFFSET=20,TOP_OFFSET=-116})[k] end; ClampUIPanelY=function(w,y) assert(w==f and y==-116); return -50 end
TomzopoToolsDB.pos=nil; TomzopoTools_Toggle(); assert(home())
local moving; f.StartMoving=function() moving=true end; local function drag() moving=false; f.__s.OnDragStart(f); f.__s.OnDragStop(f); return moving end
assert(not drag() and TomzopoToolsDB.pos==nil,"dragged like a floating window")
local prof=gameWindow("left",700,"ProfessionsFrame"); assert(at(prof,4) and f.__scale==1,"not beside professions")
local side=new("t"); side.__l,side.__r=700,740; prof.__children={side}; prof.__s.OnSizeChanged(prof); flush(); assert(at(prof,44),"over the window's own tabs")
local second=gameWindow("center",1200,"DressUpFrame"); assert(at(second,4) and f.__scale<1 and f.__scale>=0.7,"no room, not smaller")
close("center"); assert(at(prof,44) and f.__scale==1)
TomzopoTools_Toggle(); TomzopoTools_Toggle(); assert(at(prof,44),"opened after the other window")
setOption("besideWindows",false); assert(f.__pt[1]=="CENTER" and f.__scale==1)
assert(drag() and TomzopoToolsDB.pos[3]==1); TomzopoTools_Toggle(); TomzopoTools_Toggle(); assert(f.__pt[1]=="CENTER" and f.__pt[4]==1,"dragged place lost")
 setOption("besideWindows",true); assert(at(prof,44))
assert(not drag())
close("left"); assert(home(),"not back in the game's spot")
UIPanelWindows.GameMenuFrame={area="center"}; gameWindow("center",900,"GameMenuFrame"); assert(home(),"beside a centred window"); close("center")
TomzopoTools_Toggle(); assert(not f:IsShown())
-- so does the panel beside the sheet, once another window is right of it
sheet(true); assert(f:IsShown() and at(CharacterFrame,44)); prof=gameWindow("right",1200,"ProfessionsFrame"); assert(at(prof,4)); close("right"); assert(at(CharacterFrame,44)); sheet(false)
TomzopoToolsDB.pos=nil
---- settings page: opened from the slash command and the tab, not in combat; changes apply at once
assert(options.registered=="Tomzopo Tools"); SlashCmdList.TOMZOPOTOOLS("settings"); assert(optionsPage=="Tomzopo Tools" and not f:IsShown())
optionsPage=nil; combat=true; SlashCmdList.TOMZOPOTOOLS("settings"); assert(optionsPage==nil,"opened in combat"); combat=false
tab.__up(tab,"RightButton",true); menu["Settings"](); assert(optionsPage=="Tomzopo Tools")
sheet(true); assert(f:IsShown() and f.__w==410 and tab:IsShown())
setOption("sheetTab",false); assert(not tab:IsShown() and not f:IsShown()); sheet(false); sheet(true); assert(not f:IsShown() and not tab:IsShown(),"sheet used with the tab off")
setOption("sheetTab",true); assert(tab:IsShown() and f:IsShown())
setOption("dock",false); assert(not f:IsShown() and tab:IsShown()); sheet(false); sheet(true); assert(not f:IsShown()); setOption("dock",true); assert(f:IsShown()); sheet(false)
SlashCmdList.TOMZOPOTOOLS(""); assert(f:IsShown() and f.__w==780); setOption("sheetTab",false); assert(f:IsShown(),"full window closed with the tab"); setOption("sheetTab",true)
optionsPage=nil; f.settings.__s.OnEnter(f.settings); f.settings.__s.OnMouseDown(f.settings); f.settings.__s.OnMouseUp(f.settings); f.settings.__s.OnClick(f.settings); f.settings.__s.OnLeave(f.settings); assert(optionsPage=="Tomzopo Tools" and f:IsShown())
TomzopoTools_Toggle(); assert(not f:IsShown())
---- minimap button: on by default, opens and closes the full window, drags round the edge, and has a setting
assert(TomzopoToolsDB.minimap==true)
local function enterWorld() for _,x in ipairs(frames) do if x.__ev and x.__ev.PLAYER_ENTERING_WORLD and x~=ev then x.__s.OnEvent(x,"PLAYER_ENTERING_WORLD") end end end
enterWorld(); local mini=TomzopoToolsMinimapButton; assert(mini:IsShown() and mini.__parent==Minimap)
local function near(x,y) local p=mini.__pt; return p[2]==Minimap and math.abs(p[4]-x)<0.01 and math.abs(p[5]-y)<0.01 end
mini.__s.OnEnter(mini); mini.__s.OnLeave(mini)
mini.__s.OnClick(mini,"LeftButton"); assert(f:IsShown() and f.__w==780); mini.__s.OnClick(mini,"LeftButton"); assert(not f:IsShown())
optionsPage=nil; mini.__s.OnClick(mini,"RightButton"); assert(optionsPage=="Tomzopo Tools" and not f:IsShown())
mini.__s.OnDragStart(mini); mouse={1000,900}; mini.__s.OnUpdate(mini); assert(near(0,100) and TomzopoToolsDB.minimapAngle==90)
mouse={700,800}; mini.__s.OnUpdate(mini); mini.__s.OnDragStop(mini); assert(near(-100,0) and not mini.__s.OnUpdate,"still follows the cursor")
setOption("minimap",false); assert(not mini:IsShown()); enterWorld(); assert(not mini:IsShown(),"back after a loading screen")
setOption("minimap",true); assert(mini:IsShown() and near(-100,0),"dragged place lost")
GetMinimapShape=function() return "SQUARE" end; TomzopoToolsDB.minimapAngle=45; enterWorld(); assert(near(100-10/math.sqrt(2),100-10/math.sqrt(2)),"off the corner"); GetMinimapShape=nil; TomzopoToolsDB.minimapAngle=nil
---- export and source links, through the real menu
TomzopoTools_Toggle(); madeUp("PALADIN",3); pickList(1)
f.source.__s.OnEnter(f.source); f.source.__s.OnClick(f.source); assert(popup=="https://example.com/tier1" and popupTitle=="Some Guide")
pickList(2); f.source.__s.OnClick(f.source); assert(popup=="https://example.com/tier2"); pickList(1)
popup=nil; f.export.__s.OnClick(f.export); retLink=popup; assert(popupTitle=="WowSims: Retribution, Made up, Tier 1",popupTitle)
 assert(retLink:find("^https://www%.wowsims%.com/forever/paladin/retribution/#"),"no settings in the link")
-- a swapped item keeps the enchant only on the same kind of item
local rs=uw[1]; local rk=ns.SetKey("PALADIN",ret,ret.versions[#ret.versions],rs)
local function shown16() for _,e in ipairs((ns.BuildEntries(rk,rs))) do if e.slot==16 then return e.enchant and e.enchant[1] end end end
assert(shown16()=="Crusader"); ns.SetSlotItem(rk,rs,16,13285); assert(ns.ListGear(rk,rs)[16].enchant==1900); equip[13285]="INVTYPE_WEAPON"; assert(ns.ListGear(rk,rs)[16][1]==13285 and ns.ListGear(rk,rs)[16].enchant==nil and shown16()==nil)
ns.SetSlotItem(rk,rs,16,0); assert(ns.ListGear(rk,rs)[16]==nil); ns.SetSlotItem(rk,rs,16,nil)
pickClass("MAGE"); f.source.__s.OnClick(f.source); assert(popup=="https://www.wowsims.com/forever/mage/dps/" and popupTitle=="WowSims")
pickClass("DRUID"); pickSpec(4); popup=nil; f.export.__s.OnClick(f.export); assert(popup==nil,"blank list exported")
wornLinks={[1]="|cnIQ4:|Hitem:12640:2543:0:0:0:0:0:0:60|h[x]|h|r"}
wornLinks[9]="|cff1eff00|Hitem:10256:7665:::::12734:0:60|h[y]|h|r"
-- worn gear, from the character sheet: for the spec with the most talent points, whatever the window shows
local worn=ns.wornButton; assert(worn.__parent==CharacterFrame and worn.__pt[1]=="TOPRIGHT" and worn.icon.__tex:find("Export"))
local function export(...) local points={...}; popup=nil
  C_ClassTalents={GetActiveConfigID=function() return 7 end}
  C_Traits={GetConfigInfo=function(c) assert(c==7); return {treeIDs={70}} end, GetGroupDisplayInfoByTreeID=function() return {{groupID=30},{groupID=10},{groupID=20}} end,
    GetGroupCurrencyInfo=function(c,ids) assert(#ids==3); return {{traitNodeGroupID=10,currencyInfos={{spent=points[2]}}},{traitNodeGroupID=20,currencyInfos={{spent=points[3]}}},{traitNodeGroupID=30,currencyInfos={{spent=points[1]}}}} end}
  worn.__s.OnClick(worn); return popup:match("/forever/(.-)/%?i=gt?#") end
pickClass("MAGE"); local place=TomzopoToolsCharDB.sheet
-- its talents: a digit each in the sim's order, left out if there are none or some aren't known
do local trees=ns.Talents.DRUID; local nodes={[1]={trees[1][1],5},[2]={trees[1][3],2},[3]={trees[3][2],1},[4]={trees[2][1],0}}; local spent={7,0,1}
  local function talents(extra) assert(export(unpack(spent))=="druid/balance"); C_Traits.GetTreeNodes=function(t) assert(t==70); return {1,2,3,4,extra} end
    C_Traits.GetNodeInfo=function(c,id) local n=nodes[id] or {999,1}; return {currentRank=n[2],activeEntry=n[2]>0 and {entryID=n[1]*10} or nil} end
    C_Traits.GetEntryInfo=function(c,id) return {definitionID=id/10} end; worn.__s.OnClick(worn); return ns.WornTalents() end
  UnitRace=function() return "Tauren","Tauren",6 end; GetProfessions=function() return nil,7 end; GetProfessionInfo=function(i) assert(i==7); return "Engineering" end
  assert(talents()=="502--01",ns.WornTalents()); talentLink=popup; assert(popup:find("/druid/balance/?i=gt#",1,true) and popupTitle:find("^WowSims: your gear and talents as Balance\n.*Tauren, Engineering"),popupTitle)
  spent={8,0,1}; assert(talents(5)==nil and popup:find("?i=g#",1,true) and popupTitle:find("^WowSims: your gear as Balance\n"),"a talent the data doesn't know"); spent={7,0,1}
  for i=1,3 do nodes[i][2]=0 end; assert(talents()==nil and popup:find("?i=g#",1,true)); GetProfessions=nil end
TomzopoToolsCharDB.feral=nil; TomzopoToolsCharDB.sheet={class="DRUID",spec="Feral Bear"}; assert(export(40,5,0)=="druid/balance" and export(0,40,5)=="druid/feralbear" and export(1,2,40)=="druid/restoration")
assert(export(0,0,0)=="druid/feralbear" and export(20,20,0)=="druid/feralbear","no clear spec: the last one looked at")
TomzopoToolsCharDB.sheet={class="DRUID",spec="Restoration"}; assert(export(0,40,5)=="druid/feralcat")
TomzopoToolsCharDB.sheet=nil; assert(export(0,0,0)=="druid/balance")
for c,n in pairs({WARRIOR="warrior/protection",PRIEST="priest/dps",PALADIN="paladin/retribution",SHAMAN="shaman/restoration"}) do local was=UnitClass; UnitClass=function() return c,c end; assert(export(1,2,40)==n,c); UnitClass=was end
-- on login the window and the sheet start on that spec, once; a reload or loading screen leaves them where they were
do f:Hide(); CharacterFrame.__shown=false
  local function enter(login,reload) for _,x in ipairs(frames) do if x.__ev and x.__ev.PLAYER_ENTERING_WORLD and x~=ev then x.__s.OnEvent(x,"PLAYER_ENTERING_WORLD",login,reload) end end; flush(); f:Hide() end
  local function open() TomzopoTools_Toggle(); local l=TomzopoToolsCharDB.last; f:Hide(); return l.class.."/"..l.spec.."/"..l.version end
  export(0,40,5); TomzopoToolsCharDB.feral="Feral Bear"; TomzopoToolsCharDB.last={class="MAGE",spec="Fire",version="Standard"}
  enter(false,true); assert(open()=="MAGE/Fire/Standard","moved by a reload"); enter(true,false); assert(open()=="DRUID/Feral Bear/Bear",open())
  TomzopoTools_Toggle(); versions(function(n,_,pick) if n=="Hybrid" then pick() end end); f:Hide(); enter(true,false); assert(open()=="DRUID/Feral Bear/Hybrid","version forgotten")
  TomzopoTools_Toggle(); pickClass("MAGE"); f:Hide(); assert(open():find("^MAGE"),"moved again in the same session"); enter(false,false); assert(open():find("^MAGE"),"moved by a loading screen")
  TomzopoToolsCharDB.sheet={class="DRUID",spec="Balance",version="Standard"}; enter(true,false); sheet(true); if not f:IsShown() then tab.__up(tab,"LeftButton",true) end
  assert(f.__w==410 and TomzopoToolsCharDB.sheet.spec=="Feral Bear",TomzopoToolsCharDB.sheet.spec); sheet(false); TomzopoToolsCharDB.sheet=nil; TomzopoTools_Toggle(); pickClass("DRUID"); pickSpec(1) end
C_Traits.GetConfigInfo=function() error("not loaded") end; worn.__s.OnClick(worn); assert(popup:find("/druid/balance/"),"talents not loaded")
C_ClassTalents,C_Traits=nil,nil; TomzopoToolsCharDB.sheet=place; worn.__s.OnClick(worn); wornLink=popup; assert(popupTitle:find("^WowSims: your gear as "))
local links0=wornLinks; wornLinks={}; popup=nil; worn.__s.OnClick(worn); assert(popup==nil,"nothing worn"); wornLinks=links0; pickClass("DRUID"); pickSpec(1)
links={}
for c,list in pairs(ns.Classes) do for i,sp in ipairs(list) do for _,v in ipairs(sp.versions) do for _,base in ipairs(v.sets) do for _,s in ipairs({base,base.tier}) do
  local gear=ns.ListGear(ns.SetKey(c,sp,v,s),s); local want={}
  for slot,id in pairs(s.enchant or {}) do local t=ns.Enchants[slot][id]; assert(t and t[1]~="" and t[2]~="" and (t.item or t.spell) and id~=911,"enchant without a name: "..id) end
  for slot,g in pairs(gear) do want[#want+1]=g[1]..","..(g.suffix or 0)..","..(g.enchant or 0) end
  local link=ns.SimLink(core.Classes[c][i],gear,ns.SimSettings[s.settings]); assert((not link or (link:find("?i=g#",1,true)==nil)==(s.settings~=nil))); assert((link==nil)==(next(s.items)==nil)); if link then links[#links+1]={link,table.concat(want," ")} end
end end end end end
---- consumables tab
faction='Horde'; wornLinks={}; if not f:IsShown() then TomzopoTools_Toggle() end
local gearTab,conTab=f.pages.gear,f.pages.consumes
local function rows(i) local t={} for _,r in ipairs(f.consumes[i].rows.rows) do if r:IsShown() then t[#t+1]=r end end; return t end
local function row(slot,alt) for i=1,2 do for _,r in ipairs(rows(i)) do if r.entry and r.entry.slot==slot and (r.alt or false)==(alt or false) then return r end end end end
local function click(r,b) r.__s.OnClick(r,b or "LeftButton") end
pickClass("WARRIOR"); pickSpec(2); pickList(1)
assert(gearTab.__checked==true and conTab.__checked==false and f.left:IsShown() and not f.consumes[1]:IsShown())
conTab.__up(conTab,"LeftButton",true)
assert(conTab.__checked==true and gearTab.__checked==false and TomzopoToolsCharDB.page=="consumes")
assert(f.consumes[1]:IsShown() and f.consumes[2]:IsShown() and not f.left:IsShown() and not f.list:IsShown())
assert(f.credit.__text:find("^Consumables from WowSims") and f.lists:IsShown() and f.specDropdown:IsShown())
-- every list has valid picks, and every slot's options draw
local walked=0
for c,list in pairs(con.Classes) do pickClass(c) for i,sp in ipairs(list) do pickSpec(i) for _,v in ipairs(sp.versions) do for _=1,1 do
  walked=walked+1; local set=assert(ns.ConsumeSets[v.consumes],sp.name); assert(next(set))
  for slot,id in pairs(set) do local t=assert(ns.Consumables[id]); assert(not t.classes or t.classes[c],c.." can't use "..t[1])
    local fits; for _,o in ipairs(ns.ConsumeOptions[slot]) do fits=fits or o==id end; assert(fits,t[1].." not offered in "..slot) end
  for slot in pairs(ns.ConsumeOptions) do local seen={}; for _,id in ipairs(ns.GetConsumeOptions(c,sp,v,slot,set[slot])) do
    assert(ns.Consumables[id] and not seen[id] and id~=set[slot]); seen[id]=true end end
end end end end
assert(walked>=35,walked)
-- fury: a heading above its slots, one stone isn't enough for two weapons, used up means not ready
pickClass("WARRIOR"); pickSpec(2); pickList(1)
assert(rows(1)[1].heading.__text=="Flask" and rows(1)[2].entry.slot=="flask" and rows(2)[1].heading.__text=="Weapons")
local total=f.progress.text.__text:match("^0 / (%d+) ready$"); assert(total,f.progress.text.__text)
owned[18262]=1; ns.Refresh(); assert(row("mh_imbue").entry.status=="ready" and row("oh_imbue").entry.status=="short" and f.progress.__v==1)
row("oh_imbue").__s.OnEnter(row("oh_imbue"))
owned[18262]=5; ns.Refresh(); assert(row("oh_imbue").entry.status=="ready" and row("oh_imbue").count.__text==5 and f.progress.__v==2)
-- wanted amounts: typed in, saved for the character and spec; green in the bags, yellow with the bank, red short
local function want(slot,t) local b=row(slot).want; b:SetText(t); b.__s.OnTextChanged(b,true); b.__s.OnEditFocusLost(b); return b.__text end
local function look(slot) return row(slot).entry.status..":"..row(slot).tint.__col end
assert(row("flask").want:IsShown() and row("flask").want.__text=="1" and look("flask")=="short:1,0.2,0.15,0.18")
owned[274274]=2; banked[274274]=3; assert(want("flask","5")=="5" and look("flask")=="bank:1,0.82,0,0.18")
assert(row("flask").count.__text==2 and row("flask").bank.__text=="+3 bank" and f.progress.text.__text:find("ready, 1 in bank"))
row("flask").__s.OnEnter(row("flask")); assert(want("flask","2")=="2" and look("flask")=="ready:0.1,0.8,0.2,0.18"); assert(want("flask","6")=="6" and look("flask")=="short:1,0.2,0.15,0.18")
assert(want("mh_imbue","4")=="4" and row("mh_imbue").entry.status=="ready" and row("oh_imbue").entry.status=="ready"); want("mh_imbue","5"); assert(row("oh_imbue").entry.status=="short","one stone counted for both hands")
pickSpec(1); assert(row("flask").want.__text=="1","amount leaked to another spec"); pickSpec(2); pickList(2); assert(row("flask").want.__text=="6","amount changed with the list"); pickList(1)
local function version(name) versions(function(n,_,pick) if n==name then pick() end end) end
click(row("Strength")); click(row("Strength",250350)); version("Two-handed"); assert(row("flask").want.__text=="1" and row("Strength").entry.id==12451 and not row("oh_imbue"),"shared between versions")
version("Dual wield"); assert(row("flask").want.__text=="6" and row("Strength").entry.id==250350 and row("oh_imbue"))
click(row("Strength"),"RightButton"); menu["Restore recommended"]()
-- typing isn't overwritten by a redraw
local b=row("flask").want; b.HasFocus=function() return true end; b.__text=""; ns.Refresh(); assert(b.__text=="",b.__text); b.HasFocus=nil
assert(want("flask","")=="1" and want("flask","0")=="1" and want("mh_imbue","1")=="1" and next(TomzopoToolsConsumablesCharDB.wants)==nil); owned[274274]=nil; banked[274274]=nil
owned[18262]=nil; ns.Refresh(); assert(row("mh_imbue").entry.status=="short" and f.progress.__v==0,"a used up stone still counted")
-- a slot opens to its options; picking one replaces it, saves it for every list of the version, and can be undone
assert(row("Strength").entry.id==12451); click(row("Strength")); local fer=assert(row("Strength",250350),"no Ferocity")
assert(fer.covered.Agility==13452 and not fer.covered.Strength,"overlap with the Mongoose missed"); fer.__s.OnEnter(fer)
click(fer); assert(row("Strength").entry.id==250350 and row("Strength",12451),"the recommended one isn't offered")
assert(row("Strength",12451).source.__text:find("Recommended"))
pickList(2); assert(row("Strength").entry.id==250350,"the list changed the consumables"); pickList(1); assert(row("Strength").entry.id==250350)
click(row("Strength"),"RightButton"); menu["Restore recommended"](); assert(row("Strength").entry.id==12451 and next(TomzopoToolsConsumablesDB.picks)==nil)
click(row("Strength"),"RightButton"); menu["Clear slot"](); assert(row("Strength").entry.id==nil and f.progress.text.__text:find("/ "..(total-1).." ready"))
click(row("Strength"),"RightButton"); assert(not menu["Clear slot"]); menu["Restore recommended"](); assert(next(TomzopoToolsConsumablesDB.picks)==nil)
-- of two that give the same only one counts, and a scroll shares its slot with the elixirs
local two={ {slot="A",id=250350}, {slot="B",id=9187}, {slot="C",id=13452}, {slot="D"} }
local cov,none=ns.Overlap(two,"B",9187); assert(cov==nil and not none); cov,none=ns.Overlap(two,"C",13452); assert(cov.Agility==9187 and not none)
cov,none=ns.Overlap(two,"D",10309); assert(cov.Agility==9187 and none); assert(ns.Overlap(two,"D",13510)==nil)
-- empty slots are hidden until asked for
local before=#rows(1); assert(not row("Agility") and not row("Rum")); local last=rows(2)[#rows(2)]; assert(last.toggle:find("^Show %d+ empty")); click(last)
assert(#rows(1)>before and row("Agility").entry.id==nil and not row("Rum"),"a slot with no use for the spec"); last=rows(2)[#rows(2)]; assert(last.toggle=="Hide empty slots"); click(last); assert(#rows(1)==before)
-- class items stay with their class
for _,id in ipairs(ns.GetConsumeOptions("WARRIOR",con.Classes.WARRIOR[2],con.Classes.WARRIOR[2].versions[1],"mh_weapon_imbue")) do error("offered "..id) end
f.source.__s.OnClick(f.source); assert(popup=="https://www.wowsims.com/forever/warrior/dps/" and popupTitle=="WowSims")
madeUp("ROGUE",1); f.source.__s.OnClick(f.source); assert(popup=="https://www.wowsims.com/forever/rogue/dps/" and f.credit.__text:find("WowSims"))
-- one column beside the sheet, the tab kept there, and back to the gear
f:Hide(); sheet(false); sheet(true); if not f:IsShown() then tab.__up(tab,"LeftButton",true) end
assert(f.__w==410 and f.consumes[1]:IsShown() and not f.consumes[2]:IsShown() and not f.viewButton:IsShown() and row("mh_imbue"))
gearTab.__up(gearTab,"LeftButton",true); assert(f.left:IsShown() and not f.consumes[1]:IsShown() and f.viewButton:IsShown() and f.progress.text.__text:find("collected"))
sheet(false); TomzopoTools_Toggle(); assert(f.left:IsShown() and f.list:IsShown() and f.credit.__text:find("Some Guide"))
print("all checks passed, sets walked: "..n)
''')

# Every sim link has to decode, independently of the addon's own code, to the gear it was made from.
def varint(b, i):
    n = shift = 0
    while True:
        n |= (b[i] & 127) << shift; shift += 7; i += 1
        if b[i - 1] < 128: return n, i
def fields(b):
    i = 0
    while i < len(b):
        tag, i = varint(b, i)
        if tag & 7 in (1, 5): n = 8 if tag & 7 == 1 else 4; v, i = b[i:i + n], i + n; yield tag >> 3, v; continue
        v, i = varint(b, i)
        if tag & 7 == 2: v, i = b[i:i + v], i + v
        yield tag >> 3, v
def decode(link):
    top = list(fields(zlib.decompress(base64.b64decode(link.split("#")[1], validate=True))))
    player = [f for n, v in top if n == 3 for f in fields(v)]  # a repeated message merges
    if "?i=g" in link: assert len(top) == len(player) == 1
    else:
        need = {1, 4, 8} if "/hunter/" in link else {1, 2, 4, 8, 15}  # the guide's own links have no party buffs or version; the site doesn't mind
        assert need <= {n for n, _ in top}, "buffs, debuffs, boss or version missing"
        assert {1, 2, 4, 8, 39, 44} <= {n for n, _ in player}, "race, class, consumables, buffs, talents or rotation missing"
    equipment, = [v for n, v in player if n == 3]
    return [tuple(dict(fields(item)).get(k, 0) for k in (1, 2, 3)) for _, item in fields(equipment)]
g = L.globals()
title = L.eval("TomzopoToolsFrame.__title")
assert title.startswith("Tomzopo Tools: " if release else "|cffff8000[Dev]|r Tomzopo Tools: "), title
if release: assert L.eval("TomzopoToolsFrame.dev == nil and core.CreateDevWindow == nil"), "dev window in a release"
else: L.execute(r'''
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
''')
links = [(l[1], l[2]) for l in g.links.values()]
for link, want in links:
    assert sorted(decode(link)) == sorted(tuple(map(int, w.split(","))) for w in want.split()), link
assert decode(g.wornLink) == [(12640, 0, 2543), (10256, 12734, 7665)], decode(g.wornLink)
L.execute(r'''
local dev=core.dev; core.dev=nil
for version,want in pairs({["v0.8.0-beta1"]="[v0.8.0 Beta 1]",["v1.12.3-alpha10"]="[v1.12.3 Alpha 10]",["v0.8.0"]=false,["@project-version@"]=false}) do
  addonVersion=version; assert((ns.BuildTag() or false)==want,version)
end
core.dev=dev; addonVersion="v0.0.0"
''')

# Each module on its own. With only one there are no tabs, and a tab saved for one that's off is ignored.
SHEET = r'''
CharacterFrame=new("f"); CharacterFrame.__shown=true; CharacterFrame.__w=540
function enter() for _,x in ipairs(frames) do if x.__ev and x.__ev.PLAYER_ENTERING_WORLD then x.__s.OnEvent(x,"PLAYER_ENTERING_WORLD") end end; flush() end
'''
ALONE = r'''
TomzopoToolsCharDB={page=OTHER}; login(); TomzopoTools_Toggle(); local f=TomzopoToolsFrame; assert(f:IsShown() and f.__w==780)
assert(f.pages[ID] and not f.pages[OTHER] and not f.pages[ID]:IsShown() and core.TabsWidth()==0)
local function pick(dd,want) local n=0; dd.__gen(nil,{CreateTitle=function() end,CreateRadio=function(_,name,isSel,go) n=n+1; if n==want then go(); assert(isSel(),name) end end}); return n end
for c=1,9 do pick(f.classDropdown,c) for s=1,pick(f.specDropdown,0) do pick(f.specDropdown,s) for v=1,pick(f.dropdown,0) do pick(f.dropdown,v); assert(f.progress.text.__text) end end end
ev.__s.OnEvent(ev,"BAG_UPDATE_DELAYED"); flush(); f.source.__s.OnClick(f.source); assert(popup:find("wowsims.com/forever/warrior",1,true)); f:Hide()
enter(); assert(f:IsShown() and f.__w==410 and f.specDropdown.__text:find("Balance")); for v=1,pick(f.dropdown,0) do pick(f.dropdown,v) end
pick(f.specDropdown,2); assert(f.dropdown:IsShown())
'''
A = start(GEAR); A.execute('ID,OTHER="gear","consumes"' + SHEET + ALONE + r'''
assert(f.left:IsShown() and f.viewButton:IsShown() and options.TomzopoTools_showCosmetic and f.dropdown.__text=="Cat: Default" and not f.export,f.dropdown.__text)
''')
A = start(CONS); A.execute('ID,OTHER="consumes","gear"' + SHEET + ALONE + r'''
assert(f.consumes[1]:IsShown() and f.progress.text.__text:find("ready") and f.dropdown.__text=="Cat" and not options.TomzopoTools_showCosmetic)
f:Hide(); TomzopoTools_Toggle(); assert(f.dropdown.__pt[2]==68,"gap where the lists would be"); assert(f.consumes[2]:IsShown() and TomzopoToolsGearDB==nil)
''')
A = start(CONS, EXPORT); A.execute('ID,OTHER="consumes","gear"' + SHEET + ALONE + "assert(not f.export and ns.wornButton)")
A = start(EXPORT); A.execute(SHEET + r'''
login(); enter(); wornLinks={[1]="|Hitem:12640:2543:0:0:0:0:0|h[x]|h"}; ns.wornButton.__s.OnClick(ns.wornButton); assert(popup:find("/druid/balance/?i=g#",1,true))
print=function() end; TomzopoTools_Toggle(); assert(TomzopoToolsFrame==nil)
''')
A = start(); A.execute(SHEET + r'''
local said; print=function(t) said=t end; login(); enter(); TomzopoTools_Toggle()
assert(said:find("Turn on a module") and TomzopoToolsFrame==nil and TomzopoToolsCharacterTab==nil and options.registered=="Tomzopo Tools")
''')
print("each module works alone")
top = list(fields(zlib.decompress(base64.b64decode(g.talentLink.split("#")[1], validate=True))))
assert [n for n, _ in top] == [3] and [n for n, _ in fields(top[0][1])] == [3, 39] and dict(fields(top[0][1]))[39] == b"502--01", top
print("sim links decoded:", len(links), "| longest:", max(len(l) for l, _ in links))
if "--links" in sys.argv: print(g.retLink); print(g.wornLink)
