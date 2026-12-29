-- Says when there's a newer version. Addons can't go online, so they tell each other: on login and on joining a group this
-- sends its version to the guild and group, and anyone there with a newer one answers with theirs.
local ADDON, ns = ...

local PREFIX = ADDON -- 16 letters at most
local REMEMBER = 7 * 24 * 60 * 60 -- seconds. A version nobody has any more, or that somebody made up, is forgotten after this.
local KINDS = { alpha = 1, beta = 2, [""] = 3 }

-- v1.2.3, v1.2.3-beta or v1.2.3-alpha as { 1, 2, 3, kind }. Nil for anything else, such as the working copy's.
local function Parse(text)
  if type(text) ~= "string" or #text > 20 then return end
  local a, b, c, suffix = text:match("^v(%d+)%.(%d+)%.(%d+)(.*)$")
  local kind = a and KINDS[suffix == "" and "" or suffix:match("^%-(%a+)$")]
  if kind then return { tonumber(a), tonumber(b), tonumber(c), kind } end
end

local function Newer(a, b)
  for i = 1, 4 do
    if a[i] ~= b[i] then return a[i] > b[i] end
  end
  return false
end
-- Full releases are for everyone, betas for those on a beta or alpha, and alphas only for those on an alpha.
local function Meant(a, b) return a[4] >= b[4] end
-- Worth telling somebody with version b about.
local function Suits(a, b) return Newer(a, b) and Meant(a, b) end

local function MyVersion()
  local text = C_AddOns.GetAddOnMetadata(ADDON, "Version")
  return Parse(text), text
end

-- quiet: only in the window's title and the minimap button's tooltip, not in the chat.
function ns.ShowUpdate(version, quiet)
  ns.update = version
  ns.DrawTitle()
  if quiet then return end
  local _, mine = MyVersion()
  ns.Print(version .. " is available, and you have " .. mine .. ". Update it where you got it, such as CurseForge.")
end

---------------------------------------------------------------- telling each other
local answering = {} -- by channel

local function Send(channel)
  answering[channel] = nil
  local mine, text = MyVersion()
  if mine then C_ChatInfo.SendAddonMessage(PREFIX, text, channel) end -- if the game refuses, as in a boss fight, there's a next time
end

local function SendToGroup()
  if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then Send("INSTANCE_CHAT") end
  if IsInRaid(LE_PARTY_CATEGORY_HOME) then Send("RAID")
  elseif IsInGroup(LE_PARTY_CATEGORY_HOME) then Send("PARTY") end
end

local ANSWERS = { GUILD = true, PARTY = true, RAID = true, INSTANCE_CHAT = true }
local function Hear(text, channel)
  local mine, theirs = MyVersion(), Parse(text)
  if not (mine and theirs and ANSWERS[channel]) then return end
  if Suits(mine, theirs) then
    if answering[channel] then return end
    -- Not all at once: whoever is first answers for everyone with the same version.
    answering[channel] = true
    C_Timer.After(1 + math.random() * 4, function() if answering[channel] then Send(channel) end end)
    return
  end
  if not Newer(mine, theirs) and Meant(theirs, mine) then answering[channel] = nil end -- somebody else has answered
  if not Suits(theirs, mine) then return end
  local known = TomzopoToolsDB.update
  local newest = known and Parse(known.version)
  if newest and Suits(newest, mine) and not Newer(theirs, newest) then
    if not Newer(newest, theirs) then known.heard = time() end
    return
  end
  TomzopoToolsDB.update = { version = text, heard = time() }
  ns.ShowUpdate(text)
end

-- What was heard before, if it's still newer than this one.
local function Recall(quiet)
  local known, mine = TomzopoToolsDB.update, MyVersion()
  if not (known and mine) then return end
  local newest = Parse(known.version)
  if newest and Suits(newest, mine) and time() - known.heard < REMEMBER then
    ns.ShowUpdate(known.version, quiet)
  else
    TomzopoToolsDB.update = nil
  end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("GROUP_JOINED")
ev:RegisterEvent("CHAT_MSG_ADDON")
ev:SetScript("OnEvent", function(_, event, arg1, arg2, arg3)
  if event == "CHAT_MSG_ADDON" then
    if arg1 == PREFIX then Hear(arg2, arg3) end
  elseif event == "GROUP_JOINED" then
    C_Timer.After(3, SendToGroup) -- once the game has the group ready
  elseif arg1 then -- login: a while later, when the guild is known and the chat has calmed down
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    C_Timer.After(8, function()
      Recall()
      if IsInGuild() then Send("GUILD") end
      SendToGroup()
    end)
  elseif arg2 then -- /reload: everyone has been told already
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    Recall(true)
  end
end)
