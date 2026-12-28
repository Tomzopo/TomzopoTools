CharacterFrame=new("f"); CharacterFrame.__shown=true; CharacterFrame.__w=540
function enter() for _,x in ipairs(frames) do if x.__ev and x.__ev.PLAYER_ENTERING_WORLD then x.__s.OnEvent(x,"PLAYER_ENTERING_WORLD") end end; flush() end
