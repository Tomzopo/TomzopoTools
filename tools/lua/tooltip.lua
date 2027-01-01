---- tracked lists in item tooltips
local db,char=TomzopoToolsGearDB,TomzopoToolsGearCharDB
for _,n in ipairs({"custom","added","situational","owned"}) do db[n]={} end; char.tooltipLists={}; ns.ListsChanged()
local function find(class,i,list) local sp=ns.Classes[class][i]; for _,s in ipairs(sp.versions[1].sets) do if s.name==list then return ns.SetKey(class,sp,sp.versions[1],s),s end end end
-- the marks' pictures as words, so what a tooltip says is "label=part, ..."
local MARK={["LeaderIcon"]="bis",["Icon_8:"]="situational",["RefreshButton"]="alternatives",["Icon_1:"]="bis",["Icon_3:"]="situational",["Icon_4:"]="alternatives"}
local function says(id) local out={}; for _,l in ipairs(itemTooltip(id)) do local part; for k,v in pairs(MARK) do if l[2]:find(k,1,true) then part=v end end
  assert(part and l[1]:find("^|T[^|]*ClassIcon_%u+:[^|]*|t |T[^|]*|t |T[^|]*|t [^|]*"),l[1]); out[#out+1]=l[1]:gsub("|T.-|t ",""):gsub("  |cffc0c0c0.-|r$","").."="..part end; return table.concat(out,", ") end
local key,set=find("DRUID",1,"BiS"); local preKey,pre=find("DRUID",1,"PreBiS"); local mageKey,mage=find("MAGE",1,"BiS")
local head=set.items[1]
assert(says(head)=="","something on no tracked list"); char.tooltipLists[key]=true; ns.ListsChanged()
assert(says(head)=="Standard: Tier 1=bis" and says(1)=="" and #itemTooltip(nil)==0,says(head))
assert(itemTooltip(head)[1][1]:find("Spell_Nature_StarFall",1,true),"not the spec's icon")
-- the class's icon, the spec's, then the list's
assert(itemTooltip(head)[1][1]:find("ClassIcon_DRUID:.*Spell_Nature_StarFall:.*"..ns.ListIcon(set):match("[^\\]+$")..":"),itemTooltip(head)[1][1])
-- after an empty line, each on a band, and nothing for what's on no list
do local l,plain=itemTooltip(head); assert(#plain==1 and plain[1]==" " and l[1][3]==6 and l[1][4] and l[1][2]:find("^BiS |T")); l,plain=itemTooltip(1); assert(#l==0 and #plain==0)
 l,plain=itemTooltip(head,1); assert(#l==0 and #plain==0,"a spell with an item's ID") end
-- each part, as the player changes the list, and an item in two of them once, in the best
ns.AddItem(key,1,900001,"situational"); ns.AddItem(key,1,900002); assert(says(900001)=="Standard: Tier 1=situational" and says(900002)=="Standard: Tier 1=alternatives")
ns.AddItem(key,2,900001); assert(says(900001)=="Standard: Tier 1=situational",says(900001))
ns.Promote(key,set,1,900002); assert(says(900002)=="Standard: Tier 1=bis" and says(head)=="Standard: Tier 1=alternatives")
ns.RemoveItem(key,1,head); assert(says(head)==""); ns.SetSlotItem(key,set,1,0); assert(says(900002)=="")
ns.SetSlotItem(key,set,1,nil); assert(says(head)=="Standard: Tier 1=bis")
-- a ring in use in one slot and on offer for the other
ns.AddItem(key,11,900003); ns.SetSlotItem(key,set,12,900003); assert(says(900003)=="Standard: Tier 1=bis",says(900003))
-- several lists, the player's own class first, and ones that are gone
char.tooltipLists[mageKey],char.tooltipLists[preKey]=true,true; char.tooltipLists["DRUID/Balance/#7"],char.tooltipLists["GONE/x/y/z"],char.tooltipLists["DRUID"]=true,true,true; ns.ListsChanged()
for _,k in ipairs({key,preKey,mageKey}) do ns.AddItem(k,1,900004) end
assert(says(900004)=="Standard: Tier 1=alternatives, Standard: Pre-Raid=alternatives, Standard: Tier 1=alternatives",says(900004))
-- each band in its list's class colour, whatever the part, and the word in the part's
do local was=RAID_CLASS_COLORS; local function c(r,g,b) return {r=r,g=g,b=b,WrapTextInColorCode=function(_,t) return t end} end
 RAID_CLASS_COLORS={DRUID=c(1,0.49,0.04),MAGE=c(0.25,0.78,0.92)}; ns.ListsChanged(); local l=itemTooltip(900004)
 assert(l[1][4].color[2]==0.49 and l[2][4].color[2]==0.49 and l[3][4].color[2]==0.78,"not the class's colour"); RAID_CLASS_COLORS=was; ns.ListsChanged() end
-- with the spec and class, also the character's own
do local l=itemTooltip(900004); local own,other=l[1][1],l[3][1]; assert(core.PlayerClass()=="DRUID" and own:find("  |cffc0c0c0"..ns.Classes.DRUID[1].name.." "..core.ClassName("DRUID").."|r",1,true),own)
 assert(other:find("  |cffc0c0c0"..ns.Classes.MAGE[1].name.." "..core.ClassName("MAGE").."|r",1,true),other) end
-- with several versions the list has its version's name
do local sp=ns.Classes.HUNTER[3]; local k=ns.SetKey("HUNTER",sp,sp.versions[1],sp.versions[1].sets[1]); char.tooltipLists[k]=true; ns.ListsChanged(); ns.AddItem(k,1,900005); assert(says(900005)==sp.versions[1].name..": Tier 1=alternatives",says(900005)) end
-- the player's own lists: their changes, name and icon, for any version, and gone once deleted, by themselves or with their heading
do local l=ns.NewList("HUNTER","Survival","Mine",{items={[1]=900010},alts={[1]={900011}}}); local k=ns.SetKey("HUNTER",ns.Classes.HUNTER[3],nil,l); char.tooltipLists[k]=true; ns.ListsChanged()
 assert(k:find("/#"..l.id.."$") and says(900010)=="Mine: Standard=bis" and says(900011)=="Mine: Standard=alternatives",says(900010)); assert(itemTooltip(900010)[1][1]:find(core.Classes.HUNTER[3].icon,1,true),"not the spec's icon")
 ns.AddItem(k,1,900012,"situational"); assert(says(900012)=="Mine: Standard=situational"); ns.Promote(k,l,1,900012); assert(says(900012)=="Mine: Standard=bis" and says(900010)=="Mine: Standard=situational",says(900010))
 ns.book.RenameList("HUNTER","Survival",l,"Renamed"); l.icon=12345; assert(says(900012)=="Renamed: Standard=bis" and itemTooltip(900012)[1][1]:find("|T12345:",1,true),"renamed, or a new icon")
 local read=ns.ReadList(ns.ExportList("HUNTER","Survival",l,k)); assert(says(900012)=="Renamed: Standard=bis"); local back=ns.book.Import(read); char.tooltipLists[ns.SetKey("HUNTER",ns.Classes.HUNTER[3],nil,back)]=true; ns.ListsChanged()
 assert(says(900012)=="Renamed: Standard=bis, Renamed 2: Standard=bis",says(900012)); ns.book.DeleteList("HUNTER","Survival",l); assert(says(900012)=="Renamed 2: Standard=bis" and char.tooltipLists[k],says(900012))
 ns.book.DeleteHeading("HUNTER","Survival",back.heading); assert(says(900012)=="" and says(900011)=="","still there without its heading"); db.headings=nil end
-- a list's first build by its name, and a recommended list of a spec with one version
do local l=ns.NewList("ROGUE","Assassination","Mine",{items={[1]=900040}}); l.build="Mutilate"; local sp=ns.Classes.ROGUE[1]; char.tooltipLists[ns.SetKey("ROGUE",sp,nil,l)]=true
 local k=ns.SetKey("ROGUE",sp,sp.versions[1],sp.versions[1].sets[1]); char.tooltipLists[k]=true; ns.AddItem(k,1,900040); ns.ListsChanged(); assert(says(900040)=="Mine: Mutilate=bis, Mutilate: Tier 1=alternatives",says(900040))
 ns.book.NameBuild("ROGUE","Assassination",l,"Poison"); assert(says(900040):find("^Mine: Poison=bis"),"a build renamed: "..says(900040))
 ns.book.DeleteList("ROGUE","Assassination",l); char.tooltipLists[k]=nil; db.headings=nil; ns.ListsChanged() end
-- in the list browser's order: the player's own by section, list and build, then the recommended ones by list and version, and again once moved
do local C,S,book="DRUID","Feral",ns.book; local sp; for _,x in ipairs(ns.Classes[C]) do if x.name==S then sp=x end end; local was=char.tooltipLists; char.tooltipLists={}
 local function new(name) local l=book.SaveList(C,S,name,{items={[1]=900030}}); char.tooltipLists[ns.SetKey(C,sp,nil,l)]=true; return l end
 local a,b,a2=new("A"),new("B"),new("x"); a.icon=12346; book.MakeBuild(C,S,a,a2,"Two"); ns.ListsChanged()
 assert(itemTooltip(900030)[2][1]:find("|T12346:",1,true),"a build without its list's icon"); a2.icon=12347; ns.ListsChanged(); assert(itemTooltip(900030)[2][1]:find("|T12347:",1,true))
 local want={}; for _,name in ipairs({"BiS","PreBiS"}) do for _,v in ipairs(sp.versions) do for _,l in ipairs(v.sets) do if l.name==name then
  local k=ns.SetKey(C,sp,v,l); char.tooltipLists[k]=true; ns.AddItem(k,1,900030); want[#want+1]=v.name..": "..ns.ListName(l).."=alternatives" end end end end
 assert(#want==4,#want); local rest=", "..table.concat(want,", ")
 local function order(own) assert(says(900030)==own..rest,says(900030)) end
 order("A: Standard=bis, A: Two=bis, B: Standard=bis"); book.PlaceList(C,S,b,b.heading,a); order("B: Standard=bis, A: Standard=bis, A: Two=bis")
 book.PlaceBuild(C,S,a2,a); order("B: Standard=bis, A: Two=bis, A: Standard=bis")
 local home=b.heading; book.AddHeading(C,S,"Other"); book.PlaceList(C,S,b,"Other"); order("A: Two=bis, A: Standard=bis, B: Standard=bis")
 book.PlaceHeading(C,S,"Other",home); order("B: Standard=bis, A: Two=bis, A: Standard=bis")
 book.DeleteHeading(C,S,"Other"); book.DeleteHeading(C,S,home); db.headings=nil; char.tooltipLists=was; ns.ListsChanged() end
-- several items added at once, and a preset, which only shows items in other places: the tooltip says where the list has them
ns.AddAnywhere(key,set,900020); assert(says(900020):find("^Standard: Tier 1=alternatives"),says(900020))
set.presets={{name="Boss",items={[1]=900020}}}; ns.PickPreset(key,set.presets[1]); ns.ListsChanged(); assert(says(900020):find("^Standard: Tier 1=alternatives") and says(head):find("^Standard: Tier 1=bis"),says(head)); ns.PickPreset(key); set.presets=nil
-- either side's version of an item, whichever is on the list, for both sides, and once
for _,side in ipairs({"Alliance","Horde"}) do faction=side; for _,id in ipairs({19120,270275}) do
  ns.SetSlotItem(key,set,13,id); assert(says(19120):find("^Standard: Tier 1=bis") and says(19120)==says(270275) and not says(19120):find("bis.*Standard: Tier 1=bis, Standard: Tier 1"),side..id..says(19120)) end end
-- what the game keeps secret is left alone
issecretvalue=function() return true end; assert(#itemTooltip(head)==0); issecretvalue=nil
-- the style of the marks is a setting. Picking lists is checked with the list browser
char.tooltipLists={[key]=true}; ns.ListsChanged(); do local s=option("tooltipMarks"); local c=s.choices(); assert(s.page:find("Gear") and s.default=="pictures" and db.tooltipMarks=="pictures" and #c==2 and c[1].value=="pictures")
 assert(itemTooltip(head)[1][2]:find("LeaderIcon",1,true)); setOption("tooltipMarks",c[2].value); assert(itemTooltip(head)[1][2]:find("Icon_1:",1,true) and says(head)=="Standard: Tier 1=bis"); setOption("tooltipMarks","pictures") end
for _,n in ipairs({"custom","added","situational","owned"}) do db[n]={} end; char.tooltipLists={}; ns.ListsChanged()
-- what was tracked for the whole account: a character takes its own class's, once, and the rest stays for the others
db.tooltipLists={[key]=true,[mageKey]=true}; char.tooltipLists=nil; ns.InitTracked(); assert(char.tooltipLists[key] and not char.tooltipLists[mageKey] and db.tooltipLists[mageKey])
char.tooltipLists[key]=nil; ns.InitTracked(); assert(next(char.tooltipLists)==nil,"untracked, it came back"); db.tooltipLists=nil; char.tooltipLists=nil; ns.InitTracked(); assert(next(char.tooltipLists)==nil); ns.ListsChanged()
print("item tooltips checked")
