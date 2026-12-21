-- Only in the tutorial pass builds: does what the player would do at the action steps.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local probe = ReplicatedStorage:WaitForChild("DeviceTest")
local Client = Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("Client")
local Gamepad = require(Client:WaitForChild("Gamepad"))
local Remotes = require(ReplicatedStorage.Shared.Remotes)
probe:GetAttributeChangedSignal("Step"):Connect(function()
	local step = probe:GetAttribute("Step")
	if step == "BuildPick" then
		print("[DEVICES] pick Ranger", Gamepad.Press(Enum.KeyCode.ButtonX))
	elseif step == "Clear-Pick" then
		Gamepad.Back()
	elseif step == "UpgradePick" then
		print("[DEVICES] pick defender", Gamepad.Press(Enum.KeyCode.ButtonY))
	elseif step == "Clear-Wave" then
		Remotes.StartWave:FireServer()
	end
end)
