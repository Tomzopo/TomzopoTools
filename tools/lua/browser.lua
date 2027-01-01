-- the list browser, through its own controls, with the provided lists locked as players have them
local said={}; local oldPrint=print; print=function(t) said[#said+1]=t end
TomzopoToolsGearDB={custom={["DRUID/Balance/Standard/BiS"]={[1]=901}}}; equip=setmetatable({},{__index=function() return "INVTYPE_HEAD" end})
-- menus with everything in them: a flat table of text to what it does, and submenus under their text
local function build(gen) local out={order={},checked={}}
  local function root(into) return {CreateTitle=function(_,t) into.order[#into.order+1]="= "..t end,CreateDivider=function() into.order[#into.order+1]="-" end,
    CreateCheckbox=function(_,t,isSel,fn) into.order[#into.order+1]=t; out[t],out.checked[t]=fn,isSel() end,
    CreateRadio=function(_,t,isSel,fn) t=t:gsub("^|T.-|t ",""); into[t]=fn; into.order[#into.order+1]=(isSel() and "*" or "")..t end,
    CreateButton=function(_,t,fn) t=t:gsub("^|%a.-|[ta] ",""); into.order[#into.order+1]=t; if fn then into[t]=fn else into[t]={order={}}; return root(into[t]) end end} end
  gen(nil,root(out)); return out end
local menu; MenuUtil.CreateContextMenu=function(_,gen) menu=build(gen) end
local dialog; StaticPopup_Show=function(which,a,b,data) local box={GetText=function(s) return s.t end,SetText=function(s,t) s.t=t end,HighlightText=function() end,SetFocus=function() end,SetCursorPosition=function() end}
  dialog={which=which,title=a,data=data,editBox=box}; local d=StaticPopupDialogs[which]; if d.OnShow then d.OnShow(dialog,data) end; return dialog end
StaticPopup_Hide=function() end
local function accept(text) local d=dialog; dialog=nil; if text then d.editBox.t=text end; StaticPopupDialogs[d.which].OnAccept(d,d.data) end
login(); local db,char=TomzopoToolsGearDB,TomzopoToolsGearCharDB; local place=TomzopoToolsDB
-- changes from before become a list on login, and the player is told
assert(#said==1 and said[1]:find("lists of your own") and next(db.custom)==nil and ns.MyLists("DRUID","Balance")[1].name=="My Tier 1")
TomzopoTools_Toggle(); local f=TomzopoToolsFrame
local function lists() return build(f.lists.__gen) end
local function first() for _,r in ipairs(f.rows.rows) do if r.entry and r.entry.slot==1 then return r.entry.id end end end
assert(table.concat(lists().order,",")=="= My Lists,My Tier 1,= Recommended,*Tier 1,Pre-Raid,-,Manage lists...",table.concat(lists().order,",")); assert(first()==278457)
lists()["My Tier 1"](); assert(first()==901 and f.lists.__text:find("My Tier 1") and char.list.last=="#1" and lists().order[2]=="*My Tier 1")
-- a provided list can't be changed, only copied: Edit offers that, and the copy opens in edit mode
lists()["Tier 1"](); said={}; cursor=902; f.rows.rows[1].__s.OnReceiveDrag(f.rows.rows[1]); assert(cursor==902 and first()==278457 and said[1]:find("make your own copy")); cursor=nil
f.editButton.__s.OnClick(f.editButton); assert(not f.flyout.editing and dialog.which=="TOMZOPOTOOLS_LIST_NAME" and dialog.editBox.t=="My Tier 1"); accept("Raid")
assert(f.flyout.editing and f.lists.__text:find("Raid") and first()==278457); cursor=902; f.rows.rows[1].__s.OnReceiveDrag(f.rows.rows[1]); assert(first()==902)
lists()["Tier 1"](); assert(not f.flyout.editing and first()==278457,"the copy's change got into the provided list"); lists()["Raid"](); assert(first()==902 and not f.flyout.editing)
-- the browser: open, with every list in its place
local wide=UIParent.__r; UIParent.__r=600; lists()["Manage lists..."](); local b=TomzopoToolsListsFrame; assert(b:IsShown() and b.spec.__text:find("Balance "..core.ClassName("DRUID"),1,true) and b.attach.__text=="Attach" and b.__pt[1]=="CENTER","without room it should start popped out"); assert(f.browse.__text:find("PrevPage"),"open, the arrow should point back")
-- the Manage lists button closes and opens it, and its class and spec are the main window's
f.browse.__s.OnEnter(f.browse); f.browse.__s.OnLeave(f.browse); f.browse.__s.OnClick(f.browse); assert(not b:IsShown() and f.browse.__text:find("NextPage")); f.browse.__s.OnClick(f.browse); assert(b:IsShown())
do local m=specMenu(b.spec); assert(#m==9); for _,c in ipairs(m) do if c.name:lower():find("classicon_mage") then c[2].pick(); assert(c.isSel() and c[2].isSel()) end end
 assert(core.selected.class=="MAGE" and b.spec.__text:find("Fire "..core.ClassName("MAGE"),1,true) and f.specDropdown.__text==b.spec.__text); core.Select("DRUID","Balance"); lists()["Raid"](); assert(b.spec.__text:find("Balance",1,true)) end
local function rows() local t={}; for _,l in ipairs({b.rows,b.provided}) do for _,r in ipairs(l.rows) do if r:IsShown() then t[#t+1]=r.list and (r.selected and "*" or "")..r.name.__text or "= "..r.title.__text end end end; return table.concat(t,",") end
local function is(want) assert(rows()==want,rows().." instead of "..want) end
local function row(name) for _,l in ipairs({b.rows,b.provided}) do for _,r in ipairs(l.rows) do if r:IsShown() and (r.list and r.name.__text==name or r.heading==name) then return r end end end; error("no row "..name) end
local function options(name) local o=row(name).options; assert(o:IsShown()); o.__s.OnClick(o) end
local function import(name) local i=row(name).import; assert(i:IsShown()); i.__s.OnClick(i) end -- and its note icon
local function add(name) local a=row(name).add; assert(a:IsShown()); a.__s.OnClick(a) end -- the plus on a section
is("= My Lists,My Tier 1,*Raid,= Recommended,Tier 1,Pre-Raid"); assert(row("Raid").source.__text=="0 / 16 collected")
row("Pre-Raid").__s.OnClick(row("Pre-Raid"),"LeftButton"); assert(char.list.last=="PreBiS" and row("Pre-Raid").selected and not row("Raid").selected)
options("Tier 1"); assert(menu.Duplicate and menu.Share and not menu.Rename and not menu.Delete and row("Tier 1").source.__text:find("from WowSims$")); menu.Source(); assert(dialog.title=="Tier 1, from WowSims" and dialog.data:find("^https://www.wowsims.com/"),dialog.title)
-- each list's menu has whether it's shown in item tooltips, provided or the player's own, whichever is open
for _,name in ipairs({"Tier 1","My Tier 1"}) do local what="Show in item tooltips"; local function lines(id) return #itemTooltip(id) end; local id=name=="Tier 1" and 278457 or 901
 options(name); assert(menu.checked[what]==false and lines(id)==0,name); menu[what](); assert(lines(id)==1,name);  options(name); assert(menu.checked[what]==true); options("Pre-Raid"); assert(menu.checked[what]==false)
 options(name); menu[what](); assert(lines(id)==0 and next(db.tooltipLists)==nil) end
-- in groups, with lines between them
options("My Tier 1"); assert(table.concat(menu.order,",")=="= My Tier 1,Show in item tooltips,-,Name, icon and tags...,Move to,-,Duplicate,Share,-,Delete",table.concat(menu.order,","))
options("Tier 1"); assert(table.concat(menu.order,",")=="= Tier 1,Show in item tooltips,-,Duplicate,Share,-,Source",table.concat(menu.order,","))
-- headings of the player's own, and lists moved under them
assert(row("My Lists").movable and row("My Lists").line:IsShown()); b.section.__s.OnClick(b.section); accept("  PvP "); b.section.__s.OnClick(b.section); accept("Raids"); is("= My Lists,My Tier 1,Raid,= PvP,= Raids,= Recommended,Tier 1,*Pre-Raid")
options("Raid"); menu["Move to"].Raids(); options("My Tier 1"); menu["Move to"]["New section..."](); accept("Old"); is("= My Lists,= PvP,= Raids,Raid,= Old,My Tier 1,= Recommended,Tier 1,*Pre-Raid")
assert(table.concat(lists().order,",")=="= Raids,Raid,= Old,My Tier 1,= Recommended,Tier 1,*Pre-Raid,-,Manage lists...","the dropdown should have the headings that have lists")
options("PvP"); menu["New list..."](); accept("Duels"); assert(f.flyout.editing and row("Duels").selected and row("Duels").source.__text=="Blank")
mouse={100,100}; b.rows.IsMouseOver=function() return true end
-- over: the row it's dropped on, in its upper half unless lower
local function drag(name,over,lower) local r,o=row(name),over and row(over); assert(r.movable and r.grip.arrows[1]:IsShown()); r.__s.OnDragStart(r); assert(r.__alpha==0.4)
  if o then o.IsMouseOver=function() return true end; o.GetCenter=function() return 0,lower and 200 or 50 end end; r.__s.OnDragStop(r); if o then o.IsMouseOver,o.GetCenter=nil,nil end
  for _,x in ipairs(b.rows.rows) do assert(x.__alpha==nil or x.__alpha==1,"still faded") end end
options("PvP"); assert(not menu["Move up"]); assert(not row("Tier 1").movable and not row("Tier 1").add:IsShown() and not row("Duels").add:IsShown())
local was=rows(); drag("PvP"); drag("PvP","PvP"); drag("PvP","Tier 1"); assert(rows()==was,"dropped where it can't go")
drag("PvP","Raid"); is("= My Lists,= Raids,Raid,= PvP,*Duels,= Old,My Tier 1,= Recommended,Tier 1,Pre-Raid"); drag("Old","Raids"); is("= My Lists,= Old,My Tier 1,= Raids,Raid,= PvP,*Duels,= Recommended,Tier 1,Pre-Raid"); drag("Old","PvP")
options("Raids"); menu.Rename(); accept("Hyjal"); options("My Tier 1"); menu["Move to"]["My Lists"](); options("Old"); menu.Delete(); assert(dialog==nil,"an empty heading needs no asking"); is("= My Lists,My Tier 1,= Hyjal,Raid,= PvP,*Duels,= Recommended,Tier 1,Pre-Raid")
options("Hyjal"); menu.Rename(); accept("PvP"); is("= My Lists,My Tier 1,= PvP,Raid,*Duels,= Recommended,Tier 1,Pre-Raid"); drag("Duels","Raid"); is("= My Lists,My Tier 1,= PvP,*Duels,Raid,= Recommended,Tier 1,Pre-Raid")
-- dragged under a row, to another heading, onto a heading, and to the lists without one
drag("Duels","Raid",true); is("= My Lists,My Tier 1,= PvP,Raid,*Duels,= Recommended,Tier 1,Pre-Raid"); drag("My Tier 1","Duels"); is("= My Lists,= PvP,Raid,My Tier 1,*Duels,= Recommended,Tier 1,Pre-Raid")
drag("Duels","PvP"); is("= My Lists,= PvP,*Duels,Raid,My Tier 1,= Recommended,Tier 1,Pre-Raid"); drag("My Tier 1","My Lists")
is("= My Lists,My Tier 1,= PvP,*Duels,Raid,= Recommended,Tier 1,Pre-Raid")
-- My Lists is a heading like any other: it can move and be renamed, and goes with its lists once that's confirmed. With none left, a new list brings it back
drag("My Lists","PvP"); is("= PvP,*Duels,Raid,= My Lists,My Tier 1,= Recommended,Tier 1,Pre-Raid"); options("My Lists"); menu.Rename(); accept("Mine"); assert(row("Mine") and ns.Headings("DRUID","Balance")[2]=="Mine")
drag("Mine","PvP"); options("Mine"); menu.Rename(); accept("My Lists"); is("= My Lists,My Tier 1,= PvP,*Duels,Raid,= Recommended,Tier 1,Pre-Raid")
do local was=core.selected.spec.name; core.Select("DRUID","Restoration"); add("My Lists"); accept("Heal"); options("My Lists"); menu.Delete(); assert(dialog.title=="My Lists and the list under it"); is("= My Lists,*Heal,= Recommended,Tier 1,Pre-Raid"); accept()
 is("= Recommended,*Tier 1,Pre-Raid"); core.Select("DRUID","Balance"); core.Select("DRUID","Restoration"); is("= Recommended,*Tier 1,Pre-Raid"); f.editButton.__s.OnClick(f.editButton); accept(); is("= My Lists,*My Tier 1,= Recommended,Tier 1,Pre-Raid"); core.Select("DRUID",was); row("Duels").__s.OnClick(row("Duels"),"LeftButton") end
-- a list's name, icon and tags
-- a stand-in for the game's icon selector, which the editor is made from. Its own OnShow and OnHide must never run: they'd taint the action buttons
IconSelectorPopupFrameIconFilterTypes={All=1}; IconDataProviderExtraType={Equipment=3}; local providers=0
IconDataProviderMixin={GetIconByIndex=function(_,i) return 1000+i end,GetNumIcons=function() return 200 end,Release=function() providers=providers-1 end}
CreateAndInitFromMixin=function(m,kind) assert(kind==3); providers=providers+1; return setmetatable({},{__index=m}) end
do local plain=CreateFrame; CreateFrame=function(kind,name,parent,template) local o=plain(kind,name,parent,template); if template~="IconSelectorPopupFrameTemplate" then return o end
  assert(parent and not parent:IsShown(),"made in view, its OnShow would run"); local function bad() error("the template's own script ran") end; o.__s.OnShow,o.__s.OnHide=bad,bad
  local icon,box,sel=new("b"),new("e"),new("f"); icon.SetIconTexture=function(s,t) s.t=t end; icon.GetIconTexture=function(s) return s.t end; icon.SetIconSelector,box.SetIconSelector=function() end,function(s,x) s.owner=x end
  o.BorderBox=new("f"); o.BorderBox.EditBoxHeaderText=new("fs"); o.BorderBox.IconSelectorEditBox=box; o.BorderBox.SelectedIconArea={SelectedIconButton=icon,SelectedIconText={SelectedIconDescription=new("fs")}}; o.BorderBox.SelectedIconArea.SelectedIconText.SelectedIconDescription.SetFontObject=function() end
  o.IconSelector=sel; sel.SetSelectedIndex=function(s,i) s.at=i end; sel.SetSelectionsDataProvider=function(s,get,count) s.get,s.count=get,count end; sel.ScrollToSelectedIndex=function() end; sel.SetSelectedCallback=function(s,fn) s.picked=fn end
  o.UpdateStateFromCursorType,o.SetSelectedIconText=function() end,function() end; o.SetIconFilter=function(s,x) assert(x==1 and s.iconDataProvider) end
  o.GetIconByIndex=function(s,i) return s.iconDataProvider:GetIconByIndex(i) end; o.GetNumIcons=function(s) return s.iconDataProvider:GetNumIcons() end; o.GetIndexOfIcon=function(_,t) return tonumber(t) and t-1000 end; return o end end
local function editList(name) options(name); menu["Name, icon and tags..."](); local e=TomzopoToolsListEditor; assert(e:IsShown() and providers==1); return e,e.BorderBox.IconSelectorEditBox end
do local e,name=editList("Duels"); local function pick(i) e.IconSelector.picked(i,e.IconSelector.get(i)) end; local function tags() for _,t in ipairs({"T","P","H","H"}) do e.tags[t].__s.OnClick(e.tags[t]) end end
 assert(name.__text=="Duels" and name.owner==e and e.IconSelector.count()==200 and e.BorderBox.EditBoxHeaderText.__text=="List name:"); pick(7); tags(); e:CancelButton_OnClick(); assert(not e:IsShown() and providers==0 and row("Duels").icon.__tex~=1007 and row("Duels").tags.__text=="","Cancel saved it")
 editList("Duels"); assert(not e.tags.T.on); pick(7); tags(); name:SetText("Arena"); e:OkayButton_OnClick(); assert(not e:IsShown() and providers==0)
 local a=row("Arena"); assert(a.icon.__tex==1007 and a.tags.__text=="Tank PvP" and f.lists.__text:find("|T1007:",1,true),a.tags.__text)
 options("Arena"); menu.Share(); local text=dialog.data; local read=ns.ReadList(text); assert(read.list.icon==1007 and read.list.tags.T and read.list.tags.P and not read.list.tags.H and text:find("!i:1007!t:TP!",1,true))
 options("Arena"); menu.Duplicate(); accept(); assert(row("Arena copy").icon.__tex==1007 and row("Arena copy").tags.__text=="Tank PvP"); options("Arena copy"); menu.Delete(); accept()
 editList("Arena"); assert(e.tags.P.on and not e.tags.H.on and e.IconSelector.at==7); name:SetText("Duels"); e:OkayButton_OnClick(); assert(row("Duels")) end
-- renaming keeps what was changed and the dropdown's text; an empty name changes nothing
row("Raid").__s.OnClick(row("Raid"),"LeftButton"); local function rename(name,to) local e,box=editList(name); box:SetText(to); e:OkayButton_OnClick(); return e end
rename("Raid","BiS"); assert(first()==902 and f.lists.__text:find("|t BiS$"),f.lists.__text); local e=rename("BiS","  "); assert(row("BiS") and e:IsShown()); e:Hide()
-- sharing has the changes, and importing opens it; beside that, a broken one only says so
options("BiS"); menu.Share(); assert(dialog.which=="TOMZOPOTOOLS_LINK"); local text=dialog.data; assert(text:find("1:902:",1,true))
import("My Lists"); accept(text); assert(row("BiS 2").selected and first()==902); import("My Lists"); said={}; accept("nonsense"); assert(#said==1 and said[1]:find("isn't a list"))
import("My Lists"); accept((ns.ExportList("MAGE","Fire",{name="Burn",items={[1]=5}}))); assert(b.spec.__text:find("Fire "..core.ClassName("MAGE"),1,true) and row("Burn").selected and char.list.last:find("^#")); assert(rows():find("^= My Lists,%*Burn,"))
core.Select("DRUID","Balance"); assert(rows():find("BiS 2") and not rows():find("Burn"))
-- it goes in the section whose icon was clicked
import("PvP"); accept(text); do local mine=ns.MyLists("DRUID","Balance"); local l=mine[#mine]; assert(l.heading=="PvP" and row(l.name).group=="PvP" and row(l.name).selected); options(l.name); menu.Delete(); accept() end
-- the provided lists are in a pane of their own at the foot, without that icon
for _,r in ipairs(b.rows.rows) do assert(not r:IsShown() or r.group,"a provided list among the player's") end
do local r=b.provided.rows[1]; assert(r.title.__text=="Recommended" and not r.import:IsShown() and b.providedPane.__h==3*core.TALL_ROW_H+20) end
-- there's room for a scroll bar only while there's something to scroll
do b.rows.__h,b.provided.__h=5000,5000; core.DrawBrowser(); assert(b.right==-10); b.rows.__h=20; core.DrawBrowser(); assert(b.right==-24 and b.provided.__pt[2]==-24); b.rows.__h,b.provided.__h=5000,5000; core.DrawBrowser(); assert(b.right==-10) end
-- a copy of a copy, and deleting the open one goes back to the first list and takes its changes along
row("BiS").__s.OnClick(row("BiS"),"LeftButton"); options("BiS"); menu.Duplicate(); assert(dialog.editBox.t=="BiS copy"); accept(); assert(first()==902 and row("BiS copy").selected and ns.MyLists("DRUID","Balance")[5].heading=="PvP")
row("BiS").__s.OnClick(row("BiS"),"LeftButton"); assert(next(db.custom)); options("BiS"); menu.Delete(); assert(dialog.title=="BiS"); accept(); assert(next(db.custom)==nil and first()==278457 and char.list.last=="BiS" and row("Tier 1").selected and not rows():find("BiS,"))
-- it attaches to the window's side, pops out again, and closes only when it's closed itself
do UIParent.__r=2000; f.__r,f.__l=1000,16; assert(place.browserAttached==nil); core.ApplyLayout(); assert(b.__pt[2]==f and b.attach.__text=="Pop out" and f.browse.__text:find("PrevPage"),"with room it should fold out of the window")
 f.__r,f.__l=1900,920; core.ApplyLayout(); assert(b.__pt[1]=="TOPRIGHT" and f.browse.__text:find("NextPage"),"on the left, the arrow should point the other way"); f.browse.__s.OnClick(f.browse); assert(f.browse.__text:find("PrevPage")); f.browse.__s.OnClick(f.browse)
 f.__r,f.__l=1000,16; core.ApplyLayout(); b.attach.__s.OnClick(b.attach); assert(place.browserAttached==false and b.attach.__text=="Attach" and b.__pt[1]=="CENTER"); UIParent.__r=wide end
f.__r,f.__l=1000,16; b.attach.__s.OnClick(b.attach); assert(place.browserAttached and b.attach.__text=="Pop out" and b.__pt[1]=="TOPLEFT" and b.__pt[2]==f and b.__h==f.__h and f.pages.gear.__pt[2]==b,"the tabs should be on its edge")
f.__r,f.__l=1900,920; core.ApplyLayout(); assert(b.__pt[1]=="TOPRIGHT" and f.pages.gear.__pt[2]==f,"no room on the right"); f.__r,f.__l=1000,16; core.ApplyLayout(); assert(f.pages.gear.__pt[2]==b); b:Hide(); assert(f.pages.gear.__pt[2]==f,"closed, it kept the tabs"); core.OpenBrowser(); b.attach.__s.OnClick(b.attach); assert(not place.browserAttached and b.__pt[1]=="CENTER")
b.__s.OnDragStop(b); assert(place.browserPos)
b:Hide(); core.PlaceBrowser(); assert(not b:IsShown(),"closed, it came back")
-- on the sheet, where one dropdown picks version and list, the player's lists come once, before the first version's
core.Select("DRUID","Feral Bear"); ns.NewList("DRUID","Feral Bear","Tank"); local docked=core.Docked; f:Hide()
CharacterFrame=new("f"); CharacterFrame.__shown=true; CharacterFrame.__w=540; for _,x in ipairs(frames) do if x.__ev and x.__ev.PLAYER_ENTERING_WORLD then x.__s.OnEvent(x,"PLAYER_ENTERING_WORLD") end end; flush()
core.Select("DRUID","Feral Bear"); local order=table.concat(build(f.dropdown.__gen).order,","); assert(order=="= My Lists,Tank,= Recommended: Bear,*Default,= Recommended: Hybrid,Default,-,Manage lists...",order)
build(f.dropdown.__gen).Tank(); assert(f.dropdown.__text=="Tank" and char.list.sheet:find("^#"),f.dropdown.__text)
print=oldPrint; print("list browser checked")
