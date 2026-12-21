-- The sounds the server asks for (Sound.Play: a name and a spot) and the run's big moments, played on this device.
-- (2026-12-17 sound pass; why the server only sends names: see server/Sound.luau)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SoundBank = require(script.Parent.SoundBank)

Remotes.Sfx.OnClientEvent:Connect(function(name, position)
	SoundBank.PlayAt(name, typeof(position) == "Vector3" and position or nil)
end)

-- a wave starts: drums; the map is won or the portal falls: a short tune (once each, flat, for this player)
local GameState = ReplicatedStorage:WaitForChild("GameState")
local last = GameState:GetAttribute("State")
GameState:GetAttributeChangedSignal("State"):Connect(function()
	local state = GameState:GetAttribute("State")
	if state == last then
		return
	end
	last = state
	if state == "Wave" then
		SoundBank.PlayAt("WaveStart")
	elseif state == "Won" then
		SoundBank.PlayAt("Victory")
	elseif state == "Lost" then
		SoundBank.PlayAt("Defeat")
	end
end)
