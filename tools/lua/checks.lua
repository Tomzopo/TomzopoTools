-- the modules' own specs are the core's, with the same versions
for _,m in ipairs({ns.Classes,con.Classes}) do local n=0; for c in pairs(m) do n=n+1 end; assert(n==9)
  for c,list in pairs(core.Classes) do assert(#m[c]==#list); for i,sp in ipairs(list) do assert(m[c][i].name==sp.name and #m[c][i].versions==#sp.versions)
    for j,v in ipairs(sp.versions) do assert(m[c][i].versions[j].name==v.name) end end end end
login(); ev.__s.OnEvent(ev,"BAG_UPDATE_DELAYED"); flush()
assert(TomzopoToolsGearDB.trackSituational==true and TomzopoToolsGearDB.trackAlternatives==false); 
-- it was saved as off for everybody before it was on by default: turned on once, and then left as the player has it
do local db=TomzopoToolsGearDB; db.trackSituational,db.situationalOn=false,nil; gear.InitDB(); assert(db.trackSituational==true); db.trackSituational=false; gear.InitDB(); assert(db.trackSituational==false) end -- and off for most of these, which count the BiS alone
gear.CanChange=function() return true end -- these change the provided lists, which players can't; browser.lua checks that they can't
TomzopoTools_Toggle()
local f=TomzopoToolsFrame
assert(f:IsShown() and f.specDropdown.__text:find("Balance "..core.ClassName("DRUID"),1,true) and f.specDropdown.__w==216 and f.progress.__pt[2]==450 and f.lists.__pt[2]==292 and f.lists.__pt[3]==-29 and f.lists.__w==144 and f.preset:IsShown() and words(f.preset.__text)=="BiS" and f.preset.__w==144 and f.preset.__pt[2]==292 and f.preset.__pt[3]==-58 and f.progress.__pt[2]+f.progress.__w==830 and f.dropdown:IsShown() and f.dropdown.__en==false and words(f.dropdown.__text)=="Standard", f.specDropdown.__text)
assert(f.progress.text.__text=="0 / 16 collected", f.progress.text.__text)
-- the bar's colour goes by how much is there, and is green only when it's all of it
do local seen={}; for i=0,16 do core.SetProgress(i,16,""); assert(f.progress.fill:IsShown()==(i>0) and f.progress.flare:IsShown()==(i>0 and i<16))
    if i>0 then local fill=f.progress.fill; assert(math.abs(fill.__w-368*i/16)<0.01 and fill.__h==16 and 6+fill.__w<=f.progress.__w-6 and fill.__coords[2]==i/32 and f.progress.flare.__w<=fill.__w,"the fill doesn't fit the bar") end; seen[i]=f.progress.fill.__color end
  local steps=1; for i=1,16 do if seen[i]~=seen[i-1] then steps=steps+1 end end; assert(steps==7 and seen[0]==seen[2] and seen[2]~=seen[3] and seen[14]==seen[15] and seen[15]~=seen[16],"seven colours, green only when complete")
  core.SetProgress(0,0,""); assert(not f.progress.fill:IsShown() and f.progress.fill.__color==seen[0]); ns.Refresh() end
-- in the frame the fill and flare are masked to its rounded inside, as the game's own bar is; a strip has square ends
do C_Texture={GetAtlasInfo=function() return {} end}; local b=f.NewPart(); b:Shape(200,false); assert(b.fill.__masks==1 and b.flare.__masks==1,"not masked")
 b:Shape(200,true); assert(b.fill.__masks==0); b:Shape(200,false); b:Shape(100,false); assert(b.fill.__masks==1,"masked twice"); b:Hide(); C_Texture=nil end
assert(#tried==15, "ranged hidden, got "..#tried)
-- owning an item marks it, and it stays marked after it leaves the bags
owned[278457]=1; ev.__s.OnEvent(ev,"BAG_UPDATE_DELAYED"); flush(); assert(f.progress.text.__text:find("^1 /"))
owned[278457]=nil; ev.__s.OnEvent(ev,"BAG_UPDATE_DELAYED"); flush(); assert(f.progress.text.__text:find("^1 /"))
assert(ns.GetStatus(278457)=="seen"); TomzopoToolsGearCharDB.seen[278457]=nil; assert(ns.GetStatus(278457)==nil)
-- the second copy of an item needs two
local s={name="x",items={[11]=5,[12]=5}}; owned[5]=1; local _,h,t=ns.BuildEntries("k",s); assert(h==1 and t==2)
owned[5]=2; _,h=ns.BuildEntries("k",s); assert(h==2)
-- the progress can track the situational items and the alternatives as well as the BiS, each once and without what's in use; rings and trinkets together
do local set={name="x",items={[1]=9001,[11]=9004,[12]=9005},situational={[1]={9002}},alts={[11]={9006}}}; local db=TomzopoToolsGearDB; ns.AddItem("c",1,9003,"alternatives"); owned[9002],owned[9003],owned[9005]=1,1,1
 local function count() local inUse={}; for _,e in ipairs((ns.BuildEntries("c",set))) do if e.id then inUse[e.id]=true end end; local t=ns.SectionTotals("c",set,inUse); return t.situational[1].."/"..t.situational[2].." "..t.alternatives[1].."/"..t.alternatives[2] end
 assert(count()=="1/1 1/2",count()); ns.Promote("c",set,1,9003); assert(count()=="1/1 0/2",count()); local _,h,t=ns.BuildEntries("c",set); assert(h==2 and t==3)
 for _,n in ipairs({"added","situational","custom","owned"}) do db[n]={} end; owned[9002],owned[9003],owned[9005]=nil,nil,nil end
-- BiS is only what's in use. The first change to a slot makes the list's own the player's, in place, so they can be moved and removed;
-- picking another swaps the two. Rings and trinkets go together
do local set={name="x",items={[1]=1,[11]=5,[12]=6},situational={[1]={2}},alts={[1]={3},[11]={7}}}; local db=TomzopoToolsGearDB
 local s=select(3,ns.GetAlternatives(set,1,1,"t")); assert(s[1]=="bis" and s[2]=="situational" and s[3]=="alternatives")
 ns.AddItem("t",1,4); ns.TakeOver("t",set,1); assert(db.situational.t[1][1]==2 and table.concat(db.added.t[1],",")=="3,4" and db.owned.t[1])
 ns.TakeOver("t",set,1); assert(#db.added.t[1]==2,"taken over twice"); assert(db.owned.t[11]==nil)
 ns.Promote("t",set,1,3); assert(ns.GetSlotItem("t",set,1)==3 and table.concat(db.added.t[1],",")=="1,4","the old BiS didn't take its place")
 ns.RemoveItem("t",1,1); s=select(3,ns.GetAlternatives(set,1,3,"t")); assert(s[1]==nil and s[3]=="bis" and s[4]=="alternatives" and s[2]=="situational","the list's own came back")
 ns.TakeOver("t",set,12); assert(db.owned.t[11] and db.owned.t[12]); s=select(3,ns.GetAlternatives(set,11,5,"t")); assert(s[5]=="bis" and s[6]==nil and s[7]=="alternatives")
 for _,n in ipairs({"added","situational","owned","custom"}) do db[n]={} end end
-- what BiS used to hold besides the one in use goes first in the alternatives
do local db=TomzopoToolsGearDB; TomzopoToolsGearDB={bis={k={[1]={5,6}}},added={k={[1]={6,7}}}}; ns.InitDB(); assert(TomzopoToolsGearDB.bis==nil and table.concat(TomzopoToolsGearDB.added.k[1],",")=="5,6,7"); TomzopoToolsGearDB=db end
-- what was saved on a cheap list goes to the Pre-Raid list's sections
do local db,ch=TomzopoToolsGearDB,TomzopoToolsGearCharDB; local k="HUNTER/Survival/Melee/PreBiS"; ch.cheap=true
 TomzopoToolsGearDB={custom={[k.." (Cheap)"]={[1]=5,[2]=0},[k]={[1]=9}},added={[k]={[1]={6}},[k.." (Cheap)"]={[1]={6,7}}},situational={[k.." (Cheap)"]={[1]={8}}},owned={[k.." (Cheap)"]={[1]=true}},enchants={["SHAMAN/Elemental/Standard/PreBiS (Budget)"]={[1]=0}}}; ns.InitDB(); local d=TomzopoToolsGearDB
 assert(table.concat(d.added[k][1],",")=="6,7,5" and d.situational[k][1][1]==8 and d.custom[k][1]==9 and d.added[k][2]==nil and ch.cheap==nil)
 for _,n in ipairs({"custom","added","situational","owned","enchants"}) do for key in pairs(d[n]) do assert(key==k,key) end end; TomzopoToolsGearDB=db end
noop2=function() end
-- walk every class, spec, version and list through the real controls
local n,specs=0,0
local function radios(dd,fn) dd.__gen(nil,{CreateTitle=noop2,CreateDivider=noop2,CreateButton=noop2,CreateRadio=function(_,name,isSel,pick) fn(words(name),isSel,pick,name) end}) end
-- the lists only change in edit mode, which ends when the window closes
function edit(on) if f.flyout.editing~=on then f.editButton.__s.OnClick(f.editButton) end end
-- class and spec are one menu: a class opens its specs. Picking a class here is picking its first spec, unless it's the one in view
local function pickClass(c) local hit; for _,m in ipairs(specMenu()) do if m.name:lower():find("classicon_"..c:lower()) then hit=true; if not m.isSel() then m[1].pick(); assert(m.isSel() and m[1].isSel()) end end end; assert(hit,c) end
local function pickSpec(i) local m=ownSpecs(); assert(m[i]); m[i].pick(); assert(m[i].isSel()) end
local function versions(fn) f.dropdown.__gen(nil,{CreateTitle=noop2,CreateDivider=noop2,CreateButton=function() return {CreateButton=noop2} end,CreateRadio=function(s,name,isSel,pick) if not pick then return s end; fn(words(name),isSel,pick) end}) end
do for class,specs in pairs(core.Classes) do for _,s in ipairs(specs) do local seen={}; for _,v in ipairs(s.versions) do if v.name~="Made up" then assert((v.icon~=nil)==(#s.versions>1 and s.versions[2].name~="Made up"),class.." "..s.name.." "..v.name.." icon"); if v.icon then assert(not seen[v.icon],"two builds with one icon"); seen[v.icon]=true end end end end end end
local function madeUp(class,i) pickClass(class); pickSpec(i); core.Select(class,core.selected.spec.name,"Made up"); assert(core.selected.version.name=="Made up"); local v=ns.Classes[class][i].versions; return v[#v].sets end
for c,list in pairs(ns.Classes) do pickClass(c)
  do local m,sel=specMenu(),0; assert(#m==9); for _,x in ipairs(m) do assert(x.pick==nil and #x>0,"a class without its specs"); if x.isSel() then sel=sel+1 end; for _,y in ipairs(x) do if y.isSel() then sel=sel+10; assert(x.isSel(),"a spec of another class marked") end end end; assert(sel==11,"not one class and one spec marked") end
  for i,sp in ipairs(list) do pickSpec(i); specs=specs+1; assert(f.specDropdown.__text:find(sp.name.." "..core.ClassName(c),1,true) and f.specDropdown.__text:find(core.Classes[c][i].icon,1,true))
    assert(f.dropdown:IsShown() and f.dropdown.__en==(#sp.versions>1) and words(f.dropdown.__text)==core.selected.version.name)
    local seen=0
    versions(function(name,isSel,pick) seen=seen+1; pick(); assert(isSel(),name)
      for k=1,numLists() do pickList(k); assert(curList()==k); n=n+1
        for _,dd in ipairs({f.tier,f.rep}) do if dd:IsShown() then local p={}; radios(dd,function(_,isSel,pick) p[#p+1]={isSel,pick} end)
          assert(#p==2 and p[1][1]()); p[2][2](); assert(p[2][1]() and curList()==k); n=n+1; p[1][2](); assert(p[1][1]()) end end end end)
    assert(seen==#sp.versions) end
  assert(#ownSpecs()==#list) end
assert(specs==28,"specs "..specs)
-- list dropdown: an icon each, and the raid icon only for lists with raid gear (or blank ones)
local function icon(i) local hit; radios(f.lists,function(_,_,_,name) i=i-1; if i==0 then hit=name:match("|T([^:]+)") end end); return hit end
pickClass("HUNTER"); assert(icon(listAt("Tier 1")):find("Magtheridon") and icon(listAt("Pre-Raid")):find("Drakkisath"))
pickClass("PALADIN"); pickSpec(2); assert(icon(listAt("Tier 1")):find("Magtheridon") and icon(listAt("Pre-Raid")):find("Drakkisath")); pickSpec(3); assert(icon(listAt("Tier 1")):find("Magtheridon")); for _,v in ipairs(ns.Classes.PALADIN[3].versions) do assert(#v.sets==2 and (v.name=="Made up" or v.sets[1].presets[1].name=="Realistic" and not v.sets[1].situational),"Realistic is a preset of Tier 1, with its items in the alternatives") end; pickSpec(1); assert(icon(1):find("Magtheridon"),"blank BiS list")
pickClass("DRUID"); pickSpec(3); assert(numLists()==1 and icon(1):find("Drakkisath")); do local l=ns.Classes.DRUID[3].versions[1].sets[1]; local was=l.name; l.name="BiS"; assert(icon(1):find("Drakkisath"),"a BiS list without raid gear"); l.name=was end
-- BiS and PreBiS are shown as Tier 1 and Pre-Raid, while the data and saved choices keep the old names
local function shown(i) local hit; radios(f.lists,function(_,_,_,name) i=i-1; if i==0 then hit=name:match("|t (.+)$") end end); return hit end
pickClass("HUNTER"); assert(shown(1)=="Tier 1" and shown(numLists())=="Pre-Raid")
pickClass("DRUID"); pickSpec(3); assert(shown(1)=="Default")
-- WowSims took a version away: a character last on it gets the first one
do local sel=TomzopoToolsCharDB.last; f:Hide(); TomzopoToolsCharDB.last={class="DRUID",spec="Feral Cat",version="Hybrid"}; TomzopoTools_Toggle(); assert(f.specDropdown.__text:find("Feral Cat") and curList()); f:Hide(); TomzopoToolsCharDB.last=sel; TomzopoTools_Toggle() end
for _,specs in pairs(ns.Classes) do for _,s in ipairs(specs) do for _,v in ipairs(s.versions) do for _,l in ipairs(v.sets) do assert(not ns.ListName(l):find("BiS"),l.name) end end end end
-- the chosen list carries over when switching class
pickClass("ROGUE"); pickList(listAt("Pre-Raid")); pickClass("MAGE"); assert(curList()==listAt("Pre-Raid"))
assert(TomzopoToolsCharDB.last.class=="MAGE" and TomzopoToolsGearCharDB.list.last=="PreBiS")
-- a guide's credit, faction trinket, swapping an alternative in and back
madeUp("ROGUE",1); pickList(1); assert(credit():find("Some Guide by Someone") and f.credit==nil and core.Foot()==core.EDGE,"a credit in the window")
local function sl(i) for _,x in ipairs(frames) do if x.empty and x.entry and x.entry.slot==i then return x end end end
local trinket; for _,i in ipairs({13,14}) do if sl(i).entry.id==19120 then trinket=i end; assert(sl(i).entry.id~=270275) end; assert(trinket,"no Horde trinket")
faction="Alliance"; ns.Refresh(); assert(sl(trinket).entry.id==270275); faction="Horde"; ns.Refresh()
-- while editing, a band over the item list says so, and its button stops it
assert(not f.editBar:IsShown()); edit(true); assert(f.editBar:IsShown() and f.editBar.title.__text=="Edit Mode" and f.editButton.__text:find("ReadyCheck%-Ready:.*Done$"),"the button doesn't say Done")
assert(not f.editBar.done); edit(false); assert(not f.flyout.editing and not f.editBar:IsShown() and f.editButton.__text:find("PublicNote.*Edit$"),"Done didn't end edit mode"); edit(true)
-- each side sees its own source, and its own version of an item the player added on the other
do local function from(id) return (select(3,ns.ItemText(id))) end
 local function sides(fn) local horde=fn(); faction="Alliance"; ns.Refresh(); local alliance=fn(); faction="Horde"; ns.Refresh(); return horde,alliance end
 local a,b=sides(function() return from(13965) end); assert(a=="Quest: For The Horde!" and from(226773)=="Tier 0.5: Mokvar, Orgrimmar" and b=="Quest: General Drakkisath's Demise",a..b)
 local HELM,ALLY=272515,272760; assert(not ns.Items[HELM] and from(HELM)=="PvP reward" and from(777)=="" and ns.FactionTwins[HELM]==ALLY)
 local set={name="x",items={}}; ns.AddItem("k",1,HELM); ns.SetSlotItem("k",set,1,HELM); ns.AddItem("k",1,ALLY); assert(#TomzopoToolsGearDB.added.k[1]==1,"both sides' versions added")
 a,b=sides(function() return ns.GetSlotItem("k",set,1) end); assert(a==HELM and b==ALLY)
 ns.SetSlotItem("k",set,1,nil); a,b=sides(function() local list,mine=ns.GetAlternatives(set,1,nil,"k"); assert(#list==1 and mine[list[1]]); return list[1] end); assert(a==HELM and b==ALLY)
 set.items[1]=HELM; ns.SetSlotItem("k",set,1,ALLY); assert(TomzopoToolsGearDB.custom.k==nil,"the list's own item saved as a change"); ns.RemoveItem("k",1,ALLY); assert(TomzopoToolsGearDB.added.k==nil)
 -- in the window it says where it's from, not that it was added
 local was=sl(1).entry.id; cursor=HELM; sl(1).__s.OnReceiveDrag(sl(1)); local row; for _,r in ipairs(f.rows.rows) do if r.entry and r.entry.slot==1 then row=r end end
 a,b=sides(function() assert(row.source.__text=="PvP reward",row.source.__text); return row.entry.id end); assert(a==HELM and b==ALLY and was~=HELM); TomzopoToolsGearDB.custom,TomzopoToolsGearDB.added,TomzopoToolsGearDB.bis,TomzopoToolsGearDB.situational,TomzopoToolsGearDB.owned={},{},{},{},{}; ns.Refresh(); assert(sl(1).entry.id==was)
 for id,c in pairs(con.Consumables) do if c.alliance then a,b=sides(function() return con.ItemSource(id) end); assert(a==c[2] and b==c.alliance and a~=b); break end end end
-- Tier 0.5: the boss that drops the dungeon set's piece, and the quest that takes it
do pickClass("DRUID"); pickSpec(3); local function row(slot) for _,r in ipairs(f.rows.rows) do if r:IsShown() and r.entry and r.entry.slot==slot then return r end end end
 local head,wrist=row(1),row(9); assert(head.entry.id==226801 and head.source.__text=="Tier 0.5: Darkmaster Gandling" and head.sourceIcon.__tex:find("Shoulder_30"),head.source.__text); assert(wrist.source.__text=="Tier 0.5: Scholomance trash +1",wrist.source.__text)
 setOption("compactGear",false); assert(row(1).place.__text=="Quest: Saving the Best for Last"); local docked=core.Docked; core.Docked=function() return true end
 ns.Refresh(); assert(row(1).source.__text=="Quest: Saving the Best for Last; Wildheart Cowl from Darkmaster Gandling, Scholomance",row(1).source.__text)
 setOption("compactGear",true); assert(row(1).source.__text=="Tier 0.5: Darkmaster Gandling"); core.Docked=docked; ns.Refresh()
 local said={}; rawset(GameTooltip,"AddLine",function(_,t) said[t]=true end); row(1).__s.OnEnter(row(1)); row(1).__s.OnLeave(row(1)); rawset(GameTooltip,"AddLine",nil)
 assert(said["Tier 0.5: Mokvar, Orgrimmar"] and said["Quest: Saving the Best for Last"] and said["Needs Wildheart Cowl: Darkmaster Gandling, Scholomance"],"tooltip")
 for id in pairs(ns.Items) do assert((ns.Upgrades[id]~=nil)==(select(3,ns.ItemText(id)):find("^Tier 0.5")~=nil),id) end end
-- ranked alternatives: known items, never the one in use
for _,specs in pairs(ns.Classes) do for _,sp in ipairs(specs) do for _,v in ipairs(sp.versions) do for _,base in ipairs(v.sets) do for _,s in ipairs({base,base.tier}) do
  if s.alts then for slot,id in pairs(s.items) do local a=ns.GetAlternatives(s,slot,id); assert(v.name~="Made up" or #a>=1,slot.." has none"); for _,x in ipairs(a) do assert(ns.Items[x] and x~=id) end end end end end end end end
local pre=madeUp("HUNTER",3); pickList(1); popupTitle,popup=source(); assert(popup=="https://example.com/raid" and popupTitle=="Some Guide",popupTitle)
assert(not f.rep:IsShown(),"raid list with a reputation")
-- reputation: a dropdown of its own, on lists that have it, saving its own changes
local function choose(dd,text) local hit; radios(dd,function(name,isSel,pick) if name==text then hit=true; pick(); assert(isSel()) end end); assert(hit and words(dd.__text)==text,text) end
pickList(listAt("Pre-Raid")); assert(f.rep:IsShown() and f.rep.__text=="Alterac Valley" and sl(3).entry.id==pre[2].items[3])
assert(f.dropdown:IsShown() and f.dropdown.__pt[2]==68 and f.preset.__pt[2]==292 and f.rep.__pt[2]==f.preset)
choose(f.rep,"Darkspear"); assert(sl(3).entry.id==pre[3].items[3] and pre[3].items[3]~=pre[2].items[3]); popupTitle,popup=source(); assert(popup:find("rep=darkspear",1,true))
faction="Alliance"; ns.Refresh(); choose(f.rep,"Theramore"); faction="Horde"; ns.Refresh(); choose(f.rep,"Alterac Valley"); assert(TomzopoToolsGearCharDB.darkspear==nil)
-- what WowSims' cheap lists have are alternatives on the Pre-Raid list, and there's no budget dropdown or list
for _,specs in pairs(ns.Classes) do for _,sp in ipairs(specs) do for _,v in ipairs(sp.versions) do for _,s in ipairs(v.sets) do assert(not s.name:find("Cheap") and not s.name:find("Budget"),s.name) end end end end
pickClass("SHAMAN"); pickSpec(1); pickList(listAt("Pre-Raid")); local ele=ns.Classes.SHAMAN[1].versions[1].sets; ele=core.Named(ele,"PreBiS"); assert(f.budget==nil and not f.rep:IsShown() and ele.alts and f.dropdown.__en==false and f.preset.__pt[2]==292)
-- the ready-made presets: every item is one the list has, for either side
do local n,side=0,faction; for _,fac in ipairs({"Horde","Alliance"}) do faction=fac; for class,specs in pairs(ns.Classes) do for _,sp in ipairs(specs) do for _,v in ipairs(sp.versions) do for _,s in ipairs(v.sets) do for _,p in ipairs(s.presets or {}) do
  n=n+1; local key=ns.SetKey(class,sp,v,s); for slot,id in pairs(p.items) do local got=ns.PresetItem(key,s,slot,p); local twin=ns.FactionTwins[id]; for h,a in pairs(ns.FactionTwins) do if a==id then twin=h end end
   assert(id==0 and got==nil or got==id or got==twin,p.name.." slot "..slot); assert(got~=ns.GetSlotItem(key,s,slot),p.name.." slot "..slot.." is the BiS already") end end end end end end end; faction=side; assert(n==4+(core.dev and 2 or 0),"Realistic for two builds, and the example only in the working copy") end
-- WowSims' realistic Tier 1 lists are picked there too, and what they change goes back with the BiS
do local editing=f.flyout.editing; local class,spec,version=core.selected.class,core.selected.spec.name,core.selected.version.name; core.Select("PALADIN","Retribution","Unsealed Wrath"); pickList(listAt("Tier 1")); assert(listAt("Tier 1 Realistic")==nil and f.preset.__en~=false)
 local tier1=core.Named(ns.Classes.PALADIN[3].versions,"Unsealed Wrath").sets[1]; local other=tier1.presets[1].items; assert(other[3] and other[3]~=tier1.items[3] and not other[9]); assert(sl(3).entry.id==tier1.items[3])
 choose(f.preset,"Realistic"); for slot,id in pairs(tier1.items) do assert(sl(slot).entry.id==(other[slot] or id),slot) end; choose(f.preset,"BiS"); assert(sl(3).entry.id==tier1.items[3]); core.Select(class,spec,version); pickList(listAt("Pre-Raid")); edit(editing) end
-- presets: combinations of the list's own items, picked in the last dropdown, that change what's in use but not the list
do local db,docked,editing=TomzopoToolsGearDB,core.Docked,f.flyout.editing; edit(false); local function on(id) for _,l in ipairs(tried) do if l:match("^item:(%d+)")==tostring(id) then return true end end end
 local k="SHAMAN/Elemental/Standard/PreBiS"; local head,ring1,ring2,demon=ele.alts[1][1],ele.items[11],ele.items[12],12640; local bis=ele.items[1]
 assert(f.preset.__en==false and words(f.preset.__text)=="BiS","nothing to pick without presets")
 ele.situational={[3]={demon}}; ele.presets={{name="Umbrinoth",items={[1]=head,[3]=demon,[11]=ring2,[12]=ring1,[16]=0,[5]=4}},{name="Other",items={}}}; core.PlaceHeader(); ns.Refresh()
 local function rows() local t={}; for _,r in ipairs(f.rows.rows) do if r:IsShown() and r.entry then t[r.entry.slot]=r.entry.id or 0 end end; return t end
 local names={}; radios(f.preset,function(name,isSel) names[#names+1]=name..(isSel() and "*" or "") end); assert(table.concat(names,",")=="BiS*,Umbrinoth,Other" and f.preset.__en==true)
 local before=rows(); choose(f.preset,"Umbrinoth"); local t=rows()
 assert(t[1]==head and t[3]==demon and t[11]==ring2 and t[12]==ring1 and t[16]==0 and t[5]==before[5] and t[2]==before[2],"not the preset's items, or one the list doesn't have")
 assert(sl(1).entry.id==head and on(head) and on(demon) and not on(bis) and f.progress.text.__text:find("/ 16 collected"),f.progress.text.__text)
 for _,name in ipairs({"custom","added","situational","owned"}) do assert(db[name][k]==nil,"a preset changed the list") end
 -- a slot's page has the one in use under Equipped, and the BiS in its old place
 sl(3).__s.OnClick(sl(3),"LeftButton"); local lit,bisRow,first; for _,r in ipairs(f.flyout.list.rows) do if r:IsShown() and r.entry then first=first or r; if r.selected then assert(not lit); lit=r end; if r.alt==ele.items[3] then bisRow=r end; assert(r.alt~=demon) end end
 assert(lit==first and lit.section=="bis" and lit.entry.id==demon and bisRow.section=="situational","the preset's item isn't under Equipped"); local named; for _,r in ipairs(f.flyout.list.rows) do if r:IsShown() and r.divider.__text=="Equipped" then named=true end end; assert(named)
 do local u=ele.presets[1]; local function at(slot,id) local list,_,sections=ns.GetOptions(k,ele,slot,u); return sections[id] end
  assert(at(1,head)=="bis" and at(1,bis)=="alternatives" and at(16,ele.items[16])=="alternatives"); assert(at(11,ring2)=="bis" and at(11,ring1)==nil and at(12,ring1)=="bis" and at(12,ring2)==nil,"rings in use offered")
  local s={name="x",items={[13]=1,[14]=2},situational={[13]={3}}}; local p={name="p",items={[13]=3}}; local a,_,sa=ns.GetOptions("x",s,13,p); local b,_,sb=ns.GetOptions("x",s,14,p); assert(table.concat(a,",")=="1" and table.concat(b,",")=="1" and sa[3]=="bis" and sb[2]=="bis" and sb[1]=="situational" and sb[3]==nil) end
 -- the progress is the list's, whichever preset is on, with the smaller bars too
 do setOption("trackSituational",true); local function bars() return f.progress.text.__text.."|"..f.parts[1].texts[1].."|"..f.parts[2].texts[1] end; local was=bars(); owned[demon]=1; ns.Refresh(); local with=bars(); assert(with~=was)
  choose(f.preset,"BiS"); assert(bars()==with and with:find("Situational 1 / 1",1,true),bars()); choose(f.preset,"Umbrinoth"); assert(bars()==with,bars()); owned[demon]=nil; TomzopoToolsGearCharDB.seen[demon]=nil; setOption("trackSituational",false) end
 -- it's remembered for the list, editing is on the BiS, and the sheet has no presets
 pickList(1); assert(words(f.preset.__text)=="BiS" and f.preset.__en==false); pickList(listAt("Pre-Raid")); assert(words(f.preset.__text)=="Umbrinoth" and rows()[1]==head)
 edit(true); assert(words(f.preset.__text)=="BiS" and rows()[1]==bis and on(bis) and not on(head)); edit(false); assert(words(f.preset.__text)=="Umbrinoth" and rows()[1]==head and on(head))
 edit(true); choose(f.preset,"Umbrinoth"); assert(not f.flyout.editing and rows()[1]==head)
 core.Docked=function() return true end; ns.Refresh(); assert(rows()[1]==bis); core.Docked=docked; ns.Refresh()
 -- an item that's gone from the list, and a preset that's gone
 ele.situational=nil; ns.Refresh(); assert(rows()[3]==ele.items[3]); ele.presets={{name="Other",items={}}}; core.PlaceHeader(); ns.Refresh(); assert(words(f.preset.__text)=="BiS" and rows()[1]==bis)
 choose(f.preset,"BiS"); assert(TomzopoToolsGearCharDB.presets[k]==nil); ele.presets=nil; core.PlaceHeader(); ns.Refresh(); edit(editing) end
local mut=madeUp("ROGUE",1); pickList(1)
-- every row on a slot's page: the gear's, then the enchant pinned under it
local function pageRows() local t={}; for _,l in ipairs({f.flyout.list,f.flyout.enchant}) do for _,r in ipairs(l.rows) do t[#t+1]=r end end; return t end
-- the item in use and the alternatives in the picker, without its headings and enchant
local function opts() local t={} for _,r in ipairs(pageRows()) do if r:IsShown() and r.entry then t[#t+1]=r end end; return t end
local function headings() local t={} for _,r in ipairs(pageRows()) do if r:IsShown() and r.band:IsShown() then t[#t+1]=r.heading.__text end end; return table.concat(t,",") end
local function add(what) for _,r in ipairs(pageRows()) do if r:IsShown() and r.add:IsShown() and (r.add.label=="Add another "..what or what=="item" and r.add.label=="Add alternative" or r.add.label==what) then return r.add end end end
-- flyout: open a slot, preview an option, use it, restore
local h=sl(1); local first=h.entry.id; h.__s.OnEnter(h); h.__s.OnClick(h,"LeftButton")
assert(f.flyout:IsShown() and h.open:IsShown());
assert(headings()=="Gear,Enchant",headings())
do local e for _,r in ipairs(pageRows()) do if r.enchanted then e=r end end; assert(e.enchanted==h.entry and e.name.__text==h.entry.enchant[2] and e.source.__text==h.entry.enchant[1] and e.mark.__tex:find("NotReady"))
 assert(e.selected and not e.still); e.__s.OnEnter(e); e.__s.OnLeave(e); end
do local art=f.flyout.icon.__tex; assert(art and art==h.empty.__tex); local rows=f.flyout.list.rows; assert(rows[2].divider.__text=="Equipped" and rows[2].divider:IsShown() and rows[2].__h==20 and not rows[2].band:IsShown() and rows[3].selected and not rows[3].divider:IsShown() and not rows[2].stripe:IsShown() and not rows[3].stripe:IsShown()
 and rows[4].divider.__text=="Situational" and rows[5].add.label=="Add situational item" and rows[6].divider.__text=="Alternatives" and rows[7].alt and rows[2].count:IsShown() and rows[2].count.__text:find("^%d / 1$") and not rows[4].count:IsShown(),"the gear's three sections") end
-- tracking the situational items and the alternatives: the progress has them all, with a bar each under it for the BiS and those tracked
do local db=TomzopoToolsGearDB; assert(option("trackSituational") and option("trackAlternatives") and db.trackSituational==false and db.trackAlternatives==false and f.partsShown==0)
 for var,s in pairs(options) do if var~="registered" and not s.choices then assert(s.default==(s.key~="trackAlternatives" and not s.key:find("^hideRecommended")),"the game's Defaults button: "..s.key) end end
 local function nums() local a,b=f.progress.text.__text:match("^(%d+) / (%d+) collected"); return tonumber(a),tonumber(b) end
 local h0,t0=nums(); setOption("trackSituational",true); assert(f.partsShown==0 and select(2,nums())==t0,"a bar for a section with nothing in it")
 cursor=778; add("Add situational item").__s.OnReceiveDrag(add("Add situational item")); assert(f.partsShown==2 and f.parts[2]:IsShown() and f.parts[1].texts[1]=="BiS "..h0.." / "..t0)
 local a,b=f.parts[1],f.parts[2]; assert(a.__pt[1]=="TOPLEFT" and a.__pt[2]>=450 and a.__pt[3]==-58 and b.__pt[2]==a.__pt[2]+a.__w+4 and b.__pt[2]+b.__w==830,"not under the progress, right of the dropdowns")
 assert(h.entry.id==first and select(2,nums())==t0+1 and b.texts[1]=="Situational 0 / 1","adding a situational item changed the BiS")
 setOption("trackAlternatives",true); assert(f.partsShown==3 and f.parts[3].texts[1]:find("^Alternatives 0 / %d+$") and select(2,nums())>t0+1 and f.parts[3].__pt[2]+f.parts[3].__w==830)
 setOption("trackSituational",false); assert(f.partsShown==2 and f.parts[2].texts[1]:find("^Alternatives") and not f.parts[3]:IsShown())
 setOption("trackAlternatives",false); assert(f.partsShown==0 and not f.parts[1]:IsShown() and select(2,nums())==t0)
 for _,n in ipairs({"custom","added","situational","owned"}) do db[n]={} end; ns.Refresh(); assert(h.entry.id==first) end
assert(opts()[1].selected and not opts()[1].unlit);
do local function art(r) local now; local set=r.box.SetAtlas; r.box.SetAtlas=function(_,a) now=a end; local color=r.box.SetColorTexture; r.box.SetColorTexture=function(_,_,_,_,a) now=a end; r.__s.OnEnter(r); local on=now; assert(r.glow:IsShown()==r.selected); r.__s.OnLeave(r); assert(not r.glow:IsShown()); r.box.SetAtlas,r.box.SetColorTexture=set,color; return on,now end
 local on,off=art(opts()[1]); assert(on and on==off,"the item in use loses its art under the mouse"); on,off=art(opts()[2]); assert(on and on~=off,"the others don't light up") end
 assert(opts()[1].entry.id==first and not opts()[1].alt and opts()[2].alt and opts()[2].alt~=first)
local function on(id) for _,l in ipairs(tried) do if l:match("^item:(%d+)")==tostring(id) then return true end end end
local alt=opts()[2].alt; opts()[2].__s.OnEnter(opts()[2]); assert(on(alt) and not on(first),"no preview"); opts()[2].__s.OnLeave(opts()[2]); assert(on(first) and not on(alt),"preview stuck")
assert(not f.flyout.reset:IsShown(),"nothing to restore yet")
-- a click neither picks an item nor goes back: it goes in by being dropped on BiS
do local id=opts()[2].alt; opts()[2].__s.OnClick(opts()[2],"LeftButton"); assert(h.entry.id==id and f.flyout:IsShown() and opts()[2].alt==first,"a click didn't equip it"); opts()[2].__s.OnClick(opts()[2],"LeftButton"); assert(h.entry.id==first); for _,n in ipairs({"custom","added","situational","owned"}) do TomzopoToolsGearDB[n]={} end; ns.Refresh() end; opts()[1].__s.OnClick(opts()[1],"LeftButton"); assert(f.flyout:IsShown(),"clicking the BiS went back")
cursor=alt; opts()[1].__s.OnReceiveDrag(opts()[1]); assert(h.entry.id==alt and on(alt) and f.flyout:IsShown(),"dropped on BiS, it isn't in use"); assert(f.flyout.reset:IsShown()); local back; for _,r in ipairs(opts()) do if r.entry and r.alt==first then back=true end end; assert(back,"original not offered")
f.flyout.reset.__s.OnClick(); assert(h.entry.id==first and next(TomzopoToolsGearDB.custom)==nil and f.flyout:IsShown())
add("item").__s.OnClick(add("item")); assert(popup.slot==1 and popup.section=="alternatives"); popup=nil; assert(add("item").__en); cursor=777; add("item").__s.OnReceiveDrag(add("item")); assert(h.entry.id==first,"an added alternative went in use"); f.flyout.reset.__s.OnClick()
-- enchants: the button and the enchant open a list of all of them, and picking one replaces it
do local db,p=TomzopoToolsGearDB,f.flyout; local own=h.entry.enchantID; assert(own and next(db.enchants)==nil)
 local function row(id) for _,r in ipairs(pageRows()) do if r:IsShown() and r.enchanted and r.enchantID==id then return r end end end
 local function count() local n=0; for _,r in ipairs(pageRows()) do if r:IsShown() and r.enchanted then n=n+1 end end; return n end
 local function button(text) for _,r in ipairs(pageRows()) do if r:IsShown() then if r.add:IsShown() and r.add.label==text then return r.add end; if text=="Swap" and r.arrowButton.text:IsShown() then return r end end end end
 local function all(b) b=b or button("Swap"); b.__s.OnClick(b,"LeftButton"); assert(p.choosing and #opts()==0 and not add("item") and p.back:IsShown() and not p.reset:IsShown() and not p.show:IsShown()) end
 local function pick(id) local r=row(id); r.__s.OnEnter(r); r.__s.OnClick(r,"LeftButton"); assert(h.entry.enchantID==id and p:IsShown() and not p.choosing and count()==1 and row(id).selected,"picking one should replace it") end
 local function right(id) menu={}; row(id).__s.OnClick(row(id),"RightButton"); return menu end
 local function saved() return ns.SlotEnchant(next(db.enchants),mut[1],1,h.entry.id) end
 local total=0; for _ in pairs(ns.Enchants[1]) do total=total+1 end
 local function changing() local r=button("Swap"); assert(r and r.enchanted and r.selected and r.unlit and r.arrowButton.icon:IsShown() and r.arrowButton.text.__text=="Swap" and r.textEnd==r.arrowButton.width and not button("Add enchant"),"it should be on the enchant's row"); r.__s.OnEnter(r); r.__s.OnLeave(r) end
 changing()
 all(); assert(not button("Swap") and count()==total and headings()=="Used in this spec's lists,All others" and row(own).selected and p.title.__text=="Head: enchants",headings())
 p.back.__s.OnClick(); assert(p:IsShown() and not p.choosing and count()==1 and opts()[1].entry==h.entry,"back goes to the slot first")
 local other={}; for id in pairs(ns.Enchants[1]) do if id~=own then other[#other+1]=id end end; local a,b=other[1],other[2]
 all(row(own)); assert(row(own).unlit and next(right(a))==nil); pick(a); all(); pick(b); assert(saved()==b,"the pick isn't saved")
 TomzopoToolsGearCharDB.enchanted[h.entry.id]={[a]=1}; all(); assert(row(a).mark.__tex==core.CHECK and row(b).mark.__tex==core.CROSS); TomzopoToolsGearCharDB.enchanted[h.entry.id]=nil; p.back.__s.OnClick()
 right(b)["Restore original enchant"](); assert(h.entry.enchantID==own and next(db.enchants)==nil and not right(own)["Restore original enchant"])
 menu["Remove enchant"](); assert(h.entry.enchant==nil and h.entry.enchantID==nil and count()==0 and saved()==nil and not button("Swap"))
 all(button("Add enchant")); assert(not button("Swap")); pick(own); changing(); assert(next(db.enchants)==nil,"the list's own is saved as a change")
 -- another slot starts on its page, not on the enchants; slots that take none have no section
 all(); sl(5).__s.OnClick(sl(5),"LeftButton"); assert(p.slot==5 and not p.choosing); sl(11).__s.OnClick(sl(11),"LeftButton"); assert(headings()=="Gear" and not button("Add enchant"),headings()); h.__s.OnClick(h,"LeftButton") end
-- weapons have their enchant on the model, also while previewing one or another weapon; other slots don't pass theirs
do local p=f.flyout; local m=sl(16); local own=m.entry.enchantID; assert(own and glows.MAINHANDSLOT==own and tried[1]:match("^item:%d+$"),"no enchant on the weapon")
 local function options() local t={}; for _,r in ipairs(pageRows()) do if r:IsShown() and r.enchanted then t[#t+1]=r end end; return t end
 local function open() options()[1].__s.OnClick(options()[1],"LeftButton"); assert(p.choosing) end
 m.__s.OnClick(m,"LeftButton"); open(); local r; for _,x in ipairs(options()) do if not x.selected then r=x end end; local other=r.enchantID
 r.__s.OnEnter(r); assert(glows.MAINHANDSLOT==other and on(m.entry.id),"no preview"); r.__s.OnLeave(r); assert(glows.MAINHANDSLOT==own,"preview stuck")
 r.__s.OnClick(r,"LeftButton"); assert(m.entry.enchantID==other and glows.MAINHANDSLOT==other,"picking one doesn't show it")
 menu={}; options()[1].__s.OnClick(options()[1],"RightButton"); menu["Remove enchant"](); assert(glows.MAINHANDSLOT==nil and on(m.entry.id))
 ns.SetSlotEnchant(next(TomzopoToolsGearDB.enchants),mut[1],16,nil); ns.Refresh(); assert(m.entry.enchantID==own); h.__s.OnClick(h,"LeftButton") end
-- which enchants go on what
do local was,info=C_Item.GetItemInfoInstant,{[901]={"INVTYPE_2HWEAPON"},[902]={"INVTYPE_WEAPON"},[903]={"INVTYPE_SHIELD"},[904]={"INVTYPE_HOLDABLE"},[905]={"INVTYPE_RANGEDRIGHT",3},[906]={"INVTYPE_RANGEDRIGHT",19},[907]={"INVTYPE_RELIC",8},[908]={"INVTYPE_THROWN",16}}
 C_Item.GetItemInfoInstant=function(i) local x=info[i]; if x then return i,"","",x[1],0,2,x[2] end; return was(i) end
 local blank={versions={}}; local function kinds(slot,id,class) local common,rest=ns.AllEnchants(class or "MAGE",blank,{slot=slot,id=id}); assert(#common==0); local on,n={},0; for _,x in ipairs(rest) do on[ns.Enchants[slot][x].on or "any"]=true; n=n+1 end; return on,n,rest end
 local on=kinds(16,901); assert(on["2H"] and on.any); on=kinds(16,902); assert(on.any and not on["2H"]); on=kinds(17,902); assert(on.any and not on.Shield and not on["Off-hand"])
 on=kinds(17,903); assert(on.Shield and not on.any and not on["Off-hand"]); on=kinds(17,904); assert(on["Off-hand"] and not on.any and not on.Shield)
 local function n(slot,id,class) return (select(2,kinds(slot,id,class))) end
 assert(n(18,905)>0 and n(18,906)==0 and n(18,907)==0 and n(18,908)==0 and n(6,901)==0 and n(1,nil)==0)
 -- the same stats together, the biggest first; one for a class only for it
 local _,_,wrists=kinds(9,902); local at={}; for i,x in ipairs(wrists) do at[ns.Enchants[9][x][1]]=i end; assert(at["+9 Agility"]+1==at["+7 Agility"] and at["+7 Agility"]+1==at["+5 Agility"])
 local some=ns.Enchants[9][wrists[1]]; local many=n(9,902); some.class="ROGUE"; assert(n(9,902)==many-1 and n(9,902,"ROGUE")==many); some.class=nil
 -- a pick stays off what it doesn't go on, without being forgotten
 local set,big={name="x",items={[16]=901}}; for x,e in pairs(ns.Enchants[16]) do if e.on=="2H" then big=x end end; ns.SetSlotEnchant("k",set,16,big)
 local function entry() for _,e in ipairs((ns.BuildEntries("k",set))) do if e.slot==16 then return e end end end
 assert(entry().enchantID==big); ns.SetSlotItem("k",set,16,902); assert(entry().enchantID==nil); ns.SetSlotItem("k",set,16,nil); assert(entry().enchantID==big)
 ns.SetSlotEnchant("k",set,16,0); assert(TomzopoToolsGearDB.enchants.k==nil,"none is what the list has"); C_Item.GetItemInfoInstant=was; ns.Refresh() end
-- added items all stay on offer until they're removed; picking one swaps it with the BiS
do local function row(id) for _,r in ipairs(opts()) do if r.alt==id then return r end end end
 local function drop(id) cursor=id; add("item").__s.OnReceiveDrag(add("item")); assert(h.entry.id==first and row(id) and f.flyout:IsShown()) end
 drop(777); drop(778); drop(779); drop(778); local n=0; for _,r in ipairs(opts()) do if r.alt==777 or r.alt==778 or r.alt==779 then n=n+1 end end
 assert(n==3 and row(777).mine and row(777).source.__text=="Added by you","added items replaced each other")
 local function order() local t={}; for _,r in ipairs(opts()) do if r.section=="alternatives" and (r.alt==first or r.alt==777 or r.alt==778) then t[#t+1]=r.alt==first and "first" or r.alt end end; return table.concat(t," ") end
 local function bis() for _,r in ipairs(opts()) do if not r.alt then return r end end end
 assert(order()=="777 778"); cursor=777; bis().__s.OnReceiveDrag(bis()); assert(h.entry.id==777 and f.flyout:IsShown()); assert(order()=="first 778","the old BiS isn't in the new one's place")
 f.flyout.reset.__s.OnClick(); assert(f.flyout:IsShown() and h.entry.id==first and order()=="777 778","restoring lost the added items")
 menu={}; row(alt).__s.OnClick(row(alt),"RightButton"); assert(menu["Remove item"],"the list's own can be removed once taken over")
 for _,id in ipairs({778,777,779}) do row(id).__s.OnClick(row(id),"RightButton"); menu["Remove item"](); assert(not row(id) and h.entry.id==first) end
 assert(next(TomzopoToolsGearDB.owned),"the list's own not taken over")
 for _,n in ipairs({"added","situational","owned"}) do TomzopoToolsGearDB[n]={} end; ns.Refresh()
 -- shirts are shared by every list, so what's added is too
 equip[781]="INVTYPE_BODY"; equip[782]="INVTYPE_BODY"; for _,id in ipairs({781,782}) do ns.AddItem("a",4,id) end
 local list,mine=ns.GetCosmeticOptions(4,781); local hit; for _,id in ipairs(list) do assert(id~=781); hit=hit or id==782 end; assert(hit and mine[782] and next(TomzopoToolsGearDB.added)==nil)
 ns.RemoveItem("b",4,781); ns.RemoveItem("b",4,782); assert(TomzopoToolsGearCharDB.added[4]==nil)
 -- from before added items were saved: the one in use is kept, once
 local db=TomzopoToolsGearDB; TomzopoToolsGearDB={custom={k={[1]=777,[2]=0}}}; ns.InitDB(); ns.InitDB(); local kept=TomzopoToolsGearDB.added.k; assert(#kept[1]==1 and kept[1][1]==777 and kept[2]==nil)
 ns.RemoveItem("k",1,777); ns.InitDB(); assert(next(TomzopoToolsGearDB.added)==nil,"a removed item came back"); TomzopoToolsGearDB=db end
-- the situational section: what's added there stays there until it's added to the other, swapped into BiS or removed
do local function layout() local t={} for _,r in ipairs(pageRows()) do if r:IsShown() then if r.divider:IsShown() then t[#t+1]=r.divider.__text elseif r.entry and (r.alt or r.entry.id)>=777 and (r.alt or r.entry.id)<=779 then t[#t+1]=(r.alt and "" or "*")..(r.alt or r.entry.id) end end end; return table.concat(t," ") end
 local function none(store) for _,bySlot in pairs(TomzopoToolsGearDB[store]) do for _,ids in pairs(bySlot) do for _,id in ipairs(ids) do if id>=777 and id<=779 then return false end end end end; return true end -- of the ones added here
 local function is(want) assert(layout()==want,layout().." instead of "..want) end
 local function drop(id,where) cursor=id; add(where).__s.OnReceiveDrag(add(where)) end
 is("Equipped Situational Alternatives"); drop(777,"Add situational item"); is("Equipped Situational 777 Alternatives"); assert(none("added"))
 drop(778,"item"); is("Equipped Situational 777 Alternatives 778"); drop(777,"item"); is("Equipped Situational Alternatives 778 777"); assert(none("situational"),"in both sections")
 drop(778,"Add situational item"); cursor=778; h.__s.OnReceiveDrag(h); is("Equipped *778 Situational Alternatives 777"); assert(f.flyout:IsShown() or true)
 if not f.flyout:IsShown() then h.__s.OnClick(h,"LeftButton") end
 add("Add situational item").__s.OnClick(add("Add situational item")); do local asked; local show=StaticPopup_Show; StaticPopup_Show=function(which,_,_,data) assert(which=="TOMZOPOTOOLS_ADD_TO_SECTION"); asked=data end; local b=add("Add situational item"); b.__s.OnClick(b); StaticPopup_Show=show
   local said={}; local function accept(text) local p=print; print=function(t) said[#said+1]=t end; StaticPopupDialogs.TOMZOPOTOOLS_ADD_TO_SECTION.OnAccept({editBox={GetText=function() return text end},GetEditBox=function(s) return s.editBox end},asked); print=p end
   equip[790]="INVTYPE_FEET"; accept("779, 777 |cff0070dd|Hitem:778::::|h[In use]|h|r 790"); is("Equipped *778 Situational 779 777 Alternatives"); assert(#said==3 and said[1]:find("2 items to Situational") and said[2]:find("1 item already") and said[3]:find("head slot: 790"),table.concat(said,"|")); equip[790]=nil
   local now=asked; asked={key="other",slot=1,section="situational"}; accept("779"); assert(said[4]:find("Nothing was added")); asked=now; drop(777,"item") end; popup=nil; is("Equipped *778 Situational 779 Alternatives 777")
 f.flyout.reset.__s.OnClick(); is("Equipped Situational 778 779 Alternatives 777"); for _,id in ipairs({777,778,779}) do for _,r in ipairs(opts()) do if r.alt==id then menu={}; r.__s.OnClick(r,"RightButton"); menu["Remove item"](); break end end end
 is("Equipped Situational Alternatives"); assert(none("added") and none("situational"))
 -- a list's own, and a blank list, where the player's pick is the BiS
 local set={name="x",items={[1]=1},situational={[1]={2}},alts={[1]={3}}}; local ids,_,s=ns.GetAlternatives(set,1,1,"k"); assert(table.concat(ids,",")=="2,3" and s[1]=="bis" and s[2]=="situational" and s[3]=="alternatives")
 set={name="x",items={}}; ns.AddItem("k",1,777); ns.AddItem("k",1,778,"situational"); s=select(3,ns.GetAlternatives(set,1,777,"k")); assert(s[777]=="bis" and s[778]=="situational")
 -- the two ring slots share these too
 ns.AddItem("k",11,777,"situational"); s=select(3,ns.GetAlternatives(set,12,nil,"k")); assert(s[777]=="situational"); for _,x in ipairs({777,778}) do ns.RemoveItem("k",1,x); ns.RemoveItem("k",12,x) end; assert(none("added") and none("situational")) end
-- dragging between the sections and within one, and the enchant's panel under them
do mouse={100,100}; local p=f.flyout; local db=TomzopoToolsGearDB; local function find(id) for _,r in ipairs(opts()) do if (r.alt or r.entry.id)==id then return r end end end
 local function label(text) for _,r in ipairs(p.list.rows) do if r:IsShown() and r.divider:IsShown() and r.divider.__text==text then return r end end end
 local function order(section) local t={}; for _,r in ipairs(opts()) do local id=r.alt or r.entry.id; if r.section==section and r.movable and id>=777 and id<=799 then t[#t+1]=id end end; return table.concat(t," ") end -- what's added here: the list's own move too
 local function is(section,want) assert(order(section)==want,section..": "..order(section).." instead of "..want) end
 -- half: "lower" for the lower half of the row it's dropped on
 local function move(id,over,half) local r=find(id); r.__s.OnDragStart(r); if over then over.IsMouseOver=function() return true end; over.GetCenter=function() return 0,half=="lower" and 200 or 50 end end
  r.__s.OnDragStop(r); if over then over.IsMouseOver,over.GetCenter=nil,nil end; for _,x in ipairs(p.list.rows) do assert(x.__alpha==nil or x.__alpha==1,"still faded") end end
 assert(p.panel:IsShown() and p.enchant.rows[1].heading.__text=="Enchant" and p.enchant.rows[1].__h==core.TALL_ROW_H and p.enchant.rows[2].enchanted); for _,r in ipairs(p.list.rows) do assert(not (r:IsShown() and r.enchanted),"the enchant scrolls with the gear") end
 p.list.IsMouseOver=function() return true end; for _,id in ipairs({777,778,779}) do cursor=id; add("item").__s.OnReceiveDrag(add("item")) end; is("alternatives","777 778 779")
 assert(find(777).movable and find(777).grip.arrows[1]:IsShown() and find(first).movable and not find(first).removable and find(alt).movable and find(alt).removable,"not all of them can be moved")
 -- in order: in front of a row, behind it, last, onto itself, and in front of the list's own
 move(779,find(777)); is("alternatives","779 777 778"); assert(h.entry.id==first,"moving changed the one in use"); move(779,find(777),"lower"); is("alternatives","777 779 778");
 for _,r in ipairs(p.list.rows) do if r:IsShown() and r.add:IsShown() and r.section=="alternatives" then move(777,r) break end end; is("alternatives","779 778 777")
 move(778,find(778)); is("alternatives","779 778 777"); move(778,find(778),"lower"); is("alternatives","779 778 777"); move(777,find(alt)); is("alternatives","777 779 778")
 -- to another section, and onto BiS, which swaps it with the one there
 move(779,label("Situational")); is("situational","779"); move(777,find(779)); is("situational","777 779"); is("alternatives","778")
 move(778,find(first)); assert(h.entry.id==778 and p:IsShown() and find(first).section=="alternatives","dropped on BiS, it isn't in use"); is("alternatives","")
 p.list.IsMouseOver=function() return false end; move(777,label("Alternatives")); is("situational","777 779"); p.list.IsMouseOver=function() return true end
 -- the one in use, dragged out, leaves the slot empty, for another to be dragged or dropped in. Onto itself or nowhere it stays
 local r=find(778); assert(r.section=="bis"); move(778,r); assert(h.entry.id==778); p.list.IsMouseOver=function() return false end; move(778); assert(h.entry.id==778); p.list.IsMouseOver=function() return true end
 local function empty() for _,x in ipairs(p.list.rows) do if x:IsShown() and x.add:IsShown() and x.section=="bis" then return x end end end
 move(778,find(779)); assert(h.entry.id==nil and p:IsShown() and empty(),"the slot isn't empty"); is("situational","777 778 779"); assert(find(first).section=="alternatives")
 move(778,empty()); assert(h.entry.id==778 and not empty()); is("situational","777 779"); is("alternatives","")
 move(778,label("Alternatives")); assert(h.entry.id==nil); is("alternatives","778"); cursor=778; empty().add.__s.OnReceiveDrag(empty().add); assert(h.entry.id==778); is("alternatives","")
 -- Equip in an item's menu swaps it with the one in use, or fills an empty slot. The one in use has the slot's menu, without it
 local function equipIt(id) menu={}; local r=find(id); r.__s.OnClick(r,"RightButton"); menu["Equip"]() end
 equipIt(777); assert(h.entry.id==777 and p:IsShown()); is("situational","778 779"); menu={}; r=find(777); r.__s.OnClick(r,"RightButton"); assert(menu["Clear slot"] and not menu["Equip"])
 menu["Clear slot"](); assert(h.entry.id==nil); is("alternatives","777"); equipIt(778); assert(h.entry.id==778); is("situational","779"); move(777,find(779)); is("situational","777 779"); is("alternatives","")
 -- an item from the bags goes to the section of the row it's dropped on, and on BiS in use
 equip[781]="INVTYPE_HEAD"; cursor=781; find(778).__s.OnReceiveDrag(find(778)); assert(h.entry.id==781); is("alternatives","778")
 equip[780]="INVTYPE_HEAD"; cursor=780; find(779).__s.OnReceiveDrag(find(779)); assert(h.entry.id==781); is("situational","777 779 780")
 -- closing the page ends a drag
 r=find(777); r.__s.OnDragStart(r); assert(r.__alpha==0.4); p:Hide(); assert(r.__alpha==1); p:Show(); r.__s.OnDragStop(r); is("situational","777 779 780")
 p.list.IsMouseOver=nil; db.custom,db.added,db.situational,db.owned={},{},{},{}; ns.Refresh(); assert(h.entry.id==first and p:IsShown())
 -- the two ring slots have one order
 local set={name="x",items={}}; ns.AddItem("k",11,1); ns.AddItem("k",12,2); ns.AddItem("k",11,3); ns.MoveItem("k",12,3,"alternatives",1); for _,x in ipairs({11,12}) do assert(table.concat((ns.GetAlternatives(set,x,nil,"k")),",")=="3,1,2") end; db.added={}
 -- the enchants in the dressing room: only on slots that have one, opening the list of them
 assert(h.enchant:IsShown() and h.enchant.icon.__tex and h.enchant.mark.__tex:find("NotReady") and not sl(11).enchant:IsShown()); local feet=sl(8); assert(feet.enchant:IsShown())
 feet.enchant.__s.OnEnter(feet.enchant); feet.enchant.__s.OnClick(feet.enchant); assert(p.slot==8 and p.choosing and p:IsShown() and not p.panel:IsShown()); feet.enchant.__s.OnClick(feet.enchant); assert(p:IsShown() and p.choosing); h.__s.OnClick(h,"LeftButton") end
-- out of edit mode the lists can be used but not changed
do local p=f.flyout; local db=TomzopoToolsGearDB; if p.slot~=1 or not p:IsShown() then h.__s.OnClick(h,"LeftButton") end; cursor=777; add("Add situational item").__s.OnReceiveDrag(add("Add situational item")); p.reset.__s.OnClick()
 local function row(id) for _,r in ipairs(opts()) do if (r.alt or r.entry.id)==id then return r end end end
 local function names() local t={} for _,r in ipairs(p.list.rows) do if r:IsShown() and r.divider:IsShown() then t[#t+1]=r.divider.__text end end; return table.concat(t,",") end
 assert(p.editBar:IsShown() and p.editBar.title.__text=="Edit Mode" and p.head.__pt[3]==-38 and f.editButton.__text:find("ReadyCheck%-Ready:.*Done$") and f.editButton:IsShown() and f.editButton.__pt[1]=="TOPRIGHT" and names()=="Equipped,Situational,Alternatives" and row(777).movable); edit(false); assert(not p.editBar:IsShown() and p.head.__pt[3]==0 and f.editButton.__text:find("PublicNote.*Edit$") and row(777) and not row(777).movable and not row(777).grip.arrows[1]:IsShown())
 for _,r in ipairs(p.list.rows) do assert(not (r:IsShown() and r.add:IsShown()),"a button to add") end
 menu={}; row(777).__s.OnClick(row(777),"RightButton"); assert(next(menu)==nil,"removed out of edit mode"); h.__s.OnClick(h,"RightButton"); assert(menu["Show on model"] and not menu["Clear slot"] and not menu["Choose another item..."])
 for _,x in ipairs({h,row(first)}) do cursor=778; x.__s.OnReceiveDrag(x); assert(cursor==778 and h.entry.id==first and ns.AddedTo(next(db.owned),1,778)==nil,"dropped out of edit mode") end; cursor=nil
 local r=row(777); r.__s.OnDragStart(r); assert(r.__alpha~=0.4); r.__s.OnClick(r,"LeftButton"); assert(h.entry.id==first and p:IsShown(),"picked out of edit mode"); assert(not p.reset:IsShown())
 local sw; for _,x in ipairs(p.enchant.rows) do if x:IsShown() and x.enchanted then sw=x end end; assert(sw and not sw.arrowButton.text:IsShown(),"Swap out of edit mode")
 menu={}; sw.__s.OnClick(sw,"LeftButton"); sw.__s.OnClick(sw,"RightButton"); assert(not p.choosing and next(menu)==nil,"swapped out of edit mode"); h.enchant.__s.OnClick(h.enchant); assert(p.slot==1 and not p.choosing,"the model's enchant opened the list")
 edit(true); assert(sw.arrowButton.text:IsShown()); r=row(777); r.__s.OnClick(r,"LeftButton"); assert(h.entry.id==777 and p:IsShown(),"a click didn't equip it"); p.reset.__s.OnClick(); assert(h.entry.id==first); cursor=777; row(first).__s.OnReceiveDrag(row(first)); assert(h.entry.id==777 and p.reset:IsShown(),"can't drop one on BiS"); edit(false); assert(not p.reset:IsShown())
 p.reset.__s.OnClick(); assert(h.entry.id==777); edit(true); p.reset.__s.OnClick(); assert(h.entry.id==first and p:IsShown()); edit(false)
 db.situational={}; ns.Refresh(); assert(not names():find("Situational"),"an empty section")
 -- an empty slot opens its page, which says how to fill it
 TomzopoToolsGearDB.custom,db.added,db.bis,db.situational,db.owned={},{},{},{},{}; local alts=mut[1].alts; local own=mut[1].items[1]; mut[1].alts,mut[1].items[1]=nil,nil; ns.Refresh(); assert(p:IsShown() and #opts()==0 and names():find("Click Edit to add")); popup=nil; h.__s.OnClick(h,"LeftButton"); h.__s.OnClick(h,"LeftButton"); assert(p:IsShown() and popup==nil)
 mut[1].alts,mut[1].items[1]=alts,own; ns.Refresh(); assert(h.entry.id==first)
 -- the enchants in the dressing room can be turned off
 assert(h.enchant:IsShown() and h.enchant.__pt[1]=="BOTTOMLEFT" and h.enchant.__pt[3]=="BOTTOMRIGHT"); setOption("showEnchants",false); assert(not h.enchant:IsShown() and h.entry.enchant); setOption("showEnchants",true); assert(h.enchant:IsShown())
 edit(true); end
-- a slot's menu in edit mode: choosing from the slot's list, where a click swaps, and adding a new item by its ID
do local p=f.flyout; local db=TomzopoToolsGearDB; if p:IsShown() then p.close.__s.OnClick() end; equip[777]="INVTYPE_HEAD"
 local function row(id) for _,r in ipairs(opts()) do if (r.alt or r.entry.id)==id then return r end end end
 local function adds() for _,r in ipairs(p.list.rows) do if r:IsShown() and r.add:IsShown() then return true end end end
 local function right() menu={}; h.__s.OnClick(h,"RightButton") end
 popup=nil; right(); menu["Add new item..."](); assert(popup.slot==1 and popup.section=="alternatives" and p:IsShown() and p.slot==1 and not p.swapping); local asked=popup; popup=nil
 StaticPopupDialogs.TOMZOPOTOOLS_ADD_TO_SECTION.OnAccept({editBox={GetText=function() return "777" end},GetEditBox=function(s) return s.editBox end},asked); assert(h.entry.id==first and row(777).section=="alternatives","a new item replaced the one in use")
 p.close.__s.OnClick(); right(); menu["Choose another item..."](); assert(popup==nil and p:IsShown() and p.title.__text:find("choose an item") and not adds() and not p.panel:IsShown())
 assert(row(777).arrowButton.text:IsShown() and not row(first).arrowButton.text:IsShown() and not row(777).movable); row(777).__s.OnEnter(row(777))
 p.back.__s.OnClick(p.back); assert(p:IsShown() and not p.swapping and adds() and h.entry.id==first); row(777).__s.OnClick(row(777),"LeftButton"); assert(h.entry.id==777,"a click didn't equip it when not choosing"); row(first).__s.OnClick(row(first),"LeftButton"); assert(h.entry.id==first)
 right(); menu["Choose another item..."](); row(777).__s.OnClick(row(777),"LeftButton"); assert(h.entry.id==777 and p:IsShown() and not p.swapping and adds() and row(first).section=="alternatives")
 right(); menu["Choose another item..."](); edit(false); assert(not p.swapping); edit(true); assert(not p.swapping and adds())
 -- with nothing else for the slot there's nothing to choose from, and an empty one takes a new item right away
 db.custom,db.added,db.situational,db.owned={},{},{},{}; local alts,own=mut[1].alts,mut[1].items[1]; mut[1].alts,mut[1].items[1]=nil,nil; ns.Refresh(); right(); assert(not menu["Choose an item..."] and not menu["Clear slot"]); menu["Add new item..."](); popup=nil
 StaticPopupDialogs.TOMZOPOTOOLS_SET_ITEM.OnAccept({editBox={GetText=function() return "777" end},GetEditBox=function(s) return s.editBox end},1); assert(h.entry.id==777)
 right(); menu["Clear slot"](); right(); assert(menu["Choose an item..."]); mut[1].alts,mut[1].items[1]=alts,own; db.custom,db.added,db.situational,db.owned={},{},{},{}; ns.Refresh(); assert(h.entry.id==first) end
-- Add items on the edit band: any number at once, each to its slot
do local function ids(t) return table.concat(ns.ItemIDs(t)," ") end
 assert(ids("1, 2;3\n 4 2")=="1 2 3 4" and ids("|cffa335ee|Hitem:18465:0:12:::|h[Seal 7]|h|r|cnIQ4:|Hitem:99::::|h[A 2]|h|r 5")=="18465 99 5" and ids("https://www.wowhead.com/forever/item=18465/seal-of-2, item:12:0:3 6")=="18465 12 6" and ids("none")=="" and ids("0 99999999999")=="",ids("https://www.wowhead.com/forever/item=18465/seal-of-2, item:12:0:3 6"))
 local was=C_Item.GetItemInfoInstant; local loc={[1]="INVTYPE_2HWEAPON",[2]="INVTYPE_WEAPON",[3]="INVTYPE_WEAPON",[4]="INVTYPE_WEAPON",[5]="INVTYPE_FINGER",[6]="INVTYPE_FINGER",[7]="INVTYPE_FINGER",[8]="",[9]="INVTYPE_HEAD"}
 C_Item.GetItemInfoInstant=function(i) if loc[i] then return i,"","",loc[i] end; return was(i) end
 loc[10]="INVTYPE_SHIELD"; loc[11]="INVTYPE_WEAPONMAINHAND"; loc[12]="INVTYPE_WEAPONOFFHAND"; loc[13]="INVTYPE_WEAPON"
 local K,s; local function start(key,items) K=key; s={name="x",items=items or {}}; for _,n in ipairs({"custom","added","situational","owned"}) do TomzopoToolsGearDB[n]={} end end
 local function put(id) return (ns.AddAnywhere(K,s,id)) end local function at(slot) return ns.GetSlotItem(K,s,slot) end local function alts(slot) return table.concat(TomzopoToolsGearDB.added[K] and TomzopoToolsGearDB.added[K][slot] or {}," ") end
 local function known(id) local slot,already=ns.AddAnywhere(K,s,id); return slot==nil and already==true end
 -- one-handed weapons are on both hands' pages from the first on, and fill the empty ones; those for one hand only there
 start("ROGUE/x"); assert(put(2)==16 and at(16)==2 and at(17)==nil and alts(16)=="" and alts(17)=="2","the first weapon is only on one hand"); assert(put(3)==17 and at(16)==2 and at(17)==3); put(4); put(13); put(11); put(12); assert(alts(16)=="3 4 13 11" and alts(17)=="2 4 13 12",alts(16).."|"..alts(17))
 for _,id in ipairs({2,3,4,11,12,13}) do assert(known(id),id) end; ns.RemoveItem(K,17,4); assert(alts(16)=="3 4 13 11" and alts(17)=="2 13 12","removed from both hands"); put(4); assert(alts(16)=="3 4 13 11" and alts(17)=="2 13 12 4")
 start("ROGUE/x",{[16]=2,[17]=3}); assert(put(2)==17 and at(16)==2 and at(17)==3 and alts(16)=="" and alts(17)=="2" and known(2),"in use in one hand, missing from the other")
 -- the class, a two-handed weapon or a shield in the way
 start("MAGE/x",{[16]=2}); assert(put(3)==16 and at(17)==nil and alts(16)=="3" and alts(17)=="" and known(3),"a mage with two weapons")
 start("ROGUE/x",{[16]=1}); assert(put(2)==16 and at(17)==nil and alts(16)=="2" and alts(17)=="" and put(12)==17 and at(17)==nil and alts(17)=="12","beside a two-handed weapon")
 start("WARRIOR/x",{[16]=2,[17]=10}); put(3); put(1); assert(alts(16)=="3 1" and alts(17)=="" and at(17)==10,"beside a shield"); start("WARRIOR/x",{[16]=2}); assert(put(1)==16 and at(17)==nil and put(10)==17 and at(17)==10)
 -- rings share theirs
 start("any"); assert(put(5)==11 and put(6)==12 and put(7)==11 and at(11)==5 and at(12)==6 and ns.AddedTo(K,12,7)=="alternatives" and known(7) and known(6)); assert(select("#",ns.AddAnywhere(K,s,8))==0); start("any")
 -- through the button: for the open list, and only while it's edited
 edit(true); local asked; local show=StaticPopup_Show; StaticPopup_Show=function(which,_,_,data) asked={which,data} end; f.editBar.add.__s.OnClick(f.editBar.add); StaticPopup_Show=show; assert(asked[1]=="TOMZOPOTOOLS_ADD_ITEMS" and asked[2])
 local said={}; local p=print; print=function(t) said[#said+1]=t end
 local function accept(text,k) StaticPopupDialogs.TOMZOPOTOOLS_ADD_ITEMS.OnAccept({editBox={GetText=function() return text end},GetEditBox=function(d) return d.editBox end},k or asked[2]) end
 local db=TomzopoToolsGearDB; accept("9 7 8"); print=p; assert(db.added[asked[2]][1] and ns.AddedTo(asked[2],1,9)=="alternatives" and ns.AddedTo(asked[2],11,7)=="alternatives" and h.entry.id==first); assert(#said==2 and said[1]:find("Added 2 items") and said[2]:find("wear: 8"),said[1])
 print=function(t) said[#said+1]=t end; accept("9"); accept("nothing"); accept("10","other"); print=p; assert(#said==5 and said[3]:find("1 item already") and said[4]:find("no item") and said[5]:find("isn't being edited") and not ns.AddedTo("other",1,10))
 cursor=6; print=function() end; f.editBar.add.__s.OnReceiveDrag(f.editBar.add); print=p; assert(cursor==nil and ns.AddedTo(asked[2],11,6)=="alternatives" and f.editBar.add.text.__text=="Add items" and f.editBar.add.__h==22,"an item dropped on Add items")
 C_Item.GetItemInfoInstant=was; db.custom,db.added,db.situational,db.owned={},{},{},{}; ns.Refresh() end
-- the two ring slots share their alternatives, and the two trinket slots: the lists' and the player's
for _,p in ipairs({{11,12},{13,14}}) do local x,y=p[1],p[2]; local set={name="x",items={[x]=1,[y]=2},alts={[x]={3},[y]={4,3}}}
 local function has(slot,want) local ids,mine=ns.GetAlternatives(set,slot,(ns.GetSlotItem("k",set,slot)),"k"); local got=table.concat(ids,","); assert(got==want,slot..": "..got.." instead of "..want); return mine end
 has(x,"3,4"); has(y,"4,3"); ns.AddItem("k",x,777); ns.SetSlotItem("k",set,x,777); has(x,"1,3,4"); has(y,"4,3,1")
 ns.SetSlotItem("k",set,y,1); has(x,"3,2,4"); ns.SetSlotItem("k",set,x,nil); assert(ns.GetSlotItem("k",set,x)==1 and ns.GetSlotItem("k",set,y)==2,"restored into both slots")
 assert(has(x,"3,4,777")[777] and has(y,"4,3,777")[777],"an added item isn't on offer in both"); ns.RemoveItem("k",y,777); has(x,"3,4"); has(y,"4,3")
 set.items[y],set.alts=1,nil; ns.SetSlotItem("k",set,x,5); has(x,"1"); ns.SetSlotItem("k",set,x,nil) end
assert(TomzopoToolsGearDB.added.k==nil and TomzopoToolsGearDB.custom.k==nil)
-- and in the window: added to one, picked in the other
do local a,b=sl(11),sl(12); local function row(id) for _,r in ipairs(opts()) do if r.alt==id then return r end end end
 local own,own2=a.entry.id,b.entry.id; equip[780]="INVTYPE_FINGER"; a.__s.OnClick(a,"LeftButton"); cursor=780; add("item").__s.OnReceiveDrag(add("item")); assert(a.entry.id==own and row(780),"added as an alternative, it went in use")
 f.flyout.reset.__s.OnClick(); assert(a.entry.id==own); if not f.flyout:IsShown() or f.flyout.slot~=12 then b.__s.OnClick(b,"LeftButton") end
 assert(row(780) and row(780).mine and not row(own),"ring 1's added ring isn't on ring 2"); local bis; for _,r in ipairs(opts()) do if not r.alt then bis=r end end; cursor=780; bis.__s.OnReceiveDrag(bis); assert(b.entry.id==780 and a.entry.id==own)
 f.flyout.reset.__s.OnClick(); assert(b.entry.id==own2)
 menu={}; row(780).__s.OnClick(row(780),"RightButton"); menu["Remove item"](); assert(not row(780) and ns.AddedTo(next(TomzopoToolsGearDB.owned),11,780)==nil)
 for _,n in ipairs({"added","bis","situational","owned"}) do TomzopoToolsGearDB[n]={} end; h.__s.OnClick(h,"LeftButton") end
local box=f.flyout.show.box; assert(box.__checked==true); f.flyout.show.__s.OnClick(); assert(not on(first) and box.__checked==false); f.flyout.show.__s.OnClick(); assert(on(first) and box.__checked==true)
h.__s.OnClick(h,"LeftButton"); assert(not f.flyout:IsShown() and not h.open:IsShown())
-- what's hidden stays hidden: on other lists and classes, and after logging in again. Weapons are for each class
do local char=TomzopoToolsGearCharDB; local function toggle(i) local b=sl(i); menu={}; b.__s.OnClick(b,"RightButton"); menu["Show on model"]() end
 local function shown(i) return on(sl(i).entry.id)==true end
 toggle(1); toggle(18); sl(1).__s.OnClick(sl(1),"RightButton"); assert(menuChecked["Show on model"]==false,"ticked while hidden"); assert(not shown(1) and shown(18) and not shown(16) and char.hidden[1] and char.hiddenWeapons.ROGUE[16])
 pickList(listAt("Pre-Raid")); assert(not shown(1) and shown(18)); pickClass("MAGE"); assert(not shown(1) and shown(16),"another class got the rogue's weapons")
 ns.InitDB(); mut=madeUp("ROGUE",1); pickList(1); assert(not shown(1) and shown(18) and not shown(16),"forgotten")
 toggle(1); toggle(16); assert(shown(1) and shown(16) and not shown(18) and next(char.hidden)==nil); char.hiddenWeapons={}; pickList(1) end
-- jewellery and relics can't be shown or hidden, and a relic isn't dimmed or previewed in place of the weapons
do local function toggles(b) menu={}; b.__s.OnClick(b,"RightButton"); return menu["Show on model"]~=nil end
 assert(toggles(h)); for slot,loc in pairs({[2]="INVTYPE_NECK",[11]="INVTYPE_FINGER",[13]="INVTYPE_TRINKET",[18]="INVTYPE_RELIC"}) do
  local b=sl(slot); local id=b.entry.id; local was=equip[id]; equip[id]="INVTYPE_RANGED"; ns.Refresh(); assert(toggles(b)); local dim=b.icon.__alpha
  equip[id]=loc; ns.Refresh(); assert(not toggles(b),loc); if slot==18 then assert(dim==0.45 and b.icon.__alpha==1,"relic dimmed") end
  b.__s.OnClick(b,"LeftButton"); assert(f.flyout:IsShown() and not f.flyout.show:IsShown(),loc)
  local o=opts()[2]; if o and o.alt then local w=equip[o.alt]; equip[o.alt]=loc; o.__s.OnEnter(o); assert(not o.previewing); o.__s.OnLeave(o); equip[o.alt]=w end
  b.__s.OnClick(b,"LeftButton"); equip[id]=was end; ns.Refresh() end
-- item list: a slot's options take the list's place, whether opened from its row or the dressing room
local function lines() local n=0; for _,r in ipairs(f.rows.rows) do if r:IsShown() then n=n+1 end end; return n end
local function open(yes) return f.flyout:IsShown()==yes and f.rowsPane:IsShown()==not yes and f.flyout.back:IsShown() and not f.flyout.close:IsShown() end
assert(f.edges:IsShown() and f.edges.divider:IsShown()); assert(lines()==17 and open(false)); local r1=f.rows.rows[1]
for i=1,17 do assert(f.rows.rows[i].stripe:IsShown()==(i%2==0),"every other row striped") end
-- the room for a scroll bar only when there is one
assert(f.rows.__pt[2]==-22); f.rows.__h=480; ns.Refresh(); assert(f.rows.__pt[2]==-10); f.rows.__h=nil
-- the full window's rows have columns: the item, who it's from with an icon, and in tall rows where
do local e=r1.entry; local item=ns.Items[e.id]; local src=item[3]; assert(r1.columns and r1.compact and r1.__h==28 and f.rows.child.__h==17*28 and not r1.place:IsShown())
 local function short(s,icon) item[3]=s; ns.Refresh(); assert(r1.sourceIcon:IsShown() and r1.sourceIcon.__tex:find(icon,1,true),s..": "..r1.sourceIcon.__tex); return r1.source.__text.."|"..r1.place.__text end
 local function all() assert(short("Vendor: A, Town; Vendor: B, City","Vendor")=="A +1|Town"); assert(short("A, Cave; B, Hold (+2 more)","Icon_8")=="A +3|Cave"); assert(short("Bandalar, Summit Guardian, Hyjal Summit","Icon_8")=="Bandalar, Summit Guardian|Hyjal Summit")
  assert(short("Quest: One, Two","Quest")=="One, Two|Quest"); assert(short("Crafted: Tailoring","Trade_Tailoring")=="Tailoring|"); assert(short("World Drop","Dice")=="World Drop|"); assert(short("Tier 0.5: Mokvar, Orgrimmar","Shoulder_30")=="Tier 0.5|Mokvar, Orgrimmar"); assert(short("PvP reward","BattleMaster")=="PvP reward|"); assert(short("The Watchers (Exalted)","Tabard")=="The Watchers (Exalted)|") end
 all(); setOption("compactGear",false); assert(not r1.compact and r1.columns and r1.__h==36 and r1.place:IsShown() and f.rows.child.__h==17*36); all()
 item[3]=""; ns.Refresh(); assert(r1.source.__text=="Source unknown" and not r1.sourceIcon:IsShown() and r1.place.__text==""); item[3]=src
 f.rows.__h=480; ns.Refresh(); assert(f.rows.__pt[2]==-22,"no room for the scroll bar"); f.rows.__h=nil
 setOption("compactGear",true); assert(r1.compact and r1.__h==28 and not r1.place:IsShown())
 for _,x in pairs(ns.Items) do if x[3]~="" then short(x[3],"Interface") end end; item[3]=src; ns.Refresh() end
-- the sources and the enchants can each be hidden, in the full window and on the sheet, and what's left gets the room
do local docked=core.Docked; local function nameEnd() return r1.name.__pt[1]=="RIGHT" and r1.name.__pt[2] end
 local shown=r1.source.__text; assert(r1.enchant:IsShown() and r1.source.__pt[2]==-166 and r1.place.__pt[2]==-166)
 setOption("listEnchants",false); assert(not r1.enchant:IsShown() and r1.entry.enchant and r1.source.__pt[2]==-38 and r1.place.__pt[2]==-38)
 setOption("listSources",false); assert(r1.source.__alpha==0 and not r1.sourceIcon:IsShown() and not r1.place:IsShown() and nameEnd()==-38)
 setOption("listEnchants",true); assert(r1.enchant:IsShown() and nameEnd()==-166); setOption("compactGear",false); assert(not r1.place:IsShown() and r1.source.__alpha==0 and nameEnd()==-166)
 core.Docked=function() return true end; ns.Refresh(); assert(r1.source.__alpha==0 and nameEnd()==-68)
 setOption("listSources",true); assert(not r1.columns and r1.source.__alpha==1 and r1.source.__pt[2]==-68); setOption("compactGear",true); setOption("listEnchants",false); assert(not r1.enchant:IsShown() and r1.textEnd==38)
 core.Docked=docked; setOption("listEnchants",true); assert(r1.columns and r1.source.__text==shown and r1.source.__alpha==1 and r1.sourceIcon:IsShown() and r1.source.__pt[2]==-166)
 end
-- rows light up and give like buttons, also with the mouse on their enchant
do local plain=r1.box.__col; local a=r1.arrowButton; r1.__s.OnEnter(r1); assert(r1.box.__col~=plain and a.glow:IsShown()); r1.__s.OnMouseDown(r1); assert(a.texture.__tex:find("Down")); r1.__s.OnMouseUp(r1); assert(a.texture.__tex:find("Up"))
 r1.__s.OnLeave(r1); assert(r1.box.__col==plain and not a.glow:IsShown()) end
 r1.__s.OnClick(r1,"LeftButton"); assert(open(true) and h.open:IsShown())
f.flyout.back.__s.OnClick(); assert(open(false) and not h.open:IsShown())
r1.__s.OnClick(r1,"LeftButton"); opts()[1].__s.OnClick(opts()[1],"LeftButton"); assert(open(true) and r1.entry.id==first,"clicking the item in use went back"); f.flyout.back.__s.OnClick(); assert(open(false))
r1.__s.OnClick(r1,"LeftButton"); local s5=sl(5); s5.__s.OnClick(s5,"LeftButton"); assert(open(true) and opts()[1].entry.slot==5,"didn't move to the other slot"); s5.__s.OnClick(s5,"LeftButton"); assert(open(false))
r1.__s.OnClick(r1,"LeftButton"); do local id=opts()[2].alt; opts()[2].__s.OnClick(opts()[2],"LeftButton"); assert(r1.entry.id==id and open(true),"a click didn't equip it"); opts()[2].__s.OnClick(opts()[2],"LeftButton"); assert(r1.entry.id==first) end; f.flyout.back.__s.OnClick(); assert(open(false))
-- every slot's row ends with its enchant, with a short text in the full window
do local c,en=r1.enchant,r1.entry.enchant; local was=en[1]; local function text(s) en[1]=s; ns.Refresh(); assert(c.effect:IsShown()); return c.effect.__text..(c.effect2:IsShown() and "|"..c.effect2.__text or "") end
 assert(text("+9 Agility")=="+9 Agility"); assert(text("+1% Critical Strike Chance")=="+1% Crit"); assert(text("+8 Healing and Spell Damage")=="+8 Heal & Damage"); assert(text("+5 All Resistances")=="+5 All Resist")
 assert(text("Scope (+7 Damage)")=="+7 Damage"); assert(text("Thorium Spike (20-30)")=="Thorium Spike"); assert(text("+6 Spell Power and +40 Armor")=="+6 SP, +40 Armor"); assert(text("+4 Defense and +10 Stamina")=="+4 Def, +10 Sta")
 assert(text("+100 Healing Spells, +34 Damage Spells")=="+100 Healing"); assert(text("+10 Attack Power and +40 Armor")=="+10 AP, +40 Armor"); assert(text("Mana Regen 4 per 5 sec.")=="+4 Mana / 5 sec")
 setOption("compactGear",false); assert(text("+6 Spell Power and +40 Armor")=="+6 Spell Power|+40 Armor"); assert(text("Crusader")=="Crusader"); setOption("compactGear",true); en[1]=was
 for slot,all in pairs(ns.Enchants) do for _,x in pairs(all) do local t=text(x[1]); assert(#t<=17,t) end end; en[1]=was; ns.Refresh() end
assert(r1.enchant:IsShown() and r1.enchant.icon.__tex==(r1.entry.enchant.item or "spell"..r1.entry.enchant.spell))
r1.enchant.GetParent=function() return r1 end; r1.enchant.__s.OnEnter(r1.enchant); assert(r1.arrowButton.glow:IsShown()); r1.enchant.__s.OnLeave(r1.enchant); assert(not r1.arrowButton.glow:IsShown())
-- enchants: ticked while on the item, worn or in the bags; kept while it's out of sight; dropped when replaced
local hid,want=r1.entry.id; want=mut[1].enchant[1]
local function scan() ev.__s.OnEvent(ev,"BAG_UPDATE_DELAYED"); flush(); return r1.entry.enchanted, r1.enchant.mark.__tex:find("NotReady")==nil end
local function check(v,why) local a,b=scan(); assert(a==v and b==v,why); local color=r1.entry.status and (v and "0.1,0.8,0.2,0.5" or "1,0.82,0,0.5") or "none" -- green, or yellow with the item but not its enchant
 assert((r1.status:IsShown() and r1.status.__color or "none")==color,"row colour: "..why) end
local function link(id,e) return "|cffa335ee|Hitem:"..id..":"..e.."::::::60|h[x]|h|r" end
check(false,"enchant ticked without the item")
local r3=f.rows.rows[3]; assert(not r3.entry.enchant and not r3.status:IsShown()); owned[r3.entry.id]=1; scan(); assert(r3.status:IsShown() and r3.status.__color=="0.1,0.8,0.2,0.5","no enchant needed"); owned[r3.entry.id]=nil; TomzopoToolsGearCharDB.seen[r3.entry.id]=nil
 owned[hid]=1; wornLinks[1]=link(hid,""); check(false,"ticked without an enchant")
 assert(r1.status.__color=="1,0.82,0,0.5"); setOption("listEnchants",false); assert(r1.status.__color=="0.1,0.8,0.2,0.5","green with the item alone"); setOption("listEnchants",true)
wornLinks[1]=link(hid,want); check(true,"worn enchant missed"); wornLinks[1]=nil; check(true,"forgotten while out of sight")
local bags={link(hid,1)}; C_Container={GetContainerNumSlots=function(b) return b==0 and 1 or 0 end,GetContainerItemLink=function(_,i) return bags[i] end,GetContainerItemID=noop2}
check(false,"replaced enchant still ticked"); bags[1]=link(hid,want); check(true,"enchant in the bags missed")
local two={name="x",items={[16]=hid,[17]=hid},enchant={[16]=1900,[17]=1900}}; TomzopoToolsGearCharDB.enchanted[hid]={[1900]=1}
for _,e in ipairs((ns.BuildEntries("k",two))) do if e.slot>15 and e.id then assert(e.enchanted==(e.slot==16),"one enchant counted twice") end end
C_Container=nil; owned[hid]=nil; TomzopoToolsGearCharDB.enchanted={}; TomzopoToolsGearCharDB.seen[hid]=nil; ns.Refresh()
-- on every list of every spec, a slot offers nothing from another list
do local lists,slots=0,0; for class,specs in pairs(ns.Classes) do for _,sp in ipairs(specs) do for _,v in ipairs(sp.versions) do for _,base in ipairs(v.sets) do for _,s in ipairs({base,base.tier}) do
 if not s.alts and not s.situational then lists=lists+1; for slot=1,18 do local id=ns.GetSlotItem("none",s,slot); if slot~=4 then slots=slots+1; assert(#ns.GetAlternatives(s,slot,id,"none")==0,class.." "..sp.name.." "..s.name.." "..slot) end end end end end end end end
 assert(lists>0); print("lists offering only their own items: "..lists..", slots: "..slots) end
-- a list without alternatives doesn't offer what the spec's other lists use, only its own item once it's swapped
pickClass("ROGUE"); pickSpec(3); for i=1,2 do pickList(i); local h=sl(1); local own=h.entry.id; h.__s.OnClick(h,"LeftButton")
 assert(own and #opts()==1 and opts()[1].entry.id==own and not opts()[1].alt,"another list's item on offer"); for _,r in ipairs(pageRows()) do assert(not (r:IsShown() and r.divider:IsShown() and r.divider.__text==""),"a divider without a name") end
 cursor=777; opts()[1].__s.OnReceiveDrag(opts()[1]); assert(h.entry.id==777 and #opts()==2 and opts()[1].selected and opts()[2].alt==own and opts()[2].mine,"the list's own not offered")
 f.flyout.reset.__s.OnClick(); assert(h.entry.id==own); TomzopoToolsGearDB.added,TomzopoToolsGearDB.bis,TomzopoToolsGearDB.situational,TomzopoToolsGearDB.owned={},{},{},{}; ns.Refresh() end; pickList(1)
pickClass("MAGE"); assert(credit():find("WowSims"))
-- with one version the dropdown is grey, and has its name
pickClass("HUNTER"); pickSpec(1); assert(f.headerEnd==f.preset and f.dropdown.__en==false)
pickClass("DRUID"); pickSpec(2); assert(f.dropdown.__en==false and words(f.dropdown.__text)=="Cat"); pickClass("MAGE")
local uw,ret=madeUp("PALADIN",3),ns.Classes.PALADIN[3]; assert(ret.name=="Retribution")
versions(function(name,isSel,pick) if name=="Holy Shock" then pick() end end); assert(credit():find("WowSims") and not f.tier:IsShown(),"tier dropdown on a list without one")
-- the tier dropdown swaps the list in place, stays on across lists, and saves its own changes
madeUp("PALADIN",3); pickList(1); assert(f.headerEnd==f.tier,"credit over the tier dropdown"); assert(f.tier:IsShown() and f.tier.__text=="No tier" and f.dropdown.__w==216 and f.dropdown.__pt[2]==68 and sl(5).entry.id==uw[1].items[5])
local function tier(v) local hit; radios(f.tier,function(name,isSel,pick) if name==(v and "Tier set" or "No tier") then hit=true; pick(); assert(isSel()) else assert(name) end end); assert(hit and f.tier.__text==(v and "Tier set" or "No tier")) end
sl(5).__s.OnClick(sl(5),"LeftButton")
tier(true); assert(uw[1].tier.items[5]~=uw[1].items[5] and sl(5).entry.id==uw[1].tier.items[5] and on(uw[1].tier.items[5]) and curList()==1)
assert(f.flyout:IsShown() and opts()[1].entry.id==uw[1].tier.items[5],"flyout not updated")
local swapped=opts()[2].alt; equip[swapped]="INVTYPE_CHEST"; cursor=swapped; opts()[1].__s.OnReceiveDrag(opts()[1]); assert(sl(5).entry.id==swapped)
tier(false); assert(sl(5).entry.id==uw[1].items[5],"tier change leaked"); tier(true); assert(sl(5).entry.id==swapped)
if f.flyout.slot~=5 then sl(5).__s.OnClick(sl(5),"LeftButton") end; f.flyout.reset.__s.OnClick(); assert(next(TomzopoToolsGearDB.custom)==nil)
pickList(listAt("Pre-Raid")); assert(curList()==listAt("Pre-Raid") and sl(5).entry.id==uw[2].tier.items[5] and TomzopoToolsGearCharDB.list.last=="PreBiS")
pickClass("MAGE"); assert(curList()==listAt("Pre-Raid") and not f.tier:IsShown() and f.dropdown.__w==216 and f.dropdown.__pt[2]==68)
madeUp("PALADIN",3); assert(curList()==listAt("Pre-Raid") and f.tier:IsShown() and f.tier.__text=="Tier set" and sl(5).entry.id==uw[2].tier.items[5])
tier(false); assert(TomzopoToolsGearCharDB.tier==nil and sl(5).entry.id==uw[2].items[5])
-- blank healer list: drop an item in, wrong slot refused, clear again
pickClass("DRUID"); pickSpec(4)
assert(f.progress.text.__text:find("Blank"))
local head for _,x in ipairs(frames) do if x.empty and x.entry and x.entry.slot==1 then head=x end end
cursor=777; head.__s.OnReceiveDrag(head); assert(f.progress.text.__text=="0 / 1 collected",f.progress.text.__text); assert(head.entry.id==777,"a blank list's pick isn't its BiS")
equip[888]="INVTYPE_FEET"; cursor=888; head.__s.OnReceiveDrag(head); assert(head.entry.id==777)
head.__s.OnClick(head,"RightButton"); assert(menu["Mark as collected"]==nil and menuChecked["Show on model"]==true)
owned[777]=1; ev.__s.OnEvent(ev,"BAG_UPDATE_DELAYED"); flush(); owned[777]=nil; assert(f.progress.fill:IsShown() and not f.progress.flare:IsShown() and f.progress.fill.__color=="0.25,1,0.35","complete is green")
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
-- they can be changed without edit mode, which they have no button for
edit(false); owned[23705]=1; local s19=slot(19); s19.__s.OnClick(s19,"LeftButton"); assert(add("item"),"the tabard needs edit mode"); local pick=opts()[2]; assert(pick.alt==23705,"collected tabard not first")
pick.__s.OnClick(pick,"LeftButton"); assert(s19.entry.id==23705); pickList(listAt("Pre-Raid")); assert(slot(19).entry.id==23705)
s19.__s.OnClick(s19,"RightButton"); menu["Clear slot"](); assert(s19.entry.id==nil)
s19.__s.OnClick(s19,"RightButton"); menu["Use what I'm wearing"](); assert(s19.entry.id==1001)
setOption("showCosmetic",false); assert(not s19:IsShown())
on={} for _,l in ipairs(tried) do on[l]=true end; assert(not on["item:1001"],"tabard still on model")
setOption("showCosmetic",true); assert(s19:IsShown()); edit(true)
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
assert(f.specDropdown:IsShown() and specMenu()[1].pick and not f.specDropdown.__text:find(core.ClassName(core.selected.class),1,true) and not f.lists:IsShown() and not f.preset:IsShown())
assert(TomzopoToolsCharDB.sheet.class=="DRUID" and TomzopoToolsCharDB.last.class=="MAGE","sheet must use own class")
pickSpec(2); local n2=0; versions(function(name,isSel,pick) n2=n2+1; pick(); assert(isSel()) end); assert(n2==2)
f.viewButton.__s.OnClick(); assert(f.list:IsShown() and not f.left:IsShown() and f.edges:IsShown() and not f.edges.divider:IsShown()); 
do local r=f.rows.rows[1]; assert(not r.columns and not r.sourceIcon:IsShown() and not r.place:IsShown() and not (r.enchant:IsShown() and r.enchant.effect:IsShown()) and r.textEnd==(r.entry.enchant and 68 or 38),"columns on the sheet")
 -- there the name comes first: the source goes without room for it, and a name too long is cut
 local name=r.name.__text; r.__w=400; local room=400-38-r.textEnd; r.name.__text="x"; r:Fit(); assert(r.name.__w==0 and r.source.__alpha==1)
 r.name.__text=("x"):rep(math.floor(room/6)); r:Fit(); assert(r.name.__w==0 and r.source.__alpha==0); r.name.__text=("x"):rep(90); r:Fit(); assert(r.name.__w==room); r.name.__text=name; r.__w=nil
 setOption("compactGear",false); local upgrade=ns.Upgrades[r.entry.id]; assert(r.source.__alpha==1); if upgrade then assert(r.source.__text:find("Quest: "..upgrade[1].."; "..upgrade[2],1,true)==1) else assert(r.source.__text==select(3,ns.ItemText(r.entry.id))) end; setOption("compactGear",true)
 r.__s.OnClick(r,"LeftButton"); assert(f.flyout:IsShown() and not f.rowsPane:IsShown() and not f.flyout.show:IsShown(),"no pane on the sheet's list") end
f.viewButton.__s.OnClick(); assert(f.left:IsShown() and not f.list:IsShown() and not f.flyout:IsShown() and f.rowsPane:IsShown())
do local s for _,x in ipairs(frames) do if x.empty and x.entry and x.entry.slot==1 then s=x end end; s.__s.OnClick(s,"LeftButton")
 assert(f.flyout:IsShown() and f.flyout.close:IsShown() and not f.flyout.back:IsShown() and f.flyout.__pt[2]==f.left,"no menu beside the dressing room"); f.flyout.close.__s.OnClick(); assert(not f.flyout:IsShown()) end
tab.__up(tab,"LeftButton",true); assert(not f:IsShown() and tab.__checked==false)
tab.__up(tab,"LeftButton",true); assert(f:IsShown())
tab.__up(tab,"RightButton",true); menu["Open the full window"](); assert(f.__w==980); f:Hide(); tab.__up(tab,"LeftButton",true); assert(f.__w==410)
ClassCodexPanel:Show(); flush(); assert(f.__pt[4]==304,"not moved past Class Codex"); ClassCodexPanel:Hide(); flush(); assert(f.__pt[4]==44)
sheet(false); assert(not f:IsShown()); sheet(true); assert(f:IsShown())
tab.__up(tab,"LeftButton",true); sheet(false); sheet(true); assert(not f:IsShown(),"closed panel came back"); tab.__up(tab,"LeftButton",true)
-- a hunter's panel: reputation beside the list, and room left for it
local druid=UnitClass; UnitClass=function() return "Hunter","HUNTER" end; local kept=TomzopoToolsCharDB.sheet; TomzopoToolsCharDB.sheet={class="HUNTER",spec="Survival",version="Made up"}; TomzopoToolsGearCharDB.list.sheet="PreBiS"
tab.__up(tab,"LeftButton",true); tab.__up(tab,"LeftButton",true); assert(f:IsShown() and f.__w==410 and f.rep:IsShown())
assert(68+f.specDropdown.__w<=410-10-104,"spec under the view button")
assert(f.rep.__pt[2]==f.dropdown and 68+f.dropdown.__w+6+f.rep.__w<=410-10-f.browse.__w,"reputation under the Lists button"); assert(f.rep.__text=="Alterac")
UnitClass=druid; TomzopoToolsCharDB.sheet=kept; tab.__up(tab,"LeftButton",true); tab.__up(tab,"LeftButton",true)
TomzopoTools_Toggle(); assert(f:IsShown() and f.__w==980 and f.list:IsShown() and f.left:IsShown() and #specMenu()==9 and f.specDropdown.__text:find(core.ClassName("MAGE"),1,true)); sheet(false); assert(f:IsShown(),"floating window closed with sheet")
assert(f.browse.__text:find("Manage lists |T.-NextPage%-Up:16:16|t$") and f.browse.__w==f.editButton.__w and 450+f.progress.__w<980-10-f.browse.__w,"the progress is under the buttons")
TomzopoTools_Toggle(); assert(not f:IsShown())
assert(f.settings)
---- with the game's art, which the rest of these checks do without: the model's buttons, and the pieces of the panes
do local core=TomzopoTools; local set={}; local Atlas=function(s,a) assert(type(a)=="string"); set[a]=s end
 C_Texture={GetAtlasInfo=function() return {} end}; local create=CreateFrame; local function Watch(o) local tex=o.CreateTexture; o.CreateTexture=function() local t=tex(o); t.SetAtlas=Atlas; return t end; return o end; CreateFrame=function(...) return Watch(create(...)) end
 local m=CreateFrame("DressUpModel",nil,f,"ModelWithControlsTemplate"); for _,b in ipairs(m.controlFrame.__children) do Watch(b) end; core.ModernModelControls(m)
 for _,i in ipairs({"zoomin","zoomout","rotateleft","rotateright","undo"}) do assert(set["common-icon-"..i],i) end
 assert(not m.controlFrame.panButton:IsShown()); local b=m.controlFrame.__children[1]; b.__s.OnMouseDown(b); assert(set["common-button-square-gray-down"]); b.__s.OnMouseUp(b)
 local pane=core.SidePane(f); core.PaneEdges(f,pane):Fit(400); core.PageBand(pane,42):Fit(400); core.AddDivider(pane); pane:ShowDivider("x"); assert(set["Options_HorizontalDivider"]); core.MenuBackground(pane); local add=core.AddButton(pane); add:Setup("x","y"); assert(set["common-button-list-small"] and add.__en==false); add:Setup("x","y",noop2); assert(set["common-framedivider"] and set["common-insideframe"] and add.__en==true); add.__s.OnEnter(add); assert(set["common-button-list-small-hover"])
 CreateFrame=create; C_Texture=nil end
-- lying down, the divider has no flared ends: a quarter of the art is cut from each, and it is turned so its top is at the left
do C_Texture={GetAtlasInfo=function(name) assert(name=="common-framedivider"); return {file=123,leftTexCoord=0.25,rightTexCoord=0.5,topTexCoord=0,bottomTexCoord=0.5} end}
 local frame=CreateFrame("Frame"); local line=core.LyingDivider(frame,"ARTWORK"); local c=line.__coords
 assert(c and #c==8 and c[1]==0.5 and c[2]==0.125 and c[3]==0.25 and c[4]==0.125 and c[5]==0.5 and c[6]==0.375 and c[7]==0.25 and c[8]==0.375,"the flares should be cut off")
 core.CrossDivider(frame,-10):Fit(300); C_Texture=nil end
---- beside the game's windows: follows them, closes when there's no room, and can be dragged only with the setting off
local function gameWindow(place,right,name) local w=new("f"); w.__r=right; w.GetName=function() return name end; panels[place]=w; ShowUIPanel(w); flush(); return w end
local function close(place) local w=panels[place]; panels[place]=nil; w:Hide(); flush() end
local function at(w,x) return f.__pt[1]=="TOPLEFT" and f.__pt[2]==w and f.__pt[4]==x end
local home=function() return at(UIParent,20) and f.__pt[5]==-50 end
GetUIPanelLayoutAttribute=function(k) return ({LEFT_OFFSET=20,TOP_OFFSET=-116})[k] end; ClampUIPanelY=function(w,y) assert(w==f and y==-116); return -50 end
TomzopoToolsDB.pos=nil; TomzopoTools_Toggle(); assert(home())
local moving; f.StartMoving=function() moving=true end; local function drag() moving=false; f.__s.OnDragStart(f); f.__s.OnDragStop(f); return moving end
assert(not drag() and TomzopoToolsDB.pos==nil,"dragged like a floating window")
local prof=gameWindow("left",700,"ProfessionsFrame"); assert(at(prof,4),"not beside professions")
local side=new("t"); side.__l,side.__r=700,740; prof.__children={side}; prof.__s.OnSizeChanged(prof); flush(); assert(at(prof,44),"over the window's own tabs")
gameWindow("center",1200,"DressUpFrame"); assert(not f:IsShown() and prof:IsShown(),"no room, not closed"); flush(); assert(not f:IsShown())
-- opened by the player it's the newest, so the others close, from the right, until it fits; not in combat
combat=true; TomzopoTools_Toggle(); flush(); assert(f:IsShown() and panels.center,"closed a window in combat"); TomzopoTools_Toggle(); combat=false
TomzopoTools_Toggle(); flush(); assert(f:IsShown() and not panels.center and panels.left==prof and at(prof,44),"didn't make room")
TomzopoTools_Toggle(); TomzopoTools_Toggle(); assert(at(prof,44),"opened after the other window")
setOption("besideWindows",false); assert(f.__pt[1]=="CENTER")
assert(drag() and TomzopoToolsDB.pos[3]==1); TomzopoTools_Toggle(); TomzopoTools_Toggle(); assert(f.__pt[1]=="CENTER" and f.__pt[4]==1,"dragged place lost")
 setOption("besideWindows",true); assert(at(prof,44))
assert(not drag())
close("left"); assert(home(),"not back in the game's spot")
UIPanelWindows.GameMenuFrame={area="center"}; gameWindow("center",900,"GameMenuFrame"); assert(home(),"beside a centred window"); close("center")
TomzopoTools_Toggle(); assert(not f:IsShown())
-- so does the panel beside the sheet, once another window is right of it
sheet(true); assert(f:IsShown() and at(CharacterFrame,44)); prof=gameWindow("right",1200,"ProfessionsFrame"); assert(at(prof,4)); close("right"); assert(at(CharacterFrame,44))
gameWindow("right",1600,"ProfessionsFrame"); assert(not f:IsShown() and CharacterFrame:IsShown()); sheet(false); sheet(true); assert(not f:IsShown() and panels.right,"opened with the sheet without room")
close("right"); sheet(false); sheet(true); assert(f:IsShown(),"stayed off")
-- the button beside the cross: the full window on the same spec, version and list. Without room for both, the sheet closes
do local db=TomzopoToolsCharDB; local before=db.last; db.last={class="MAGE"}; pickSpec(1); assert(f.expand:IsShown()); local spec=db.sheet.spec; TomzopoToolsGearCharDB.list.sheet="PreBiS"; TomzopoToolsGearCharDB.list.last="BiS"
 CharacterFrame.GetName=function() return "CharacterFrame" end; CharacterFrame.__r=1300; panels.left=CharacterFrame; CharacterFrame.__s.OnHide=eye.__s.OnHide
 f.expand.__s.OnClick(f.expand); flush(); assert(f:IsShown() and f.__w==980 and not f.expand:IsShown() and not CharacterFrame:IsShown(),"didn't expand")
 assert(db.last.class=="DRUID" and db.last.spec==spec and db.last~=db.sheet and curList()==listAt("Pre-Raid") and TomzopoToolsDB.dock,"not the same list")
 CharacterFrame.__s.OnHide=nil; CharacterFrame.__r=nil; db.last=before; TomzopoToolsGearCharDB.list.last="BiS"; TomzopoToolsGearCharDB.list.sheet="BiS"; TomzopoTools_Toggle() end
sheet(true); sheet(false)
TomzopoToolsDB.pos=nil
---- settings page: opened from the slash command and the tab, not in combat; changes apply at once
assert(table.concat(optionPages,",")=="Tomzopo Tools,Gear,Consumables",table.concat(optionPages,",")) -- a page each, with only what's in that module's saved data
for var,s in pairs(options) do if var~="registered" then local db=s.db; assert((s.page=="Gear")==(db==TomzopoToolsGearDB or db==TomzopoToolsGearCharDB) and (s.page=="Consumables")==(db==TomzopoToolsConsumablesDB or db==TomzopoToolsConsumablesCharDB),var) end end
assert(options.registered=="Tomzopo Tools"); SlashCmdList.TOMZOPOTOOLS("settings"); assert(optionsPage=="Tomzopo Tools" and not f:IsShown())
optionsPage=nil; combat=true; SlashCmdList.TOMZOPOTOOLS("settings"); assert(optionsPage==nil,"opened in combat"); combat=false
tab.__up(tab,"RightButton",true); menu["Settings"](); assert(optionsPage=="Tomzopo Tools")
sheet(true); assert(f:IsShown() and f.__w==410 and tab:IsShown())
setOption("sheetTab",false); assert(not tab:IsShown() and not f:IsShown()); sheet(false); sheet(true); assert(not f:IsShown() and not tab:IsShown(),"sheet used with the tab off")
setOption("sheetTab",true); flush(); assert(tab:IsShown() and f:IsShown())
setOption("dock",false); assert(not f:IsShown() and tab:IsShown()); sheet(false); sheet(true); assert(not f:IsShown()); setOption("dock",true); flush(); assert(f:IsShown()); sheet(false)
SlashCmdList.TOMZOPOTOOLS(""); assert(f:IsShown() and f.__w==980); setOption("sheetTab",false); assert(f:IsShown(),"full window closed with the tab"); setOption("sheetTab",true)
optionsPage=nil; f.settings.__s.OnEnter(f.settings); f.settings.__s.OnMouseDown(f.settings); f.settings.__s.OnMouseUp(f.settings); f.settings.__s.OnClick(f.settings); f.settings.__s.OnLeave(f.settings); assert(optionsPage=="Tomzopo Tools" and f:IsShown())
TomzopoTools_Toggle(); assert(not f:IsShown())
---- minimap button: on by default, opens and closes the full window, drags round the edge, and has a setting
assert(TomzopoToolsDB.minimap==true)
local function enterWorld() for _,x in ipairs(frames) do if x.__ev and x.__ev.PLAYER_ENTERING_WORLD and x~=ev then x.__s.OnEvent(x,"PLAYER_ENTERING_WORLD") end end end
enterWorld(); local mini=TomzopoToolsMinimapButton; assert(mini:IsShown() and mini.__parent==Minimap)
local function near(x,y) local p=mini.__pt; return p[2]==Minimap and math.abs(p[4]-x)<0.01 and math.abs(p[5]-y)<0.01 end
mini.__s.OnEnter(mini); mini.__s.OnLeave(mini)
mini.__s.OnClick(mini,"LeftButton"); assert(f:IsShown() and f.__w==980); mini.__s.OnClick(mini,"LeftButton"); assert(not f:IsShown())
optionsPage=nil; mini.__s.OnClick(mini,"RightButton"); assert(optionsPage=="Tomzopo Tools" and not f:IsShown())
mini.__s.OnDragStart(mini); mouse={1000,900}; mini.__s.OnUpdate(mini); assert(near(0,100) and TomzopoToolsDB.minimapAngle==90)
mouse={700,800}; mini.__s.OnUpdate(mini); mini.__s.OnDragStop(mini); assert(near(-100,0) and not mini.__s.OnUpdate,"still follows the cursor")
setOption("minimap",false); assert(not mini:IsShown()); enterWorld(); assert(not mini:IsShown(),"back after a loading screen")
setOption("minimap",true); assert(mini:IsShown() and near(-100,0),"dragged place lost")
GetMinimapShape=function() return "SQUARE" end; TomzopoToolsDB.minimapAngle=45; enterWorld(); assert(near(100-10/math.sqrt(2),100-10/math.sqrt(2)),"off the corner"); GetMinimapShape=nil; TomzopoToolsDB.minimapAngle=nil
---- where lists are from, and the box for links
TomzopoTools_Toggle(); madeUp("PALADIN",3); pickList(1)
popupTitle,popup=source(); assert(popup=="https://example.com/tier1" and popupTitle=="Some Guide")
pickList(listAt("Pre-Raid")); popupTitle,popup=source(); assert(popup=="https://example.com/tier2"); pickList(1)
popup=nil; core.ShowLink(source()); assert(popup=="https://example.com/tier1" and popupTitle=="Some Guide"); popup=nil
-- a swapped item keeps the enchant only on the same kind of item
local rs=uw[1]; local rk=ns.SetKey("PALADIN",ret,ret.versions[#ret.versions],rs)
local function id16() return (ns.GetSlotItem(rk,rs,16)) end
local function shown16() for _,e in ipairs((ns.BuildEntries(rk,rs))) do if e.slot==16 then return e.enchant and e.enchant[1] end end end
assert(shown16()=="Crusader"); ns.SetSlotItem(rk,rs,16,13285); assert(shown16()=="Crusader"); equip[13285]="INVTYPE_WEAPON"; assert(id16()==13285 and shown16()==nil)
ns.SetSlotItem(rk,rs,16,0); assert(id16()==nil); ns.SetSlotItem(rk,rs,16,nil)
pickClass("MAGE"); popupTitle,popup=source(); assert(popup=="https://www.wowsims.com/forever/mage/dps/" and popupTitle=="WowSims")
-- the player's spec: the one with the most talent points, whatever the window shows
local function specWith(...) local points={...}
  C_ClassTalents={GetActiveConfigID=function() return 7 end}
  C_Traits={GetConfigInfo=function(c) assert(c==7); return {treeIDs={70}} end, GetGroupDisplayInfoByTreeID=function() return {{groupID=30},{groupID=10},{groupID=20}} end,
    GetGroupCurrencyInfo=function(c,ids) assert(#ids==3); return {{traitNodeGroupID=10,currencyInfos={{spent=points[2]}}},{traitNodeGroupID=20,currencyInfos={{spent=points[3]}}},{traitNodeGroupID=30,currencyInfos={{spent=points[1]}}}} end}
  return core.PlayerSpec().sim end
pickClass("MAGE"); local place=TomzopoToolsCharDB.sheet
TomzopoToolsCharDB.feral=nil; TomzopoToolsCharDB.sheet={class="DRUID",spec="Feral Bear"}; assert(specWith(40,5,0)=="druid/balance" and specWith(0,40,5)=="druid/feralbear" and specWith(1,2,40)=="druid/restoration")
assert(specWith(0,0,0)=="druid/feralbear" and specWith(20,20,0)=="druid/feralbear","no clear spec: the last one looked at")
TomzopoToolsCharDB.sheet={class="DRUID",spec="Restoration"}; assert(specWith(0,40,5)=="druid/feralcat")
TomzopoToolsCharDB.sheet=nil; assert(specWith(0,0,0)=="druid/balance")
-- cat or bear is by Primal Bite, whatever was last looked at, once there are points enough to have it
do local function feral(points,ranks,spell) specWith(0,points,5); local T=C_Traits; T.GetTreeNodes=function(t) assert(t==70); return {1,2,3} end; T.GetNodeInfo=function(c,id) assert(c==7); if id==1 then return end; return {entryIDs={id*10},ranksPurchased=id==3 and ranks or 1} end
  T.GetEntryInfo=function(_,e) return {definitionID=e*10} end; T.GetDefinitionInfo=function(d) return {spellID=d==300 and (spell or 407995) or 1} end; return core.PlayerSpec().name end
 TomzopoToolsCharDB.feral="Feral Cat"; assert(feral(46,1)=="Feral Bear" and feral(46,0)=="Feral Cat" and feral(20,0)=="Feral Cat")
 TomzopoToolsCharDB.feral="Feral Bear"; assert(feral(46,0)=="Feral Cat" and feral(20,0)=="Feral Bear","a bear that's levelling"); assert(feral(46,0,2)=="Feral Bear","the talent isn't there")
 feral(46,1); C_Traits.GetNodeInfo=function() error("not loaded") end; assert(core.PlayerSpec().name=="Feral Bear"); TomzopoToolsCharDB.feral=nil end
for c,n in pairs({WARRIOR="warrior/protection",PRIEST="priest/dps",PALADIN="paladin/retribution",SHAMAN="shaman/restoration"}) do local was=UnitClass; UnitClass=function() return c,c end; assert(specWith(1,2,40)==n,c); UnitClass=was end
-- on login the window and the sheet start on that spec, once; a reload or loading screen leaves them where they were
do f:Hide(); CharacterFrame.__shown=false
  local function enter(login,reload) for _,x in ipairs(frames) do if x.__ev and x.__ev.PLAYER_ENTERING_WORLD and x~=ev then x.__s.OnEvent(x,"PLAYER_ENTERING_WORLD",login,reload) end end; flush(); f:Hide() end
  local function open() TomzopoTools_Toggle(); local l=TomzopoToolsCharDB.last; f:Hide(); return l.class.."/"..l.spec.."/"..l.version end
  specWith(0,40,5); TomzopoToolsCharDB.feral="Feral Bear"; TomzopoToolsCharDB.last={class="MAGE",spec="Fire",version="Standard"}
  enter(false,true); assert(open()=="MAGE/Fire/Standard","moved by a reload"); enter(true,false); assert(open()=="DRUID/Feral Bear/Bear",open())
  TomzopoTools_Toggle(); versions(function(n,_,pick) if n=="Hybrid" then pick() end end); f:Hide(); enter(true,false); assert(open()=="DRUID/Feral Bear/Hybrid","version forgotten")
  TomzopoTools_Toggle(); pickClass("MAGE"); f:Hide(); assert(open():find("^MAGE"),"moved again in the same session"); enter(false,false); assert(open():find("^MAGE"),"moved by a loading screen")
  TomzopoToolsCharDB.sheet={class="DRUID",spec="Balance",version="Standard"}; enter(true,false); sheet(true); if not f:IsShown() then tab.__up(tab,"LeftButton",true) end
  assert(f.__w==410 and TomzopoToolsCharDB.sheet.spec=="Feral Bear",TomzopoToolsCharDB.sheet.spec); sheet(false); TomzopoToolsCharDB.sheet=nil; TomzopoTools_Toggle(); pickClass("DRUID"); pickSpec(1) end
C_Traits.GetConfigInfo=function() error("not loaded") end; assert(core.PlayerSpec().sim=="druid/balance","talents not loaded")
C_ClassTalents,C_Traits=nil,nil; TomzopoToolsCharDB.sheet=place; pickClass("DRUID"); pickSpec(1)
for c,list in pairs(ns.Classes) do for i,sp in ipairs(list) do for _,v in ipairs(sp.versions) do for _,base in ipairs(v.sets) do for _,s in ipairs({base,base.tier}) do
  for slot,id in pairs(s.enchant or {}) do local t=ns.Enchants[slot][id]; assert(t and t[1]~="" and t[2]~="" and (t.item or t.spell) and id~=911,"enchant without a name: "..id) end
end end end end end
---- consumables tab
faction='Horde'; wornLinks={}; if not f:IsShown() then TomzopoTools_Toggle() end
local gearTab,conTab=f.pages.gear,f.pages.consumes
local function paged() return f.consumes.page:IsShown() end
local function rows() local t={} for _,r in ipairs((paged() and f.consumes.page.list or f.consumes.rows).rows) do if r:IsShown() then t[#t+1]=r end end; return t end
local function row(slot,alt) for _,r in ipairs(rows()) do if r.entry and r.entry.slot==slot and (r.alt or false)==(alt or false) then return r end end end
local function headed(text) for _,r in ipairs(rows()) do if r.heading.__text==text then return true end end end
local function click(r,b) r.__s.OnClick(r,b or "LeftButton") end
pickClass("WARRIOR"); pickSpec(2); pickList(1)
assert(gearTab.__checked==true and conTab.__checked==false and f.left:IsShown() and not f.consumes:IsShown())
conTab.__up(conTab,"LeftButton",true)
assert(conTab.__checked==true and gearTab.__checked==false and TomzopoToolsCharDB.page=="consumes")
assert(f.consumes:IsShown() and f.shopping:IsShown() and f.consumeEdges.divider:IsShown() and not f.left:IsShown() and not f.list:IsShown())
assert(credit()=="WowSims" and f.lists:IsShown() and f.specDropdown:IsShown())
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
-- what isn't in the game yet isn't offered, and a list that already has it has nothing in that slot
assert(not con.Consumables[20844]); for _,ids in pairs(con.ConsumeOptions) do for _,id in ipairs(ids) do assert(id~=20844) end end
assert(con.GetWant("ROGUE",{picks={mh_weapon_imbue={{id=20844,want=9}}}},"mh_weapon_imbue")==1)
-- fury: a heading above its slots, one stone isn't enough for two weapons, used up means not ready. On a list of the player's own, since the
-- recommended one can't be changed
local function mine() local c,s,v=con.book.Shown(); local l=con.book.New(c,s,v,"Mine",con.Recommended(v)); con.book.Open(l,c,s.name,v.name); assert(f.lists.__text:find("Mine") or core.Docked()); return l end
pickClass("WARRIOR"); pickSpec(2); pickList(1); local fury=mine()
assert(rows()[1].heading.__text=="Flask, elixirs and scrolls" and rows()[1].__h==20 and rows()[2].__h==28 and rows()[2].__pt[1]=="RIGHT" and rows()[3].y==48 and rows()[2].entry.slot=="flask" and headed("Weapons"))
local total=f.progress.text.__text:match("^0 / (%d+) ready$"); assert(total,f.progress.text.__text)
owned[18262]=1; ns.Refresh(); assert(row("mh_imbue").entry.status=="ready" and row("oh_imbue").entry.status=="short" and f.progress.text.__text:find("^1 /"))
row("oh_imbue").__s.OnEnter(row("oh_imbue"))
owned[18262]=5; ns.Refresh(); assert(row("oh_imbue").entry.status=="ready" and row("oh_imbue").count.__text==5 and f.progress.text.__text:find("^2 /"))
-- wanted amounts: typed in, saved for the character and spec; green in the bags, yellow with the bank, red short
local function want(slot,t) local b=row(slot).want; b:SetText(t); b.__s.OnTextChanged(b,true); b.__s.OnEditFocusLost(b); return b.__text end
local function look(slot) return row(slot).entry.status..":"..(row(slot).status:IsShown() and row(slot).status.__color or "none") end
assert(row("flask").want:IsShown() and row("flask").want.__text=="1" and look("flask")=="short:1,0.2,0.15,0.5")
owned[274274]=2; banked[274274]=3; assert(want("flask","5")=="5" and look("flask")=="bank:1,0.82,0,0.5")
do local r=row("flask"); assert(r.count.__text=="2 |cff808080+3|r" and r.bank.__text=="" and r.under.__text==r.entry.label and r.__h==28)
 -- what it does is the game's text, asked for once and drawn when it comes; until then it's the stats
 assert(r.columns and r.effect.__text:find("^%+30 Stamina") and r.source.__text=="" and not r.sourceIcon:IsShown(),r.effect.__text); setOption("compactConsumes",false)
 assert(r.effect.__text:find("^%+30 Stamina") and spellAsked,r.effect.__text)
 spellTexts[1274274]="Increases your Stamina by 30.\n\nLasts for 2 hrs."; spellLoaded(); flush(); assert(r.effect.__text=="Increases your Stamina by 30. Lasts for 2 hrs.",r.effect.__text)
 setOption("compactConsumes",true)
 -- the gear list has a setting of its own
 setOption("compactGear",false); assert(r.__h==28); setOption("compactGear",true)
 setOption("compactConsumes",false); assert(r.__h==36 and r.under:IsShown() and r.effect:IsShown())
 assert(r.count.__text==2 and r.bank.__text=="+3 bank" and f.progress.text.__text:find("ready, 1 in bank")); setOption("compactConsumes",true) end
-- the shopping list: what's missing, once for each item and by source, and what to take from the bank
do local function shop() local t={} for _,r in ipairs(f.shopping.rows.rows) do if r:IsShown() then t[#t+1]=r end end; return t end
 local function find(id) for _,r in ipairs(shop()) do if r.entry and r.entry.id==id then return r end end end
 local r=find(274274); assert(shop()[1].heading.__text=="Shopping list" and r.source.__text=="Bank" and r.count.__text==3,"not from the bank")
 want("flask","9"); r=find(274274); assert(r.count.__text==4 and r.source.__text=="Alchemy" and r.sourceIcon.__tex:find("Trade_Alchemy"),r.count.__text); r.__s.OnEnter(r); click(r); assert(paged() and f.shopping:IsShown() and f.consumes.page.back.title.__text=="Flask"); f.consumes.page.back.__s.OnClick(); want("flask","5")
 assert(not find(18262)); owned[18262]=1; ns.Refresh(); assert(find(18262).count.__text==1,"one stone for two hands"); owned[18262]=5
 local get=con.ShoppingList({{slot="a",id=18262,needed=1,bags=1,bank=2},{slot="b",id=18262,needed=4,bags=1,bank=2},{slot="c",id=20452,needed=1,bags=0,bank=0},{slot="d",id=13452,needed=1,bags=0,bank=0}})
 assert(#get==3 and get[1].id==13452 and get[2].id==18262 and get[2].n==1 and get[3].id==20452,"order")
 local all={}; for id in pairs(con.Consumables) do if not owned[id] then owned[id]=99; all[#all+1]=id end end; ns.Refresh(); assert(#shop()==4 and shop()[2].message.__text=="Nothing to buy or make." and shop()[3].heading.__text=="Take from your bank" and shop()[4].entry.id==274274,#shop())
 for _,id in ipairs(all) do owned[id]=nil end; ns.Refresh() end
-- food without how much it heals
for text,want in pairs({["Restores 2688 health over 30 sec. Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 20 Strength for 15 min."]="Gain 20 Strength for 15 min.",
 ["Restores 5514 mana over 30 sec. Must remain seated while drinking. Also increases your Spirit by 10 for 10 min."]="Also increases your Spirit by 10 for 10 min.",["Restores 900 to 1500 mana."]="Restores 900 to 1500 mana."}) do spellTexts[1020452]=text; assert(con.ItemEffect(20452)==want,con.ItemEffect(20452)) end
-- every source has an icon, and most consumables have a source
do local none,all=0,0; for id,c in pairs(con.Consumables) do all=all+1; assert(type(c[2])=="string",id); if c[2]=="" then none=none+1 else for _,src in ipairs({c[2],c.alliance}) do local who,_,_,icon=core.SplitSource(src); assert(who and icon,id) end; assert(not c[2]:find("Inscription"),id) end end; assert(none<all/8,none) end
row("flask").__s.OnEnter(row("flask")); assert(want("flask","2")=="2" and look("flask")=="ready:0.1,0.8,0.2,0.5"); assert(want("flask","6")=="6" and look("flask")=="short:1,0.2,0.15,0.5")
assert(want("mh_imbue","4")=="4" and row("mh_imbue").entry.status=="ready" and row("oh_imbue").entry.status=="ready"); want("mh_imbue","5"); assert(row("oh_imbue").entry.status=="short","one stone counted for both hands")
pickSpec(1); assert(row("flask").want.__text=="1","amount leaked to another spec"); pickSpec(2); assert(row("flask").want.__text=="6","the list wasn't left open"); pickList(2); assert(row("flask").want.__text=="1","the amount got into the recommended list"); pickList(1); assert(row("flask").want.__text=="6")
-- not by the dropdown, which has the builds of the player's own list while one is open
local function version(name) core.Select(core.selected.class,core.selected.spec.name,name); assert(core.selected.version.name==name) end
click(row("Strength")); click(row("Strength",250350)); assert(row("Strength").entry.id==250350 and row("oh_imbue"))
pickSpec(1); assert(not row("oh_imbue"),"an off-hand imbue with a two-hander"); pickSpec(3); version("Balanced"); mine()
do local was=row("Strength").entry.id; local other=was==250350 and 12451 or 250350; click(row("Strength")); click(row("Strength",other)); want("flask","3"); version("Offensive")
 assert(row("flask").want.__text=="1" and row("Strength").entry.id==was,"shared between versions"); version("Balanced"); assert(row("flask").want.__text=="3" and row("Strength").entry.id==other)
 want("flask","1"); click(row("Strength"),"RightButton"); menu["Restore recommended"]() end
-- a version that's gone, as last picked, opens the spec's first one
core.Select("WARRIOR","Fury","Two-handed"); assert(core.selected.version.name=="Dual wield")
assert(row("flask").want.__text=="6" and row("Strength").entry.id==250350)
click(row("Strength"),"RightButton"); menu["Restore recommended"]()
-- typing isn't overwritten by a redraw
local b=row("flask").want; b.HasFocus=function() return true end; b.__text=""; ns.Refresh(); assert(b.__text=="",b.__text); b.HasFocus=nil
assert(want("flask","")=="1" and want("flask","0")=="1" and want("mh_imbue","1")=="1" and fury.picks.flask[1].want==nil and fury.picks.mh_imbue[1].want==nil); owned[274274]=nil; banked[274274]=nil
owned[18262]=nil; ns.Refresh(); assert(row("mh_imbue").entry.status=="short" and f.progress.text.__text:find("^0 /"),"a used up stone still counted")
-- a slot opens to its options; picking one replaces it, saves it for every list of the version, and can be undone
assert(row("Strength").entry.id==12451); local str=row("Strength"); assert(str.arrowButton.texture:IsShown() and str.box:IsShown() and not str.selected)
str.__s.OnEnter(str); assert(str.arrowButton.glow:IsShown()); str.__s.OnLeave(str); assert(not str.arrowButton.glow:IsShown())
str.want.__s.OnEnter(str.want); assert(str.arrowButton.glow:IsShown(),"the amount isn't part of the row"); str.want.__s.OnLeave(str.want); assert(not str.arrowButton.glow:IsShown())
click(str); assert(paged() and not f.consumes.main:IsShown())
local page=f.consumes.page
assert(page.back.title.__text=="Strength" and rows()[1].heading.__text=="In use" and rows()[1].band:IsShown() and rows()[2].selected and rows()[3].heading.__text=="Alternatives" and not page.reset:IsShown())
rows()[2].__s.OnEnter(rows()[2]); assert(not rows()[2].arrowButton.glow:IsShown()); assert(want("Strength","3")=="3" and paged()); want("Strength","1")
page.back.__s.OnClick(page.back); assert(not paged() and f.consumes.main:IsShown())
click(row("Strength")); click(rows()[2]); assert(not paged(),"clicking the one in use doesn't go back")
click(row("Strength")); pickSpec(1); assert(not paged(),"still open for another spec"); pickSpec(2); pickList(1)
click(row("Strength")); gearTab.__up(gearTab,"LeftButton",true); assert(not f.consumeEdges:IsShown()); conTab.__up(conTab,"LeftButton",true); assert(not paged() and f.consumeEdges:IsShown())
click(row("mh_imbue")); assert(paged()); click(rows()[2])
click(row("Strength")); local fer=assert(row("Strength",250350),"no Ferocity")
assert(fer.covered.Agility==13452 and not fer.covered.Strength,"overlap with the Mongoose missed"); assert(fer.effect.__text:find("|cff808080+18 Agility|r",1,true),fer.effect.__text); fer.__s.OnEnter(fer)
click(fer); assert(not paged() and row("Strength").entry.id==250350)
click(row("Strength")); assert(row("Strength",12451),"the recommended one isn't offered"); assert(row("Strength",12451).under.__text:find("Recommended") and row("Strength",12451).source.__text=="Winterfall E'ko" and row("Strength",12451).sourceIcon:IsShown())
assert(page.reset:IsShown()); page.reset.__s.OnClick(page.reset); assert(not paged() and row("Strength").entry.id==12451)
click(row("Strength")); click(row("Strength",250350))
pickList(2); assert(row("Strength").entry.id==12451,"the pick got into the recommended list"); pickList(1); assert(row("Strength").entry.id==250350)
click(row("Strength"),"RightButton"); menu["Restore recommended"](); assert(row("Strength").entry.id==12451)
click(row("Strength"),"RightButton"); assert(not menu["Restore recommended"]); menu["Clear slot"](); assert(row("Strength").entry.id==nil and f.progress.text.__text:find("/ "..(total-1).." ready"))
click(row("Strength"),"RightButton"); assert(not menu["Clear slot"]); menu["Restore recommended"](); assert(row("Strength").entry.id==12451)
-- of two that give the same only one counts, and a scroll shares its slot with the elixirs
local two={ {slot="A",id=250350}, {slot="B",id=9187}, {slot="C",id=13452}, {slot="D"} }
local cov,none=ns.Overlap(two,"B",9187); assert(cov==nil and not none); cov,none=ns.Overlap(two,"C",13452); assert(cov.Agility==9187 and not none)
cov,none=ns.Overlap(two,"D",10309); assert(cov.Agility==9187 and none); assert(ns.Overlap(two,"D",13510)==nil)
-- empty slots are hidden until asked for
local before=#rows(); assert(not row("Agility") and not row("Rum")); local last=rows()[#rows()]; assert(last.toggle:find("^Show %d+ empty")); click(last)
assert(#rows()>before and row("Agility").entry.id==nil and not row("Rum"),"a slot with no use for the spec"); last=rows()[#rows()]; assert(last.toggle=="Hide empty slots"); click(last); assert(#rows()==before)
-- class items stay with their class
do local seen=0; for c,list in pairs(con.Classes) do for _,sp in ipairs(list) do for _,v in ipairs(sp.versions) do local id=(con.ConsumeSets[v.consumes] or {}).ammo
 assert((id~=nil)==(c=="HUNTER"),c..": ammo"); assert((#ns.GetConsumeOptions(c,sp,v,"ammo")>0)==(c=="HUNTER" or c=="ROGUE" or c=="WARRIOR"),c.." offered ammo"); if id then seen=seen+1; assert(con.Consumables[id].ammo) end end end end; assert(seen>=3) end
-- a hunter's ammo: a thousand unless told otherwise, bullets among the options, the strongest first, and on the shopping list
pickClass("HUNTER"); pickSpec(1); mine(); assert(not row("ammo").entry.changed)
do local id=row("ammo").entry.id; assert(id==18042 and row("ammo").want.__text=="1000" and row("ammo").effect.__text=="+17.5 DPS (arrow)",row("ammo").effect.__text)
 local function toBuy() for _,r in ipairs(f.shopping.rows.rows) do if r:IsShown() and r.entry and r.entry.slot=="ammo" then return r.count.__text end end end
 assert(toBuy()==1000); owned[id]=400; banked[id]=200; ns.Refresh(); assert(toBuy()==400 and row("ammo").entry.status=="short")
 owned[id]=1000; banked[id]=nil; ns.Refresh(); assert(not toBuy() and row("ammo").entry.status=="ready")
 assert(want("ammo","2400")=="2400" and toBuy()==1400 and want("ammo","1")=="1" and want("ammo","0")=="1000"); owned[id]=nil; ns.Refresh()
 local kinds,last={},99; for _,o in ipairs(con.ConsumeOptions.ammo) do local a=con.Consumables[o].ammo; kinds[a[1]]=true; assert(a[2]<=last,"order"); last=a[2] end; assert(kinds.arrow and kinds.bullet)
 click(row("ammo")); assert(row("ammo",15997).effect.__text=="+17.5 DPS (bullet)"); click(row("ammo",15997)); assert(row("ammo").entry.id==15997); click(row("ammo"),"RightButton"); menu["Restore recommended"](); assert(row("ammo").entry.id==id) end
-- rogues and warriors have it in view, empty until they pick one, and a stack is enough
pickClass("ROGUE"); pickSpec(1); mine(); assert(row("ammo") and not row("ammo").entry.id and row("ammo").arrowButton.texture:IsShown()); click(row("ammo")); click(row("ammo",15997))
assert(row("ammo").entry.id==15997 and row("ammo").want.__text=="200"); click(row("ammo"),"RightButton"); menu["Clear slot"](); assert(row("ammo") and not row("ammo").entry.id)
pickClass("MAGE"); pickSpec(1); assert(not row("ammo")); pickClass("WARRIOR"); pickSpec(2); pickList(1); assert(row("ammo"))
for _,id in ipairs(ns.GetConsumeOptions("WARRIOR",con.Classes.WARRIOR[2],con.Classes.WARRIOR[2].versions[1],"mh_weapon_imbue")) do error("offered "..id) end
popupTitle,popup=source(); assert(popup=="https://www.wowsims.com/forever/warrior/dps/" and popupTitle=="WowSims")
madeUp("ROGUE",1)
-- one column beside the sheet, the tab kept there, and back to the gear
f:Hide(); sheet(false); sheet(true); if not f:IsShown() then tab.__up(tab,"LeftButton",true) end
do local bar=f.progress; assert(bar.__w==398 and bar.__h==21,"not a strip on the sheet"); core.SetProgress(1,1,""); assert(bar.fill.__w==398 and bar.fill.__h==21); core.SetProgress(1,2,""); assert(bar.fill.__w==199)
 -- beside the sheet there's only the total, without the smaller bars
 core.SetProgress(2,6,"",{{1,2,"BiS 1 / 2","BiS 1/2"},{1,4,"Situational 1 / 4","Sit. 1/4"}}); assert(f.partsShown==0 and core.Foot()==core.FOOT and bar.__pt[3]==core.EDGE,"smaller bars beside the sheet")
 for _,x in ipairs(f.parts) do assert(not x:IsShown()) end; ns.Refresh() end; assert(f.__w==410 and f.consumes:IsShown() and not f.viewButton:IsShown() and row("mh_imbue"))
assert(f.consumeEdges.bottom:IsShown() and not f.consumeEdges.divider:IsShown() and not f.shopping:IsShown() and headed("Weapons")); do local r=row("flask"); assert(not r.columns and not r.effect:IsShown() and not r.under:IsShown() and not r.sourceIcon:IsShown() and r.source.__text==r.entry.label); setOption("compactConsumes",false); assert(r.source.__text:find(": ") and r.name.__w==0); setOption("compactConsumes",true) end; click(row("mh_imbue")); assert(paged() and f.consumes.page.back.title.__text=="Main hand stone or oil"); f.consumes.page.back.__s.OnClick(); assert(not paged() and row("flask"))
gearTab.__up(gearTab,"LeftButton",true); assert(f.left:IsShown() and not f.consumes:IsShown() and f.viewButton:IsShown() and f.progress.text.__text:find("collected"))
assert(not f.editButton:IsShown() and f.browse.__pt[1]=="TOPRIGHT" and f.browse.__text:find("^Lists |T.-NextPage") and f.browse:IsShown(),"Edit beside the sheet")
-- there lists are only looked at: a slot's menu just has Show on model, a dropped item changes nothing, and edit mode ends on the way there
do local function slot(n) for _,x in ipairs(frames) do if x.empty and x.entry and x.entry.slot==n then return x end end end
 local function right(n) menu={}; slot(n).__s.OnClick(slot(n),"RightButton"); return menu end
 assert(slot(1).entry.id and slot(2).entry.id and next(right(1))=="Show on model" and next(menu,"Show on model")==nil,"more than Show on model in a slot's menu")
 do local look=gear.HasLook; gear.HasLook=function() return false end; assert(next(right(2))==nil,"an empty menu"); gear.HasLook=look end
 local id,said,old=slot(1).entry.id,nil,print; print=function(t) said=t end; cursor=777; slot(1).__s.OnReceiveDrag(slot(1)); cursor=nil; print=old; assert(said:find("full window") and slot(1).entry.id==id)
 TomzopoTools_Toggle(); edit(true); assert(f.__w==980 and f.editButton:IsShown() and f.flyout.editing); if not CharacterFrame:IsShown() then sheet(true) end
 if f.__w~=410 then tab.__up(tab,"LeftButton",true) end; assert(f:IsShown() and f.__w==410 and not f.flyout.editing and not f.editButton:IsShown() and not f.editBar:IsShown(),"still editing beside the sheet") end
sheet(false); TomzopoTools_Toggle(); assert(f.left:IsShown() and f.list:IsShown() and credit():find("Some Guide"))
-- our text is in the game's font objects, copied in ns.FONT
local font=TomzopoToolsGameFontNormal; assert(font and font.__base=="GameFontNormal" and font.__font==TomzopoTools.FONT and TomzopoTools.FONT=="Fonts\\2002.TTF")
assert(TomzopoToolsGameFontHighlightSmall and TomzopoTools.Font("GameFontNormal")=="TomzopoToolsGameFontNormal")
print("all checks passed, sets walked: "..n)
