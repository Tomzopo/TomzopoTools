return function(ns) for class,i in pairs({ROGUE=1,PALADIN=3,HUNTER=3}) do
      local v=ns.Classes[class][i].versions; v[#v+1]={name="Made up",consumes=v[#v].consumes} end end
