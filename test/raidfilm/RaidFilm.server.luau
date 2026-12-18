-- Raid boss film (test/raidfilm.project.json only): one real raid run; each raid boss in turn is spawned on the path,
-- held still, brought to its first Seal mark (Seals up, shield shell on) and handed to the client to film.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Server = game:GetService("ServerScriptService").Server
local Config = require(ReplicatedStorage.Shared.Config)
local Raid = require(ReplicatedStorage.Shared.Raid)
local GameService = require(Server.GameService)
local State = require(Server.State)
local cue = ReplicatedStorage.RaidFilmCue

local function mark(name)
	print("[FILM]", DateTime.now().UnixTimestampMillis, name)
end

local held = nil
RunService.Heartbeat:Connect(function()
	if held and not held.dead then
		held.speedMult = 0
	end
end)

cue.OnServerEvent:Connect(function(player, step, arg)
	if step == "StartRaid" then
		Config.FirstBreakTime, Config.BreakTime = 9999, 9999 -- (no wave walks in while a boss is filmed)
		local profile = require(Server.DataService).Get(player)
		if profile then
			profile.Cleared = profile.Cleared or {}
			for id in Config.Maps do
				profile.Cleared[id] = { Normal = true, Hard = true }
			end
		end
		for _ = 1, 60 do
			if State.Get("State") == "Lobby" then
				break
			end
			task.wait(0.5)
		end
		State.Set("Mode", "Raid")
		GameService.StartRun()
		task.wait(3)
		print("[RAIDFILM] raid run on", State.Get("Map"), "mode", State.Get("Mode"), "this week", Raid.ThisWeek().Id)
		cue:FireClient(player, "RaidReady")
	elseif step == "Boss" then
		local EnemyService = require(Server.EnemyService)
		local RaidService = require(Server.RaidService)
		for _, e in EnemyService.GetActive() do
			e.dead = true
		end
		EnemyService.Clear()
		task.wait(0.5)
		local boss = EnemyService.Spawn(arg, 1, 30)
		held = boss
		RaidService.BossSpawned(boss)
		task.wait(1)
		cue:FireClient(player, "BossPlain", boss.model)
	elseif step == "Shield" then
		local EnemyService = require(Server.EnemyService)
		local boss = held
		-- down to its first Seal mark: the Seals rise and the shield shell goes on
		for _ = 1, 40 do
			if boss.shielded or boss.raid and boss.raid.set then
				break
			end
			EnemyService.Damage(boss, boss.maxHealth * 0.05, player, false, false)
		end
		local deadline = os.clock() + 6
		while os.clock() < deadline and not (boss.raid and boss.raid.set) do
			task.wait(0.2)
		end
		task.wait(1.5)
		local set = boss.raid and boss.raid.set
		local seal = set and set.seals[1] and set.seals[1].ward
		local shell = boss.model:FindFirstChild("RaidShieldShell")
		local look = boss.model:FindFirstChild("Look")
		print("[RAIDFILM]", boss.stats.DisplayName, "look", look and #look:GetChildren() or "none", "shielded", tostring(boss.shielded),
			"seals", set and #set.seals or 0, "shell", shell and shell.Material.Name or "none",
			"seal look", seal and seal.model:FindFirstChild("Look") and "own" or "none")
		cue:FireClient(player, "BossReady", boss.model, seal and seal.model or nil)
	elseif step == "Done" then
		mark("film end")
		pcall(function()
			game:GetService("StudioTestService"):EndTest("raid film done")
		end)
	end
end)
mark("server ready")
