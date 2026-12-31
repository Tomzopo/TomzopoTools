TomzopoToolsCharDB={page=OTHER}; login(); TomzopoTools_Toggle(); local f=TomzopoToolsFrame; assert(f:IsShown() and f.__w==980)
assert(f.pages[ID] and not f.pages[OTHER] and not f.pages[ID]:IsShown() and core.TabsWidth()==0)
local function pick(dd,want) local n=0; dd.__gen(nil,{CreateTitle=function() end,CreateRadio=function(_,name,isSel,go) n=n+1; if n==want then go(); assert(isSel(),name) end end}); return n end
for c=1,9 do pick(f.classDropdown,c) for s=1,pick(f.specDropdown,0) do pick(f.specDropdown,s) for v=1,pick(f.dropdown,0) do pick(f.dropdown,v); assert(f.progress.text.__text) end end end
ev.__s.OnEvent(ev,"BAG_UPDATE_DELAYED"); flush(); f.source.__s.OnClick(f.source); assert(popup:find("wowsims.com/forever/warrior",1,true)); f:Hide()
enter(); assert(f:IsShown() and f.__w==410 and f.specDropdown.__text:find("Balance")); for v=1,pick(f.dropdown,0) do pick(f.dropdown,v) end
pick(f.specDropdown,3); assert(f.dropdown:IsShown())
