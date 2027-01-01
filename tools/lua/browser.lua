-- the list browser, through its own controls, with the provided lists locked as players have them
local said={}; local oldPrint=print; print=function(t) said[#said+1]=t end
TomzopoToolsGearDB={custom={["DRUID/Balance/Standard/BiS"]={[1]=901}}}; equip=setmetatable({},{__index=function() return "INVTYPE_HEAD" end})
-- menus with everything in them: a flat table of text to what it does, and submenus under their text
local function build(gen) local out={order={},checked={}}
  local function root(into) return {CreateTitle=function(_,t) into.order[#into.order+1]="= "..t end,CreateDivider=function() into.order[#into.order+1]="-" end,
    CreateCheckbox=function(_,t,isSel,fn) assert(t:find("^|%a"),"no icon: "..t); t=words(t); into.order[#into.order+1]=t; out[t],out.checked[t]=fn,isSel() end,
    CreateRadio=function(_,t,isSel,fn) t=t:gsub("^|T.-|t ",""); into.order[#into.order+1]=(isSel() and "*" or "")..t; if fn then into[t]=fn else into[t]={order={}}; return root(into[t]) end end,
    CreateButton=function(_,t,fn) assert(t:find("^|%a"),"no icon: "..t); t=t:gsub("^|%a.-|[ta] ",""); into.order[#into.order+1]=t; if fn then into[t]=fn else into[t]={order={}}; return root(into[t]) end end} end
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
assert(table.concat(lists().order,",")=="= My Lists,*My Tier 1,= Recommended,Tier 1,Pre-Raid,-,Manage lists...",table.concat(lists().order,",")); assert(first()==901); lists()["Tier 1"](); assert(first()==278457)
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
-- a list's only build, in a row under it unless it's folded, is left out here, and a * on the list says that it's lit; one() is that row. A + is a folded list
local function rows() local t={}; for _,l in ipairs({b.rows,b.provided}) do for i,r in ipairs(l.rows) do if r:IsShown() then local up,down=l.rows[i-1],l.rows[i+1]
  assert(r.fold:IsShown()==(r.part=="list" or r.title.__text=="Recommended")); if r.part=="list" then local has=down~=nil and down:IsShown() and down.part=="build"; assert(has==not r.folded,"a list without its builds, or folded with them"); assert(r.folded or not r.selected) end
  if not (r.part=="build" and up.part=="list" and up.count==1) then t[#t+1]=r.list and (r.folded and "+" or "")..((r.selected or r.part=="list" and r.count==1 and not r.folded and down.selected) and "*" or "")..r.name.__text or "= "..(r.folded and "+" or "")..r.title.__text end end end end; return table.concat(t,",") end
local function is(want) assert(rows()==want,rows().." instead of "..want) end
local function row(name) for _,l in ipairs({b.rows,b.provided}) do for _,r in ipairs(l.rows) do if r:IsShown() and (r.list and r.name.__text==name or r.heading==name) then return r end end end; error("no row "..name) end
local function one(name) for _,l in ipairs({b.rows,b.provided}) do for i,r in ipairs(l.rows) do if r:IsShown() and r.part=="list" and r.name.__text==name then assert(r.count==1 and not r.folded); return l.rows[i+1] end end end; error("no list "..name) end
-- a list's menu, with what its only build's has besides that
local function options(name) local r=row(name); local of; if r.count==1 then local o=one(name).options; assert(o:IsShown()); o.__s.OnClick(o); of=menu end
 assert(r.options:IsShown()); r.options.__s.OnClick(r.options); if of then setmetatable(menu,{__index=of}); menu.build=of end end
local function fold(name) local a=row(name).fold; assert(a:IsShown()); a.__s.OnEnter(a); a.__s.OnClick(a) end -- and the minus or plus that hides and shows its builds
local function import(name) local i=row(name).import; assert(i:IsShown()); i.__s.OnClick(i) end -- and its note icon
local function add(name) local a=row(name).add; assert(a:IsShown()); a.__s.OnClick(a) end -- the plus on a section
is("= My Lists,My Tier 1,*Raid,= Recommended,Tier 1,Pre-Raid"); assert(one("Raid").source.__text=="0 / 16 collected" and one("Raid").name.__text=="Standard" and row("Raid").source.__text=="1 build" and row("Tier 1").source.__text=="1 build, from WowSims")
row("Pre-Raid").__s.OnClick(row("Pre-Raid"),"LeftButton"); assert(char.list.last=="PreBiS" and one("Pre-Raid").selected and not one("Raid").selected)
-- folded, a list's only build is hidden too. The list is lit for it, if it's the open one, and keeps its menu
do local open=rows(); fold("Raid"); is("= My Lists,My Tier 1,+Raid,= Recommended,Tier 1,*Pre-Raid"); fold("Pre-Raid"); is("= My Lists,My Tier 1,+Raid,= Recommended,Tier 1,+*Pre-Raid"); assert(char.list.last=="PreBiS","the arrow opened a list")
 row("Raid").__s.OnClick(row("Raid"),"LeftButton"); is("= My Lists,My Tier 1,+*Raid,= Recommended,Tier 1,+Pre-Raid"); row("Raid").options.__s.OnClick(row("Raid").options); assert(menu["Move to"] and menu.Duplicate)
 row("Pre-Raid").__s.OnClick(row("Pre-Raid"),"LeftButton"); fold("Raid"); fold("Pre-Raid"); is(open); assert(next(place.folded.gear)==nil) end
for name,gold in pairs({["Pre-Raid"]=true,Raid=false}) do local r=one(name); r.__s.OnEnter(r); assert(r.glow:IsShown()==gold,"only the open list glows"); r.__s.OnLeave(r); assert(not r.glow:IsShown()) end
options("Tier 1"); assert(menu.Duplicate and not menu.Share and not menu.build.Share and not menu.Rename and not menu.Delete and row("Tier 1").source.__text:find("from WowSims$")); menu.Source(); assert(dialog.title=="Tier 1, from WowSims" and dialog.data:find("^https://www.wowsims.com/"),dialog.title)
-- each list's menu has whether it's shown in item tooltips, provided or the player's own, whichever is open
for _,name in ipairs({"Tier 1","My Tier 1"}) do local what="Track in item tooltips"; local function lines(id) return #itemTooltip(id) end; local id=name=="Tier 1" and 278457 or 901
 options(name); assert(menu.build.checked[what]==false and lines(id)==0,name); menu[what](); assert(lines(id)==1,name);  options(name); assert(menu.build.checked[what]==true); options("Pre-Raid"); assert(menu.build.checked[what]==false)
 options(name); menu[what](); assert(lines(id)==0 and next(TomzopoToolsGearCharDB.tooltipLists)==nil) end
-- and a pin on each build's row, like the star: grey, or lit while it's tracked, and a click turns it on or off. A folded list has it for its builds
for name,id in pairs({["Tier 1"]=278457,["My Tier 1"]=901}) do local t=one(name).track
 local function looks(tracked) assert(t:IsShown() and t.icon.__desat==not tracked and t.__pt[1]=="LEFT" and #itemTooltip(id)==(tracked and 1 or 0),name) end
 looks(false); assert(not row(name).track:IsShown()); local open=char.list.last; t.__s.OnEnter(t); t.__s.OnClick(t); looks(true); assert(char.list.last==open and one("Pre-Raid").track.icon.__desat); options(name); assert(menu.build.checked["Track in item tooltips"]==true)
 fold(name); local m=row(name).track; assert(m:IsShown() and not m.icon.__desat and m.__pt[1]=="RIGHT" and row(name).tracked=="Standard",tostring(row(name).tracked)); m.__s.OnEnter(m); m.__s.OnClick(m); assert(not row(name).folded and not row(name).track:IsShown())
 options(name); menu["Track in item tooltips"](); looks(false); fold(name); assert(not row(name).track:IsShown()); fold(name); assert(next(TomzopoToolsGearCharDB.tooltipLists)==nil) end
-- in groups, with lines between them
options("My Tier 1"); assert(table.concat(menu.order,",")=="= My Tier 1,Name, icon and tags...,Move to,New build,-,Duplicate,Share,-,Delete",table.concat(menu.order,",")); assert(table.concat(menu.build.order,",")=="= My Tier 1: Standard,Track in item tooltips,-,Name and icon...,-,Duplicate to,Share",table.concat(menu.build.order,","))
options("Tier 1"); assert(table.concat(menu.order,",")=="= Tier 1,Duplicate,-,Source",table.concat(menu.order,",")); assert(table.concat(menu.build.order,",")=="= Tier 1: Standard,Track in item tooltips,-,Duplicate to,-,Source",table.concat(menu.build.order,","))
-- headings of the player's own, and lists moved under them
assert(row("My Lists").movable and row("My Lists").line:IsShown()); b.section.__s.OnClick(b.section); accept("  PvP "); b.section.__s.OnClick(b.section); accept("Raids"); is("= My Lists,My Tier 1,Raid,= PvP,= Raids,= Recommended,Tier 1,*Pre-Raid")
options("Raid"); menu["Move to"].Raids(); options("My Tier 1"); menu["Move to"]["New section..."](); accept("Old"); is("= My Lists,= PvP,= Raids,Raid,= Old,My Tier 1,= Recommended,Tier 1,*Pre-Raid")
assert(table.concat(lists().order,",")=="= Raids,Raid,= Old,My Tier 1,= Recommended,Tier 1,*Pre-Raid,-,Manage lists...","the dropdown should have the headings that have lists")
options("PvP"); menu["New list..."](); accept("Duels"); assert(f.flyout.editing and one("Duels").selected and one("Duels").source.__text=="Blank")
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
import("My Lists"); accept(text); assert(one("BiS 2").selected and first()==902); import("My Lists"); said={}; accept("nonsense"); assert(#said==1 and said[1]:find("isn't a list"))
import("My Lists"); accept((ns.ExportList("MAGE","Fire",{name="Burn",items={[1]=5}}))); assert(b.spec.__text:find("Fire "..core.ClassName("MAGE"),1,true) and one("Burn").selected and char.list.last:find("^#")); assert(rows():find("^= My Lists,%*Burn,"))
core.Select("DRUID","Balance"); assert(rows():find("BiS 2") and not rows():find("Burn"))
-- it goes in the section whose icon was clicked
import("PvP"); accept(text); do local mine=ns.MyLists("DRUID","Balance"); local l=mine[#mine]; assert(l.heading=="PvP" and row(l.name).group=="PvP" and one(l.name).selected); options(l.name); menu.Delete(); accept() end
-- the provided lists are in a pane of their own at the foot, without that icon
for _,r in ipairs(b.rows.rows) do assert(not r:IsShown() or r.group,"a provided list among the player's") end
do local r=b.provided.rows[1]; assert(r.title.__text=="Recommended" and not r.import:IsShown() and b.providedPane.__h==3*core.TALL_ROW_H+2*core.ROW_H+20) end
-- the divider over it is dragged to give either pane more room, and is kept; dragged all the way back up, the pane is sized by itself again
do local s,pane,at=b.split,b.providedPane,mouse; local full,least,was=pane.__h,2*core.TALL_ROW_H+20,b.__h; b.__h=700; core.DrawBrowser(); assert(s:IsShown() and pane.__h==full and core.TALL_ROW_H*3+20<full)
 local function pull(by) mouse={100,100}; s.__s.OnEnter(s); s.__s.OnMouseDown(s,"LeftButton"); mouse={100,100+by}; s.__s.OnUpdate(s); s.__s.OnMouseUp(s,"LeftButton"); assert(not s.__s.OnUpdate,"still follows the cursor") end
 pull(-10); assert(pane.__h==full-10 and TomzopoToolsDB.recommendedHeight==full-10); core.DrawBrowser(); assert(pane.__h==full-10,"not kept"); pull(-900); assert(pane.__h==least)
 b.provided.rows[1].fold.__s.OnClick(b.provided.rows[1].fold); assert(pane.__h==core.TALL_ROW_H+20,"folded, it's just the heading"); b.provided.rows[1].fold.__s.OnClick(b.provided.rows[1].fold); assert(pane.__h==least)
 pull(900); assert(pane.__h==full and TomzopoToolsDB.recommendedHeight==nil)
 -- without room for all of it, it can take more than it has by itself, but leaves the player's own two rows
 b.__h=62+34+2+full+least-5; core.DrawBrowser(); local auto=pane.__h; assert(auto<full-5); pull(900); assert(pane.__h==full-5 and TomzopoToolsDB.recommendedHeight==full-5)
 s.__s.OnMouseDown(s,"RightButton"); assert(not s.__s.OnUpdate); mouse=at; TomzopoToolsDB.recommendedHeight=nil; b.__h=was; core.DrawBrowser(); assert(pane.__h==full) end
-- the whole section folds too, down to its heading, on every spec's. The lists in it keep their own, and the open one stays open
do local open=rows(); local function section() local a=b.provided.rows[1].fold; a.__s.OnEnter(a); a.__s.OnClick(a) end; local mine=open:match("^(.*),= Recommended"); local last,tall=char.list.last,b.providedPane.__h
 fold("Pre-Raid"); section(); is(mine..",= +Recommended"); assert(b.providedPane.__h==core.TALL_ROW_H+20 and b.providedPane:IsShown() and char.list.last==last and place.folded.gear.recommended)
 core.Select("MAGE","Fire"); assert(b.provided.rows[1].folded and not b.provided.rows[2]:IsShown()); core.Select("DRUID","Balance"); lists()["Tier 1"](); is(mine..",= +Recommended")
 section(); assert(row("Pre-Raid").folded and one("Tier 1").selected); fold("Pre-Raid"); assert(next(place.folded.gear)==nil)
 -- settings hide it here, in the dropdown or both, off by default. Here, the player's own get the room
 local own,name=b.ownPane,ns.MyLists("DRUID","Balance")[1].name; assert(own.__pt[2]==b.providedPane); local function dropped() return not table.concat(lists().order,","):find("Recommended",1,true) end
 -- in the options those two are under the first: ticked and grey while it's on, with what was picked kept
 do local all,one=option("hideRecommended",db),option("hideRecommendedBrowser",db); assert(all.row==true and one.row.data.indent and one.row.data.above==all and option("hideRecommendedDropdown",db).row.data.above==all)
  local r=optionRow(one); local function looks(ticked,on) assert((r.Checkbox:GetChecked() and true or false)==ticked and r.Checkbox.__en==on,"the switch under another") end
  looks(false,true); setOption("hideRecommended",true,db); looks(true,false); assert(db.hideRecommendedBrowser==false); setOption("hideRecommendedBrowser",true,db); setOption("hideRecommendedBrowser",false,db); looks(true,false)
  setOption("hideRecommended",false,db); looks(false,true); setOption("hideRecommendedBrowser",true,db); looks(true,true); setOption("hideRecommended",true,db); setOption("hideRecommended",false,db); looks(true,true); setOption("hideRecommendedBrowser",false,db); looks(false,true) end
 local function check(all,browser,dropdown,here,there) for key,on in pairs({hideRecommended=all,hideRecommendedBrowser=browser,hideRecommendedDropdown=dropdown}) do assert(option(key).default==false); setOption(key,on) end
  assert(b.providedPane:IsShown()==not here and (rows():find("Recommended")==nil)==here and dropped()==there,"hidden in the wrong place")
  if here then assert(own.__pt[1]=="BOTTOMRIGHT" and own.__pt[2]==-core.EDGE and own.__pt[3]==34) else assert(b.providedPane.__h==tall and own.__pt[2]==b.providedPane) end end
 assert(db.hideRecommended==false and db.hideRecommendedBrowser==false and db.hideRecommendedDropdown==false and place.hideRecommended==nil)
 check(true,false,false,true,true); is(mine); assert(char.list.last=="BiS" and f.lists.__text:find("Tier 1")) -- one that's open stays open, and Edit still copies it
 f.editButton.__s.OnClick(f.editButton); assert(dialog.editBox.t=="My Tier 1"); dialog=nil
 lists()[name](); check(false,false,false,false,false); check(true,false,false,true,true); check(false,true,false,true,false); check(false,false,true,false,true); check(false,true,true,true,true)
 assert(lists().order[#lists().order]=="Manage lists..."); core.Select("WARRIOR",core.Classes.WARRIOR[1].name); assert(#ns.MyLists("WARRIOR",core.selected.spec.name)==0 and not dropped(),"nothing left to open"); core.Select("DRUID","Balance")
 check(false,false,false,false,false); lists()["Tier 1"](); is(open) end
-- there's room for a scroll bar only while there's something to scroll
do b.rows.__h,b.provided.__h=5000,5000; core.DrawBrowser(); assert(b.right==-10); b.rows.__h=20; core.DrawBrowser(); assert(b.right==-24 and b.provided.__pt[2]==-24); b.rows.__h,b.provided.__h=5000,5000; core.DrawBrowser(); assert(b.right==-10) end
-- a copy of a copy, and deleting the open one goes back to the first list and takes its changes along
row("BiS").__s.OnClick(row("BiS"),"LeftButton"); options("BiS"); menu.Duplicate(); assert(dialog.editBox.t=="BiS copy"); accept(); assert(first()==902 and one("BiS copy").selected and ns.MyLists("DRUID","Balance")[5].heading=="PvP")
row("BiS").__s.OnClick(row("BiS"),"LeftButton"); assert(next(db.custom)); options("BiS"); menu.Delete(); assert(dialog.title=="BiS"); accept(); assert(next(db.custom)==nil and first()==278457 and char.list.last=="BiS" and one("Tier 1").selected and not rows():find("BiS,"))
-- it attaches to the window's side, pops out again, and closes only when it's closed itself
do UIParent.__r=2000; f.__r,f.__l=1000,16; assert(place.browserAttached==nil); core.ApplyLayout(); assert(b.__pt[2]==f and b.attach.__text=="Pop out" and f.browse.__text:find("PrevPage"),"with room it should fold out of the window")
 f.__r,f.__l=1900,920; core.ApplyLayout(); assert(b.__pt[1]=="TOPRIGHT" and f.browse.__text:find("NextPage"),"on the left, the arrow should point the other way"); f.browse.__s.OnClick(f.browse); assert(f.browse.__text:find("PrevPage")); f.browse.__s.OnClick(f.browse)
 f.__r,f.__l=1000,16; core.ApplyLayout(); b.attach.__s.OnClick(b.attach); assert(place.browserAttached==false and b.attach.__text=="Attach" and b.__pt[1]=="CENTER"); UIParent.__r=wide end
f.__r,f.__l=1000,16; b.attach.__s.OnClick(b.attach); assert(place.browserAttached and b.attach.__text=="Pop out" and b.__pt[1]=="TOPLEFT" and b.__pt[2]==f and b.__h==f.__h and f.pages.gear.__pt[2]==b,"the tabs should be on its edge")
f.__r,f.__l=1900,920; core.ApplyLayout(); assert(b.__pt[1]=="TOPRIGHT" and f.pages.gear.__pt[2]==f,"no room on the right"); f.__r,f.__l=1000,16; core.ApplyLayout(); assert(f.pages.gear.__pt[2]==b); b:Hide(); assert(f.pages.gear.__pt[2]==f,"closed, it kept the tabs"); core.OpenBrowser(); b.attach.__s.OnClick(b.attach); assert(not place.browserAttached and b.__pt[1]=="CENTER")
-- as in the game, setting the browser's strata sets that of the icon selector in it, which has to stay over the main window
do local e=TomzopoToolsListEditor; local at; e.SetFrameStrata=function(_,s) at=s end; b.SetFrameStrata=function() at="HIGH" end
 b.attach.__s.OnClick(b.attach); assert(place.browserAttached and at=="DIALOG"); core.ApplyLayout(); assert(at=="DIALOG"); b.attach.__s.OnClick(b.attach); assert(not place.browserAttached and at=="DIALOG"); at="HIGH"; editList(ns.MyLists("DRUID","Balance")[1].name); assert(at=="DIALOG"); e:Hide(); e.SetFrameStrata,b.SetFrameStrata=nil,nil end
-- it opens where the tabs are on the attached browser's edge, so they're hidden while it's open
do local e,name=TomzopoToolsListEditor,ns.MyLists("DRUID","Balance")[1].name; local shown,was=true,core.ShowTabs; core.ShowTabs=function(on) shown=on; was(on) end; local function tabs(on) assert(shown==on,on and "the tabs are gone" or "the tabs are in the way") end
 tabs(true); b.attach.__s.OnClick(b.attach); editList(name); tabs(false); core.ApplyLayout(); tabs(false); e:Hide(); tabs(true); editList(name); editList(name); tabs(false); b:Hide(); e:Hide(); tabs(true); core.OpenBrowser(); b.attach.__s.OnClick(b.attach); assert(not place.browserAttached); core.ShowTabs=was end
b.__s.OnDragStop(b); assert(place.browserPos)
b:Hide(); core.PlaceBrowser(); assert(not b:IsShown(),"closed, it came back")
-- every version's lists are there, and opening one opens its version
do core.OpenBrowser(); core.Select("HUNTER","Survival","Melee weave"); local _,spec=ns.book.Shown(); local function at(version,name) for _,r in ipairs(b.provided.rows) do if r:IsShown() and r.part=="build" and r.version and r.version.name==version and ns.ListName(r.list)==name then return r end end; error("no "..version.." "..name) end
 is("= My Lists,= Recommended,Tier 1,*Melee weave,Melee,Ranged,Pre-Raid,Melee weave,Melee,Ranged")
 do local r,m=row("Tier 1"),at("Melee","Tier 1"); assert(r.source.__text=="3 builds, from WowSims" and r.options:IsShown() and not r.selected and m.__h==core.ROW_H and r.__h==core.TALL_ROW_H and m.source.__text:find("^%d+ / %d+ collected$"),m.source.__text); assert(m.icon.__tex:find("MeleeDamage") and at("Ranged","Tier 1").icon.__tex:find("Marksmanship"),m.icon.__tex); r.__s.OnClick(r,"RightButton"); assert(table.concat(menu.order,",")=="= Tier 1,Duplicate with its builds,-,Source",table.concat(menu.order,","))
  -- all its builds are copied, each with its own items, and the open one's copy opens
  core.Select("HUNTER","Survival","Melee"); options("Tier 1"); menu["Duplicate with its builds"](); assert(dialog.editBox.t=="My Tier 1"); accept(); is("= My Lists,My Tier 1,Melee weave,*Melee,Ranged,= Recommended,Tier 1,Melee weave,Melee,Ranged,Pre-Raid,Melee weave,Melee,Ranged")
  local mine=ns.MyLists("HUNTER","Survival"); assert(#mine==3 and words(f.dropdown.__text)=="Melee" and row("My Tier 1").icon.__tex==row("Tier 1").icon.__tex); for i,v in ipairs(spec.versions) do local from=ns.BaseLists(v)[1]; for slot,id in pairs(from.items) do assert(mine[i].items[slot]==id,v.name) end; for slot in pairs(mine[i].items) do assert(from.items[slot],v.name) end end
  options("My Tier 1"); menu.Delete(); accept(); assert(#ns.MyLists("HUNTER","Survival")==0); core.Select("HUNTER","Survival","Melee weave") end
 local function click(r) r.__s.OnClick(r,"LeftButton") end; click(at("Melee","Pre-Raid")); assert(core.selected.version.name=="Melee" and words(f.dropdown.__text)=="Melee" and char.list.last=="PreBiS"); is("= My Lists,= Recommended,Tier 1,Melee weave,Melee,Ranged,Pre-Raid,Melee weave,*Melee,Ranged"); click(row("Tier 1")); assert(core.selected.version.name=="Melee" and char.list.last=="BiS","a list should open in the open build")
 -- a list's menu is about its own version, not the open one
 local function menuOf(r) r.options.__s.OnClick(r.options) end; local ranged=ns.BaseLists(spec.versions[3])[1]
 menuOf(at("Ranged","Tier 1")); menu["Track in item tooltips"](); assert(TomzopoToolsGearCharDB.tooltipLists["HUNTER/Survival/Ranged/BiS"]); menu["Track in item tooltips"](); assert(next(TomzopoToolsGearCharDB.tooltipLists)==nil and core.selected.version.name=="Melee")
 menu.Duplicate(); accept("Shots"); assert(core.selected.version.name=="Ranged" and one("Shots").selected);
 -- a copy of a provided one has its icon, and its build's name and icon
 assert(row("Shots").icon.__tex==row("Tier 1").icon.__tex and words(f.dropdown.__text)=="Ranged" and one("Shots").icon.__tex:find("Marksmanship"),row("Shots").icon.__tex)
 -- so does a copy of a build under another name, unless that name has one of its own
 for name,icon in pairs({["Ranged copy"]="Marksmanship",Melee="MeleeDamage"}) do build(f.dropdown.__gen)["New build"]["Copy of current"](); accept(name); assert(words(f.dropdown.__text)==name and f.dropdown.__text:find(icon),f.dropdown.__text); menuOf((function() for _,r in ipairs(b.rows.rows) do if r:IsShown() and r.selected then return r end end end)()); menu.Delete(); accept() end
 do local l=ns.MyLists("HUNTER","Survival")[1]; l.build=nil; core.PlaceHeader(); core.Refresh() end for slot,id in pairs(ranged.items) do assert(ns.MyLists("HUNTER","Survival")[1].items[slot]==id) end
 -- the player's own open in whichever version is open
 click(at("Melee","Tier 1")); click(row("Shots")); assert(core.selected.version.name=="Melee" and one("Shots").selected); add("My Lists"); assert(dialog.title=="Name your list:"); dialog=nil
 -- the provided lists' pane is as tall as its rows, but leaves room for the player's own
 do local tall=b.__h; local all=3*core.TALL_ROW_H+6*core.ROW_H+20; b.__h=700; core.DrawBrowser(); assert(b.providedPane.__h==all,b.providedPane.__h); b.__h=480; core.DrawBrowser(); assert(b.providedPane.__h==480-62-34-2-3*core.TALL_ROW_H-20 and b.providedPane.__h<all,b.providedPane.__h); b.__h=tall; core.DrawBrowser() end
 -- with one of the player's own open the version dropdown has its builds, and the list dropdown each provided list once
 local function dd() return build(f.dropdown.__gen) end; local function text(t) return table.concat(t.order,",") end; local mineAt=function(n) return ns.MyLists("HUNTER","Survival")[n] end
 assert(words(f.dropdown.__text)=="Standard" and f.dropdown.__en and text(dd())=="*Standard,-,New build",text(dd())); assert(text(lists())=="= My Lists,*Shots,= Recommended,Tier 1,Pre-Raid,-,Manage lists...",text(lists()))
 assert(text(dd()["New build"])=="Blank,Copy of current"); dd()["New build"].Blank(); accept("Melee"); assert(words(f.dropdown.__text)=="Melee" and f.lists.__text:find("|t Shots$") and f.flyout.editing and next(mineAt(2).items)==nil and mineAt(2).of==mineAt(1).id)
 cursor=902; f.rows.rows[1].__s.OnReceiveDrag(f.rows.rows[1]); assert(first()==902); assert(text(dd())=="Standard,*Melee,-,New build"); assert(lists().order[2]=="*Shots" and not text(lists()):find("Shots,Melee"))
 assert(text(dd()["New build"])=="Blank,Copy of current"); dd()["New build"]["Copy of current"](); assert(dialog.editBox.t=="Melee copy"); accept("Standard"); assert(words(f.dropdown.__text)=="Standard 2" and first()==902,"a build's name was taken twice")
 dd().Standard(); assert(first()==ranged.items[1] and row("Shots").source.__text=="3 builds"); is("= My Lists,Shots,*Standard,Melee,Standard 2,= Recommended,Tier 1,Melee weave,Melee,Ranged,Pre-Raid,Melee weave,Melee,Ranged")
 local function build2(name) for _,r in ipairs(b.rows.rows) do if r:IsShown() and r.part=="build" and r.list.id and r.name.__text==name then return r end end end
 -- a build's menu: no moving to a section, and it's shared, tracked and copied on its own
 assert(build2("Melee").movable and row("Shots").movable and build2("Melee").box.__pt[2]==44 and row("Shots").box.__pt[2]==0); menuOf(build2("Melee")); assert(menu.order[1]=="= Shots: Melee" and not menu["Move to"] and not menu["New build"])
 menu["Track in item tooltips"](); assert(itemTooltip(902)[1] and table.concat((function() local t={}; for _,l in ipairs(itemTooltip(902)) do t[#t+1]=tostring(type(l)=="table" and l[1] or l) end; return t end)()," "):find("Shots: Melee",1,true)); menu["Track in item tooltips"]()
 menu.Share(); assert(ns.ReadList(dialog.data).name=="Shots: Melee" and ns.ReadList(dialog.data).list.items[1]==902)
 assert(build2("Melee").icon.__tex:find("MeleeDamage"),"a build by a version's name should have its icon"); menuOf(build2("Standard")); assert(menu.Delete and menu.order[1]=="= Shots: Standard"); local function edit(name,to,i) menuOf(build2(name)); menu["Name and icon..."](); local e=TomzopoToolsListEditor; local box=e.BorderBox.IconSelectorEditBox; assert(e:IsShown() and box.__text==name and e.BorderBox.EditBoxHeaderText.__text=="Build name:" and not e.tags.T:IsShown()); if i then e.IconSelector.picked(i,e.IconSelector.get(i)) end; box:SetText(to); e:OkayButton_OnClick(); assert(not e:IsShown()) end
 edit("Standard","Melee"); assert(words(f.dropdown.__text)=="Melee 2"); edit("Melee 2","Ranged"); assert(words(f.dropdown.__text)=="Ranged" and build2("Ranged").icon.__tex:find("Marksmanship"),"renamed without a pick, its icon should go by its name")
 -- each build has an icon of its own, the first too, and the list keeps its own. A copy has it as well
 do local was=row("Shots").icon.__tex; edit("Ranged","Ranged",9); edit("Melee","Melee",11); assert(build2("Ranged").icon.__tex==1009 and build2("Melee").icon.__tex==1011 and row("Shots").icon.__tex==was and f.dropdown.__text:find("|T1009:",1,true) and f.lists.__text:find(was,1,true)); assert(row("Shots").name.__text=="Shots")
  dd()["New build"]["Copy of current"](); accept("Third"); assert(build2("Third").icon.__tex==1009); menuOf(build2("Third")); menu.Delete(); accept(); assert(words(f.dropdown.__text)=="Ranged") end
 -- with another list open, a copy is of the first build
 do local was=mineAt(1); click(at("Melee","Tier 1")); menuOf(row("Shots")); assert(text(menu["New build"])=="Blank,Copy of Ranged",text(menu["New build"])); menu["New build"]["Copy of Ranged"](); assert(dialog.editBox.t=="Ranged copy"); dialog=nil; click(build2("Ranged")); assert(char.list.last=="#"..was.id) end
 -- shared from its own row it has all its builds: their names, icons and order, which is first, and the list's icon, tags and presets
 do local l=mineAt(1); l.tags,l.icon,l.presets={T=true},1012,{{name="Boss",items={[1]=0}}}; ns.AddHeading("HUNTER","Survival","Other"); core.Refresh(); menuOf(row("Shots")); menu.Share(); local text=dialog.data; local parts={}; for p in text:gmatch("[^+]+") do parts[#parts+1]=p end
  assert(#parts==3 and not text:find("[|%s]") and ns.ReadList(parts[1]).name=="Shots" and ns.ReadList(parts[2]).name=="Shots: Melee" and ns.ReadList(parts[3]).name=="Shots: Standard 2","what older versions make of it")
  local function count() return #ns.MyLists("HUNTER","Survival") end
  import("Other"); said={}; accept(text); assert(#said==1 and said[1]:find("Shots 2, with 3 builds,",1,true) and count()==6)
  local new=mineAt(4); assert(new.name=="Shots 2" and new.heading=="Other" and new.build=="Ranged" and new.buildIcon==1009 and new.icon==1012 and new.tags.T and new.presets[1].name=="Boss" and new.of==nil and new.link==nil)
  assert(mineAt(5).name=="Melee" and mineAt(5).of==new.id and mineAt(5).icon==1011 and mineAt(5).items[1]==902 and mineAt(5).heading=="Other" and mineAt(6).name=="Standard 2" and mineAt(6).of==new.id)
  assert(rows():find("= Other,Shots 2,*Ranged,Melee,Standard 2,",1,true),rows()); assert(char.list.last=="#"..new.id)
  -- all of it or nothing, and not any number of builds
  for _,bad in ipairs({text:sub(1,-3),text.."+junk",text..("+"..parts[2]):rep(28)}) do import("Other"); said={}; accept(bad); assert(#said==1 and count()==6,said[1]) end; assert(said[1]:find("too many"))
  -- a build without its list is one of its own; so is one that follows another spec's list
  import("Other"); accept(parts[2]); assert(count()==7 and mineAt(7).name=="Shots: Melee" and mineAt(7).of==nil); import("Other"); accept(ns.ExportList("MAGE","Fire",{name="Burn",items={[1]=5}}).."+"..parts[2]); assert(count()==8 and mineAt(8).of==nil and mineAt(8).name=="Shots: Melee 2"); core.Select("HUNTER","Survival","Melee")
  do local m=ns.MyLists("MAGE","Fire"); ns.DeleteList("MAGE","Fire",m[#m]) end
  -- builds by the same name get a number, and one without a name has the text's
  local function sign(body) local a,b=1,0; for i=1,#body do a=(a+body:byte(i))%65521; b=(b+a)%65521 end; return body..("!%04X%04X"):format(b,a) end
  local odd=sign("TZT1!HUNTER!Survival!Odd!b:Same:99999999999!l:3!1:5:0:").."+"..sign("TZT1!HUNTER!Survival!Two!o:Same!1:6:0:").."+"..sign("TZT1!HUNTER!Survival!Three!o:%7C%0A!1:7:0:"); import("Other"); accept(odd)
  assert(count()==11 and mineAt(9).build=="Same" and mineAt(9).buildIcon==nil and mineAt(9).link==nil and mineAt(10).name=="Same 2" and mineAt(11).name=="Three" and mineAt(11).of==mineAt(9).id)
  ns.DeleteHeading("HUNTER","Survival","Other"); assert(count()==3)
  -- one with more builds than can be imported isn't shared
  for i=1,28 do ns.MakeBuild("HUNTER","Survival",l,ns.NewList("HUNTER","Survival","b"..i),"b"..i) end; core.Select("HUNTER","Survival","Melee"); menuOf(row("Shots")); dialog=nil; said={}; menu.Share(); assert(dialog==nil and #said==1 and said[1]:find("one at a time")); while mineAt(4) do ns.DeleteList("HUNTER","Survival",mineAt(4)) end
  l.presets=nil; core.Select("HUNTER","Survival","Melee"); click(build2("Ranged")) end
 -- a list is duplicated and deleted with its builds, and deleting the open build goes back to its list
 do local l=mineAt(1); l.tags={T=true}; l.icon=1011; core.Refresh() end; menuOf(row("Shots")); menu["Duplicate with its builds"](); accept("Two"); do local n=0; for _,r in ipairs(b.rows.rows) do if r:IsShown() and r.part=="build" and r.icon.__tex==1011 then n=n+1 end end; assert(n==2 and row("Two").icon.__tex==1011 and row("Two").tags.__text=="Tank","icons and tags in a copy") end; do local n=0; for _,r in ipairs(b.rows.rows) do if r:IsShown() and r.part=="build" and r.icon.__tex==1009 then n=n+1 end end; assert(n==2,"the first build's icon wasn't copied") end; assert(#ns.MyLists("HUNTER","Survival")==6 and row("Two").source.__text=="3 builds"); is("= My Lists,Shots,Ranged,Melee,Standard 2,Two,*Ranged,Melee,Standard 2,= Recommended,Tier 1,Melee weave,Melee,Ranged,Pre-Raid,Melee weave,Melee,Ranged")
 drag("Two","Shots"); assert(rows():find("^= My Lists,Two,%*Ranged,Melee,Standard 2,Shots,Ranged,Melee,Standard 2,")); drag("Two","Shots",true); assert(rows():find("^= My Lists,Shots,Ranged,Melee,Standard 2,Two,%*Ranged,Melee,Standard 2,"),rows())
 -- folding hides just its builds, and the list is lit if one of them is open, whichever it is
 do local tier=",= Recommended,Tier 1,Melee weave,Melee,Ranged,Pre-Raid,Melee weave,Melee,Ranged"; local open=rows(); local two=row("Two").list
  fold("Two"); is("= My Lists,Shots,Ranged,Melee,Standard 2,+*Two"..tier); assert(row("Two").source.__text=="3 builds"); dd().Melee(); is("= My Lists,Shots,Ranged,Melee,Standard 2,+*Two"..tier); dd().Ranged()
  -- dragged, its builds go along, and others go before and after it
  drag("Two","Shots"); is("= My Lists,+*Two,Shots,Ranged,Melee,Standard 2"..tier); fold("Two"); is("= My Lists,Two,*Ranged,Melee,Standard 2,Shots,Ranged,Melee,Standard 2"..tier); fold("Two")
  drag("Shots","Two"); is("= My Lists,Shots,Ranged,Melee,Standard 2,+*Two"..tier); drag("Shots","Two",true); is("= My Lists,+*Two,Shots,Ranged,Melee,Standard 2"..tier); drag("Two","Two"); drag("Two","Two",true); is("= My Lists,+*Two,Shots,Ranged,Melee,Standard 2"..tier)
  fold("Shots"); drag("Two","Shots",true); is("= My Lists,+Shots,+*Two"..tier); local was=rows(); drag("Two","Shots",true); drag("Shots","Two"); assert(rows()==was); fold("Shots")
  -- a click opens it still, and renaming it keeps it folded
  click(row("Shots")); is("= My Lists,Shots,*Ranged,Melee,Standard 2,+Two"..tier); click(row("Two")); assert(row("Two").folded and row("Two").selected); ns.RenameList("HUNTER","Survival",two,"Second"); core.DrawBrowser(); assert(row("Second").folded); ns.RenameList("HUNTER","Survival",two,"Two"); core.DrawBrowser()
  -- a recommended one is folded in every version, but not in other specs, and the pane at the foot gets shorter
  local tall=b.__h; b.__h=900; core.DrawBrowser(); fold("Tier 1"); is("= My Lists,Shots,Ranged,Melee,Standard 2,+*Two,= Recommended,+Tier 1,Pre-Raid,Melee weave,Melee,Ranged"); assert(b.providedPane.__h==3*core.TALL_ROW_H+3*core.ROW_H+20); b.__h=tall
  core.Select("HUNTER","Survival","Ranged"); assert(row("Tier 1").folded); core.Select("DRUID","Balance"); assert(not row("Tier 1").folded); core.Select("HUNTER","Survival","Melee"); click(row("Tier 1")); assert(row("Tier 1").selected and not row("Two").selected)
  -- it's in the saved data, which is all there is after a /reload
  assert(place.folded.gear["#"..two.id] and place.folded.gear["HUNTER/Survival/BiS"] and place.folded.consumes==nil); place.folded=CopyTable(place.folded); core.DrawBrowser(); assert(row("Two").folded and row("Tier 1").folded)
  -- the game's art, where the client has it
  do local a,had=row("Two").fold.icon,C_Texture; a.SetAtlas=function(s,name) s.atlas=name end; C_Texture={GetAtlasInfo=function() return {} end}; fold("Two"); assert(a.atlas=="ui-questtrackerbutton-secondary-collapse"); fold("Two"); assert(a.atlas=="ui-questtrackerbutton-secondary-expand" and not a.__desat); a.SetAtlas,C_Texture=nil,had end
  fold("Tier 1"); click(row("Two")); fold("Two"); is(open); fold("Two") end
 assert(row("Two").folded); fold("Two"); dd().Melee(); assert(first()==902); for _,r in ipairs(b.rows.rows) do if r:IsShown() and r.selected then menuOf(r) break end end; menu.Delete(); assert(dialog.title=="Two: Melee"); accept(); assert(char.list.last=="#"..row("Two").list.id and words(f.dropdown.__text)=="Ranged")
 fold("Two"); assert(next(place.folded.gear)); menuOf(row("Two")); menu.Delete(); assert(dialog.title=="Two and its builds"); accept(); assert(next(place.folded.gear)==nil,"a deleted list is still folded"); assert(#ns.MyLists("HUNTER","Survival")==3 and words(f.dropdown.__text)=="Melee"); menuOf(row("Shots")); menu.Delete(); accept(); assert(#ns.MyLists("HUNTER","Survival")==0 and next(db.custom)==nil); b:Hide() end
-- a spec opens on the first of the player's own lists, in the order they're shown, and on a recommended one only without any
do local P,S="PRIEST","Shadow"; local function open() return words(f.lists.__text) end; local function back() core.Select("ROGUE","Combat"); assert(open()=="Pre-Raid" or open()=="Tier 1",open()); core.Select(P,S); return open() end
 local one,two=ns.NewList(P,S,"One"),ns.NewList(P,S,"Two"); ns.MakeBuild(P,S,one,ns.NewList(P,S,"Other"),"Other"); assert(back()=="One",open())
 ns.PlaceList(P,S,two,"My Lists",one); assert(back()=="Two","not in the player's order"); ns.AddHeading(P,S,"Later"); ns.PlaceList(P,S,two,"Later"); ns.PlaceList(P,S,one,"My Lists"); assert(back()=="One","not by section")
 lists()["Pre-Raid"](); core.Select(P,S); assert(open()=="Pre-Raid","the one picked didn't stay open"); assert(back()=="One")
 -- and so does the window each time it's opened, on the character's own spec
 local was=UnitClass; UnitClass=function() return "Priest",P end; local own=core.PlayerSpec; core.PlayerSpec=function() return core.Named(core.Classes[P],S) end; local function again() f:Hide(); TomzopoTools_Toggle(); assert(core.selected.class==P and core.selected.spec.name==S); return open() end
 lists().Two(); assert(again()=="One"); lists()["Pre-Raid"](); assert(again()=="One"); core.Select("ROGUE","Combat"); assert(again()=="One"); ns.SetFavourite(P,S,two); assert(again()=="Two"); ns.SetFavourite(P,S,core.Named(ns.Classes[P],S).versions[1].sets[2],{name="Standard"}); assert(again()==ns.ListName(core.Named(ns.Classes[P],S).versions[1].sets[2]),open()); ns.SetFavourite(P,S,nil)
 UnitClass,core.PlayerSpec=was,own; core.Select(P,S); ns.DeleteList(P,S,one); ns.DeleteList(P,S,two); assert(back()~="One" and not open():find("Two")) end
-- on the sheet, where one dropdown picks version and list, the player's lists come once, before the first version's
core.Select("DRUID","Feral"); ns.MakeBuild("DRUID","Feral",ns.NewList("DRUID","Feral","Tank"),ns.NewList("DRUID","Feral","Threat"),"Threat"); local docked=core.Docked; f:Hide()
CharacterFrame=new("f"); CharacterFrame.__shown=true; CharacterFrame.__w=540; for _,x in ipairs(frames) do if x.__ev and x.__ev.PLAYER_ENTERING_WORLD then x.__s.OnEvent(x,"PLAYER_ENTERING_WORLD") end end; flush()
core.Select("DRUID","Feral"); local order=table.concat(build(f.dropdown.__gen).order,","); assert(order=="= My Lists,*Tank,= Recommended,Tier 1,Pre-Raid,-,Manage lists...",order); build(f.dropdown.__gen)["Pre-Raid"].Bear()
do local d=build(f.dropdown.__gen); assert(table.concat(d.Tank.order,",")=="Standard,Threat" and table.concat(d["Pre-Raid"].order,",")=="*Bear,Cat,Hybrid" and table.concat(d["Tier 1"].order,",")=="Cat"); d["Pre-Raid"].Hybrid(); assert(words(f.dropdown.__text)=="Hybrid: Pre-Raid" and f.dropdown.__text:find("PrimalAgression")) end; build(f.dropdown.__gen).Tank.Threat(); assert(words(f.dropdown.__text)=="Tank: Threat"); build(f.dropdown.__gen).Tank.Standard(); assert(words(f.dropdown.__text)=="Tank" and char.list.sheet:find("^#"),f.dropdown.__text)

CharacterFrame.__shown=false; core.Docked=docked
-- builds are dragged into order within their list, the first too: then the next one is the list, and everything stays with what it was about
do f:Hide(); TomzopoTools_Toggle(); local P,S="PRIEST","Shadow"; core.Select(P,S); core.OpenBrowser(); local spec=select(2,ns.book.Shown())
 local function new(name,id) return ns.NewList(P,S,name,{items={[1]=id}}) end; local function key(l) return ns.SetKey(P,spec,nil,l) end
 local other,a,x,bb,c=new("Other",1),new("Raid",901),new("Last",2),new("B",902),new("C",903); ns.MakeBuild(P,S,a,bb,"Night"); ns.MakeBuild(P,S,a,c,"Third")
 a.icon,a.buildIcon,a.tags,bb.icon,a.link,bb.link=1012,1009,{T=true},1011,"recommended",nil; a.presets={{name="Boss",items={[1]=0}}}
 ns.AddItem(key(a),1,950); ns.PickPreset(key(a),a.presets[1]); TomzopoToolsGearCharDB.tooltipLists[key(a)]=true; TomzopoToolsGearCharDB.tooltipLists[key(bb)]=true; ns.ListsChanged(); lists().Raid()
 local function r(list,part) for _,w in ipairs(b.rows.rows) do if w:IsShown() and w.list==list and w.part==part then return w end end; error("no row") end
 local function put(what,over,lower,part) local from,o=r(what,"build"),r(over,part or "build"); from.__s.OnDragStart(from); o.IsMouseOver=function() return true end; o.GetCenter=function() return 0,lower and 200 or 50 end
  from.__s.OnDragStop(from); o.IsMouseOver,o.GetCenter=nil,nil end
 local function order(want) local t={}; for _,w in ipairs(b.rows.rows) do if w:IsShown() and w.list then t[#t+1]=(w.part=="list" and "= " or "")..w.name.__text end end; t=table.concat(t,","); assert(t==want,t.." instead of "..want) end
 local rest="= Last,Standard"
 assert(r(a,"build").movable and r(bb,"build").grip.arrows[1]:IsShown() and r(other,"build").movable and r(other,"build").grip.arrows[1]:IsShown()); for _,w in ipairs(b.provided.rows) do assert(not w.movable) end
 order("= Other,Standard,= Raid,Standard,Night,Third,"..rest)
 put(bb,bb); put(a,a,true); order("= Other,Standard,= Raid,Standard,Night,Third,"..rest)
 put(bb,c,true); order("= Other,Standard,= Raid,Standard,Third,Night,"..rest); assert(a.of==nil and bb.of==a.id); put(bb,c); order("= Other,Standard,= Raid,Standard,Night,Third,"..rest)
 -- the first one down, with a question about one of them open
 menu=nil; r(bb,"build").options.__s.OnClick(r(bb,"build").options); menu.Delete(); local hidden; local hide=StaticPopup_Hide; StaticPopup_Hide=function(w) hidden=w end; put(a,bb,true); StaticPopup_Hide=hide; assert(hidden=="TOMZOPOTOOLS_LIST_DELETE"); dialog=nil
 order("= Other,Standard,= Raid,Night,Standard,Third,"..rest)
 assert(bb.of==nil and bb.name=="Raid" and bb.build=="Night" and bb.icon==1012 and bb.buildIcon==1011 and bb.tags.T and bb.link==nil and bb.heading=="My Lists")
 assert(a.of==bb.id and c.of==bb.id and a.name=="Standard" and a.icon==1009 and a.tags==nil and a.build==nil and a.buildIcon==nil and a.link=="recommended")
 assert(r(bb,"list").icon.__tex==1012 and r(bb,"build").icon.__tex==1011 and r(a,"build").icon.__tex==1009 and r(a,"build").selected,"another build is open")
 assert(char.list.last=="#"..a.id and ns.PresetItem and char.presets[key(a)] and db.added[key(a)]); local t=table.concat({itemTooltip(950)[1][1],itemTooltip(902)[1][1]}," "); assert(t:find("|T1009:",1,true) and t:find("Raid: Standard",1,true) and t:find("|T1012:",1,true),t)
 local d=build(f.dropdown.__gen); assert(table.concat(d.order,",")=="Night,*Standard,Third,-,New build",table.concat(d.order,",")); assert(words(f.dropdown.__text)=="Standard" and words(f.lists.__text)=="Raid")
 -- copied and shared in the new order
 r(bb,"list").options.__s.OnClick(r(bb,"list").options); menu["Duplicate with its builds"](); accept("Copy"); order("= Other,Standard,= Raid,Night,Standard,Third,"..rest..",= Copy,Night,Standard,Third")
 menu.Share(); local text=dialog.data; dialog=nil; assert(text:find("!b:Night:1011!",1,true) and text:find("^[^+]+!b:Night[^+]+%+[^+]+!o:Standard![^+]+%+[^+]+!o:Third!"),text)
 local copy=ns.MyLists(P,S)[6]; assert(copy.name=="Copy" and copy.items[1]==902 and copy.icon==1012 and copy.buildIcon==1011); ns.DeleteList(P,S,copy); import("My Lists"); accept(text); order("= Other,Standard,= Raid,Night,Standard,Third,"..rest..",= Raid 2,Night,Standard,Third")
 ns.DeleteList(P,S,ns.MyLists(P,S)[6]); core.Select(P,S)
 -- over the list's own row is first. The list is moved whole after, and a build that was first can be deleted
 put(c,bb,false,"list"); order("= Other,Standard,= Raid,Third,Night,Standard,"..rest); local m=r(c,"list"); m.__s.OnDragStart(m); local o=r(other,"list"); o.IsMouseOver=function() return true end; o.GetCenter=function() return 0,50 end; m.__s.OnDragStop(m); o.IsMouseOver,o.GetCenter=nil,nil
 order("= Raid,Third,Night,Standard,= Other,Standard,"..rest); core.Select("ROGUE","Combat"); core.Select(P,S); assert(char.list.last=="#"..c.id,"a spec opens on the new first build"); put(a,c); order("= Raid,Standard,Third,Night,= Other,Standard,"..rest); ns.DeleteList(P,S,c); core.Refresh(); order("= Raid,Standard,Night,= Other,Standard,"..rest); assert(a.name=="Raid" and a.icon==1012 and a.buildIcon==1009 and a.tags.T)
 -- the first build can be deleted on its own: the next becomes the list. The only one can't
 do local n,m,l=new("Temp",903),new("Two",904),new("Last",905); ns.MakeBuild(P,S,n,m,"Two"); ns.MakeBuild(P,S,n,l,"Last"); n.icon,n.tags=1012,{T=true}; core.Refresh()
  local function delete(w) menu=nil; r(w,"build").options.__s.OnClick(r(w,"build").options); menu.Delete(); accept() end; order("= Raid,Standard,Night,= Other,Standard,"..rest..",= Temp,Standard,Two,Last")
  r(n,"build").__s.OnClick(r(n,"build"),"LeftButton"); assert(char.list.last=="#"..n.id); delete(n); order("= Raid,Standard,Night,= Other,Standard,"..rest..",= Temp,Two,Last")
  assert(m.of==nil and l.of==m.id and m.name=="Temp" and m.build=="Two" and m.icon==1012 and m.tags.T and char.list.last=="#"..m.id,"the next build is the list, and open")
  r(l,"build").__s.OnClick(r(l,"build"),"LeftButton"); delete(m); assert(l.of==nil and l.name=="Temp" and l.build=="Last" and char.list.last=="#"..l.id,"the open one stays open")
  menu=nil; r(l,"build").options.__s.OnClick(r(l,"build").options); assert(menu.Share and not menu.Delete); ns.DeleteList(P,S,l); core.Select(P,S); order("= Raid,Standard,Night,= Other,Standard,"..rest) end
 -- a build is dragged to another list: in front of a build there, or last on the list itself. What's about it goes along, and the list it was first in goes to the next
 do local start="= Raid,Standard,Night,= Other,Standard,"..rest; local n,m,l=new("Temp",903),new("Two",904),new("Solo",905); ns.MakeBuild(P,S,n,m,"Two"); n.icon,n.buildIcon,n.tags=1012,1013,{T=true}; l.icon,l.buildIcon,l.tags=1014,1015,{H=true}; ns.SetFavourite(P,S,n); core.Refresh()
  order(start..",= Temp,Standard,Two,= Solo,Standard"); r(n,"build").__s.OnClick(r(n,"build"),"LeftButton"); put(n,x,false,"list"); order("= Raid,Standard,Night,= Other,Standard,= Last,Standard,Standard 2,= Temp,Two,= Solo,Standard")
  assert(n.of==x.id and n.icon==1013 and n.tags==nil and n.build==nil and m.of==nil and m.name=="Temp" and m.icon==1012 and m.tags.T and char.list.last=="#"..n.id and ns.IsFavourite(P,S,n) and words(f.lists.__text)=="Last" and words(f.dropdown.__text)=="Standard 2")
  put(n,m); order(start..",= Temp,Standard 2,Two,= Solo,Standard"); assert(n.of==nil and m.of==n.id and n.name=="Temp" and n.icon==1012 and n.buildIcon==1013 and n.tags.T,"put first in another list, it's that list"); put(m,x,true); order("= Raid,Standard,Night,= Other,Standard,= Last,Standard,Two,= Temp,Standard 2,= Solo,Standard")
  -- the only build of a list takes that with it, so it asks. Without a name of its own it has the list's. A folded list takes it too
  local was=rows(); dialog=nil; put(l,n,true); assert(rows()==was and dialog.title:find("only build of Solo",1,true)); accept(); order("= Raid,Standard,Night,= Other,Standard,= Last,Standard,Two,= Temp,Standard 2,Solo"); assert(l.of==n.id and l.icon==1015 and l.tags==nil and l.buildIcon==nil)
  core.SetFolded(ns.book,P,S,n,true); core.Refresh(); put(m,n,false,"list"); order("= Raid,Standard,Night,= Other,Standard,"..rest..",= Temp"); core.SetFolded(ns.book,P,S,n,false); core.Refresh(); order(start..",= Temp,Standard 2,Solo,Two")
  -- nor anywhere else: onto a section or a recommended list, or to a list that's gone when the question is answered
  was=rows(); dialog=nil; local from,o=r(m,"build"),row("My Lists"); from.__s.OnDragStart(from); o.IsMouseOver=function() return true end; from.__s.OnDragStop(from); o.IsMouseOver=nil; assert(rows()==was and dialog==nil); put(x,n,true); ns.DeleteList(P,S,n); accept(); core.Refresh(); order(start); assert(x.of==nil)
  ns.SetFavourite(P,S,nil); core.Select(P,S) end
 -- a build is duplicated to any of the lists, its own first, or to a new one. A recommended build too
 do local start="= Raid,Standard,Night,= Other,Standard,"..rest; local function dup(w) menu=nil; w.options.__s.OnClick(w.options); return menu["Duplicate to"] end
  local to=dup(r(bb,"build")); assert(table.concat(to.order,",")=="Raid,Other,Last,-,New list...",table.concat(to.order,",")); to.Raid(); assert(dialog.editBox.t=="Night copy"); dialog=nil
  to.Other(); assert(dialog.title:find("Other") and dialog.editBox.t=="Night"); accept(); order("= Raid,Standard,Night,= Other,Standard,Night,"..rest); local copy=ns.Builds(P,S,other)[1]; assert(copy.items[1]==902 and copy.icon==1011 and char.list.last=="#"..copy.id); ns.DeleteList(P,S,copy)
  dup(r(bb,"build"))["New list..."](); assert(dialog.editBox.t=="Raid copy"); accept("Solo"); order(start..",= Solo,Night"); copy=ns.MyLists(P,S)[#ns.MyLists(P,S)]; assert(copy.of==nil and copy.items[1]==902 and copy.build=="Night" and copy.buildIcon==1011 and copy.icon==1012 and copy.tags.T and copy.tags~=a.tags); ns.DeleteList(P,S,copy); core.Refresh()
  dup(r(a,"build"))["New list..."](); accept("Solo"); order(start..",= Solo,Standard"); copy=ns.MyLists(P,S)[#ns.MyLists(P,S)]; ns.DeleteList(P,S,copy); core.Refresh()
  local w; for _,p in ipairs(b.provided.rows) do if p:IsShown() and p.part=="build" then w=w or p end end; local set,name=w.list,w.version.name; to=dup(w); assert(to.order[1]=="Raid"); to.Other(); assert(dialog.editBox.t==name); accept("Best"); copy=ns.Builds(P,S,other)[1]; assert(copy.name=="Best" and copy.items[1]==set.items[1]); ns.DeleteList(P,S,copy)
  core.Refresh(); dup(w)["New list..."](); accept("Mine"); order(start..",= Mine,"..name); ns.DeleteList(P,S,ns.MyLists(P,S)[#ns.MyLists(P,S)]); core.Select(P,S); order(start) end
 -- the name window stays about the list, and a build is made for it, when another is put first meanwhile
 do local e=TomzopoToolsListEditor; r(a,"list").options.__s.OnClick(r(a,"list").options); menu["Name, icon and tags..."](); menu["New build"].Blank(); local ask=dialog; put(bb,a); e.BorderBox.IconSelectorEditBox:SetText("Raids"); e:OkayButton_OnClick(); dialog=ask; accept("New"); order("= Raids,Night,Standard,New,= Other,Standard,"..rest) end

 -- the favourite: one for each spec, which opens instead of the first. The star is left of every build, and not on lists
 local function star(l) local s=r(l,"build").star; assert(s:IsShown()); s.__s.OnEnter(s); s.__s.OnClick(s) end; local function back() core.Select("ROGUE","Combat"); core.Select(P,S); return char.list.last end
 for _,l in ipairs({b.rows,b.provided}) do for _,w in ipairs(l.rows) do if w:IsShown() then assert(w.star:IsShown()==(w.part=="build")) end end end
 star(x); assert(ns.IsFavourite(P,S,x) and back()=="#"..x.id); star(other); assert(not ns.IsFavourite(P,S,x) and back()=="#"..other.id); star(other); assert(ns.Favourite(P,S)==nil and back()=="#"..bb.id)
 lists().Raids(); star(bb); lists().Other(); core.Select(P,S); assert(char.list.last=="#"..other.id,"only another spec opens the favourite"); assert(back()=="#"..bb.id)
 -- the same star on the builds in the dropdown, which goes out when another is clicked. fakes: the game's menu rows
 do local gens={}; MenuTemplates={AttachBasicButton=function(row) local x=_G.new("b"); row.button=x; return x end}; local rowsOf=function() local all={}; f.dropdown.__gen(nil,{CreateDivider=function() end,CreateButton=function() return {CreateButton=function() end} end,
   CreateRadio=function(_,t) local d={AddInitializer=function(_,init) local w={}; w.AttachTexture=function() w.star=_G.new("t"); w.star.SetDesaturated=function(s,v) s.lit=not v end; return w.star end; init(w); all[#all+1]=w end}; return d end}); return all end
  lists().Raids(); local m=rowsOf(); assert(#m==#ns.Builds(P,S,bb)+1); local function lit() local t={}; for i,w in ipairs(m) do t[i]=tostring(w.star.lit) end; return table.concat(t,",") end
  m[2].button.__s.OnEnter(); m[2].button.__s.OnClick(); assert(lit()=="false,true,false",lit()); assert(ns.IsFavourite(P,S,ns.Builds(P,S,bb)[1])); m[1].button.__s.OnClick(); assert(lit()=="true,false,false" and ns.IsFavourite(P,S,bb)); m[1].button.__s.OnClick(); assert(ns.Favourite(P,S)==nil)
  core.Select("HUNTER","Survival"); lists()["Pre-Raid"](); m=rowsOf(); assert(#m==3); m[3].button.__s.OnClick(); local _,p=ns.Favourite("HUNTER","Survival"); assert(p.version=="Ranged" and p.list=="PreBiS"); m[3].button.__s.OnClick()
  core.Select("DRUID","Feral","Cat"); lists()["Tier 1"](); m=rowsOf(); assert(#m==1,"a version without the open list"); m[1].button.__s.OnClick(); _,p=ns.Favourite("DRUID","Feral"); assert(p.version=="Cat" and p.list=="BiS" and lit()=="true"); m[1].button.__s.OnClick(); MenuTemplates=nil; core.Select(P,S) end
 ns.SetFavourite(P,S,bb); core.SetFolded(ns.book,P,S,bb,true); ns.PlaceBuild(P,S,a,bb); assert(core.IsFolded(ns.book,P,S,a) and not core.IsFolded(ns.book,P,S,bb),"being folded is the list's"); core.SetFolded(ns.book,P,S,a,false); core.Refresh(); assert(ns.IsFavourite(P,S,bb) and not ns.IsFavourite(P,S,a) and bb.of==a.id and back()=="#"..bb.id and words(f.dropdown.__text)=="Night","the favourite is the build, wherever it goes"); star(a); star(bb); assert(not ns.IsFavourite(P,S,a) and back()=="#"..bb.id)
 r(a,"list").options.__s.OnClick(r(a,"list").options); menu["Duplicate with its builds"](); accept("Copy"); assert(back()=="#"..bb.id,"a copy is the favourite")
 ns.DeleteList(P,S,a); assert(next(db.favourites)==nil and back()=="#"..other.id,"a favourite that's gone");
 -- a recommended one too, over the player's own lists, and it opens its version
 do local H,U="HUNTER","Survival"; local mine=ns.NewList(H,U,"Mine"); core.Select(H,U); assert(char.list.last=="#"..mine.id); local function at(version) for i,w in ipairs(b.provided.rows) do if w:IsShown() and w.part=="build" and w.version.name==version and w.list.name=="PreBiS" then return w end end error("no row") end
  local function click(w) w.star.__s.OnEnter(w.star); w.star.__s.OnClick(w.star) end; local function opens() core.Select("ROGUE","Combat"); core.Select(H,U); return core.selected.version.name.." "..char.list.last end
  click(at("Ranged")); assert(ns.IsFavourite(H,U,at("Ranged").list,at("Ranged").version) and not ns.IsFavourite(H,U,at("Melee").list,at("Melee").version) and char.list.last=="#"..mine.id,"a star shouldn't open it")
  assert(opens()=="Ranged PreBiS" and at("Ranged").selected,opens()); core.Select(H,U,"Melee"); assert(core.selected.version.name=="Melee" and char.list.last=="PreBiS"); lists().Mine(); assert(char.list.last=="#"..mine.id)
  click(at("Melee")); assert(opens()=="Melee PreBiS"); click(at("Melee")); assert(opens()=="Melee weave #"..mine.id,opens()); ns.DeleteList(H,U,mine); core.Select(P,S) end while ns.MyLists(P,S)[1] do ns.DeleteList(P,S,ns.MyLists(P,S)[1]) end; TomzopoToolsGearCharDB.tooltipLists={}; ns.ListsChanged(); b:Hide() end
print=oldPrint; print("list browser checked")
