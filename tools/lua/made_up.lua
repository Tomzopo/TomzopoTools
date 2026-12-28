return function(ns, core, stream, low, high)
  local pool={} for slot=1,18 do local seen={}; pool[slot]={}
    for _,specs in pairs(ns.Classes) do for _,sp in ipairs(specs) do for _,v in ipairs(sp.versions) do for _,s in ipairs(v.sets) do
      local id=s.items[slot]; if id and not seen[id] then seen[id]=true; table.insert(pool[slot],id) end end end end end
    table.sort(pool[slot]) end
  ns.SimSettings[#ns.SimSettings+1]={stream,low,high}; local settings=#ns.SimSettings
  local function copy(t) if type(t)~="table" then return t end; local c={}; for k,v in pairs(t) do c[k]=copy(v) end; return c end
  local function list(from,name,url) local s=copy(from); s.name,s.url,s.settings,s.tier,s.alts=name,"https://example.com/"..url,settings,nil,{}
    for slot,id in pairs(s.items) do s.alts[slot]={}; for _,x in ipairs(pool[slot]) do if x~=id and #s.alts[slot]<10 then table.insert(s.alts[slot],x) end end end
    return s end
  local function swap(s,slot) s.items[slot],s.alts[slot][1]=s.alts[slot][1],s.items[slot]; return s end
  local function version(class,i,base) local sp=ns.Classes[class][i]; for _,v in ipairs(sp.versions) do if v.name==base then
    local m={name="Made up",credit="Gear sets from Some Guide by Someone, 2026-01-01",sets={}}; table.insert(sp.versions,m); table.insert(core.Classes[class][i].versions,{name="Made up"}); return m.sets,v.sets end end; error("no "..base) end
  local s,from=version("ROGUE",1,"Mutilate"); s[1]=list(from[1],"BiS","bis"); s[2]=list(from[2],"PreBiS","pre"); s[1].items[13]=19120
  ns.FactionTwins[19120]=270275; for _,id in ipairs({19120,270275}) do ns.Items[id]=ns.Items[id] or {"Trinket "..id,3,"Quest"} end
  s,from=version("PALADIN",3,"Holy Shock"); for i=1,2 do s[i]=list(from[i],from[i].name,"tier"..i); s[i].tier=swap(list(from[i],from[i].name.." (tier)","tier"..i),5); s[i].enchant[16]=1900 end
  s,from=version("HUNTER",3,"Ranged"); s[1]=list(from[1],"BiS","raid"); s[2]=list(from[2],"PreBiS","rep=av"); s[3]=swap(list(from[2],"PreBiS (Darkspear)","rep=darkspear"),3); s[4]=swap(list(from[2],"PreBiS (Cheap)","tier=cheap"),1)
end
