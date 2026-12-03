package.path = "./tests/?.lua;" .. package.path
local M = require("mock_wow")
M.install()
local messages = {}
BigWigsAPI = {RegisterCountdown = function() end}
BigWigsLoader = {RegisterMessage = function(owner, msg, fn) messages[msg] = fn end}
M.loadAddon(".", "GruntCount")
local hub = KennyAddonsHub
local mod = {}
local function fire(msg, ...)
  if messages[msg] then messages[msg](msg, ...) end
end
fire("BigWigs_StartCountdown", mod, 1, "cancelled", 10)
fire("BigWigs_StopCountdown", mod, "cancelled")
M.advance(5)
M.check(hub.PlayVoice(1, "Master", 2), "cancelled countdown should not mute siblings at its old start time")
M.advance(20)
hub.voiceUntil = 0
fire("BigWigs_StartCountdown", mod, 1, "replace", 8)
fire("BigWigs_StartCountdown", mod, 1, "replace", 20)
M.advance(3)
M.check(hub.PlayVoice(1, "Master", 2), "replacement countdown should invalidate old start timer")
M.advance(30)
hub.voiceUntil = 0
fire("BigWigs_StartCountdown", mod, 1, "wipe", 8)
fire("BigWigs_OnBossWipe", mod)
M.advance(3)
M.check(hub.PlayVoice(1, "Master", 2), "wipe should invalidate old start timer")
M.advance(30)
hub.voiceUntil = 0
fire("BigWigs_StartCountdown", mod, 1, "active", 5, "target")
M.check(not hub.PlayVoice(1, "Master", 2), "active countdown reserves the voice channel")
fire("BigWigs_StopCountdown", mod, "active", "target")
M.advance(1.1)
M.check(hub.PlayVoice(1, "Master", 2), "cancelled active countdown releases its reservation")
M.advance(30)
hub.MarkVoiceBusy(10)
local reservation = hub.voiceUntil
fire("BigWigs_StartCountdown", mod, 1, "busy", 5)
fire("BigWigs_StopCountdown", mod, "busy")
M.advance(2)
M.check(hub.voiceUntil == reservation, "cancellation preserves another voice's reservation")
M.advance(30)
M.sounds = {}
M.slash("/gruntcount", "critters")
M.advance(0)
M.slash("/gruntcount", "work")
M.advance(5)
M.check(#M.sounds <= 6, "second preview should not stack multiple concurrent countdowns")
M.done("GruntCount regression")
