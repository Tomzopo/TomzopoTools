assert(f.consumes:IsShown() and f.progress.text.__text:find("ready") and f.dropdown.__text=="Bear" and not option("showCosmetic") and table.concat(optionPages,",")=="Tomzopo Tools,Consumables")
f:Hide(); TomzopoTools_Toggle(); assert(f.dropdown.__pt[2]==68,"gap where the lists would be"); assert(f.consumes:IsShown() and TomzopoToolsGearDB==nil)
