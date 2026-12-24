-- Only in the device pass builds: walks one player through the same route as Rule 1 of CLAUDE.md (the Outpost,
-- every side-menu screen and its tabs, the trade screens, a run with a Ranger, its upgrade panel, the Oak Barricade,
-- a boss and the win screen; in the Trading Plaza build its spawn and trade screens). At each step the client measures and the
-- runner takes a screenshot. Ends the play test with the number of problems.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Server = game:GetService("ServerScriptService").Server
local GameService = require(Server.GameService)
local TowerService = require(Server.TowerService)
local State = require(Server.State)
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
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
	local ok = pcall(waitFor, function() return answered[name] ~= nil end, 60 + (probe:GetAttribute("HoldLong") or 0), name)
	steps += 1
	if not ok or answered[name] < 0 then
		print("[DEVICES] step", name, "FAILED")
		total += 1
	else
		total += answered[name]
	end
end

local ok, err = pcall(function()
	waitFor(function() return State.Get("State") == "Lobby" and player.Character ~= nil end, 90, "the Outpost")
	task.wait(6) -- screens built, pictures loaded
	step("Outpost")
	if ReplicatedStorage:FindFirstChild("PlazaPreview") then
		-- the Trading Plaza place (same code, no runs): its spawn, the menu, the trade screens and the dock screens
		step("Menu")
		for _, panel in { "Trade", "Stall" } do
			step("Clear-" .. panel)
			Remotes.OpenPanel:FireClient(player, panel)
			step(panel)
		end
		for _, name in { "Shop", "Pets", "Backpack", "Book" } do
			step("Dock-" .. name)
		end
		return
	end
	if ReplicatedStorage:FindFirstChild("LoadoutPass") then
		-- (device_pass.py --loadout, 2026-12-18) the loadout: My defenders with its Bring / Leave at home buttons, a
		-- run's build bar with the five cards, a Ranger's panel, the Ranger one level before its two branches, and a
		-- Mana Well's panel (a defender without a shot)
		local DataService = require(Server.DataService)
		local UnitService = require(Server.UnitService)
		local profile = DataService.Get(player)
		profile.Loadout = nil
		profile.Owned.Towers.Ballista = true
		profile.Owned.Towers.StormObelisk = true
		DataService.Publish(player)
		local volley = UnitService.Give(player, "VolleyRanger")
		UnitService.Give(player, "RimeCrystal")
		UnitService.SetSquad(player, "Ranger", volley.id)
		Remotes.OpenPanel:FireClient(player, "Summon", "Mine")
		step("Units")
		step("Clear-Run")
		UnitService.SetSquad(player, "Ranger", nil)
		State.Set("Map", "CursedForest")
		-- (the whole route stays in the first break: with waves running, the wave banner and the next-goal chip came
		-- up under three of the defender pictures and the Road and Cut checks counted them, 2026-12-18)
		Config.FirstBreakTime = 100000
		GameService.StartRun()
		waitFor(function() return State.Get("State") == "Break" end, 60, "the run")
		-- (the one-time line "A run takes 5 defenders..." comes 7 s into the run and stays 4 s: on the Xbox preset it and
		-- the Next line covered 22% of the road box, before wave 1. The picture is taken once it has faded.)
		task.wait(12)
		State.Set("Gold", 5000)
		local rootPart = player.Character:WaitForChild("HumanoidRootPart")
		local y = rootPart.Position.Y
		local spot = require(ReplicatedStorage.Shared.MapOutline).Start.Forest.FirstSpot
		-- a defender on the nearest free ground to `near`, the hero 11 studs from it (Y picks the nearest defender)
		local function buildAt(towerType, near)
			local why
			-- (rings 3 studs apart out to 45, a try every 15 degrees: the sixth defender of the group found no free
			-- ground on the coarser rings, between the road, the edge and the five before it)
			for ring = 0, 15 do
				local distance = ring * 3
				for i = 0, (distance == 0 and 0 or 23) do
					local at = near + Vector3.new(math.cos(i * math.pi / 12) * distance, 0, math.sin(i * math.pi / 12) * distance)
					local before = {}
					for _, m in workspace.Towers:GetChildren() do
						before[m] = true
					end
					local placed, reason = TowerService.Place(player, towerType, at)
					why = reason or why
					if placed then
						for _, m in workspace.Towers:GetChildren() do
							if not before[m] then
								return m, at, why
							end
						end
					end
				end
			end
			error("could not build a " .. towerType .. " near the spawn: " .. tostring(why))
		end
		local function standBy(at)
			local flat = Vector3.new(rootPart.Position.X - at.X, 0, rootPart.Position.Z - at.Z)
			local away = flat.Magnitude > 0.5 and flat.Unit or Vector3.xAxis
			rootPart.CFrame = CFrame.lookAt(Vector3.new(at.X, y, at.Z) + away * 11, Vector3.new(at.X, y, at.Z))
			rootPart.AssemblyLinearVelocity = Vector3.zero
		end
		local ranger, rangerAt = buildAt("Ranger", spot)
		standBy(rangerAt)
		task.wait(6) -- (on phones the next-goal chip shows for 5 s when a run starts)
		step("Run")
		step("Defender")
		State.Set("Gold", 5000)
		assert(TowerService.Upgrade(player, ranger), "the Ranger's level 2")
		task.wait(1)
		step("Branch_Defender")
		TowerService.Sell(player, ranger)
		local _, wellAt = buildAt("ManaWell", spot)
		standBy(wellAt)
		task.wait(2)
		step("Well_Defender")
		-- each new defender with its panel, at level 1 and at level 3 with its first branch (their Tripo looks:
		-- TowerService LEVEL_LOOKS). One at a time on the same ground, the hero 11 studs from it like the steps above:
		-- the panel that opens is the nearest defender's (with the whole group standing, the Drum pictures showed the
		-- Mana Well's panel, and from the group's outer side the camera looked through the defender).
		for _, m in workspace.Towers:GetChildren() do
			TowerService.Sell(player, m)
		end
		for _, entry in { { "ManaWell", "Well" }, { "WarDrum", "Drum" }, { "BoulderCatapult", "Catapult" }, { "VenomBloom", "Bloom" }, { "ThornSower", "Sower" }, { "SunPrism", "Prism" }, { "GaleTotem", "Gale" }, { "HornetHive", "Hive" }, { "GuardPost", "Guard" },
			-- (the five older defenders the same way: the picture judge needs them as the bar to compare with)
			{ "Ranger", "Ranger" }, { "FlameCannon", "Flame" }, { "FrostCrystal", "Frost" }, { "StormObelisk", "Storm" }, { "Ballista", "Ballista" } } do
			State.Set("Gold", 50000)
			profile.Owned.Towers[entry[1]] = true -- (most of them unlock on later maps)
			-- (every defender on the same spot, so every picture has the same camera: on 2026-12-20 some were built
			-- a ring further out, behind a house roof. The spot is free once the one before is gone.)
			for _ = 1, 30 do
				if #workspace.Towers:GetChildren() == 0 then
					break
				end
				task.wait(0.2)
			end
			local model, at, refused = buildAt(entry[1], spot)
			print("[DEVICES] built", entry[1], math.round((at - spot).Magnitude), "studs from the picture spot", refused or "")
			-- (the hero at a fixed place beside the defender, on the picture's right and a little toward the camera,
			-- which looks along (0.42, 0, 0.90): in front of the defender the hero's back filled the foreground)
			rootPart.CFrame = CFrame.lookAt(Vector3.new(at.X - 5.8, y, at.Z - 0.6), Vector3.new(at.X, y, at.Z))
			rootPart.AssemblyLinearVelocity = Vector3.zero
			task.wait(2)
			step(entry[2] .. "1_Defender")
			assert(TowerService.Upgrade(player, model), entry[1] .. " level 2")
			task.wait(2)
			step(entry[2] .. "2_Defender") -- (2026-12-20: the level 2 looks get their picture check too)
			assert(TowerService.Upgrade(player, model, Config.DefaultBranch(entry[1])), entry[1] .. " level 3")
			task.wait(2)
			step(entry[2] .. "3_Defender")
			TowerService.Sell(player, model)
			task.wait(0.5)
		end
		return
	end
	if ReplicatedStorage:FindFirstChild("Maps45Pass") then
		-- (device_pass.py --maps45, 2026-12-16) what v90 added: the Summon screen, the Pets screen with an egg hatch,
		-- the map table, and a run on Map 4 (Stormspire Cliffs: flyers) and Map 5 (Sunken Crypt: Hex Lantern)
		local DataService = require(Server.DataService)
		local UnitService = require(Server.UnitService)
		local profile = DataService.Get(player)
		profile.Scrolls = 12
		UnitService.Publish(player)
		Remotes.OpenPanel:FireClient(player, "Summon", "Ember")
		step("Summon")
		local volley = UnitService.Give(player, "VolleyRanger")
		UnitService.SetSquad(player, "Ranger", volley.id)
		Remotes.OpenPanel:FireClient(player, "Summon", "Mine")
		step("Units")
		local okTen, ten = UnitService.Summon(player, "Hall", 10, "Scrolls")
		assert(okTen, "ten summons: " .. tostring(ten))
		Remotes.OpenPanel:FireClient(player, "Summon", "Hall", ten)
		task.wait(1.2)
		step("SummonTen")
		step("Clear-Summon")
		pcall(function()
			DataService.AddGold(player, 100000)
		end)
		task.wait(1)
		step("Dock-Pets")
		step("Hatch")
		step("Clear-Maps")
		Remotes.OpenPanel:FireClient(player, "Maps")
		step("Maps")
		local MapOutline = require(ReplicatedStorage.Shared.MapOutline)
		for _, n in { 4, 5 } do
			local mapId = Config.MapOrder[n]
			local prefix = "Map" .. n .. "_"
			step("Clear-" .. prefix .. "Run")
			if State.Get("State") ~= "Lobby" then
				GameService.ToOutpost()
				waitFor(function() return State.Get("State") == "Lobby" and player.Character ~= nil end, 60, "the Outpost")
				task.wait(3)
			end
			State.Set("Map", mapId)
			GameService.StartRun()
			waitFor(function() return State.Get("State") == "Break" end, 90, "the run on " .. mapId)
			task.wait(2)
			State.Set("Gold", 5000)
			local spot = MapOutline.Start[Config.Maps[mapId].Theme].FirstSpot
			local rootPart = player.Character:WaitForChild("HumanoidRootPart")
			local y = rootPart.Position.Y
			local function placeNear(kind, around)
				for _, distance in { 0, 6, 10, 14, 18 } do
					for i = 0, (distance == 0 and 0 or 7) do
						local angle = i * math.pi / 4
						local at = around + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
						if TowerService.Place(player, kind, at) then
							return at
						end
					end
				end
				return nil
			end
			local placedAt = placeNear("Ranger", spot)
			assert(placedAt, "could not build a Ranger near the first spot on " .. mapId)
			if Config.Towers.HexLantern and Config.Towers.HexLantern.Maps and Config.Towers.HexLantern.Maps[mapId] then   -- (full check 2026-12-21: the lantern has no Maps list since the loadout)
				State.Set("Gold", 5000)
				assert(placeNear("HexLantern", placedAt + Vector3.new(0, 0, 14)), "could not build a Hex Lantern on " .. mapId)
			end
			local flat = Vector3.new(rootPart.Position.X - placedAt.X, 0, rootPart.Position.Z - placedAt.Z)
			local away = flat.Magnitude > 0.5 and flat.Unit or Vector3.xAxis
			rootPart.CFrame = CFrame.lookAt(Vector3.new(placedAt.X, y, placedAt.Z) + away * 11, Vector3.new(placedAt.X, y, placedAt.Z))
			rootPart.AssemblyLinearVelocity = Vector3.zero
			task.wait(6)
			step(prefix .. "Run")
			step(prefix .. "Defender")
			-- the map's own boss and its special monster on the road (a flyer, a veiled skeleton)
			pcall(function()
				local EnemyService = require(Server.EnemyService)
				State.Set("BossAlert", (State.Get("BossAlert") or 0) + 1)
				if n == 4 then
					EnemyService.Spawn("StormRoc", 1, 40)
					EnemyService.Spawn("ThunderRoc", 1, 60)
				else
					EnemyService.Spawn("BoneKing", 1, 40)
					EnemyService.Spawn("VeiledSkeleton", 1, 60)
				end
			end)
			task.wait(5)
			step(prefix .. "Boss")
			GameService.EndGame(true)
			task.wait(4)
			step(prefix .. "Victory")
		end
		return
	end
	-- the Summon screen (shared/Units): a banner tab, My defenders, a 10-summon result; the Volley Ranger stays on the
	-- Ranger's build card for the run below.
	local DataService = require(Server.DataService)
	local UnitService = require(Server.UnitService)
	local profile = DataService.Get(player)
	profile.Scrolls = 12
	UnitService.Publish(player)
	Remotes.OpenPanel:FireClient(player, "Summon", "Ember")
	step("Summon")
	local volley = UnitService.Give(player, "VolleyRanger")
	UnitService.Give(player, "KeenRanger")
	UnitService.Give(player, "RimeCrystal")
	UnitService.SetSquad(player, "Ranger", volley.id)
	Remotes.OpenPanel:FireClient(player, "Summon", "Mine")
	step("Units")
	local okTen, ten = UnitService.Summon(player, "Hall", 10, "Scrolls")
	assert(okTen, "ten summons: " .. tostring(ten))
	Remotes.OpenPanel:FireClient(player, "Summon", "Hall", ten)
	task.wait(1.2) -- (the ten pop in 0.8 s)
	step("SummonTen")
	step("Clear-Summon")
	-- things to show in the screens: five of a pet (the Fuse card), Pet Dust, gear in the backpack, a season level
	pcall(function()
		local PetService = require(Server.PetService)
		PetService.Give(player, "Slimey", Config.PetFuseCount)
		PetService.AddDust(player, 500)
		local ItemService = require(Server.ItemService)
		for _ = 1, 4 do
			ItemService.GiveReward(player, nil, 20)
		end
	end)
	task.wait(2)
	step("Menu")
	-- every side-menu screen through its own dock button (what a player taps), its tabs one by one
	local TABS = {
		Shop = { "Titles", "Skins", "Robux", "Codes" },
		Looks = { "Codex" },
		Book = { "Defenders", "Legends" },
	}
	for _, name in { "Shop", "Daily", "Backpack", "Heroes", "Quests", "Pets", "Season", "Looks", "Trade", "Book" } do
		step("Dock-" .. name)
		for _, tab in TABS[name] or {} do
			step("Tab-" .. name .. "-" .. tab)
		end
	end
	-- the Outpost's map table (Maps) and the trade screens a second player brings: a request, the offer window,
	-- the last look before the swap (sent the way TradeService sends them)
	step("Clear-Maps")
	Remotes.OpenPanel:FireClient(player, "Maps")
	step("Maps")
	step("Clear-TradeRequest")
	Remotes.Trade:FireClient(player, "Request", { From = "Builder_Kid42", FromId = 1, Seconds = 60 })
	step("TradeRequest")
	local function offer(stage)
		local pet = { Key = "Pet:1", Asset = { Kind = "Pet", Id = 1 }, Name = "Slimey", Rarity = 1, Kind = "Pet",
			PetKind = "Slimey" }
		local gear = { Key = "Item:2", Asset = { Kind = "Item", Id = 2 }, Name = "King's Cleaver", Rarity = 4,
			Kind = "Item", Sub = "Sword" }
		-- (the two longest words a defender's name has: ten letters must stay 11 px on a phone's card)
		local sky = { Key = "Unit:3", Asset = { Kind = "Unit", Id = 3 }, Name = "Skybreaker Obelisk", Rarity = 6, Kind = "Unit",
			PetKind = "SkybreakerObelisk", Stars = 2 }
		local maw = { Key = "Unit:4", Asset = { Kind = "Unit", Id = 4 }, Name = "Dragonmaw Cannon", Rarity = 5, Kind = "Unit",
			PetKind = "DragonmawCannon", Stars = 1 }
		return { Id = 1, Stage = stage, Partner = "Builder_Kid42", PartnerId = 1, Mine = { pet, sky }, Theirs = { gear, pet, maw },
			ReadyMe = stage == "Confirm", ReadyThem = true, ConfirmMe = false, ConfirmThem = false, LockLeft = 0,
			ConfirmLeft = stage == "Confirm" and 3 or 0, Balance = "Fair", Busy = false }
	end
	step("Clear-TradeWindow")
	Remotes.Trade:FireClient(player, "State", offer("Offer"))
	step("TradeWindow")
	Remotes.Trade:FireClient(player, "State", offer("Confirm"))
	step("TradeConfirm")
	Remotes.Trade:FireClient(player, "Closed", "Trade cancelled")
	step("Clear-Run")
	State.Set("Map", "CursedForest")
	GameService.StartRun()
	waitFor(function() return State.Get("State") == "Break" end, 60, "the run")
	task.wait(2)
	State.Set("Gold", 5000)
	-- a Ranger on the first building spot, the hero 11 studs from it on its own side (Y picks the nearest defender)
	-- the map's own first building spot (the one the tutorial points at), else rings round the hero
	-- (tower mastery: 340 Ranger kills, so the panel shows its "Veteran look 340 / 500 kills" row and the Target button)
	require(Server.DataService).AddTowerKills(player, "Ranger", 340)
	local spot = require(ReplicatedStorage.Shared.MapOutline).Start.Forest.FirstSpot
	local rootPart = player.Character:WaitForChild("HumanoidRootPart")
	local y = rootPart.Position.Y
	-- (rings of spots round the spawn, nearest first: some maps have rocks or the path right next to it)
	local placedAt, why
	for _, distance in { 0, 6, 10, 14 } do
		for i = 0, (distance == 0 and 0 or 7) do
			local angle = i * math.pi / 4
			local at = spot + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
			local ok, message = TowerService.Place(player, "Ranger", at)
			if ok then
				placedAt = at
				break
			end
			why = message
		end
		if placedAt then
			break
		end
	end
	assert(placedAt, "could not build a Ranger near the spawn: " .. tostring(why))
	local flat = Vector3.new(rootPart.Position.X - placedAt.X, 0, rootPart.Position.Z - placedAt.Z)
	local away = flat.Magnitude > 0.5 and flat.Unit or Vector3.xAxis
	local stand = Vector3.new(placedAt.X, y, placedAt.Z) + away * 11
	rootPart.CFrame = CFrame.lookAt(stand, Vector3.new(placedAt.X, y, placedAt.Z))
	rootPart.AssemblyLinearVelocity = Vector3.zero
	task.wait(6) -- (on phones the next-goal chip shows for 5 s when a run starts, then leaves the road clear)
	step("Run")
	step("Defender")
	-- the Oak Barricade on the path, at the level before the last: its two branch buttons where Upgrade stands, no
	-- Target button, no mastery row (shared/Mastery hides tiers on path towers)
	for _, m in workspace.Towers:GetChildren() do
		TowerService.Sell(player, m)
	end
	State.Set("Gold", 5000)
	local wall
	for i = 2, #Config.Path - 1 do
		for _, f in { 0.3, 0.5, 0.7 } do
			local at = Config.Path[i]:Lerp(Config.Path[i + 1], f)
			if TowerService.Place(player, "Barricade", at) then
				wall = at
				break
			end
		end
		if wall then
			break
		end
	end
	assert(wall, "could not build an Oak Barricade on the path")
	local model
	for _, m in workspace.Towers:GetChildren() do
		model = m
	end
	for _ = 2, #Config.Towers.Barricade.Levels - 1 do
		State.Set("Gold", 5000)
		TowerService.Upgrade(player, model, Config.DefaultBranch(model:GetAttribute("TowerType")))
	end
	local flat2 = Vector3.new(rootPart.Position.X - wall.X, 0, rootPart.Position.Z - wall.Z)
	local away2 = flat2.Magnitude > 0.5 and flat2.Unit or Vector3.xAxis
	rootPart.CFrame = CFrame.lookAt(Vector3.new(wall.X, y, wall.Z) + away2 * 11, Vector3.new(wall.X, y, wall.Z))
	rootPart.AssemblyLinearVelocity = Vector3.zero
	task.wait(2)
	step("Barricade")
	if probe:GetAttribute("UnitLooks") then
		-- (UNIT_LOOKS=1 python scripts/device_pass.py: Lemp 2026-12-16 "upload them now") every Legendary and Mythic
		-- unit placed and walked through its levels (both wall branches): the log names the look it wears; then the
		-- units side by side at each level for the screenshots, and a Rare and an Epic unit with their banners
		local Units = require(ReplicatedStorage.Shared.Units)
		local UnitService = require(Server.UnitService)
		-- (every defender unlocked: a fresh test player has only won nothing, so the Storm Obelisk and Ballista are locked)
		local owner = require(Server.DataService).Get(player)
		for towerType in Config.Towers do
			owner.Owned.Towers[towerType] = true
		end
		require(Server.DataService).Publish(player)
		-- (the run goes on meanwhile: keep the portal whole and the road empty, or the run is lost before the last shot)
		local keepAlive = true
		task.spawn(function()
			while keepAlive do
				-- (killed, not removed: a removed goblin counts as one that reached the portal and the run is lost)
				local EnemyService = require(Server.EnemyService)
				for _, e in EnemyService.GetActive() do
					pcall(EnemyService.Damage, e, 1e9)
				end
				task.wait(0.3)
			end
		end)
		local function clear()
			for _, m in workspace.Towers:GetChildren() do
				TowerService.Sell(player, m)
			end
			task.wait(0.3)
		end
		local function lookOf(m)
			local look = m:FindFirstChild("Look")
			local painted = 0
			for _, part in (look and look:GetDescendants() or {}) do
				if part:IsA("MeshPart") and part.TextureID ~= "" then
					painted += 1
				end
			end
			return look and look:GetAttribute("LookName") or "none", painted
		end
		-- free spots: a grid round the hero's spot (off the path) and points along the path (walls)
		local function offPath(n, centre)
			local out = {}
			for _, r in { 0, 8, 16, 24 } do
				for i = 0, (r == 0 and 0 or 11) do
					local a = i * math.pi / 6
					table.insert(out, centre + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
				end
			end
			return out
		end
		local function onPath()
			local out = {}
			for i = 2, #Config.Path - 1 do
				for _, f in { 0.3, 0.5, 0.7 } do
					table.insert(out, Config.Path[i]:Lerp(Config.Path[i + 1], f))
				end
			end
			return out
		end
		local function placeUnit(unit, spots)
			UnitService.SetSquad(player, unit.Base, UnitService.Give(player, unit.Id).id)
			local why = "no spot"
			for _, at in spots do
				State.Set("Gold", 100000)
				local ok, reason = TowerService.Place(player, unit.Base, at)
				why = reason or why
				if ok then
					for _, m in workspace.Towers:GetChildren() do
						if m:GetAttribute("Unit") == unit.Id and not m:GetAttribute("Checked") then
							m:SetAttribute("Checked", true)
							return m, at
						end
					end
				end
			end
			return nil, why
		end
		local function upgrade(m, branch)
			State.Set("Gold", 100000)
			TowerService.Upgrade(player, m, branch)
			task.wait(0.4)
		end
		local top = {}
		for _, unit in Units.List do
			if unit.Rarity >= Units.LegendRarity then
				table.insert(top, unit)
			end
		end
		-- the check: each unit, each level (walls: both branches), the look it wears and its painted parts
		local wrong = 0
		for _, unit in top do
			for _, branch in (unit.Base == "Barricade" and { "Thornwall", "Rootwall" } or { false }) do
				clear()
				local m = placeUnit(unit, unit.Base == "Barricade" and onPath() or offPath(1, placedAt))
				if not m then
					print("[DEVICES] UNITLOOK", unit.Id, "NOT PLACED")
					wrong += 1
					continue
				end
				local before = nil
				for level = 1, #Config.Towers[unit.Base].Levels do
					if level > 1 then
						-- (level 3 is a branch: the walls go both ways, the others the first branch)
						upgrade(m, branch or Config.DefaultBranch(unit.Base))
					end
					local name, painted = lookOf(m)
					local own = string.find(name, "_" .. string.lower(unit.Id), 1, true) ~= nil
					-- (each level wears a new look: the same name twice means the upgrade did not happen)
					local moved = name ~= before
					before = name
					if not own or painted == 0 or not moved then
						wrong += 1
					end
					print("[DEVICES] UNITLOOK", unit.Id, "level", level, branch or "", name, "painted", painted,
						own and "OWN" or "NOT OWN", moved and "" or "NOT UPGRADED")
				end
			end
		end
		print("[DEVICES] UNITLOOK checked", #top, "units,", wrong, "problems")
		-- the shots: the off-path units side by side (two groups of five) and the two walls, at each level
		local groups = { {}, {}, {} }
		for _, unit in top do
			table.insert(unit.Base == "Barricade" and groups[3] or (#groups[1] < 5 and groups[1] or groups[2]), unit)
		end
		for g, group in groups do
			clear()
			local placed = {}
			-- (a row across the view, 7 studs apart, round the first building spot; further rows if a spot is taken)
			local spots = g == 3 and onPath() or {}
			if g ~= 3 then
				for _, row in { 0, 8, -8, 16 } do
					for _, x in { 0, -7, 7, -14, 14 } do
						table.insert(spots, placedAt + Vector3.new(x, 0, row))
					end
				end
			end
			for _, unit in group do
				local m, at = placeUnit(unit, spots)
				if m then
					table.insert(placed, { m = m, at = at, unit = unit })
				end
			end
			-- the hero stands back from the group's middle, facing it
			local mid = Vector3.zero
			for _, p in placed do
				mid += p.at / #placed
			end
			-- (the row runs along X: look at it square on, from the hero's side of it; the walls from where he stands)
			local back = g == 3 and Vector3.new(rootPart.Position.X - mid.X, 0, rootPart.Position.Z - mid.Z)
				or Vector3.new(0, 0, rootPart.Position.Z >= mid.Z and 1 or -1)
			back = back.Magnitude > 0.5 and back.Unit or Vector3.zAxis
			-- the shot: a fixed camera like the run camera (20 back, 13 up, looking down at the row), the hero behind it
			local ground = Vector3.new(mid.X, y, mid.Z)
			probe:SetAttribute("ShotCam", CFrame.lookAt(ground + back * (g == 3 and 26 or 34) + Vector3.new(0, g == 3 and 18 or 24, 0), ground + Vector3.new(0, 4, 0)))
			-- (the hero off to one side, out of the picture: the game fades what stands between camera and hero)
			rootPart.CFrame = CFrame.lookAt(ground + back:Cross(Vector3.yAxis) * 30, ground)
			rootPart.AssemblyLinearVelocity = Vector3.zero
			for level = 1, 3 do
				if level > 1 then
					for _, p in placed do
						upgrade(p.m, p.unit.Base == "Barricade" and (p.unit.Id == "IronoakWall" and "Thornwall" or "Rootwall") or Config.DefaultBranch(p.unit.Base))
					end
				end
				task.wait(5) -- (the new look's meshes and paints load on the client)
				step(string.format("UnitLooks%d-L%d", g, level))
			end
		end
		-- the banners: a Rare (Keen Ranger) and an Epic (Ember Ranger) side by side
		clear()
		local placed = {}
		for _, id in { "KeenRanger", "EmberRanger" } do
			local m, at = placeUnit(Units.ById[id], offPath(1, placedAt))
			if not m then
				print("[DEVICES] UNITBANNER", id, "NOT PLACED:", at)
			else
				table.insert(placed, at)
				print("[DEVICES] UNITBANNER", id, m:FindFirstChild("MasteryMark") and "banner shown" or "NO BANNER")
			end
		end
		if #placed == 2 then
			local mid = (placed[1] + placed[2]) / 2
			local back = Vector3.new(rootPart.Position.X - mid.X, 0, rootPart.Position.Z - mid.Z)
			back = back.Magnitude > 0.5 and back.Unit or Vector3.xAxis
			local ground = Vector3.new(mid.X, y, mid.Z)
			probe:SetAttribute("ShotCam", CFrame.lookAt(ground + back * 24 + Vector3.new(0, 15, 0), ground + Vector3.new(0, 4, 0)))
			rootPart.CFrame = CFrame.lookAt(ground + back:Cross(Vector3.yAxis) * 26, ground)
			rootPart.AssemblyLinearVelocity = Vector3.zero
		end
		task.wait(3)
		step("UnitBanners")
		clear()
		keepAlive = false
		probe:SetAttribute("ShotCam", nil)
	end
	-- a boss fight: the Goblin King on the road (boss bar, his charge), then the win screen and its chest
	pcall(function()
		local EnemyService = require(Server.EnemyService)
		State.Set("BossAlert", (State.Get("BossAlert") or 0) + 1)
		EnemyService.Spawn("GoblinKing", 1, 40)
	end)
	task.wait(5)
	step("Boss")
	GameService.EndGame(true)
	task.wait(4)
	step("Victory")
end)
if not ok then
	total += 1
	print("[DEVICES] server FAILED:", err)
end
print(string.format("[DEVICES] DONE %s %d steps, %d problems", tostring(probe:GetAttribute("Device")), steps, total))
pcall(function()
	game:GetService("StudioTestService"):EndTest("done")
end)
