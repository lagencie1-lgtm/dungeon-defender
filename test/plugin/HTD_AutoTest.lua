-- HTD_AutoTest: Studio plugin for scripts/autotest.sh and scripts/studio_test.ps1 (rebuilt 2026-12-06 on the new PC;
-- the old copy only lived in the old PC's plugin folder). When Studio opens a place file named htd-autotest*, it
-- starts a play test by itself; the test scripts end it with StudioTestService:EndTest.
-- Install: copy this file to %LOCALAPPDATA%\Roblox\Plugins\ (scripts/install_plugin.sh does it).
local RunService = game:GetService("RunService")
if not RunService:IsEdit() then
	return -- (plugins also load inside the play test itself)
end
task.wait(3)
local name = string.lower(game.Name)
if not string.find(name, "htd%-autotest") then
	return
end
print("[HTD_AutoTest] starting play test for", game.Name)
local ok, result = pcall(function()
	return game:GetService("StudioTestService"):ExecutePlayModeAsync({})
end)
print("[HTD_AutoTest] play test finished", ok, result)
