assert(f.consumes:IsShown() and f.progress.text.__text:find("ready") and f.dropdown.__text=="Bear: Default" and not option("showCosmetic") and table.concat(optionPages,",")=="Tomzopo Tools,Consumables")
f:Hide(); TomzopoTools_Toggle(); assert(f.lists:IsShown() and f.dropdown.__pt[2]==246,"no list dropdown"); assert(f.consumes:IsShown() and TomzopoToolsGearDB==nil)
