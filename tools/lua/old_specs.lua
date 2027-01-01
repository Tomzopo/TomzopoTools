-- cat and bear used to be specs of their own: what was saved and shared for them is Feral's now
local function gearList(id,name,heading,item,of) return {id=id,name=name,heading=heading,of=of,items={[1]=item},enchant={},suffix={},situational={},alts={}} end
equip=setmetatable({},{__index=function() return "INVTYPE_HEAD" end})
TomzopoToolsDB={folded={gear={["#1"]=true,["DRUID/Feral Bear/Default"]=true,["DRUID/Feral Cat/BiS"]=true,["MAGE/Fire/BiS"]=true}}}
TomzopoToolsGearDB={lastList=5,added={["DRUID/Feral Bear/#3"]={[1]={903}}},situational={["DRUID/Feral Cat/#1"]={[1]={904}}},owned={["DRUID/Feral Cat/#1"]={[1]=true}},enchants={["DRUID/Feral Bear/#3"]={[5]=0}},
  custom={["DRUID/Feral Cat/#1"]={[1]=905},["DRUID/Feral Cat/Cat/BiS"]={[1]=906},["DRUID/Feral Catnip/x"]={[1]=907}},tooltipLists={["DRUID/Feral Bear/#3"]=true,["DRUID/Feral Bear/Hybrid/Default"]=true,["DRUID/Feral Cat/Cat/PreBiS"]=true},
  lists={["DRUID/Feral Cat"]={gearList(1,"Raid","My Lists",901),gearList(2,"Fast","My Lists",901,1)},["DRUID/Feral Bear"]={gearList(3,"Raid","Tanking",902),gearList(4,"Fast","Tanking",902,3),gearList(5,"Own","My Lists",902)}},
  headings={["DRUID/Feral Bear"]={"Tanking","My Lists"}},favourites={["DRUID/Feral Cat"]=1,["DRUID/Feral Bear"]={version="Bear",list="Default"}}}
TomzopoToolsGearDB.lists["DRUID/Feral Cat"][1].link=7
TomzopoToolsConsumablesDB={lastList=8,lists={["DRUID/Feral Cat"]={{id=7,name="Cat food",heading="My Lists",picks={}}},["DRUID/Feral Bear"]={{id=8,name="Bear food",heading="My Lists",picks={}}}},favourites={["DRUID/Feral Bear"]=8}}
local function character(spec,version,list,food)
  TomzopoToolsCharDB={feral=spec,last={class="DRUID",spec=spec,version=version},sheet={class="DRUID",spec=spec,version=version}}
  TomzopoToolsGearCharDB={list={last=list,sheet="Default"},listSpec={last="DRUID/"..spec,sheet="MAGE/Fire"},presets={["DRUID/"..spec.."/"..list]="Boss"}}
  TomzopoToolsConsumablesCharDB={list={["DRUID/"..spec.."/"..version]=food}} end
character("Feral Bear","Hybrid","#3","#8")
local plainLogin=login; login=function() options={}; plainLogin() end -- the settings are registered once each
login(); local db,cdb=TomzopoToolsGearDB,TomzopoToolsConsumablesDB

-- the lists, in one order, with the sections together and a number for a name that's taken. Their ids are as they were
local function names(lists) local t={}; for i,l in ipairs(lists) do t[i]=l.id..":"..l.name..(l.of and "<"..l.of or "")..":"..l.heading end; return table.concat(t,",") end
assert(names(gear.MyLists("DRUID","Feral"))=="1:Raid:My Lists,2:Fast<1:My Lists,3:Raid 2:Tanking,4:Fast<3:Tanking,5:Own:My Lists,6:My Cat Tier 1:My Lists",names(gear.MyLists("DRUID","Feral")))
assert(table.concat(gear.Headings("DRUID","Feral"),",")=="My Lists,Tanking" and names(con.MyLists("DRUID","Feral"))=="7:Cat food:My Lists,8:Bear food:My Lists")
-- and what goes by them: changes, tracked lists, favourites, links and folded ones
local key="DRUID/Feral/#"; assert(db.custom[key..1][1]==905 and db.situational[key..1][1][1]==904 and db.owned[key..1][1] and db.added[key..3][1][1]==903 and db.enchants[key..3][5]==0)
assert(db.tooltipLists[key..3] and db.tooltipLists["DRUID/Feral/Hybrid/PreBiS"] and db.tooltipLists["DRUID/Feral/Hybrid/Default"]==nil and db.tooltipLists["DRUID/Feral/Cat/PreBiS"] and db.custom["DRUID/Feral Catnip/x"] and gear.MyLists("DRUID","Feral")[6].items[1]==906 and db.custom["DRUID/Feral/Cat/BiS"]==nil)
assert(gear.Favourite("DRUID","Feral").id==1 and con.Favourite("DRUID","Feral").id==8); assert(select(2,core.LinkedList(gear.book,"DRUID","Feral",gear.Favourite("DRUID","Feral"))).id==7)
local folded=TomzopoToolsDB.folded.gear; assert(folded["#1"] and folded["DRUID/Feral/Default"]==nil and folded["DRUID/Feral/BiS"] and folded["MAGE/Fire/BiS"])
local function leftOver(t,seen) for k,v in pairs(t) do for _,x in ipairs({k,v}) do if type(x)=="string" then assert(not x:find("Feral Cat$") and not x:find("Feral Bear") and not x:find("Feral Cat/"),x) end end; if type(v)=="table" then leftOver(v) end end end
local function check(version,list,food) local c,g,e=TomzopoToolsCharDB,TomzopoToolsGearCharDB,TomzopoToolsConsumablesCharDB
  assert(c.feral==nil and c.last.spec=="Feral" and c.last.version==version and c.sheet.spec=="Feral" and g.listSpec.last=="DRUID/Feral" and g.listSpec.sheet=="MAGE/Fire" and g.presets["DRUID/Feral/"..list]=="Boss" and e.list["DRUID/Feral/"..version]==food)
  for _,t in ipairs({TomzopoToolsDB,c,db,g,cdb,e}) do leftOver(t) end end
