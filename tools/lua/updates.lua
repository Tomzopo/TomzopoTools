---- newer versions, heard from other players' addons
local f=TomzopoToolsFrame; local up; for _,x in ipairs(frames) do if x.__ev and x.__ev.CHAT_MSG_ADDON then up=x end end
local said,oldPrint={},print; print=function(t) said[#said+1]=t end
local function fire(...) up.__s.OnEvent(up,...) end
local function hear(v,channel) fire("CHAT_MSG_ADDON","TomzopoTools",v,channel or "GUILD","Someone-Realm") end
local function took(want) local got=table.concat(sent,","); sent={}; assert(got==want,"sent "..got.." not "..want) end
local function told(want) local n=#said; local last=said[n]; said={}; if want then assert(n==1 and last:find(want,1,true),want) else assert(n==0,last) end end
local function start(v,login) addonVersion=v; core.update=nil; timers={}; fire("PLAYER_ENTERING_WORLD",login,not login); flush() end
local function fresh(v) TomzopoToolsDB.update=nil; start(v,true); sent,said={},{} end
-- who's told what on login, and on joining a group
flush(); fresh("v1.0.0"); start("v1.0.0",true); took("")
inGuild=true; start("v1.0.0",true); took("GUILD v1.0.0"); group="PARTY"; start("v1.0.0",true); took("GUILD v1.0.0,PARTY v1.0.0")
for _,g in ipairs({"PARTY","RAID","INSTANCE_CHAT"}) do group=g; fire("GROUP_JOINED"); flush(); took(g.." v1.0.0") end
start("v1.0.0",false); took(""); fire("PLAYER_ENTERING_WORLD",false,false); flush(); took(""); group=nil
-- a newer one is said once, and is in the title of the full window only
f:Hide(); TomzopoTools_Toggle(); assert(not f.__title:find("available")); hear("v1.1.0"); told("v1.1.0 is available, and you have v1.0.0"); hear("v1.1.0"); told()
assert(f.__title:find("(v1.1.0 is available)",1,true)); f:Hide()
CharacterFrame:Show(); TomzopoToolsCharacterTab.__up(TomzopoToolsCharacterTab,"LeftButton",true); assert(core.Docked() and f:IsShown() and not f.__title:find("available")); f:Hide()
local line; GameTooltip.AddLine=function(_,t) line=t end; TomzopoToolsMinimapButton.__s.OnEnter(TomzopoToolsMinimapButton); assert(line=="v1.1.0 is available"); GameTooltip.AddLine=nil
hear("v1.0.9"); told(); assert(core.update=="v1.1.0"); hear("v1.10.0"); told("v1.10.0"); took("")
-- remembered at the next login, quietly on a /reload, until it's installed or not heard for a week
start("v1.0.0",true); told("v1.10.0"); start("v1.0.0",false); told(); assert(core.update=="v1.10.0")
clock=clock+6*86400; hear("v1.10.0"); clock=clock+6*86400; start("v1.0.0",true); told("v1.10.0")
clock=clock+8*86400; start("v1.0.0",true); told(); assert(TomzopoToolsDB.update==nil and core.update==nil)
hear("v1.10.0"); told("v1.10.0"); start("v1.10.0",true); told(); assert(TomzopoToolsDB.update==nil)
-- full releases are for everyone, betas for those on a beta or alpha, and alphas for those on an alpha; the full release is newer than its beta
for _,t in ipairs({{"v1.0.0","v1.1.0-beta"},{"v1.0.0-beta","v1.0.0",true},{"v1.0.0-beta","v1.1.0-beta",true},{"v1.0.0-beta","v1.1.0-alpha"},{"v1.0.0-alpha","v1.1.0-beta",true},{"v1.1.0-alpha","v1.0.0-beta"},{"v1.0.0-alpha","v1.1.0-alpha",true},{"v1.0.0-alpha","v1.1.0",true},{"v1.0.0-beta","v1.1.0",true},{"v1.1.0-beta","v1.0.0"},{"v1.0.0","v1.0.0-beta"}}) do
  fresh(t[1]); hear(t[2]); told(t[3] and t[2]) end
-- anything else is ignored, and so is everything on the working copy
fresh("v1.0.0"); for _,v in ipairs({"","v2","v2.0.0-rc","v2.0.0beta","v2.0.0-","2.0.0","v2.0.0 |cffff0000","@project-version@","v"..("9"):rep(30)..".0.0"}) do hear(v); told() end
hear("v2.0.0","WHISPER"); told(); fire("CHAT_MSG_ADDON","Questie","v2.0.0","GUILD","x"); told(); flush(); took("")
fresh("@project-version@"); start("@project-version@",true); hear("v2.0.0"); hear("v0.1.0"); flush(); told(); took("")
-- somebody with an older one is answered, once, unless another player already has
fresh("v1.5.0"); hear("v1.0.0"); hear("v1.1.0"); took(""); flush(); took("GUILD v1.5.0"); hear("v1.5.0"); flush(); took("")
hear("v1.0.0","RAID"); hear("v1.5.0","RAID"); flush(); took(""); hear("v1.0.0"); hear("v1.4.0"); flush(); took("GUILD v1.5.0"); told()
hear("v1.0.0"); hear("v1.6.0-beta"); flush(); took("GUILD v1.5.0") -- a beta is no answer to somebody on a full release
fresh("v1.5.0-beta"); hear("v1.0.0"); flush(); took("")
print=oldPrint; addonVersion="v0.0.0"; inGuild=false; core.update=nil; TomzopoToolsDB.update=nil; core.DrawTitle()
print("updates checked")
