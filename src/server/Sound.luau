-- Plays sounds at a spot in the world (or for everybody if no spot is given).
-- (2026-12-17, sound pass: the server no longer makes a Sound and a holder part for every play, which every player
-- then had to receive and load before it could start, so sounds came late or not at all. It sends the name and the
-- spot; each device plays its own preloaded copy, SoundBank.PlayAt.)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Sound = {}
local lastPlayed = {}

function Sound.Play(name, position)
	local info = Config.Sounds[name]
	if not info then
		return
	end
	-- the same sound at most once per Gap seconds (Config.Sounds; ~15 a second by default)
	local now = os.clock()
	if lastPlayed[name] and now - lastPlayed[name] < (info.Gap or 0.07) then
		return
	end
	lastPlayed[name] = now
	Remotes.Sfx:FireAllClients(name, position)
end

return Sound
