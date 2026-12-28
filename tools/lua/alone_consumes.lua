assert(f.consumes[1]:IsShown() and f.progress.text.__text:find("ready") and f.dropdown.__text=="Cat" and not options.TomzopoTools_showCosmetic)
f:Hide(); TomzopoTools_Toggle(); assert(f.dropdown.__pt[2]==68,"gap where the lists would be"); assert(f.consumes[2]:IsShown() and TomzopoToolsGearDB==nil)