check("Hybrid","#3","#8")
-- another character after that, whose own data is still from before. The lists aren't moved twice
local before=names(gear.MyLists("DRUID","Feral")); character("Feral Cat","Cat","#1","#7"); login(); check("Cat","#1","#7"); assert(names(gear.MyLists("DRUID","Feral"))==before)
-- a list made with an older version since goes with the others
db.lists["DRUID/Feral Cat"]={gearList(9,"Raid","New",901)}; db.headings["DRUID/Feral Cat"]={"New"}; login()
assert(names(gear.MyLists("DRUID","Feral"))==before..",9:Raid 3:New" and table.concat(gear.Headings("DRUID","Feral"),",")=="My Lists,Tanking,New")
-- Bear's Default is Pre-Raid now, also for who has logged in since it was Feral's. Consumables' Default stays
do local was,cwas=db.favourites["DRUID/Feral"],cdb.favourites["DRUID/Feral"]; db.favourites["DRUID/Feral"],cdb.favourites["DRUID/Feral"]={version="Bear",list="Default"},{version="Bear",list="Default"}; db.custom["DRUID/Feral/Bear/Default"]={[1]=908}; login()
  local _,p=gear.Favourite("DRUID","Feral"); local _,c=con.Favourite("DRUID","Feral"); assert(p.version=="Bear" and p.list=="PreBiS" and c.list=="Default"); local l=gear.MyLists("DRUID","Feral"); assert(l[#l].name=="My Bear Pre-Raid" and l[#l].items[1]==908,l[#l].name)
  db.favourites["DRUID/Feral"],cdb.favourites["DRUID/Feral"]=was,cwas end
-- sections alone, without lists, and the old specs' order is the cat's first
db.lists,db.headings={},{["DRUID/Feral Bear"]={"Empty"}}; login(); assert(table.concat(gear.Headings("DRUID","Feral"),",")=="Empty" and #gear.MyLists("DRUID","Feral")==0)

-- what each character tracks moves too
do local g=TomzopoToolsGearCharDB; local was=g.tooltipLists; g.tooltipLists={["DRUID/Feral Cat/#1"]=true,["DRUID/Feral Bear/Bear/Default"]=true}; login()
 assert(g.tooltipLists["DRUID/Feral/#1"] and g.tooltipLists["DRUID/Feral/Bear/PreBiS"]); local n=0; for _ in pairs(g.tooltipLists) do n=n+1 end; assert(n==2); g.tooltipLists=was end
-- text shared before is for Feral, in both modules, and new text says so
for _,was in ipairs({"Feral Cat","Feral Bear"}) do
  local text=gear.ExportList("DRUID",was,gearList(nil,"Old","x",901)); assert(text:find("!"..core.Encode(was).."!",1,true)); local read=assert(gear.ReadList(text)); assert(read.spec=="Feral" and read.list.items[1]==901)
  local list=gear.ImportList(read); assert(gear.ExportList("DRUID","Feral",list):find("^TZT1!DRUID!Feral!"))
  assert(con.ReadList(con.ExportList("DRUID",was,{name="Old",picks={}})).spec=="Feral") end
-- it opens like any other spec: without a favourite or lists, on the version it was left on, or the first. Each has its own page on WowSims
db.lists,db.favourites,cdb.lists,cdb.favourites={},{},{},{}
C_ClassTalents={GetActiveConfigID=function() return 7 end}
C_Traits={GetConfigInfo=function() return {treeIDs={70}} end,GetGroupDisplayInfoByTreeID=function() return {{groupID=1},{groupID=2},{groupID=3}} end,GetGroupCurrencyInfo=function() return {{traitNodeGroupID=2,currencyInfos={{spent=27}}}} end}
TomzopoToolsCharDB.last=nil; TomzopoTools_Toggle(); local function at() return core.selected.spec.name.."/"..core.selected.version.name end; assert(at()=="Feral/Bear",at())
local function page() local _,url=gear.book.Source(); local _,other=con.book.Source(); assert(url==other); return url:match("forever/(.+)/$") end
assert(page()=="druid/feralbear"); core.Select("DRUID","Feral","Cat"); assert(page()=="druid/feralcat"); local _,url=gear.book.Source(nil,core.selected.spec.versions[1]); assert(url:find("feralbear"),"another version's than the open one")
TomzopoTools_Toggle(); TomzopoTools_Toggle(); assert(at()=="Feral/Cat",at())
print("old specs' lists moved")
