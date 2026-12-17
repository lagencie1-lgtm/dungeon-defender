-- Hero pose capture helper (scripts/hero_pose.py copies it to %LOCALAPPDATA%\Roblox\Plugins). Does nothing unless the
-- opened place is an htd-heropose build: then it sets Studio's Device Emulator to an iPhone 13 in landscape
-- (844x390 points) and starts a play test, so test/heropose runs.
local RunService = game:GetService("RunService")
if RunService:IsRunning() or not string.find(game.Name, "htd%-heropose") then
	return
end
task.delay(8, function()
	local sim = game:GetService("StudioDeviceSimulatorService")
	local ok, err = pcall(function()
		sim:SetDeviceAsync("iphone_13")
	end)
	pcall(function()
		sim:SetOrientationAsync(Enum.ScreenOrientation.LandscapeLeft)
	end)
	print("[HEROPOSE] plugin emulator", ok and "set" or ("FAILED: " .. tostring(err)))
	local played, playErr = pcall(function()
		game:GetService("StudioTestService"):ExecutePlayModeAsync({})
	end)
	print("[HEROPOSE] play test finished", played, playErr)
end)
