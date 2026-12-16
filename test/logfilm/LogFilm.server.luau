-- Film rig for the Cursed Forest log traps: start view, a log rolling over goblins, the empty rack.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local GameService = require(Server.GameService)
local DataService = require(Server.DataService)
local EnemyService = require(Server.EnemyService)
local MapTwistService = require(Server.MapTwistService)
local State = require(Server.State)
local cue = ReplicatedStorage.FilmCue
require(ReplicatedStorage.Shared.Config).TwistStandIns = true -- (plays before the painted logs exist)

local function mark(name)
	print("[FILM]", DateTime.now().UnixTimestampMillis, name)
end

local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
local deadline = os.clock() + 20
while not DataService.Get(player) and os.clock() < deadline do
	task.wait(0.2)
end

local goblins = {}
cue.OnServerEvent:Connect(function(sender, step)
	if sender ~= player then
		return
	end
	mark(step)
	local ok, err = pcall(function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if step == "StartRun" then
			for _ = 1, 60 do
				if State.Get("State") == "Lobby" then
					break
				end
				task.wait(0.5)
			end
			State.Set("Map", "CursedForest")
			State.Set("Mode", "Campaign")
			State.Set("Difficulty", "Normal")
			GameService.StartRun()
			task.wait(2)
			print("[FILM] traps", #MapTwistService.Traps())
			cue:FireClient(player, "RunReady")
		elseif step == "Goblins" then
			local west = MapTwistService.Traps()[1]
			local length = EnemyService.PathLength()
			local bestD, best = 0, math.huge
			for d = 0, length, 1 do
				local p = EnemyService.PathPoint(d)
				local gap = (Vector3.new(p.X, 0, p.Z) - Vector3.new(west.rest.Position.X, 0, west.rest.Position.Z)).Magnitude
				if gap < best then
					best, bestD = gap, d
				end
			end
			for i = -2, 2 do
				local g = EnemyService.Spawn("Goblin", 3, bestD + i * 2.5)
				g.speedMult = 0.05
				table.insert(goblins, g)
			end
			local stand = west.stakeAt - west.out * 2 + Vector3.new(0, 2, 0)
			root.CFrame = CFrame.lookAt(stand, Vector3.new(west.stakeAt.X, stand.Y, west.stakeAt.Z))
			cue:FireClient(player, "GoblinsReady")
		elseif step == "Cut" then
			print("[FILM] cut", MapTwistService.HeroStruck(player, root))
			cue:FireClient(player, "CutDone")
		elseif step == "Done" then
			pcall(function()
				game:GetService("StudioTestService"):EndTest("film done")
			end)
		end
	end)
	if not ok then
		print("[FILM] error", err)
		cue:FireClient(player, step .. "Ready")
	end
end)
mark("server ready")
