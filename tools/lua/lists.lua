-- the player's own lists: made, copied, renamed, deleted, shared as text, and made from changes to the provided lists
login()
local db=TomzopoToolsGearDB
equip=setmetatable({},{__index=function(_,id) return "INVTYPE_HEAD" end})
local function set(class,i,v,l) local sp=ns.Classes[class][i]; local ver=sp.versions[v]; return ver.sets[l],sp,ver,ns.SetKey(class,sp,ver,ver.sets[l]) end
-- blank, and names
local a=ns.NewList("DRUID","Balance","  My\n|cffff0000raid|r  list "); assert(a.name=="My cffff0000raid r list" and next(a.items)==nil and ns.MyLists("DRUID","Balance")[1]==a,a.name)
ns.RenameList("DRUID","Balance",a,"Raid"); local b=ns.NewList("DRUID","Balance","Raid"); assert(a.name=="Raid" and b.name=="Raid 2" and a.id~=b.id)
ns.RenameList("DRUID","Balance",a,"Raid"); assert(a.name=="Raid","its own name was taken"); ns.RenameList("DRUID","Balance",a," | "); assert(a.name=="Raid","renamed to nothing")
assert(#ns.CleanName(("x"):rep(99))==40 and ns.CleanName("x"..("é"):rep(40))=="x"..("é"):rep(19),"cut inside a letter")
ns.DeleteList("DRUID","Balance",a); assert(#ns.MyLists("DRUID","Balance")==1); ns.DeleteList("DRUID","Balance",b); assert(db.lists["DRUID/Balance"]==nil and #ns.MyLists("DRUID","Balance")==0)
assert(ns.NewList("DRUID","Balance","Raid").id>b.id,"an id used again"); db.lists={}
-- every provided list: the copy draws the same, and survives being shared; a copy's changes leave the provided one alone
local n=0
for class,specs in pairs(ns.Classes) do for _,sp in ipairs(specs) do for _,v in ipairs(sp.versions) do for _,s in ipairs(v.sets) do
  local copy=ns.NewList(class,sp.name,ns.ListName(s),s); n=n+1
  local text=ns.ExportList(class,sp.name,copy); local function gearOf(t) return t:match("^TZT1![^!]+![^!]+![^!]+(.*)!%x+$") end; assert(gearOf(text)==gearOf(ns.ExportList(class,sp.name,s)),"a provided list shared differently"); assert(not text:find("[|%s]"),text)
  local read,why=ns.ReadList(" "..text:sub(1,20).."\n"..text:sub(21).." "); assert(read,why); local back=ns.ImportList(read); assert(back~=copy and back.name~=copy.name and read.class==class and read.spec==sp.name)
  for _,slot in ipairs(ns.SLOT_ORDER) do if not ns.COSMETIC[slot] then for _,l in ipairs({copy,back}) do
    assert(ns.GetSlotItem("x",l,slot)==ns.GetSlotItem("x",s,slot) and l.enchant[slot]==(l.items[slot] and s.enchant and s.enchant[slot]),slot)
    assert(l.suffix[slot]==(s.suffix and s.suffix[slot]),"suffix") end end end
  for i,p in ipairs(s.presets or {}) do for _,l in ipairs({copy,back}) do assert(l.presets[i].name==p.name and l.presets[i]~=p); for _,slot in ipairs(ns.SLOT_ORDER) do assert(ns.PresetItem("x",l,slot,l.presets[i])==ns.PresetItem("x",s,slot,p),p.name.." lost slot "..slot) end end end
  copy.items[1]=1; assert(s.items[1]~=1) end end end end
db.lists={}
-- sections go along, and rings share theirs under the first slot
do local s={name="x",items={[1]=11,[11]=5,[12]=6},situational={[1]={12}},alts={[1]={13,14},[12]={7}}}
  local l=ns.NewList("MAGE","Fire","Secs",s); assert(table.concat(l.alts[1],",")=="13,14" and l.situational[1][1]==12 and l.alts[11][1]==7 and l.alts[12]==nil)
  local back=ns.ReadList(ns.ExportList("MAGE","Fire",l)).list; assert(table.concat(back.alts[1],",")=="13,14" and back.situational[1][1]==12 and back.alts[11][1]==7)
  owned[13]=1; ns.ScanAll(); assert(TomzopoToolsGearCharDB.seen[13]==1,"own lists aren't scanned"); owned[13]=nil; db.lists={} end
-- presets go along, each with its own slots, and the one picked is forgotten with its list
do local s={name="x",items={[1]=11,[16]=5},situational={[1]={12}},presets={{name="Boss: 1, 2!",items={[1]=12,[16]=0}},{name="None",items={}}}}
  local l=ns.NewList("MAGE","Fire","Pre",s); assert(l.presets~=s.presets and l.presets[1].items~=s.presets[1].items)
  local back=ns.ReadList(ns.ExportList("MAGE","Fire",l)).list; assert(#back.presets==2 and back.presets[1].name=="Boss: 1, 2!" and back.presets[1].items[1]==12 and back.presets[1].items[16]==0 and next(back.presets[2].items)==nil)
  local key="MAGE/Fire/#"..l.id; ns.PickPreset(key,l.presets[1]); assert(ns.Preset(key,l)==l.presets[1]); ns.DeleteList("MAGE","Fire",l); assert(TomzopoToolsGearCharDB.presets[key]==nil); db.lists={} end
-- text from others: broken or foreign text is refused, and odd values are left out
do local l=ns.NewList("MAGE","Fire","Café! 100%",(set("MAGE",2,1,1))); local text=ns.ExportList("MAGE","Fire",l); assert(ns.ReadList(text).name=="Café! 100%")
  for _,bad in ipairs({"","hello",text:sub(1,-12),(text:gsub("MAGE","MAGI")),(text:gsub("^TZT1","TZT2"))}) do local r,why=ns.ReadList(bad); assert(r==nil and type(why)=="string",bad) end
  assert(ns.ReadList(nil)==nil)
  local function sign(body) local a,b=1,0; for i=1,#body do a=(a+body:byte(i))%65521; b=(b+a)%65521 end; return body..("!%04X%04X"):format(b,a) end
  local r=assert(ns.ReadList(sign("TZT1!MAGE!Fire!%7Cx%0A!1:5:999999:%7Cx!5:6:0:of%20%7Cx!6:7:0:of%20Magic!4:6:0:!99:7:0:!2:0:0:!3:99999999999:0:!a1:8,8,x,0!s19:3!junk!1"))); l=r.list
  assert(r.name=="x" and l.items[1]==5 and l.enchant[1]==nil and l.suffix[1]==nil and l.items[5]==6 and l.suffix[5]==nil and l.suffix[6]=="of Magic" and l.items[4]==nil and l.items[99]==nil and l.items[2]==nil and l.items[3]==nil and #l.alts[1]==1 and l.situational[19]==nil)
  do local many={}; for i=1,50 do many[i]="p:n"..i..":1:5" end
    local p=ns.ReadList(sign("TZT1!MAGE!Fire!x!1:5:0:!p:%7Cx%0A:1:7,4:6,19:6,99:7,2:0,3:99999999999,junk!p:x:1:8!p:%7C:1:5!p::1:5!p:y!"..table.concat(many,"!"))).list.presets
    assert(#p==30 and p[1].name=="x" and p[1].items[1]==7 and p[1].items[2]==0 and p[1].items[3]==nil and p[1].items[4]==nil and p[1].items[19]==nil and p[1].items[99]==nil and p[2].name=="n1") end
  assert(ns.ReadList(sign("TZT1!MAGE!Holy!x!1:5:0:"))==nil and ns.ReadList(sign("TZT1!NOBODY!Fire!x!1:5:0:"))==nil); db.lists={} end
-- changes to the provided lists become a list, as the player saw them, and the provided one is as it came
do local s,sp,_,key=set("DRUID",1,1,1); local first=s.items[1]
  ns.Promote(key,s,1,901); ns.AddItem(key,2,902,"situational"); ns.SetSlotItem(key,s,3,0); ns.SetSlotEnchant(key,s,5,0)
  local _,_,_,same=set("DRUID",1,1,2); db.owned[same]={[1]=true}; db.custom["DRUID/Gone/Standard/BiS"]={[1]=5}
  local hs,hsp,hv,hkey=set("DRUID",3,2,1); ns.SetSlotItem(hkey,hs,1,903)
  assert(ns.MoveChanges()==2,"not two lists"); local l=ns.MyLists("DRUID","Balance"); assert(#l==1 and l[1].name=="My Tier 1",l[1].name); l=l[1]
  assert(l.items[1]==901 and l.alts[1][1]==first and l.situational[2][1]==902 and l.items[3]==nil and l.enchant[5]==nil and l.items[6]==s.items[6])
  assert(ns.GetSlotItem(key,s,1)==first and db.custom[key]==nil and db.owned[key]==nil and db.owned[same]==nil and db.custom["DRUID/Gone/Standard/BiS"])
  local h=ns.MyLists("DRUID","Feral Bear")[1]; assert(h.name=="My Hybrid Default" and h.items[1]==903,h.name); assert(ns.MoveChanges()==0 and #ns.MyLists("DRUID","Balance")==1,"moved twice") end
-- changes to a cheap list, from before there was none, end up in the player's own copy of the Pre-Raid list
do db.lists={}; db.custom["SHAMAN/Elemental/Standard/PreBiS (Budget)"]={[1]=905}; ns.InitDB(); assert(ns.MoveChanges()==1); local l=ns.MyLists("SHAMAN","Elemental")[1]
  assert(l.name=="My Pre-Raid" and table.concat(l.alts[1],","):find("905") and l.items[1]==set("SHAMAN",1,1,2).items[1],l.name); db.lists={} end
print("own lists copied and shared: "..n)
