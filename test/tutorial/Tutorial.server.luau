-- Only in the tutorial pass builds (scripts/tutorial_pass.py): a brand-new player (saves are off in Studio) walks
-- through every tutorial step; at each one the device-pass client measures the screen and the runner takes a picture.
-- Steps: Outpost (walk to the circle), Build (Ranger card glows), BuildPick (Ranger picked: arrow on the spot),
-- StartWave (Start wave glows), Sword (wave 1: Sword glows), Upgrade (after wave 1: arrow over the Ranger),
-- UpgradePick (Ranger picked: Upgrade glows), End (upgraded: the last line).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local GameService = require(Server.GameService)
local TowerService = require(Server.TowerService)
local State = require(Server.State)
local probe = ReplicatedStorage.DeviceTest

local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
local function waitFor(predicate, limit, what)
	local deadline = os.clock() + limit
	repeat
		if predicate() then
			return true
		end
		task.wait(0.1)
	until os.clock() > deadline
	error("timed out waiting for " .. what)
end

local answered = {}
probe.OnServerEvent:Connect(function(sender, step, count)
	if sender == player then
		answered[step] = count
	end
end)

local total, steps = 0, 0
local function step(name)
	probe:SetAttribute("Step", name)
	local ok = pcall(waitFor, function() return answered[name] ~= nil end, 60, name)
	steps += 1
	if not ok or answered[name] < 0 then
		print("[DEVICES] step", name, "FAILED")
		total += 1
	else
		total += answered[name]
	end
	print("[DEVICES] HINT", name, tostring(player:GetAttribute("TutorialDone")))
end

local ok, err = pcall(function()
	waitFor(function() return State.Get("State") == "Lobby" and player.Character ~= nil end, 90, "the Outpost")
	waitFor(function() return player:GetAttribute("TutorialDone") == false end, 20, "a new player")
	task.wait(6)
	step("Outpost")
	State.Set("Map", "CursedForest")
	GameService.StartRun()
	waitFor(function() return State.Get("State") == "Break" end, 60, "the run")
	task.wait(3)
	step("Build")
	step("BuildPick") -- (the helper client picks the Ranger, the way a controller does)
	step("Clear-Pick") -- (and puts it away again)
	local spot = require(ReplicatedStorage.Shared.MapOutline).Start.Forest.FirstSpot
	local placed
	for _, d in { 0, 6, 10 } do
		for i = 0, (d == 0 and 0 or 7) do
			local a = i * math.pi / 4
			if TowerService.Place(player, "Ranger", spot + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)) then
				placed = true
				break
			end
		end
		if placed then
			break
		end
	end
	assert(placed, "could not build a Ranger")
	local ranger
	for _, m in workspace:WaitForChild("Towers"):GetChildren() do
		if m:GetAttribute("Owner") == player.UserId then
			ranger = m
		end
	end
	task.wait(1)
	step("StartWave")
	step("Clear-Wave") -- (the helper client presses Start wave)
	waitFor(function() return State.Get("State") == "Wave" and (State.Get("Wave") or 0) >= 1 end, 30, "wave 1")
	task.wait(2)
	step("Sword")
	waitFor(function()
		local s = State.Get("State")
		return (s == "Break" and (State.Get("Wave") or 0) >= 1) or s == "Won" or s == "Lost"
	end, 180, "the end of wave 1")
	if State.Get("State") == "Break" then
		-- the upgrade lesson: enough mana, the hero beside the Ranger
		State.Set("Gold", math.max(State.Get("Gold") or 0, 500))
		task.wait(1)
		step("Upgrade")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and ranger then
			root.CFrame = CFrame.new(ranger:GetPivot().Position + Vector3.new(5, 3, 0))
		end
		task.wait(1)
		step("UpgradePick") -- (the helper client picks the nearest defender, the way a controller does)
		assert(TowerService.Upgrade(player, ranger), "could not upgrade the Ranger")
		task.wait(1)
	end
	step("End")
end)
if not ok then
	total += 1
	print("[DEVICES] server FAILED:", err)
end
print(string.format("[DEVICES] DONE %s %d steps, %d problems", tostring(probe:GetAttribute("Device")), steps, total))
pcall(function()
	game:GetService("StudioTestService"):EndTest("done")
end)
