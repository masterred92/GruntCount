-- Grunt Count: two gag countdown voices for BigWigs (BigWigs > Countdown > Voice). Vanilla NPCs don't count out loud,
-- so each number is a grunt instead: 5 murloc, 4 kobold, 3 gnoll, 2 goblin, 1 gnome. Registered with
-- BigWigsAPI:RegisterCountdown; BigWigs plays them (by FileDataID) wherever it runs a countdown. Nothing bundled.
local _, ns = ...

-- data[i] is the sound BigWigs plays when it reaches number i
ns.Voices = {
  { id = "GruntCount: Critters", name = "Grunt Count: Critters", data = {
    550357, -- 1 gnome
    550515, -- 2 goblin
    550351, -- 3 gnoll
    553311, -- 4 kobold ("You no take candle!")
    555997, -- 5 murloc
  } },
  { id = "GruntCount: Work Work", name = "Grunt Count: Work Work", data = {
    558137, -- 1 peon: ready to work
    558119, -- 2 peasant: yes
    558128, -- 3 peasant: what
    558136, -- 4 peon: yes
    558141, -- 5 peon: what
  } },
}

-- Track countdowns by the same identity BigWigs uses, so an old timer cannot
-- mute other voices when that countdown was stopped or replaced.
local COUNT_FROM = 5
local countdowns = {}

local function stopCountdown(_, module, label, guid)
  for countdown in pairs(countdowns) do
    if countdown.module == module and countdown.label == label and countdown.guid == guid then
      countdowns[countdown] = nil
    end
  end
end

local function stopModule(_, module)
  for countdown in pairs(countdowns) do
    if countdown.module == module then countdowns[countdown] = nil end
  end
end

function ns.OnStartCountdown(_, module, _, label, seconds, guid)
  if issecretvalue and (issecretvalue(seconds) or issecretvalue(label) or issecretvalue(guid)) then return end
  seconds = tonumber(seconds)
  if not seconds or seconds < 1 or seconds == math.huge or seconds ~= seconds then return end
  stopCountdown(nil, module, label, guid)
  local countdown = { module = module, label = label, guid = guid }
  countdowns[countdown] = true
  local ends = GetTime() + seconds + 1
  local function reserveVoice()
    if not countdowns[countdown] then return end
    local remaining = ends - GetTime()
    if remaining <= 0 then
      countdowns[countdown] = nil
      return
    end
    -- Renew a short reservation instead of clearing the shared deadline,
    -- which could belong to another addon or a concurrent countdown.
    local delay = math.min(remaining, 1)
    ns.Hub.MarkVoiceBusy(delay)
    C_Timer.After(delay, reserveVoice)
  end
  local wait = math.max(0, seconds - COUNT_FROM)
  if wait == 0 then reserveVoice() else C_Timer.After(wait, reserveVoice) end
end

function ns.HookCountdowns()
  if ns.countHooked or type(BigWigsLoader) ~= "table" or type(BigWigsLoader.RegisterMessage) ~= "function" then return ns.countHooked end
  ns.countHooked = pcall(function()
    BigWigsLoader.RegisterMessage(ns, "BigWigs_StartCountdown", ns.OnStartCountdown)
    BigWigsLoader.RegisterMessage(ns, "BigWigs_StopCountdown", stopCountdown)
    BigWigsLoader.RegisterMessage(ns, "BigWigs_OnBossWipe", stopModule)
    BigWigsLoader.RegisterMessage(ns, "BigWigs_OnBossDisable", stopModule)
    BigWigsLoader.RegisterMessage(ns, "BigWigs_OnPluginDisable", stopModule)
  end)
  return ns.countHooked
end

ns.Core.Setup({ cmd = "/gruntcount", required = { "PlaySoundFile", "C_Timer.After", "GetTime" },
  optional = { "BigWigsAPI.RegisterCountdown", "BigWigsLoader.RegisterMessage" },
  debugLines = function()
    return { "voices registered with BigWigs: " .. tostring(ns.registered == true),
      "quiet for other voice lines during BigWigs countdowns: " .. tostring(ns.countHooked == true) }
  end })

function ns.Register()
  ns.HookCountdowns()
  if ns.registered or type(BigWigsAPI) ~= "table" or type(BigWigsAPI.RegisterCountdown) ~= "function" then return ns.registered end
  local n = 0
  for _, v in ipairs(ns.Voices) do
    -- pcall: BigWigs errors if the id is already registered (e.g. after /reload with another copy)
    if pcall(BigWigsAPI.RegisterCountdown, BigWigsAPI, v.id, v.name, v.data) then n = n + 1 end
  end
  ns.registered = n > 0
  return ns.registered
end

ns.Register()

local function say(msg) print("|cff9acd32Grunt Count|r: " .. msg) end

local previewUntil = 0

SLASH_GRUNTCOUNT1 = "/gruntcount"
SlashCmdList.GRUNTCOUNT = function(msg)
  msg = strtrim((msg or ""):lower())
  if msg == "debug" then ns.Core.PrintDebug() return end
  local pick = (msg == "work" and ns.Voices[2]) or ((msg == "critters" or msg == "test") and ns.Voices[1])
  if not pick then
    say("pick a voice in BigWigs > Countdown. Preview: /gruntcount critters or /gruntcount work. Setup check: /gruntcount debug")
    if not ns.registered then say("BigWigs isn't loaded, so the voices aren't registered.") end
    return
  end
  if InCombatLockdown() then say("not in combat.") return end
  if GetTime() < previewUntil then say("a preview is already playing.") return end
  previewUntil = GetTime() + 5
  ns.Hub.MarkVoiceBusy(6) -- our other addons wait until the preview is over
  for n = 5, 1, -1 do
    C_Timer.After(5 - n, function() if not InCombatLockdown() then pcall(PlaySoundFile, pick.data[n], "Master") end end)
  end
  say(pick.name .. ": 5... 4... 3... 2... 1...")
end
