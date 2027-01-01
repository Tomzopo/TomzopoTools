-- consumable lists: made from the picks there were before, changed, linked to gear lists, browsed on their own tab and shared
local said={}; local oldPrint=print; print=function(t) said[#said+1]=t end
equip=setmetatable({},{__index=function() return "INVTYPE_HEAD" end})
local KEY="DRUID/Balance/Standard"; local rec=con.ConsumeSets[con.Classes.DRUID[1].versions[1].consumes]
local sp=con.Classes.DRUID[1]; local other=con.GetConsumeOptions("DRUID",sp,sp.versions[1],"flask",rec.flask)[1]; assert(other)
local function build(gen) local out={order={}}
  local function root(into) return {CreateTitle=function(_,t) into.order[#into.order+1]="= "..t end,CreateDivider=function() end,CreateCheckbox=function(_,t,_,fn) out[t]=fn end,
    CreateRadio=function(_,t,isSel,fn) t=t:gsub("^|T.-|t ",""); into[t]=fn; into.order[#into.order+1]=(isSel() and "*" or "")..t end,
    CreateButton=function(_,t,fn) t=t:gsub("^|%a.-|[ta] ",""); into.order[#into.order+1]=t; if fn then into[t]=fn else into[t]={order={}}; return root(into[t]) end end} end
  gen(nil,root(out)); return out end
local menu; MenuUtil.CreateContextMenu=function(_,gen) menu=build(gen) end
local dialog; StaticPopup_Show=function(which,a,b,data) local box={GetText=function(s) return s.t end,SetText=function(s,t) s.t=t end,HighlightText=function() end,SetFocus=function() end,SetCursorPosition=function() end}
  dialog={which=which,title=a,data=data,editBox=box}; local d=StaticPopupDialogs[which]; if d.OnShow then d.OnShow(dialog,data) end; return dialog end
StaticPopup_Hide=function() end
local function accept(text) local d=dialog; dialog=nil; if text then d.editBox.t=text end; StaticPopupDialogs[d.which].OnAccept(d,d.data) end
local function opened(class,i,v) local sp=con.Classes[class][i]; return con.OpenedList(class,sp,sp.versions[v or 1]) end

-- what was picked before becomes a list with its amounts, open for the character. Those of a version that's gone stay
TomzopoToolsConsumablesDB={picks={[KEY]={flask=other,food=0},["DRUID/Gone/Standard"]={food=5}}}; TomzopoToolsConsumablesCharDB={wants={[KEY]={flask=5,food=3},["DRUID/Feral Bear/Bear"]={Strength=2}}}
local plainLogin=login; login=function() options={}; plainLogin() end -- the settings are registered once each
login(); local db=TomzopoToolsConsumablesDB; local l=opened("DRUID",1)
assert(#said==1 and said[1]:find("lists of your own") and l.name=="My Consumables" and l.picks.flask[1].id==other and l.picks.flask[1].want==5 and l.picks.food==nil and l.picks.mh_imbue[1].id==rec.mh_imbue)
assert(opened("DRUID",3).name=="My Bear Consumables" and opened("DRUID",3).picks.Strength[1].want==2 and opened("DRUID",3,2).name=="Default" and opened("MAGE",1).name=="Default")
assert(db.picks["DRUID/Gone/Standard"].food==5 and db.picks[KEY]==nil and TomzopoToolsConsumablesCharDB.wants==nil and con.Recommended(con.Classes.DRUID[1].versions[1]).picks.flask[1].want==nil)
-- another character: the same picks, and a list of their own only for other amounts
TomzopoToolsConsumablesCharDB={}; login(); assert(#con.MyLists("DRUID","Balance")==1 and opened("DRUID",1)==l and opened("DRUID",3).name=="Default")
TomzopoToolsConsumablesCharDB={wants={[KEY]={flask=5}}}; login(); assert(#con.MyLists("DRUID","Balance")==1 and opened("DRUID",1)==l)
TomzopoToolsConsumablesCharDB={wants={[KEY]={flask=7}}}; login(); assert(opened("DRUID",1).name=="My Consumables 2" and opened("DRUID",1).picks.flask[1].want==7 and l.picks.flask[1].want==5)
TomzopoToolsConsumablesDB,TomzopoToolsConsumablesCharDB=nil,nil; login(); db=TomzopoToolsConsumablesDB; local char=TomzopoToolsConsumablesCharDB; said={}

-- each tab has its own lists in the same dropdown
TomzopoTools_Toggle(); local f=TomzopoToolsFrame; local gearTab,conTab=f.pages.gear,f.pages.consumes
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
local function rows() local t={}; for _,l in ipairs({b.rows,b.provided}) do for _,r in ipairs(l.rows) do if r:IsShown() then t[#t+1]=r.list and (r.selected and "*" or "")..r.name.__text or "= "..r.title.__text end end end; return table.concat(t,",") end
local function is(text) assert(rows()==text,rows().." instead of "..text) end
local function line(name) for _,l in ipairs({b.rows,b.provided}) do for _,r in ipairs(l.rows) do if r:IsShown() and (r.list and r.name.__text==name or r.heading==name) then return r end end end; error("no row "..name) end
local function options(name) local o=line(name).options; o.__s.OnClick(o) end
is("= My Lists,*Raid,Cheap,= Recommended,Default"); assert(line("Raid").source.__text:find("^0 / %d+ ready$") and line("Default").source.__text:find("ready, from WowSims$"),line("Default").source.__text)
options("Raid"); assert(menu.Duplicate and menu["Move to"] and not menu["Linked consumables"],"only gear lists link")
tab(gearTab); assert(b:IsShown() and b.__title=="Gear Lists"); is("= My Lists,= Recommended,*Tier 1,Pre-Raid")
-- sections are each tab's own
b.section.__s.OnClick(b.section); accept("Gear only"); assert(rows():find("Gear only")); tab(conTab); assert(not rows():find("Gear only")); tab(gearTab)

-- a gear list linked to a consumable list opens it too; others leave it as it is
local function gearList(name) ns.NewList("DRUID","Balance",name); core.Refresh(); return ns.MyLists("DRUID","Balance")[#ns.MyLists("DRUID","Balance")] end
local one,two=gearList("One"),gearList("Two"); local function now() return char.list[KEY] end
options("Tier 1"); assert(not menu["Linked consumables"]); options("One"); assert(table.concat(menu["Linked consumables"].order,",")=="*None,Recommended,Raid,Cheap" and not menu["Share with its consumables"]); menu["Linked consumables"].Cheap()
assert(one.link==raid.id+1 and now()=="#"..raid.id,"it isn't open, so nothing should change"); assert(line("One").tags.__text:find("INV_Potion_41") and line("Two").tags.__text=="")
line("One").__s.OnEnter(line("One")); click(line("One")); assert(now()=="#"..one.link); tab(conTab); assert(f.lists.__text:find("Cheap"))
-- others can be picked after, which showing the window again doesn't undo; an unlinked list changes nothing
lists().Raid(); f:Hide(); TomzopoTools_Toggle(); core.Select("DRUID","Balance"); assert(f.lists.__text:find("Raid")); tab(gearTab); lists().Two(); assert(now()=="#"..raid.id); lists().One(); assert(now()=="#"..one.link)
options("One"); menu["Linked consumables"].Recommended(); assert(one.link=="recommended" and now()=="recommended","linking the open list should open it")
options("One"); menu.Duplicate(); accept("Three"); local three=ns.MyLists("DRUID","Balance")[3]; assert(three.link=="recommended"); options("Three"); menu["Linked consumables"].Raid(); assert(now()=="#"..raid.id)
options("Three"); menu["Linked consumables"].None(); assert(three.link==nil and now()=="#"..raid.id); options("One"); menu["Linked consumables"].Raid(); options("Two"); menu["Linked consumables"].Raid(); assert(one.link==two.link,"two can share one")

-- shared with its consumables, both come back, linked to each other
options("One"); menu.Share(); assert(not dialog.data:find("+",1,true)); options("One"); menu["Share with its consumables"](); local text=dialog.data; assert(text:find("^TZT1!.*%+TZC1!") and not text:find("[|%s]"),text)
local gears,cons=#ns.MyLists("DRUID","Balance"),#con.MyLists("DRUID","Balance"); local function import(t) said={}; local i=b.rows.rows[1].import; i.__s.OnClick(i); accept(t) end
import(text); local g,c=ns.MyLists("DRUID","Balance")[gears+1],con.MyLists("DRUID","Balance")[cons+1]; assert(#said==2 and g.name=="One 2" and c.name=="Raid 2" and g.link==c.id and now()=="#"..c.id and line("One 2").selected and c.picks.flask[1].id==other and c.picks.flask[1].want==4)
-- all of it or nothing
import(text:sub(1,-3)); assert(#said==1 and said[1]:find("missing or changed") and #ns.MyLists("DRUID","Balance")==gears+1); import(""); assert(said[1]:find("isn't a list")); import("TZX1!x"); assert(#said==1 and said[1]:find("turned off"))
-- consumables on their own open on their tab, whichever one they're pasted on
import((text:match("%+(.*)$"))); assert(f.consumes:IsShown() and f.lists.__text:find("Raid 3") and TomzopoToolsCharDB.page=="consumes")
-- odd values from others are left out
do local function sign(body) local a,b=1,0; for i=1,#body do a=(a+body:byte(i))%65521; b=(b+a)%65521 end; return body..("!%04X%04X"):format(b,a) end
  local r=assert(con.ReadList(sign("TZC1!DRUID!Balance!x!t:H!cflask:"..other..":99999,"..other..":1,1:1!cNope:"..other..":1!cfood:13510:1!cmh_imbue:x"))); assert(r.list.tags.H and #r.list.picks.flask==1 and r.list.picks.flask[1].want==9999); local n=0; for _ in pairs(r.list.picks) do n=n+1 end; assert(n==1,n)
  assert(con.ReadList(text)==nil and ns.ReadList(text:match("%+(.*)$"))==nil,"the other kind of list") end
-- every recommended list survives being shared
for class,specs in pairs(con.Classes) do for _,sp in ipairs(specs) do for _,v in ipairs(sp.versions) do local from=con.Recommended(v); local read=assert(con.ReadList(con.ExportList(class,sp.name,from)))
  for slot,picks in pairs(from.picks) do assert(read.list.picks[slot][1].id==picks[1].id,slot) end end end end

-- deleting a list takes it out of the links, and what's open goes back to the recommended one
lists().Raid(); options("Raid"); menu.Delete(); accept(); assert(f.lists.__text:find("Default") and not rows():find("Raid,")); tab(gearTab); assert(line("Two").tags.__text=="" and ns.MyLists("DRUID","Balance")[2].link==raid.id); lists().Two(); assert(f.lists.__text:find("Two"))
-- a blank one has every recommended slot in view, to fill
tab(conTab); local a=line("My Lists").add; a.__s.OnClick(a); accept("Empty"); assert(row("flask").entry.id==nil and line("Empty").source.__text=="Blank" and f.progress.text.__text:find("^Blank"))
click(row("flask")); click(row("flask",other)); assert(row("flask").entry.id==other and f.progress.text.__text=="0 / 1 ready")

-- beside the sheet, in the one dropdown for lists and versions
f:Hide(); CharacterFrame=new("f"); CharacterFrame.__shown=true; CharacterFrame.__w=540; for _,x in ipairs(frames) do if x.__ev and x.__ev.PLAYER_ENTERING_WORLD then x.__s.OnEvent(x,"PLAYER_ENTERING_WORLD") end end; flush()
core.Select("DRUID","Feral Bear"); local function sheet() return build(f.dropdown.__gen) end; assert(f.dropdown.__text=="Bear: Default" and not f.lists:IsShown() and table.concat(sheet().order,",")=="= Recommended: Bear,*Default,= Recommended: Hybrid,Default,Manage lists...",f.dropdown.__text)
click(row("Strength"),"RightButton"); menu["Clear slot"](); accept("Tank"); assert(f.dropdown.__text=="Tank" and row("Strength").entry.id==nil)
print=oldPrint; print("consumable lists checked")
