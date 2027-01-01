TomzopoToolsCharDB={page=OTHER}; login(); TomzopoTools_Toggle(); local f=TomzopoToolsFrame; assert(f:IsShown() and f.__w==980)
assert(f.pages[ID] and not f.pages[OTHER] and not f.pages[ID]:IsShown() and core.TabsWidth()==0)
local function pick(dd,want) local n=0; dd.__gen(nil,{CreateTitle=function() end,CreateDivider=function() end,CreateButton=function() end,CreateRadio=function(s,name,isSel,go) if not go then return s end; n=n+1; if n==want then go(); assert(isSel(),name) end end}); return n end
for c=1,9 do for s=1,#specMenu()[c] do local m=specMenu()[c]; m[s].pick(); assert(m.isSel() and m[s].isSel(),m[s].name) for v=1,pick(f.dropdown,0) do pick(f.dropdown,v); assert(f.progress.text.__text) end end end
ev.__s.OnEvent(ev,"BAG_UPDATE_DELAYED"); flush(); f:Hide()
enter(); assert(f:IsShown() and f.__w==410 and f.specDropdown.__text:find("Balance")); for v=1,pick(f.dropdown,0) do pick(f.dropdown,v) end
pick(f.specDropdown,2); assert(f.dropdown:IsShown())
