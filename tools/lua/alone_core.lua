local said; print=function(t) said=t end; login(); enter(); TomzopoTools_Toggle()
assert(said:find("Turn on a module") and TomzopoToolsFrame==nil and TomzopoToolsCharacterTab==nil and options.registered=="Tomzopo Tools" and #optionPages==1)
