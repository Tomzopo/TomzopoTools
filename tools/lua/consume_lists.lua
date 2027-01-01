-- consumable lists: made from the picks there were before, changed, linked to gear lists, browsed on their own tab and shared
local said={}; local oldPrint=print; print=function(t) said[#said+1]=t end
equip=setmetatable({},{__index=function() return "INVTYPE_HEAD" end})
local KEY="DRUID/Balance/Standard"; local rec=con.ConsumeSets[con.Classes.DRUID[1].versions[1].consumes]
local sp=con.Classes.DRUID[1]; local other=con.GetConsumeOptions("DRUID",sp,sp.versions[1],"flask",rec.flask)[1]; assert(other)
local function build(gen) local out={order={}}
  local function root(into) return {CreateTitle=function(_,t) into.order[#into.order+1]="= "..t end,CreateDivider=function() end,CreateCheckbox=function(_,t,_,fn) out[words(t)]=fn end,
    CreateRadio=function(_,t,isSel,fn) t=t:gsub("^|T.-|t ",""); into.order[#into.order+1]=(isSel() and "*" or "")..t; if fn then into[t]=fn else into[t]={order={}}; return root(into[t]) end end,
    CreateButton=function(_,t,fn) assert(t:find("^|%a"),"no icon: "..t); t=t:gsub("^|%a.-|[ta] ",""); into.order[#into.order+1]=t; if fn then into[t]=fn else into[t]={order={}}; return root(into[t]) end end} end
  gen(nil,root(out)); return out end
local menu; MenuUtil.CreateContextMenu=function(_,gen) menu=build(gen) end
local dialog; StaticPopup_Show=function(which,a,b,data) local box={GetText=function(s) return s.t end,SetText=function(s,t) s.t=t end,HighlightText=function() end,SetFocus=function() end,SetCursorPosition=function() end}
  dialog={which=which,title=a,data=data,editBox=box}; local d=StaticPopupDialogs[which]; if d.OnShow then d.OnShow(dialog,data) end; return dialog end
StaticPopup_Hide=function() end
local function accept(text) local d=dialog; dialog=nil; if text then d.editBox.t=text end; StaticPopupDialogs[d.which].OnAccept(d,d.data) end
local function opened(class,i,v) local sp=con.Classes[class][i]; return con.OpenedList(class,sp,sp.versions[v or 1]) end

-- what was picked before becomes a list with its amounts, open for the character. Those of a version that's gone stay
TomzopoToolsConsumablesDB={picks={[KEY]={flask=other,food=0},["DRUID/Gone/Standard"]={food=5}}}; TomzopoToolsConsumablesCharDB={wants={[KEY]={flask=5,food=3},["DRUID/Feral/Bear"]={Strength=2}}}
local plainLogin=login; login=function() options={}; plainLogin() end -- the settings are registered once each
login(); local db=TomzopoToolsConsumablesDB; local l=opened("DRUID",1)
assert(#said==1 and said[1]:find("lists of your own") and l.name=="My Consumables" and l.picks.flask[1].id==other and l.picks.flask[1].want==5 and l.picks.food==nil and l.picks.mh_imbue[1].id==rec.mh_imbue)
assert(opened("DRUID",2).name=="My Bear Consumables" and opened("DRUID",2).picks.Strength[1].want==2 and opened("DRUID",2,2).name=="Default" and opened("MAGE",1).name=="Default")
assert(db.picks["DRUID/Gone/Standard"].food==5 and db.picks[KEY]==nil and TomzopoToolsConsumablesCharDB.wants==nil and con.Recommended(con.Classes.DRUID[1].versions[1]).picks.flask[1].want==nil)
-- another character: the same picks, and a list of their own only for other amounts
TomzopoToolsConsumablesCharDB={}; login(); assert(#con.MyLists("DRUID","Balance")==1 and opened("DRUID",1)==l and opened("DRUID",2).name=="Default")
TomzopoToolsConsumablesCharDB={wants={[KEY]={flask=5}}}; login(); assert(#con.MyLists("DRUID","Balance")==1 and opened("DRUID",1)==l)
TomzopoToolsConsumablesCharDB={wants={[KEY]={flask=7}}}; login(); assert(opened("DRUID",1).name=="My Consumables 2" and opened("DRUID",1).picks.flask[1].want==7 and l.picks.flask[1].want==5)
TomzopoToolsConsumablesDB,TomzopoToolsConsumablesCharDB=nil,nil; login(); db=TomzopoToolsConsumablesDB; local char=TomzopoToolsConsumablesCharDB; said={}

-- each tab has its own lists in the same dropdown
TomzopoTools_Toggle(); local f=TomzopoToolsFrame; local gearTab,conTab=f.pages.gear,f.pages.consumes; assert(gearTab:IsShown() and conTab:IsShown()); core.ShowTabs(false); core.ApplyLayout(); assert(not gearTab:IsShown() and not conTab:IsShown()); core.ShowTabs(true); assert(gearTab:IsShown() and conTab:IsShown())
local function tab(t) t.__up(t,"LeftButton",true) end
local function lists() return build(f.lists.__gen) end
local function order() return table.concat(lists().order,",") end
assert(order()=="= Recommended,*Tier 1,Pre-Raid,Manage lists..."); assert(f.preset:IsShown()); tab(conTab); assert(not f.preset:IsShown() and not f.rep:IsShown(),"Gear's dropdowns on another tab"); assert(order()=="= Recommended,*Default,Manage lists..." and f.lists.__text:find("Default") and f.lists:IsShown() and not f.editButton:IsShown(),order())
local function row(slot,alt) for _,r in ipairs((f.consumes.page:IsShown() and f.consumes.page.list or f.consumes.rows).rows) do if r:IsShown() and r.entry and r.entry.slot==slot and r.alt==alt then return r end end error("no row "..slot) end
local function click(r,b) r.__s.OnClick(r,b or "LeftButton") end
-- the recommended list can't be changed: picking, clearing and amounts offer a copy, which has the change
click(row("flask")); click(row("flask",other)); assert(dialog.title:find("can't be changed") and dialog.editBox.t=="My Consumables" and next(con.MyLists("DRUID","Balance"))==nil)
dialog=nil; f.consumes.page.back.__s.OnClick(); assert(row("flask").entry.id==rec.flask); click(row("flask")); click(row("flask",other)); accept("Raid")
local raid=con.MyLists("DRUID","Balance")[1]; assert(f.lists.__text:find("Raid") and row("flask").entry.id==other and char.list[KEY]=="#"..raid.id and order()=="= My Lists,*Raid,= Recommended,Default,Manage lists...",order())
local function want(slot,t) local b=row(slot).want; b:SetText(t); b.__s.OnTextChanged(b,true) end
want("flask","4"); lists().Default(); assert(row("flask").entry.id==rec.flask and row("flask").want.__text=="1" and char.list[KEY]=="recommended"); want("flask","9"); assert(row("flask").entry.want==1)
local box=row("flask").want; box.__s.OnEditFocusGained(box); assert(dialog.which=="TOMZOPOTOOLS_LIST_NAME"); dialog=nil; click(row("flask"),"RightButton"); assert(not menu["Restore recommended"]); menu["Clear slot"](); accept("Cheap")
do local r=row("flask"); assert(r.entry.id==nil and r.entry.changed,"an empty slot should stay in view") end; lists().Raid(); assert(row("flask").want.__text=="4")
-- a new pick keeps the amount
click(row("flask")); click(row("flask",rec.flask)); assert(raid.picks.flask[1].want==4 and not row("flask").entry.changed); click(row("flask")); click(row("flask",other))

-- the browser stays open from tab to tab, with that tab's lists
lists()["Manage lists..."](); local b=TomzopoToolsListsFrame; assert(b:IsShown() and b.__title=="Consumable Lists",b.__title)
-- a list's only build, in a row under it unless it's folded, is left out here, and a * on the list says that it's lit; only() is that row. A + is a folded list
local function rows() local t={}; for _,l in ipairs({b.rows,b.provided}) do for i,r in ipairs(l.rows) do if r:IsShown() then local up,down=l.rows[i-1],l.rows[i+1]
  assert(r.track:IsShown()==(r.part=="build" and b.__title=="Gear Lists"),"only gear lists are tracked"); assert(r.fold:IsShown()==(r.part=="list" or r.title.__text=="Recommended")); if r.part=="list" then local has=down~=nil and down:IsShown() and down.part=="build"; assert(has==not r.folded,"a list without its builds, or folded with them"); assert(r.folded or not r.selected) end
  if not (r.part=="build" and up.part=="list" and up.count==1) then t[#t+1]=r.list and (r.folded and "+" or "")..((r.selected or r.part=="list" and r.count==1 and not r.folded and down.selected) and "*" or "")..r.name.__text or "= "..(r.folded and "+" or "")..r.title.__text end end end end; return table.concat(t,",") end
local function is(text) assert(rows()==text,rows().." instead of "..text) end
local function line(name) for _,l in ipairs({b.rows,b.provided}) do for _,r in ipairs(l.rows) do if r:IsShown() and (r.list and r.name.__text==name or r.heading==name) then return r end end end; error("no row "..name) end
local function only(name) for _,l in ipairs({b.rows,b.provided}) do for i,r in ipairs(l.rows) do if r:IsShown() and r.part=="list" and r.name.__text==name then assert(r.count==1 and not r.folded); return l.rows[i+1] end end end; error("no list "..name) end
-- a list's menu, with what its only build's has besides that
local function options(name) local r=line(name); local of; if r.count==1 then local o=only(name).options; assert(o:IsShown()); o.__s.OnClick(o); of=menu end
 assert(r.options:IsShown()); r.options.__s.OnClick(r.options); if of then setmetatable(menu,{__index=of}); menu.build=of end end
is("= My Lists,*Raid,Cheap,= Recommended,Default"); assert(only("Raid").source.__text:find("^0 / %d+ ready$") and line("Default").source.__text=="1 build, from WowSims" and only("Default").source.__text:find("ready$"),line("Default").source.__text)
options("Raid"); assert(menu.Duplicate and menu["Move to"] and not menu["Linked consumables"],"only gear lists link")
tab(gearTab); assert(b:IsShown() and b.__title=="Gear Lists"); is("= My Lists,= Recommended,*Tier 1,Pre-Raid")
-- sections are each tab's own
b.section.__s.OnClick(b.section); accept("Gear only"); assert(rows():find("Gear only")); tab(conTab); assert(not rows():find("Gear only")); tab(gearTab)

-- a gear list linked to a consumable list opens it too; others leave it as it is
local function gearList(name) ns.NewList("DRUID","Balance",name); core.Refresh(); return ns.MyLists("DRUID","Balance")[#ns.MyLists("DRUID","Balance")] end
local one,two=gearList("One"),gearList("Two"); local function now() return char.list[KEY] end
options("Tier 1"); assert(not menu["Linked consumables"]); options("One"); assert(table.concat(menu["Linked consumables"].order,",")=="*None,Recommended,Raid,Cheap" and not menu["Share with its consumables"]); menu["Linked consumables"].Cheap()
assert(one.link==raid.id+1 and now()=="#"..raid.id,"it isn't open, so nothing should change"); assert(only("One").tags.__text:find("INV_Potion_41") and only("Two").tags.__text=="")
only("One").__s.OnEnter(only("One")); click(line("One")); assert(now()=="#"..one.link); tab(conTab); assert(f.lists.__text:find("Cheap"))
-- others can be picked after, until the window is opened again, which starts afresh; an unlinked list changes nothing
lists().Raid(); core.Select("DRUID","Balance"); assert(f.lists.__text:find("Raid")); f:Hide(); TomzopoTools_Toggle(); assert(f.lists.__text:find("Cheap"),f.lists.__text); lists().Raid(); tab(gearTab); lists().Two(); assert(now()=="#"..raid.id); lists().One(); assert(now()=="#"..one.link)
options("One"); menu["Linked consumables"].Recommended(); assert(one.link=="recommended" and now()=="recommended","linking the open list should open it")
options("One"); menu.Duplicate(); accept("Three"); local three=ns.MyLists("DRUID","Balance")[3]; assert(three.link=="recommended"); options("Three"); menu["Linked consumables"].Raid(); assert(now()=="#"..raid.id)
options("Three"); menu["Linked consumables"].None(); assert(three.link==nil and now()=="#"..raid.id); options("One"); menu["Linked consumables"].Raid(); options("Two"); menu["Linked consumables"].Raid(); assert(one.link==two.link,"two can share one")

-- each tab's lists are folded on their own, though their ids are the same
do local function fold(name) local a=line(name).fold; a.__s.OnEnter(a); a.__s.OnClick(a) end; assert(one.id==raid.id); local gears=rows(); tab(conTab); lists().Raid(); local cons=rows(); fold("Raid"); fold("Default"); is("= My Lists,+*Raid,Cheap,= Recommended,+Default")
 tab(gearTab); assert(rows()==gears); fold("One"); tab(conTab); fold("Raid"); fold("Default"); is(cons); tab(gearTab); assert(line("One").folded); fold("One"); assert(rows()==gears)
 -- and so is the whole section, and the settings are each tab's own
 local a=b.provided.rows[1].fold; a.__s.OnClick(a); assert(rows():find(",= %+Recommended$")); tab(conTab); is(cons); core.SetFolded(con.book,"DRUID","Balance",nil,false); tab(gearTab); a.__s.OnClick(a); assert(rows()==gears)
 setOption("hideRecommended",true,TomzopoToolsGearDB); assert(not rows():find("Recommended") and not order():find("Recommended")); tab(conTab); is(cons); assert(order():find("= Recommended,Default"))
 setOption("hideRecommended",false,TomzopoToolsGearDB); setOption("hideRecommended",true,db); lists().Raid(); assert(not rows():find("Recommended") and not order():find("Recommended")); tab(gearTab); assert(rows()==gears and order():find("= Recommended")); setOption("hideRecommended",false,db); tab(conTab); is(cons); tab(gearTab) end

-- shared with its consumables, both come back, linked to each other
options("One"); menu.Share(); assert(not dialog.data:find("+",1,true)); options("One"); menu["Share with its consumables"](); local text=dialog.data; assert(text:find("^TZT1!.*%+TZC1!") and not text:find("[|%s]"),text)
local gears,cons=#ns.MyLists("DRUID","Balance"),#con.MyLists("DRUID","Balance"); local function import(t) said={}; local i=b.rows.rows[1].import; i.__s.OnClick(i); accept(t) end
import(text); local g,c=ns.MyLists("DRUID","Balance")[gears+1],con.MyLists("DRUID","Balance")[cons+1]; assert(#said==2 and g.name=="One 2" and c.name=="Raid 2" and g.link==c.id and now()=="#"..c.id and only("One 2").selected and c.picks.flask[1].id==other and c.picks.flask[1].want==4)
-- all of it or nothing
import(text:sub(1,-3)); assert(#said==1 and said[1]:find("missing or changed") and #ns.MyLists("DRUID","Balance")==gears+1); import(""); assert(said[1]:find("isn't a list")); import("TZX1!x"); assert(#said==1 and said[1]:find("turned off"))
-- consumables on their own open on their tab, whichever one they're pasted on
import((text:match("%+(.*)$"))); assert(f.consumes:IsShown() and f.lists.__text:find("Raid 3") and TomzopoToolsCharDB.page=="consumes")
-- a whole list goes with every list its builds are linked to, each once and with its own builds, and the links are the same after
do local D,B="DRUID","Balance"; local function add(book,main,name,link) local l=book.NewList(D,B,name); book.MakeBuild(D,B,main,l,name); l.link=link; return l end
 local was=one.link; one.link=raid.id; local cheap=con.MyLists(D,B)[2]; assert(cheap.name=="Cheap"); tab(gearTab); local x,y,z,w=add(ns,one,"X",cheap.id),add(ns,one,"Y","recommended"),add(ns,one,"Z",raid.id),add(ns,one,"W"); local night=add(con,raid,"Night"); night.picks.flask={{id=other,want=2}}; core.Refresh()
 options("One"); menu.Share(); assert(not dialog.data:find("TZC") and not dialog.data:find("!l:"),"links without what they're to"); options("One"); menu["Share with its consumables"](); local text=dialog.data; local _,n=text:gsub("TZC1!",""); assert(n==3,n)
 local g,c=#ns.MyLists(D,B),#con.MyLists(D,B); import(text); local G,C=ns.MyLists(D,B),con.MyLists(D,B); assert(#G==g+5 and #C==c+3 and #said==3,#said)
 local r; for i=c+1,c+3 do if C[i].name:find("^Raid") then r=C[i] end end; local ch; for i=c+1,c+3 do if C[i].name:find("^Cheap") then ch=C[i] end end
 assert(G[g+1].link==r.id and G[g+2].link==ch.id and G[g+3].link=="recommended" and G[g+4].link==r.id and G[g+5].link==nil and G[g+5].of==G[g+1].id and now()=="#"..r.id)
 local nights=con.Builds(D,B,r); assert(#nights==1 and nights[1].name=="Night" and nights[1].picks.flask[1].want==2)
 -- and a consumable list with builds is shared from its own tab
 tab(conTab); options("Raid"); menu.Share(); local _,n=dialog.data:gsub("TZC1!",""); assert(n==2); import(dialog.data); assert(#con.MyLists(D,B)==c+5 and f.consumes:IsShown() and con.MyLists(D,B)[c+5].of==con.MyLists(D,B)[c+4].id)
 con.DeleteList(D,B,con.MyLists(D,B)[c+4]); con.DeleteList(D,B,r); con.DeleteList(D,B,ch); con.DeleteList(D,B,night); ns.DeleteList(D,B,G[g+1]); for _,l in ipairs({x,y,z,w}) do ns.DeleteList(D,B,l) end; one.link=was; core.Select(D,B) end
-- odd values from others are left out
do local function sign(body) local a,b=1,0; for i=1,#body do a=(a+body:byte(i))%65521; b=(b+a)%65521 end; return body..("!%04X%04X"):format(b,a) end
  local r=assert(con.ReadList(sign("TZC1!DRUID!Balance!x!t:H!cflask:"..other..":99999,"..other..":1,1:1!cNope:"..other..":1!cfood:13510:1!cmh_imbue:x"))); assert(r.list.tags.H and #r.list.picks.flask==1 and r.list.picks.flask[1].want==9999); local n=0; for _ in pairs(r.list.picks) do n=n+1 end; assert(n==1,n)
  assert(con.ReadList(text)==nil and ns.ReadList(text:match("%+(.*)$"))==nil,"the other kind of list") end
-- every recommended list survives being shared
for class,specs in pairs(con.Classes) do for _,sp in ipairs(specs) do for _,v in ipairs(sp.versions) do local from=con.Recommended(v); local read=assert(con.ReadList(con.ExportList(class,sp.name,from)))
  for slot,picks in pairs(from.picks) do assert(read.list.picks[slot][1].id==picks[1].id,slot) end end end end

-- deleting a list takes it out of the links, and what's open goes back to the recommended one
lists().Raid(); options("Raid"); menu.Delete(); accept(); assert(f.lists.__text:find("Default") and not rows():find("Raid,")); tab(gearTab); assert(only("Two").tags.__text=="" and ns.MyLists("DRUID","Balance")[2].link==raid.id); lists().Two(); assert(f.lists.__text:find("Two"))
-- a blank one has every recommended slot in view, to fill
tab(conTab); local a=line("My Lists").add; a.__s.OnClick(a); accept("Empty"); assert(row("flask").entry.id==nil and only("Empty").source.__text=="Blank" and f.progress.text.__text:find("^Blank"))
click(row("flask")); click(row("flask",other)); assert(row("flask").entry.id==other and f.progress.text.__text=="0 / 1 ready")

-- a spec opens on the first of the player's own, unless they've picked one there, and changing just the version doesn't
do local H,S="HUNTER","Survival"; core.Select("DRUID","Balance"); tab(conTab); local function open() return words(f.lists.__text) end; local mine=con.NewList(H,S,"Mine"); con.NewList(H,S,"Second")
 core.Select(H,S,"Melee"); assert(open()=="Mine",open()); core.Select(H,S,"Ranged"); assert(open()=="Default",open()); core.Select(H,S,"Melee"); assert(open()=="Mine"); lists().Default()
 core.Select("DRUID","Balance"); core.Select(H,S,"Melee"); assert(open()=="Default","the one picked was forgotten"); core.Select("DRUID","Balance"); core.Select(H,S,"Ranged"); assert(open()=="Mine")
 con.DeleteList(H,S,mine); core.Select("DRUID","Balance"); core.Select(H,S,"Ranged"); assert(open()=="Second","one that's gone") end
-- their favourite opens over one picked before, but not over the consumables a gear list is linked to, nor when a list is opened there
do local H,S="HUNTER","Survival"; core.Select("DRUID","Balance"); tab(conTab); local function open() return words(f.lists.__text) end; local one,two=con.MyLists(H,S)[1],con.NewList(H,S,"Star"); local g_name=one.name; local function back() core.Select("DRUID","Balance"); core.Select(H,S,"Ranged") end
 back(); lists().Default(); back(); assert(open()=="Default"); con.SetFavourite(H,S,two); back(); assert(open()=="Star",open()); lists()[one.name](); core.Select(H,S,"Ranged"); assert(open()==one.name,"only another spec opens it")
 core.Select("DRUID","Balance"); con.book.Open(one,H,S,"Ranged"); assert(open()==one.name,"another was opened")
 local g=ns.NewList(H,S,"Linked"); g.link=one.id; back(); assert(open()==one.name,"the link comes first")
 -- the recommended one too, and its version comes with it, from either tab
 do local was=g.link; g.link=nil; con.SetFavourite(H,S,con.Recommended(con.Classes[H][3].versions[3]),con.Classes[H][3].versions[3]); local v=con.Classes[H][3].versions[3].name; con.ChooseList(H,S,v,one.id)
  core.Select("DRUID","Balance"); core.Select(H,S); assert(core.selected.version.name==v and open()=="Default",open()); tab(gearTab); core.Select("DRUID","Balance"); core.Select(H,S); assert(core.selected.version.name==v); tab(conTab); con.SetFavourite(H,S,two); g.link=was end
 -- builds are in the order the player puts them, and links stay with the list when another build is first
 local b2=con.NewList(H,S,"Night"); con.MakeBuild(H,S,one,b2,"Night"); con.PlaceBuild(H,S,b2,one); assert(b2.of==nil and b2.name==g_name and one.of==b2.id and g.link==b2.id); back(); assert(open()==g_name and words(f.dropdown.__text)=="Night",f.dropdown.__text)
 tab(gearTab); core.Refresh(); options("Linked"); assert(table.concat(menu["Linked consumables"].order,","):find("*"..g_name,1,true)); con.DeleteList(H,S,one); assert(select(2,core.LinkedList(ns.book,H,S,g))==b2)
 -- a link that wasn't moved, as with TZT: Gear off, is still to the list
 con.MakeBuild(H,S,b2,con.NewList(H,S,"Third"),"Third"); local third=con.Builds(H,S,b2)[1]; g.link=third.id; assert(select(2,core.LinkedList(ns.book,H,S,g))==b2); con.book.Choose("DRUID","Balance",core.selected.spec and con.Classes.DRUID[1].versions[1].name,"recommended"); back(); tab(conTab); assert(words(f.dropdown.__text)=="Night")
 ns.DeleteList(H,S,g); con.DeleteList(H,S,b2); con.DeleteList(H,S,two) end
-- beside the sheet, in the one dropdown for lists and versions
f:Hide(); CharacterFrame=new("f"); CharacterFrame.__shown=true; CharacterFrame.__w=540; for _,x in ipairs(frames) do if x.__ev and x.__ev.PLAYER_ENTERING_WORLD then x.__s.OnEvent(x,"PLAYER_ENTERING_WORLD") end end; flush()
core.Select("DRUID","Feral"); local function sheet() return build(f.dropdown.__gen) end; assert(words(f.dropdown.__text)=="Bear: Default" and not f.lists:IsShown() and table.concat(sheet().order,",")=="= Recommended,*Default,Manage lists..." and table.concat(sheet().Default.order,",")=="*Bear,Cat,Hybrid",f.dropdown.__text)
click(row("Strength"),"RightButton"); menu["Clear slot"](); accept("Tank"); assert(words(f.dropdown.__text)=="Tank" and row("Strength").entry.id==nil)
print=oldPrint; print("consumable lists checked")
