-- A defender built on top of the hero (Lemp 2026-12-01: "when you place a tower on yourself you get locked"): the
-- server picks the nearest free ground (TowerService freePlayers) and this glides the hero there, on
-- 1 - exp(-k*dt), about 0.3 s, no effect and no sound. The server snaps the hero there itself if this didn't run.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local player = Players.LocalPlayer
local K = 14 -- 95% of the way in about 0.21 s
local MAX_TIME = 0.4 -- then it lands exactly on the goal

local gliding = nil

Remotes.FreeFromTower.OnClientEvent:Connect(function(goal)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if typeof(goal) ~= "CFrame" or not root then
		return
	end
	if gliding then
		gliding:Disconnect()
	end
	local started = os.clock()
	gliding = RunService.PreSimulation:Connect(function(dt)
		if not root.Parent then
			gliding:Disconnect()
			gliding = nil
			return
		end
		local turn = root.CFrame.Rotation -- (the hero keeps facing where the player steers)
		local at = root.Position:Lerp(goal.Position, 1 - math.exp(-K * dt))
		local done = (at - goal.Position).Magnitude < 0.05 or os.clock() - started > MAX_TIME
		root.CFrame = CFrame.new(done and goal.Position or at) * turn
		root.AssemblyLinearVelocity = Vector3.zero
		if done then
			gliding:Disconnect()
			gliding = nil
		end
	end)
end)
