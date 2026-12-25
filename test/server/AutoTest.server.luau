-- Only in the test build (test.project.json): plays the game by itself at high
-- speed and prints [AUTOTEST] lines, so errors show up in Studio's log.
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local Server = ServerScriptService:WaitForChild("Server")
local function log(...)
	print("[AUTOTEST]", ...)
end

local function step(name, fn)
	-- (a focused run: ReplicatedStorage's AutoTestOnly attribute lists the steps to run, separated by "|")
	local only = game:GetService("ReplicatedStorage"):GetAttribute("AutoTestOnly")
	if only and not table.find(string.split(only, "|"), name) then
		return true
	end
	local ok, err = pcall(fn)
	log(name, ok and "OK" or ("FAILED: " .. tostring(err)))
	return ok
end

task.wait(4)
local GameService = require(Server.GameService)
local TowerService = require(Server.TowerService)
local ItemService = require(Server.ItemService)
local DataService = require(Server.DataService)
local State = require(Server.State)
local Clock = require(Server.Clock)
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
local waited = 0
while not DataService.Get(player) and waited < 20 do
	task.wait(0.5)
	waited += 0.5
end
log("player", player.Name, "profile", DataService.Get(player) ~= nil, "state", State.Get("State"))

-- Storm Obelisk and Ballista unlock by winning a map, never with gems (2026-11-30)
step("towers unlock by play", function()
	assert(not Config.TowerUnlocked("Ballista", {}, {}), "Ballista open without a win")
	assert(Config.TowerUnlocked("Ballista", { CursedForest = { Easy = true } }, {}), "Ballista still locked after a Cursed Forest win")
	assert(not Config.TowerUnlocked("StormObelisk", { CursedForest = { Normal = true } }, {}), "Storm Obelisk open after the wrong map")
	assert(Config.TowerUnlocked("StormObelisk", { MagmaFortress = { Normal = true } }, {}), "Storm Obelisk locked after Magma Fortress")
	assert(Config.TowerUnlocked("StormObelisk", {}, { StormObelisk = true }), "a tower bought with gems got locked again")
	assert(Config.TowerUnlocked("Ranger", nil, nil), "Ranger locked")
	for towerType, info in Config.Towers do
		assert(info.UnlockGems == nil, towerType .. " still has a gem price")
		assert(info.UnlockMap == nil or Config.Maps[info.UnlockMap], towerType .. " unlocks on an unknown map")
	end
	local p = DataService.Get(player)
	local cleared, bought = p.Cleared, p.Owned.Towers.Ballista
	p.Cleared, p.Owned.Towers.Ballista = {}, nil
	local ok, why = TowerService.Place(player, "Ballista", Vector3.zero)
	p.Cleared, p.Owned.Towers.Ballista = cleared, bought
	log("locked Ballista:", ok, why)
	assert(ok == false and tostring(why):find("Win Cursed Forest"), "a locked Ballista could be built")
end)

-- a won Magma Fortress run unlocks the Storm Obelisk and is saved on the player (Lemp 2026-12-01: two wins on live v78
-- and it stayed locked); a challenge win counts as a map win; an old save that beat a map's boss gets the map counted
step("magma win unlocks the storm obelisk", function()
	local HttpService = game:GetService("HttpService")
	for _ = 1, 60 do
		if State.Get("State") == "Lobby" and not State.Get("LoadingRun") then
			break
		end
		task.wait(0.5)
	end
	local p = DataService.Get(player)
	local savedCleared, savedOwned = p.Cleared, p.Owned.Towers.StormObelisk
	p.Cleared, p.Owned.Towers.StormObelisk = {}, nil
	local ok, err = pcall(function()
		for _, mode in { "Campaign", "Pacifist" } do
			p.Cleared = {}
			State.Set("Map", "MagmaFortress")
			State.Set("Mode", mode)
			State.Set("Difficulty", "Normal")
			GameService.StartRun()
			task.wait(1)
			assert(State.Get("Map") == "MagmaFortress", mode .. ": the Magma run is on " .. tostring(State.Get("Map")))
			GameService.EndGame(true)
			assert(State.Get("State") == "Won", mode .. ": the run didn't end as won")
			local shown = HttpService:JSONDecode(player:GetAttribute("Cleared") or "{}")
			log(mode, "magma win: profile", HttpService:JSONEncode(p.Cleared), "screen", player:GetAttribute("Cleared"))
			assert(type(p.Cleared.MagmaFortress) == "table" and p.Cleared.MagmaFortress.Normal, mode .. ": Magma win not saved")
			assert(Config.TowerUnlocked("StormObelisk", shown, {}), mode .. ": the screen still shows the Storm Obelisk locked")
			GameService.ToOutpost()
			task.wait(0.5)
		end
		-- an old save: the Golem beaten, no Magma win counted
		local old = DataService.FixUp({ BossFirst = { MoltenGolem = true }, Cleared = { CursedForest = { Normal = true } } })
		assert(old.Cleared.MagmaFortress and old.Cleared.MagmaFortress.Easy, "old save with the Golem beaten not repaired")
		assert(not old.Cleared.MagmaFortress.Normal, "the repair opened Hard")
		assert(old.Cleared.CursedForest.Normal, "the repair lost a real win")
		local fresh = DataService.FixUp({})
		assert(next(fresh.Cleared) == nil, "a new save got a map win")
	end)
	p.Cleared, p.Owned.Towers.StormObelisk = savedCleared, savedOwned
	State.Set("Mode", "Campaign")
	DataService.Publish(player)
	assert(ok, err)
end)

step("give gold and unlocks", function()
	local p = DataService.Get(player)
	p.Gold = 100000
	p.Scrap = 1000
	p.Gems = 1000
	p.Owned.Towers.StormObelisk = true
	p.Owned.Towers.Ballista = true
	DataService.Publish(player)
end)

step("roll items", function()
	for _ = 1, 40 do
		local item = ItemService.Roll(math.random(1, 30), 3)
		assert(item.name and item.slot and item.rarity)
	end
	ItemService.VictoryChest("Hard")
end)
-- the 8 gear sets are sold (Lemp 2026-12-15): no piece is free, boots and amulets only with the full set for now,
-- a Robux receipt grants once (the same PurchaseId twice = one grant), the full set brings its matching looks.
-- Afterwards every set but Lanternwood is owned, for the look tests; Lanternwood stays for the client's gem-buy test.
step("gear sets are sold", function()
	local RS = game:GetService("ReplicatedStorage")
	local GearLooks = require(RS.Shared.GearLooks)
	local Store = require(RS.Shared.Store)
	local StoreService = require(Server.StoreService)
	local p = DataService.Get(player)
	for _, slot in GearLooks.Slots do
		for _, set in GearLooks.Sets do
			local item = GearLooks.Find(slot.Id, set.Id)
			assert(item and not item.Free and item.Price > 0 and item.Robux > 0, set.Id .. " " .. slot.Id .. " is free")
			assert(Store.Products[item.Product], "no Robux product for " .. item.Product)
			assert(p.Owned[slot.Id][set.Id] == nil, "a new player owns " .. set.Id .. " " .. slot.Id)
		end
	end
	for _, set in GearLooks.Sets do
		local outfit = Store.Skins[set.Id .. "Outfit"]
		assert(outfit and not outfit.Free and outfit.Robux == GearLooks.SetRobux, set.Id .. " outfit is free")
		for _, skinId in Store.SetSkins[set.Id] do
			assert(not Store.Skins[skinId].Free, skinId .. " is still free")
		end
	end
	-- a receipt for one piece, sent twice
	local product = Store.Products.LookHelmSkinsMoonstone
	local savedId = product.Id
	product.Id = 999000101
	local receipt = { PlayerId = player.UserId, ProductId = product.Id, PurchaseId = "autotest-helm-1" }
	assert(StoreService.ProcessReceipt(receipt) == Enum.ProductPurchaseDecision.PurchaseGranted, "helm receipt not granted")
	assert(p.Owned.HelmSkins.Moonstone == true and p.Equipped.HelmSkin == "Moonstone", "the bought helm is not owned and worn")
	p.Owned.HelmSkins.Moonstone = nil
	assert(StoreService.ProcessReceipt(receipt) == Enum.ProductPurchaseDecision.PurchaseGranted, "repeat receipt refused")
	assert(p.Owned.HelmSkins.Moonstone == nil, "the same receipt granted twice")
	product.Id = savedId
	-- a full-set receipt: all five pieces, the outfit and the matching looks
	local setProduct = Store.Products.SetSuncrest
	savedId = setProduct.Id
	setProduct.Id = 999000102
	assert(StoreService.ProcessReceipt({ PlayerId = player.UserId, ProductId = setProduct.Id, PurchaseId = "autotest-set-1" })
		== Enum.ProductPurchaseDecision.PurchaseGranted, "set receipt not granted")
	setProduct.Id = savedId
	for _, slot in GearLooks.Slots do
		assert(p.Owned[slot.Id].Suncrest == true, "the full set missed " .. slot.Id)
	end
	for _, skinId in Store.SetSkins.Suncrest do
		assert(p.Owned.Skins[skinId] == true, "the full set missed " .. skinId)
	end
	for _, set in GearLooks.Sets do
		if set.Id ~= "Lanternwood" then
			DataService.GrantSetLook(player, nil, set.Id)
		end
	end
	for _, slot in GearLooks.Slots do
		p.Equipped[slot.Field] = slot.Default
	end
	DataService.Publish(player)
	StoreService.Refresh(player)
end)
-- (before the test reward is ready: the client compares Gems while it tries on gear looks)
-- gem hatching and pity (Lemp 2026-12-10, paid summons): the odds on screen add up to 100, the pity hatch is a sure
-- Legendary or better and resets the count, and gems are refused where paid random items are restricted
step("egg odds and pity", function()
	local PetService = require(Server.PetService)
	for _, egg in Config.Eggs do
		for _, pity in { false, true } do
			local sum = 0
			for _, c in Config.EggOdds(egg, pity) do
				sum += c[2]
				assert(not pity or c[2] == 0 or Config.Pets[c[1]].Rarity >= Config.EggPityRarity, "pity odds hold a low pet")
			end
			assert(math.abs(sum - 100) < 0.001, egg.Id .. " odds add up to " .. sum)
		end
	end
	local profile = DataService.Get(player)
	local gold, gems, restricted = profile.Gold, profile.Gems, player:GetAttribute("PaidRandomRestricted")
	profile.Gold += 1000
	profile.PetPity = profile.PetPity or {}
	profile.PetPity.ForestEgg = Config.Eggs[1].PityAt - 1
	local ok, pet = PetService.Hatch(player, "ForestEgg")
	assert(ok, tostring(pet))
	assert(Config.Pets[pet.kind].Rarity >= Config.EggPityRarity and pet.pity, "the pity hatch gave " .. pet.kind)
	assert(profile.PetPity.ForestEgg == 0, "pity did not reset")
	player:SetAttribute("PaidRandomRestricted", true)
	profile.Gems += 1000
	assert(not PetService.Hatch(player, "ForestEgg", "Gems"), "gems hatched in a restricted country")
	player:SetAttribute("PaidRandomRestricted", false)
	local done, second = PetService.Hatch(player, "ForestEgg", "Gems")
	assert(done, "gem hatch: " .. tostring(second))
	local expected = gems + 1000 - Config.Eggs[1].GemPrice + (pet.indexGems or 0) + (second.indexGems or 0)
	assert(profile.Gems == expected, "gem hatch cost: " .. profile.Gems .. " gems left, expected " .. expected)
	-- leave the save as it was (the pets the test hatched go again)
	for i = #profile.Pets, 1, -1 do
		if profile.Pets[i].id == pet.id or profile.Pets[i].id == second.id then
			table.remove(profile.Pets, i)
		end
	end
	profile.Gold, profile.Gems = gold, gems
	player:SetAttribute("PaidRandomRestricted", restricted)
	DataService.Publish(player)
	log("pity pet", pet.kind, "gem pet", second.kind)
end)
player:SetAttribute("TestRewardReady", true)

local function placeTowers()
	local types = { "Ranger", "FlameCannon", "FrostCrystal", "StormObelisk", "Ballista", "Ranger", "Ranger" }
	if Config.TowerOnMap("HexLantern", State.Get("Map")) then
		-- (as a player would: lanterns along the lane where veiled monsters walk)
		types = { "Ranger", "FlameCannon", "HexLantern", "FrostCrystal", "StormObelisk", "Ballista", "HexLantern", "Ranger" }
	end
	local placed = 0
	local pts = Config.Path
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local dir = (b - a).Unit
		local side = Vector3.new(-dir.Z, 0, dir.X)
		for _, t in { 0.3, 0.7 } do
			for _, sign in { -1, 1 } do
				-- 11 studs off the lane, then further out: the raised ground leaves less room beside the lanes
				local reasons = {}
				for _, k in { 11, 14, 17 } do
					local pos = a:Lerp(b, t) + side * (k * sign)
					local ok, reason = TowerService.Place(player, types[placed % #types + 1], pos)
					if ok then
						placed += 1
						reasons = {}
						break
					end
					table.insert(reasons, tostring(reason))
				end
				for _, reason in reasons do
					if reason ~= "Can't build on the path" and reason ~= "Too close to another defender"
						and reason ~= "Too close to the portal" and reason ~= "Too close to the edge" then
						log("place failed:", reason)
						break
					end
				end
			end
		end
	end
	-- upgrade every other defender twice
	for i, model in workspace.Towers:GetChildren() do
		if i % 2 == 0 then
			TowerService.Upgrade(player, model)
			TowerService.Upgrade(player, model, Config.DefaultBranch(model:GetAttribute("TowerType"))) -- (level 3 is a choice of two branches now)
		end
	end
	log("placed", placed, "build points", State.Get("BuildUsed"), "/", State.Get("BuildMax"))
end

local RUNS = {
	{ "MagmaFortress", "Campaign", 120 },
	{ "CrystalCaves", "Campaign", 120 },
	{ "StormspireCliffs", "Campaign", 120 },
	{ "SunkenCrypt", "Campaign", 120 },
	{ "CursedForest", "Campaign", 90 },
	{ "CursedForest", "BossRush", 40 },
	{ "CursedForest", "Endless", 40 },
}
local fetchTested = false
local barricadeTested = false

-- the Oak Barricade (2026-11-24): stands on the path, stops enemies, loses health to them, is repaired by a hero near
-- it, branches at level 3 (Thornwall / Rootwall), and breaks under boss slams
function testBarricade()
	local EnemyService = require(Server.EnemyService)
	local pts = Config.Path
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	-- the middle of the longest straight stretch: far from bends, start and portal
	local best, bestLength = 1, 0
	for i = 1, #pts - 1 do
		local length = (pts[i + 1] - pts[i]).Magnitude
		if length > bestLength then
			best, bestLength = i, length
		end
	end
	local spotAt = pts[best]:Lerp(pts[best + 1], 0.5) + Vector3.new(1.5, 0, 0.5) -- (a little off the middle: it snaps)
	-- placeTowers() fills the Build Points: sell defenders until two barricades fit (the off-path check may place one)
	for _, m in workspace.Towers:GetChildren() do
		if (State.Get("BuildUsed") or 0) + 2 * Config.BuildPoints.Barricade <= (State.Get("BuildMax") or 0) then
			break
		end
		TowerService.Sell(player, m)
	end
	local before = State.Get("BuildUsed") or 0
	local ok, reason = TowerService.Place(player, "Barricade", spotAt)
	assert(ok, "barricade not placed: " .. tostring(reason))
	local wall
	for _, m in workspace.Towers:GetChildren() do
		if m:GetAttribute("TowerType") == "Barricade" then
			wall = m
		end
	end
	assert(wall, "no barricade model")
	local d = wall:GetAttribute("PathDistance")
	assert(d and (State.Get("BuildUsed") or 0) == before + Config.BuildPoints.Barricade, "build points not counted")
	local ok2, reason2 = TowerService.Place(player, "Barricade", spotAt + Vector3.new(0, 0, 2))
	assert(not ok2, "two barricades on one spot")
	log("barricade at", math.floor(d), "of the path; second one refused:", reason2)
	local ok3 = TowerService.Place(player, "Barricade", pts[best]:Lerp(pts[best + 1], 0.5) + Vector3.new(30, 0, 30))
	-- (only refused when that spot is off the path: a far spot may land on another stretch)
	log("barricade off the path", ok3 and "placed on another stretch" or "refused")
	if ok3 then
		for _, m in workspace.Towers:GetChildren() do
			if m:GetAttribute("TowerType") == "Barricade" and m ~= wall then
				TowerService.Sell(player, m)
			end
		end
	end
	-- the hero far away (no repairs), tough goblins walking into it
	if root then
		root.CFrame = CFrame.new(pts[1] + Vector3.new(0, 6, 0))
	end
	local goblins = {}
	for i = 1, 6 do
		local g = EnemyService.Spawn("Goblin", 60, math.max(0, d - 20 - i * 2))
		g.healthMultiplier = 1 -- (tough so the towers can't kill them, but they hit the wall like wave 1 goblins)
		table.insert(goblins, g)
	end
	Clock.scale = 4
	local waited = 0
	while waited < 10 and (wall:GetAttribute("Health") or 0) >= (wall:GetAttribute("MaxHealth") or 1) do
		task.wait(0.25)
		waited += 0.25
	end
	task.wait(1)
	local passed, stopped, smashing, backRow = 0, 0, 0, 0
	for _, e in goblins do
		if not e.dead then
			if e.distance > d then
				passed += 1
			elseif e.wall then
				stopped += 1
				if e.bashing then
					smashing += 1
					if (e.pileRow or 0) > 0 then
						backRow += 1
					end
				end
			end
		end
	end
	-- (Lemp 2026-11-26: every goblin in the pile smashes the wall, not only the front row)
	log("barricade pile:", smashing, "of", stopped, "smashing,", backRow, "of them behind the front row")
	assert(smashing >= math.max(3, stopped - 1), "not every goblin in the pile smashes the wall")
	assert(stopped <= Config.Barricade.Abreast or backRow >= 1, "nobody behind the front row smashes the wall")
	local hurt = wall:GetAttribute("Health")
	log("barricade: health", hurt, "/", wall:GetAttribute("MaxHealth"), "stopped", stopped, "passed", passed, "after", waited, "s")
	assert(passed == 0, "goblins walked through the barricade")
	assert(stopped >= 3, "goblins did not stop at the barricade")
	assert(hurt < wall:GetAttribute("MaxHealth"), "the goblins did not hurt the barricade")
	-- (Lemp 2026-12-01: "one barricade holded everything all game long") the pile takes it down at the rate
	-- Config.WallHit gives, and a hero standing beside it doesn't heal it
	Clock.scale = 1 -- (real speed from here: at 4x the pile would break the level 1 wall before the upgrades below)
	-- (counted before the hero walks up: goblins next to the hero may turn on him)
	local expected = 0
	for _, e in goblins do
		if not e.dead and e.bashing then
			expected += Config.WallHit(e.name, e.healthMultiplier) * ((e.pileRow or 0) == 0 and 1 or Config.Barricade.PileShare)
		end
	end
	-- (2026-12-19: the rate is measured with the hero still far away, then the hero walks up for the no-healing
	-- check. Measured with the hero beside the wall it came out anywhere from 8 to 49 health/s over 30 runs and
	-- failed three of them; measured this way 48 with the hero away and 33 with him there. Likely his pet: a pet's
	-- hit pushes a goblin back (PetMoves), and a goblin that is off its place at the wall does not smash)
	local fromHealth, fromTime = wall:GetAttribute("Health"), Clock.now
	task.wait(1)
	local rate = (fromHealth - wall:GetAttribute("Health")) / math.max(0.01, Clock.now - fromTime)
	if root then
		root.CFrame = CFrame.new(wall.PrimaryPart.Position + Vector3.new(0, 4, 0) + wall.PrimaryPart.CFrame.LookVector * 4)
	end
	local besideHealth, besideTime = wall:GetAttribute("Health"), Clock.now
	task.wait(1)
	local besideRate = (besideHealth - wall:GetAttribute("Health")) / math.max(0.01, Clock.now - besideTime)
	log("barricade: smashed at", math.floor(rate), "health/s (expected about", math.floor(expected), "), with the hero beside it",
		math.floor(besideRate), "health/s, repairing", wall:GetAttribute("Repairing"))
	assert(wall:GetAttribute("Repairing") ~= true and besideRate >= 0, "the barricade healed while the pile smashed it")
	assert(rate > expected * 0.5, "the pile hurts the barricade too slowly")
	-- the balance rule (Config.Barricade.BreakBy): a front row of goblins on Normal breaks a fresh level 1 wall at wave 1
	-- and a fresh level 3 wall at the last wave in under BreakBy seconds (no towers, no repairs)
	local lastWave = 0
	for _, m in Config.Maps do
		lastWave = math.max(lastWave, #(m.Waves or {}))
	end
	local row = Config.Barricade.Abreast
	local tower = Config.Towers.Barricade
	local first = tower.Levels[1].Health / (row * Config.WallHit("Goblin", 1))
	local lateGrowth = 1 + (lastWave - 1) * Config.WaveHealthGrowth
	local strongest = tower.Levels[3].Health
	for _, b in tower.Branches do
		strongest = math.max(strongest, b.Health or 0)
	end
	local last = strongest / (row * Config.WallHit("Goblin", lateGrowth))
	log("barricade balance: a goblin front row breaks level 1 at wave 1 in", math.floor(first * 10) / 10,
		"s, the strongest level 3 at wave", lastWave, "in", math.floor(last * 10) / 10, "s (rule: under", Config.Barricade.BreakBy, ")")
	assert(first <= Config.Barricade.BreakBy and last <= Config.Barricade.BreakBy, "the barricade holds a pile too long")
	-- level 2, then level 3 needs a branch
	assert(TowerService.Upgrade(player, wall), "upgrade to level 2 failed")
	local plain, why = TowerService.Upgrade(player, wall)
	assert(not plain, "level 3 without a branch")
	assert(TowerService.Upgrade(player, wall, "Thornwall"), "Thornwall upgrade failed (" .. tostring(why) .. ")")
	assert(wall:GetAttribute("Level") == 3 and wall:GetAttribute("Branch") == "Thornwall", "branch not set")
	local hp = {}
	for _, e in goblins do
		hp[e] = e.health
	end
	if root then
		root.CFrame = CFrame.new(pts[1] + Vector3.new(0, 6, 0))
	end
	-- (up to 6 s: goblins that turned on the hero beside the wall need a moment to go back to smashing it; a fixed
	-- 1.5 s counted 2 to 6 of them from run to run and 0 on 2026-12-18)
	local thorned, thornWait = 0, 0
	repeat
		task.wait(0.5)
		thornWait += 0.5
		thorned = 0
		for _, e in goblins do
			if e.wall and e.bashing and e.health < hp[e] then
				thorned += 1
			end
		end
	until thorned >= 1 or thornWait >= 6
	log("thornwall hurt", thorned, "goblins in the pile after", thornWait, "s")
	assert(thorned >= 1, "the Thornwall did not hurt the goblins hitting it")
	-- four boss slams break it: it stays as a stump the goblins walk over (Lemp 2026-11-26: broken, not gone)
	local used = State.Get("BuildUsed")
	for _ = 1, 5 do
		if wall:GetAttribute("Broken") ~= true then
			TowerService.Stun(wall.PrimaryPart.Position, 6, 0.1)
		end
	end
	assert(wall.Parent and wall:GetAttribute("Broken") == true, "boss slams did not break the barricade (or it vanished)")
	assert(State.Get("BuildUsed") == used, "a broken barricade still holds its build points")
	task.wait(1)
	local walking = 0
	for _, e in goblins do
		if not e.dead and not e.wall then
			walking += 1
		end
	end
	log("barricade broke; goblins walking again", walking)
	assert(walking >= 3, "goblins stayed stuck after the barricade broke")
	-- the rebuild: costs RebuildCost mana, takes RebuildTime of game time (so less real time at a faster speed)
	State.Set("Gold", 100000)
	local gold = State.Get("Gold")
	assert(TowerService.Rebuild(player, wall), "rebuild refused")
	assert(State.Get("Gold") == gold - Config.Barricade.RebuildCost, "rebuild did not cost its mana")
	assert(not TowerService.Rebuild(player, wall), "a second rebuild was accepted while one runs")
	local scale = Clock.scale
	Clock.scale = 10
	local started = os.clock()
	while wall:GetAttribute("Broken") == true and os.clock() - started < 8 do
		task.wait(0.1)
	end
	local took = os.clock() - started
	Clock.scale = scale
	log("barricade rebuilt in", math.floor(took * 10) / 10, "s real at 10x (", Config.Barricade.RebuildTime, "s of game time )")
	assert(wall:GetAttribute("Broken") == false, "the barricade did not finish its rebuild")
	assert(took >= Config.Barricade.RebuildTime / 10 * 0.8, "the rebuild ran faster than its game time")
	assert(wall:GetAttribute("Health") == wall:GetAttribute("MaxHealth"), "a rebuilt barricade is not at full health")
	TowerService.Sell(player, wall) -- (the Rootwall below goes on the same spot)
	-- Rootwall: the lane in front of it walks slowly
	State.Set("Gold", 100000)
	assert(TowerService.Place(player, "Barricade", spotAt), "second barricade not placed")
	for _, m in workspace.Towers:GetChildren() do
		if m:GetAttribute("TowerType") == "Barricade" then
			wall = m
		end
	end
	TowerService.Upgrade(player, wall)
	assert(TowerService.Upgrade(player, wall, "Rootwall"), "Rootwall upgrade failed")
	-- a dented wall never heals while it stands, not even with the hero beside it (Lemp 2026-12-01: "only let
	-- barricade repair when its actually broken")
	TowerService.Stun(wall.PrimaryPart.Position, 6, 0.1)
	local dented = wall:GetAttribute("Health")
	if root then
		root.CFrame = CFrame.new(wall.PrimaryPart.Position + Vector3.new(0, 4, 0) + wall.PrimaryPart.CFrame.LookVector * 4)
	end
	task.wait(1.5)
	log("barricade dented to", dented, "with the hero beside it:", wall:GetAttribute("Health"))
	assert(wall:GetAttribute("Health") <= dented, "a standing barricade healed itself")
	if root then
		root.CFrame = CFrame.new(pts[1] + Vector3.new(0, 6, 0))
	end
	local slowed = EnemyService.Spawn("Goblin", 60, wall:GetAttribute("PathDistance") - 8)
	task.wait(0.5)
	log("rootwall: slow", slowed.slowFactor)
	assert(slowed.slowFactor < 1, "the Rootwall does not slow the lane in front of it")
	TowerService.Sell(player, wall)
	for _, e in goblins do
		EnemyService.Damage(e, 1e9)
	end
	EnemyService.Damage(slowed, 1e9)
	Clock.scale = 1
end
-- Knockback is a slow, never a wall (Lemp 2026-12-01: a hero spamming the sword at the entrance kept every monster
-- out). A goblin hit by a Longsword every 0.5 s (a crit-length hit-stop each time) for 10 s, with the same step the
-- game uses, still gains at least Config.Knockback.MinWalkShare of its normal walk; a crowd weapon too; and a boss
-- is never pushed.
step("knockback can't hold a monster", function()
	local EnemyService = require(Server.EnemyService)
	local rules = Config.Knockback
	local saved = Clock.now
	local function hold(knock, every)
		local e = { stats = { Speed = 9 }, distance = 0 }
		local t, nextHit, dt = 0, 0, 1 / 60
		while t < 10 do
			Clock.now = saved + t
			if t >= nextHit then
				EnemyService.HitStop(e, 0.11)
				EnemyService.Knockback(e, knock)
				nextHit += every
			end
			e.distance += EnemyService.KnockStep(e, dt, 9, Clock.now) * dt
			t += dt
		end
		return e.distance / (9 * 10)
	end
	local sword, crowd, twin = hold(rules.Hit, 0.5), hold(rules.CrowdHit, 0.85), hold(rules.Hit, 0.25)
	local boss = { stats = { Speed = 4, Boss = true }, distance = 0 }
	EnemyService.Knockback(boss, 6)
	Clock.now = saved
	log(("walk share under hits: Longsword %.2f, Greatsword %.2f, Twin Blades %.2f"):format(sword, crowd, twin))
	for name, share in { Longsword = sword, Greatsword = crowd, TwinBlades = twin } do
		assert(share >= rules.MinWalkShare, name .. " holds a goblin back: it walks only " .. share .. " of its path")
	end
	assert((boss.knockLeft or 0) == 0, "a boss got pushed by a hero")
end)


-- the Baby Dragon follows the test player, for the pet look check
step("equip baby dragon", function()
	local ArtService = require(Server.ArtService)
	ArtService.WaitModel("pet_babydragon", 60)
	local profile = DataService.Get(player)
	profile.Pets = profile.Pets or {}
	table.insert(profile.Pets, { id = "testdragon", kind = "BabyDragon", level = 1, xp = 0, evolved = false })
	player:SetAttribute("TestPetLocked", true) -- the test client equips it (only a client can call that remote)
	require(Server.PetService).Equip(player, "testdragon") -- and on the server, so the runs below have a pet
end)

-- Trading (Lemp 2026-12-10, shared/Trade.luau): a trade moves every thing exactly once, a replay after a crash
-- never copies or loses anything, and the scam guards hold. Works on stand-in saves, not the player's own.
step("trade: atomic swap, replay, guards", function()
	local Trade = require(game:GetService("ReplicatedStorage").Shared.Trade)
	local function save()
		return { Pets = {}, Items = {}, Owned = { Skins = {}, Titles = { None = true } }, Equipped = { Title = "None",
			Skins = {} }, Gear = {}, Wins = 3 }
	end
	local a, b = save(), save()
	table.insert(a.Pets, { id = "tA1", kind = "Phoenix", level = 7, xp = 3, tier = 1, starlit = true })
	table.insert(a.Pets, { id = "tA2", kind = "Slimey", level = 1, xp = 0 })
	table.insert(b.Items, { id = "tB1", slot = "Weapon", base = "Longsword", rarity = 5, ilvl = 20, stats = { Power = 9 },
		plus = 2, name = "Test Blade" })
	a.Owned.Skins.CapeRed = true
	a.Equipped.Skins.Cape = "CapeRed"
	-- guards: team pets, worn gear, free and pass looks can't be offered
	a.PetTeam = { "tA2" }
	assert(not Trade.CanOffer(a, { Kind = "Pet", Id = "tA2" }), "a team pet could be offered")
	a.PetTeam = {}
	b.Gear = { Weapon = "tB1" }
	assert(not Trade.CanOffer(b, { Kind = "Item", Id = "tB1" }), "worn gear could be offered")
	b.Gear = {}
	assert(not Trade.CanOffer(a, { Kind = "Look", Slot = "Titles", Id = "None" }), "the free title could be offered")
	a.Owned.Skins.CapeVIP = true
	assert(not Trade.CanOffer(a, { Kind = "Look", Slot = "Skins", Id = "CapeVIP" }), "the VIP pass cape could be offered")
	assert(Trade.Clean({ Kind = "Gems", Id = "x" }) == nil, "gems could be offered")
	-- the swap: Starlit Golden Phoenix + Red Cape for a +2 Legendary blade
	local giveA = { { Kind = "Pet", Id = "tA1" }, { Kind = "Look", Slot = "Skins", Id = "CapeRed" } }
	local giveB = { { Kind = "Item", Id = "tB1" } }
	for _, asset in giveA do
		assert(Trade.CanOffer(a, asset), "can't offer " .. Trade.Key(asset))
	end
	local snapsA, snapsB = {}, {}
	for _, asset in giveA do
		table.insert(snapsA, Trade.Snapshot(a, asset))
	end
	for _, asset in giveB do
		table.insert(snapsB, Trade.Snapshot(b, asset))
	end
	assert(Trade.CanReceive(b, snapsA, giveB) and Trade.CanReceive(a, snapsB, giveA), "can't receive")
	assert(Trade.ApplySide(a, "T1", giveA, snapsB), "side A didn't apply")
	-- (the server "dies" here: B's save never got the trade. B joins again and replays its side from the ledger)
	assert(Trade.ApplySide(b, "T1", giveB, snapsA), "side B didn't replay")
	assert(not Trade.ApplySide(b, "T1", giveB, snapsA), "a second replay applied again")
	assert(not Trade.ApplySide(a, "T1", giveA, snapsB), "a second apply applied again")
	local function count(list, id)
		local n = 0
		for _, x in list do
			if x.id == id then
				n += 1
			end
		end
		return n
	end
	assert(count(a.Pets, "tA1") == 0 and count(b.Pets, "tA1") == 1, "the Phoenix is not on exactly one side")
	assert(count(b.Items, "tB1") == 0 and count(a.Items, "tB1") == 1, "the blade is not on exactly one side")
	assert(b.Pets[1].starlit == true and b.Pets[1].tier == 1 and b.Pets[1].level == 7, "the Phoenix lost its form or level")
	assert(a.Owned.Skins.CapeRed == nil and b.Owned.Skins.CapeRed == true, "the cape is not on exactly one side")
	assert(a.Equipped.Skins.Cape == nil, "the giver still wears the traded cape")
	assert(not Trade.CanReceive(b, { Trade.Snapshot(b, { Kind = "Look", Slot = "Skins", Id = "CapeRed" }) }, {}),
		"a look could be received twice")
	-- a full pet bag can't take more pets
	local full = save()
	for i = 1, Config.PetBagSize do
		table.insert(full.Pets, { id = "f" .. i, kind = "Slimey", level = 1, xp = 0 })
	end
	assert(not Trade.CanReceive(full, { { Kind = "Pet", Id = "x", Data = { id = "x", kind = "Slimey" } } }, {}),
		"a full pet bag took a pet")
	-- value hint: a Starlit Golden Phoenix is worth far more than one Slimey
	assert(Trade.Balance(Trade.Value(snapsA[1]), Trade.Value(Trade.Snapshot(a, { Kind = "Pet", Id = "tA2" })))
		== "YouGiveMore", "the value hint can't see a lopsided trade")
	log("trade guards and replay OK")
end)

-- the Collection Book: every pet has a page, numbers are unique and never move, forms get stamped
step("collection book", function()
	local Collection = require(game:GetService("ReplicatedStorage").Shared.Collection)
	for kind in Config.Pets do
		assert(Collection.ByKey["Pet:" .. kind], kind .. " has no page in the Collection Book (add it at the END of CreatureOrder)")
	end
	local seen = {}
	for _, entry in Collection.Entries do
		local n = entry.Section .. Collection.NumberText(entry)
		assert(not seen[n], "two pages share " .. n)
		seen[n] = true
	end
	assert(Collection.ByKey["Pet:Slimey"].Number == 1 and Collection.ByKey["Pet:VoidDrake"].Number == 12,
		"creature numbers moved (players use them)")
	local book = { Pets = { { id = "s1", kind = "Glowbug", tier = 2, starlit = true } } }
	local new = Collection.Scan(book)
	assert(#new == 2 and book.Book["Pet:Glowbug"].s and book.Book["Pet:Glowbug"].r, "a Starlit Rainbow didn't stamp both forms")
	assert(#Collection.Scan(book) == 0, "a form was stamped twice")
	assert(Config.StarlitChance > 0 and Config.StarlitChance <= 0.01, "the Starlit chance is off")
	log("book pages", #Collection.Entries, "stamps", Collection.Count(book.Book))
end)

-- three pets walk with the hero: the lead and two helpers (slots opened for the test)
step("pet team", function()
	local PetService = require(Server.PetService)
	Config.PetTeamLevels = { 1, 1, 1 }
	local profile = DataService.Get(player)
	table.insert(profile.Pets, { id = "testslime", kind = "Slimey", level = 1, xp = 0, evolved = false })
	table.insert(profile.Pets, { id = "testowl", kind = "CrystalOwl", level = 1, xp = 0, evolved = false })
	PetService.Equip(player, "testdragon", "Lead")
	PetService.Equip(player, "testslime")
	PetService.Equip(player, "testowl")
	local team = PetService.Team(player)
	log("team", #team, team[1] and team[1].kind, "followers", #PetService.FollowersOf(player), "slots", PetService.SlotsOf(player))
	assert(#team == 3 and #PetService.FollowersOf(player) == 3, "three pets should walk with the hero")
	assert(team[1].kind == "BabyDragon", "the dragon should lead")
	local bonuses = PetService.TeamBonuses(player)
	log("bonuses", #bonuses, bonuses[1][1], bonuses[1][2], bonuses[2][1], bonuses[2][2])
	assert(bonuses[2][2] == Config.Pets.Slimey.Bonus * Config.PetHelperBonus, "a helper gives half its bonus")
	PetService.Equip(player, "testslime", "Off")
	assert(#PetService.Team(player) == 2, "a pet can rest")
	PetService.Equip(player, "testslime")
	assert(#PetService.FollowersOf(player) == 3)
end)

-- a line-up of every enemy type at the Outpost, for the look check
step("enemy line-up", function()
	local EnemyService = require(Server.EnemyService)
	local ArtService = require(Server.ArtService)
	local started = os.clock()
	for _, look in { "goblin", "imp", "knight", "slime", "golem", "shade" } do
		ArtService.WaitModel("enemy_" .. look, 60)
	end
	for _, boss in { "boss_goblin_king", "boss_molten_golem", "boss_shadow_queen" } do
		ArtService.WaitModel(boss, 30)
	end
	log("enemy models loaded after", math.floor(os.clock() - started), "s")
	local names = {}
	for name in Config.Enemies do
		table.insert(names, name)
	end
	table.sort(names)
	local lineup = Instance.new("Folder")
	lineup.Name = "LineUp"
	lineup.Parent = workspace
	local c = Config.OutpostCenter
	for i, name in names do
		local e = EnemyService.Spawn(name, 1, 0)
		local model = e and e.model or nil
		if model then
			local x = (i - (#names + 1) / 2) * 9
			local copy = model:Clone() -- (Clear below destroys the real ones)
			copy:PivotTo(CFrame.lookAt(c + Vector3.new(x, Config.Enemies[name].Size, -4), c + Vector3.new(x, Config.Enemies[name].Size, 40)))
			copy.Parent = lineup
			local look = copy:FindFirstChild("Look")
			local bits = {}
			for _, part in look and look:GetChildren() or {} do
				table.insert(bits, part.Name .. "=" .. tostring(part.Color))
			end
			log("line-up", name, tostring(Config.Enemies[name].Color), table.concat(bits, " | "))
		end
	end
	EnemyService.Clear()
	log("line-up", #lineup:GetChildren())
end)
-- a row of every pet model at the Outpost, for the pet look check
step("pet line-up", function()
	local ArtService = require(Server.ArtService)
	local kinds = {}
	for kind in Config.Pets do
		table.insert(kinds, kind)
	end
	table.sort(kinds)
	local row = Instance.new("Folder")
	row.Name = "PetRow"
	row.Parent = workspace
	local c = Config.OutpostCenter
	for i, kind in kinds do
		local template = ArtService.WaitModel("pet_" .. string.lower(kind), 30)
		if template then
			local look = template:Clone()
			local _, size = look:GetBoundingBox()
			look:ScaleTo(look:GetScale() * 3.2 / size.Y)
			local box, newSize = look:GetBoundingBox()
			local x = (i - (#kinds + 1) / 2) * 4.2
			local y = newSize.Y / 2 + 1.6 -- (the plaza ground sits a little above zero)
			local target = CFrame.lookAt(c + Vector3.new(x, y, 15), c + Vector3.new(x, y, 40))
			look:PivotTo(target * box:ToObjectSpace(look:GetPivot()))
			look.Parent = row
		end
	end
	log("pet row", #row:GetChildren())
end)
task.wait(95) -- time for the Outpost look check on the client
step("painted oak", function()
	local art = require(Server.ArtService)
	local oak = assert(art.WaitModel("tree_oak", 20), "oak model did not load")
	local body = oak:FindFirstChild("Body")
	local paint = art.Image("paint_tree_oak", 5)
	assert(body and body:IsA("MeshPart") and #oak:GetChildren() == 1, "expected one painted MeshPart")
	assert(paint and body.TextureID == paint, "oak is missing its painted atlas")
end)
-- The first-wave rescue (RescueService): Cursed Forest, wave 1, one Ranger on the tutorial's first spot, the hero
-- standing still at the keep. The Sneak must come out at corner 5, get past that Ranger alive, and every hero must be
-- shown a spot where it can still be caught; then the hero catches it there (a hit by the player counts as a rescue).
step("first-wave rescue", function()
	local EnemyService = require(Server.EnemyService)
	local MapOutline = require(game:GetService("ReplicatedStorage").Shared.MapOutline)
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
	State.Set("Gold", 1000)
	local spot = MapOutline.Start.Forest.FirstSpot
	-- built on the hero's own feet: the hero slides out to free ground, never stays locked inside (Lemp 2026-12-01)
	local Ground = require(game:GetService("ReplicatedStorage").Shared.Ground)
	local hero = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local heroWas = hero and hero.CFrame
	if hero then
		local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
		local lift = humanoid and humanoid.RigType == Enum.HumanoidRigType.R15 and humanoid.HipHeight + hero.Size.Y / 2 or 3
		hero.CFrame = CFrame.new(Vector3.new(spot.X, Ground.At(spot.X, spot.Z) + lift + 0.1, spot.Z))
		hero.AssemblyLinearVelocity = Vector3.zero
		task.wait(0.3)
	end
	local placed, why = TowerService.Place(player, "Ranger", spot)
	log("rescue: Ranger on the first spot", placed, why or "")
	if hero and placed then
		task.wait(1)
		local model = nil
		for _, m in workspace.Towers:GetChildren() do
			model = m
		end
		local moved = (Vector3.new(hero.Position.X, 0, hero.Position.Z) - Vector3.new(spot.X, 0, spot.Z)).Magnitude
		log(string.format("built on the hero: inside %s, moved %.1f studs", tostring(TowerService.Inside(model, player.Character)), moved))
		assert(not TowerService.Inside(model, player.Character), "the hero is locked inside the defender built on them")
		assert(moved < 10, "the hero was thrown too far from the defender built on them")
	end
	if hero and heroWas then
		hero.CFrame = heroWas -- (back where the rescue check expects the hero)
		task.wait(0.2)
	end
	-- before the first wave a defender sells for everything it cost (Config.RefundWindow)
	do
		local manaBefore = State.Get("Gold")
		local model = nil
		for _, m in workspace.Towers:GetChildren() do
			model = m
		end
		local ok, refund = TowerService.Sell(player, model)
		log("refund before wave 1:", ok, refund, "of", Config.Towers.Ranger.Cost, "mana", manaBefore, "->", State.Get("Gold"))
		assert(ok and refund == Config.Towers.Ranger.Cost, "selling before the first wave didn't give everything back")
		placed, why = TowerService.Place(player, "Ranger", spot)
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local home = root and root.Position
	Clock.scale = 2
	-- skip the break (the server's own Start wave button)
	for _ = 1, 40 do
		if State.Get("State") == "Break" then
			break
		end
		task.wait(0.25)
	end
	local sneak, escapedAt, spotSeen = nil, nil, nil
	local deadline = os.clock() + 90
	while os.clock() < deadline do
		if root and home then
			root.CFrame = CFrame.new(home) -- the hero stands still at the keep (no help from it)
		end
		for _, e in EnemyService.GetActive() do
			if e.stats.Rescue and not e.dead then
				sneak = e
			end
		end
		local at = player:GetAttribute("RescueAt")
		if sneak and typeof(at) == "Vector3" then
			spotSeen = at
			escapedAt = sneak.health .. "/" .. sneak.maxHealth
			break
		end
		task.wait(0.1)
	end
	assert(sneak, "no Sneak in Cursed Forest's first wave")
	log("rescue: Sneak started at", math.floor(EnemyService.CornerDistance(5)), "studs; past the Ranger with health",
		escapedAt or "?", "catch spot", spotSeen)
	assert(spotSeen, "the Sneak never slipped past, or no catch spot was shown")
	-- the hero runs to the spot and catches it
	root.CFrame = CFrame.new(spotSeen + Vector3.new(0, 4, 0))
	local rescuesBefore = player:GetAttribute("Rescues") or 0
	for _ = 1, 60 do
		if sneak.dead then
			break
		end
		if (sneak.position - spotSeen).Magnitude < 14 then
			EnemyService.Damage(sneak, 25, player, true, false)
		end
		task.wait(0.1)
	end
	log("rescue: caught", sneak.dead, "rescues", player:GetAttribute("Rescues") or 0, "spot cleared",
		player:GetAttribute("RescueAt") == nil, "portal", State.Get("PortalHealth"))
	assert((player:GetAttribute("Rescues") or 0) == rescuesBefore + 1, "catching the Sneak was not counted as a rescue")
	Clock.scale = 1
	GameService.EndGame(false)
	GameService.ToOutpost()
	task.wait(2)
end)

-- (blind check 2026-12-18) 2x speed must not make the hero weaker: cooldowns run on game time, the hero walks faster
step("hero keeps up at 2x", function()
	local HeroService = require(Server.HeroService)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	Clock.scale = 2
	HeroService.ApplySpeed()
	local walk = humanoid and humanoid.WalkSpeed
	player:SetAttribute("WhirlwindReadyAt", 0)
	HeroService.UseAbility(player, "E")
	local span = player:GetAttribute("WhirlwindReadyAtSpan")
	local full = player:GetAttribute("CooldownE")
	Clock.scale = 1
	HeroService.ApplySpeed()
	player:SetAttribute("WhirlwindReadyAt", 0)
	log("hero at 2x: walk", walk, "(1x", Config.Hero.WalkSpeed, ") second ability cooldown", span, "of", full)
	assert(not humanoid or math.abs(walk - Config.Hero.WalkSpeed * Config.HeroWalkScale(2)) < 0.01, "the hero doesn't walk faster at 2x")
	assert(humanoid == nil or humanoid.WalkSpeed == Config.Hero.WalkSpeed, "the walk didn't go back to 1x")
	-- (an ability that needs a target nearby gives no span here: then only the walk is checked)
	assert(span == nil or math.abs(span - full / 2) < 0.05, "the cooldown at 2x is not half as long")
end)

-- (blind check 2026-12-18, point 7) the wave's Goblin Captain: defenders do TowerShare, heroes full; a hero who hit it
-- gets a boon pick of two; picking adds a stack; a new run clears the boons
step("goblin captain and boons", function()
	local EnemyService = require(Server.EnemyService)
	local BoonService = require(Server.BoonService)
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
	BoonService.Reset(player)
	local captain = GameService.MakeCaptain("Brute", 1)
	assert(captain.maxHealth == Config.Captain.Health, "Captain health " .. captain.maxHealth)
	local before = captain.health
	EnemyService.Damage(captain, 100, nil)
	local fromTower = before - captain.health
	before = captain.health
	EnemyService.Damage(captain, 20, player)
	local fromHero = before - captain.health
	log("captain: 100 from a defender does", fromTower, ", 20 from the hero does", fromHero)
	assert(math.abs(fromTower - 100 * Config.Captain.TowerShare) < 0.01, "defenders hurt the Captain too much or too little")
	assert(math.abs(fromHero - 20) < 0.01, "the hero doesn't do full damage to the Captain")
	local gold = State.Get("Gold")
	EnemyService.Damage(captain, 99999, nil)
	local offer = player:GetAttribute("BoonOffer")
	log("captain down: mana", gold, "->", State.Get("Gold"), "offer", offer)
	assert(captain.dead, "the Captain didn't fall")
	assert(type(offer) == "string" and #string.split(offer, ",") == 2, "no pick of two boons after the Captain fell")
	local id = string.split(offer, ",")[1]
	assert(BoonService.Pick(player, id), "picking a boon on offer failed")
	assert(not BoonService.Pick(player, id), "picked twice from one offer")
	assert(player:GetAttribute("Boon_" .. id) == 1 and player:GetAttribute("BoonOffer") == nil, "the pick didn't count")
	-- a Captain only the defenders hit gives no pick
	local second = GameService.MakeCaptain("Brute", 1)
	EnemyService.Damage(second, 99999, nil)
	assert(player:GetAttribute("BoonOffer") == nil, "a boon for a Captain the hero never touched")
	GameService.EndGame(false)
	assert(player:GetAttribute("Boon_" .. id) == nil, "boons outlived the run")
	GameService.ToOutpost()
	task.wait(2)
end)

-- The Target button (Config.TargetModes): First = furthest along the path, Strongest = most health, Flying = flyers
-- first; the Ballista starts on Strongest (what it always did), the Frost Crystal has no choice, a bad name is refused.
step("tower target choice", function()
	local pick = TowerService.PickTarget
	local front = { health = 10, stats = {} }
	local tough = { health = 90, stats = {} }
	local flyer = { health = 20, stats = { Flying = true } }
	local inRange = { front, tough, flyer } -- (InRange's order: the one furthest along first)
	local model = Instance.new("Model")
	model:SetAttribute("Target", "First")
	assert(pick(model, inRange) == front, "First didn't shoot the front goblin")
	model:SetAttribute("Target", "Strongest")
	assert(pick(model, inRange) == tough, "Strongest didn't shoot the toughest goblin")
	model:SetAttribute("Target", "Flying")
	assert(pick(model, inRange) == flyer, "Flying didn't shoot the flyer")
	assert(pick(model, { front, tough }) == front, "Flying with no flyer didn't fall back to First")
	model:Destroy()
	log("target choice: First, Strongest, Flying pick right")
end)
-- Co-op (docs/coop.md, Config.Coop): each player has their own mana and Build Points; the team earns more with more
-- players (like the monsters' health) and each one gets a fair share; numbers a solo test can check
step("co-op shares, own mana and build points", function()
	local near = function(a, b)
		return math.abs(a - b) < 1e-6
	end
	assert(near(State.Share(1), 1), "solo must keep the whole solo economy")
	assert(near(State.Share(2), 1.35 / 2) and near(State.Share(4), 2.05 / 4), "co-op share isn't (1 + 0.35 x extra) / players")
	local bp = {}
	for n = 1, 4 do
		bp[n] = math.ceil(Config.BuildLimit * State.Share(n) - 1e-6)
	end
	log("build points each with 1-4 players:", table.concat(bp, " / "))
	assert(bp[1] == 30 and bp[2] == 21 and bp[3] == 17 and bp[4] == 16, "build point shares changed")
	-- your own mana: a spend comes off your pile, the team total follows, a team payout comes back in full solo
	local was = player:GetAttribute("Mana")
	State.Set("Gold", 500)
	assert(player:GetAttribute("Mana") == 500 and State.Get("Gold") == 500 * #Players:GetPlayers(), "team mana total wrong")
	assert(State.TrySpend(120, player) and player:GetAttribute("Mana") == 380, "a spend didn't come off your own mana")
	assert(not State.TrySpend(1000, player), "spent more mana than you have")
	if #Players:GetPlayers() == 1 then
		State.AddGold(37)
		assert(player:GetAttribute("Mana") == 417, "a solo payout wasn't paid in full")
		assert(not State.IsAway(player), "a solo player must never count as away")
	end
	-- your own Build Points
	local used = player:GetAttribute("BuildUsed") or 0
	local ok = State.BuildRoom(player, (player:GetAttribute("BuildMax") or 0) - used + 1)
	assert(not ok, "built past your own Build Points")
	State.AddBuild(player, 2)
	assert(player:GetAttribute("BuildUsed") == used + 2, "your Build Points didn't count")
	State.AddBuild(player, -2)
	State.Set("Gold", was or 0)
	log("co-op: own mana, own build points, shares 30/21/17/16 OK")
end)
-- Summoned defenders (shared/Units, Lemp 2026-12-10: paid summons "better than those games"): the odds on screen add
-- up to 100 on every banner and pity, pity summons give only what they promise and reset, featured units come more
-- often, no unit is weaker than its plain defender, copies add stars then pay Crests, every summon pays a Crest, gem
-- summons are refused where paid random items are restricted (Scrolls still work), the build card takes the unit
step("summon odds, pity and stars", function()
	local Units = require(game:GetService("ReplicatedStorage").Shared.Units)
	local UnitService = require(Server.UnitService)
	local traits = { Burn = true, Chill = true, Splash = true, Chain = true, Stun = true, Overcharge = true }
	local seen = {}
	for _, unit in Units.List do
		assert(not seen[unit.Id], "two units named " .. unit.Id)
		seen[unit.Id] = true
		assert(Config.Towers[unit.Base], unit.Id .. " builds on an unknown defender")
		assert(unit.Rarity >= 3 and unit.Rarity <= 6, unit.Id .. " has rarity " .. unit.Rarity)
		assert(not unit.Trait or traits[unit.Trait.Kind], unit.Id .. " has an unknown trait")
		for level, plain in Config.Towers[unit.Base].Levels do
			local better = Units.Stats(plain, unit.Id, 1)
			for _, k in { "Damage", "Range", "Health", "Chains", "BurnDps", "Radius", "SlowTime", "BossBonus" } do
				assert(not plain[k] or better[k] >= plain[k] - 0.051, unit.Id .. " level " .. level .. " has less " .. k)
			end
			assert(not plain.Cooldown or better.Cooldown <= plain.Cooldown + 0.0051, unit.Id .. " shoots slower")
			assert(not plain.Slow or better.Slow <= plain.Slow + 0.0051, unit.Id .. " slows less")
			local five = Units.Stats(plain, unit.Id, 5)
			assert((five.Damage or five.Health or 0) > (better.Damage or better.Health or 0), unit.Id .. ": stars add nothing")
		end
	end
	for _, banner in Units.Banners do
		for _, id in banner.Featured do
			assert(Units.ById[id], banner.Id .. " features an unknown unit " .. id)
		end
		for _, pity in { false, "Legend", "Mythic" } do
			local sum = 0
			for _, entry in Units.Odds(banner.Id, pity or nil) do
				sum += entry[2]
				local rarity = Units.ById[entry[1]].Rarity
				assert(pity ~= "Legend" or entry[2] == 0 or rarity >= Units.LegendRarity, "Legendary pity holds " .. entry[1])
				assert(pity ~= "Mythic" or entry[2] == 0 or rarity >= Units.MythicRarity, "Mythic pity holds " .. entry[1])
			end
			assert(math.abs(sum - 100) < 0.001, banner.Id .. " odds add up to " .. sum)
		end
	end
	local function chance(bannerId, id)
		for _, entry in Units.Odds(bannerId) do
			if entry[1] == id then
				return entry[2]
			end
		end
		return 0
	end
	assert(chance("Ember", "PhoenixCannon") > chance("Ember", "StarfallRanger"), "a featured Mythic is not more likely")
	assert(Units.LookName("VolleyRanger", "tower_ranger_l2") == "tower_ranger_l2_volleyranger", "Legendary look name")
	assert(Units.LookName("KeenRanger", "tower_ranger_l2") == nil and Units.BannerModel("KeenRanger") == "unit_banner_rare",
		"a Rare unit should carry the rarity banner, not its own look")
	assert(math.abs(chance("Hall", "PhoenixCannon") - chance("Hall", "StarfallRanger")) < 1e-9, "the Hall favours a unit")

	local profile = DataService.Get(player)
	local saved = { Units = profile.Units, Squad = profile.Squad, UnitPity = profile.UnitPity, Scrolls = profile.Scrolls,
		Crests = profile.Crests, Gems = profile.Gems, restricted = player:GetAttribute("PaidRandomRestricted") }
	profile.Units, profile.Squad, profile.UnitPity = {}, {}, { Legend = Units.PityLegend - 1, Mythic = 0 }
	profile.Scrolls, profile.Crests = 1, 0
	local ok, results = UnitService.Summon(player, "Hall", 1, "Scrolls")
	assert(ok, tostring(results))
	assert(Units.ById[results[1].kind].Rarity >= Units.LegendRarity and results[1].pity == "Legend", "the pity summon gave " .. results[1].kind)
	local mythic = Units.ById[results[1].kind].Rarity >= Units.MythicRarity
	assert(profile.UnitPity.Legend == 0 and profile.UnitPity.Mythic == (mythic and 0 or 1), "pity counts after a pity summon: "
		.. profile.UnitPity.Legend .. ", " .. profile.UnitPity.Mythic)
	assert(profile.Scrolls == 0 and profile.Crests == Units.CrestsPerSummon, "a summon paid " .. profile.Crests .. " Crests")
	assert(not UnitService.Summon(player, "Hall", 1, "Scrolls"), "summoned with no Scrolls left")
	profile.UnitPity.Mythic = Units.PityMythic - 1
	profile.Gems = Units.TenGems
	player:SetAttribute("PaidRandomRestricted", true)
	assert(not UnitService.Summon(player, "Hall", 10, "Gems"), "gems summoned in a restricted country")
	player:SetAttribute("PaidRandomRestricted", false)
	local done, ten = UnitService.Summon(player, "Frost", 10, "Gems")
	assert(done and #ten == 10, "ten gem summons: " .. tostring(ten))
	assert(profile.Gems == 0, "ten summons left " .. profile.Gems .. " gems")
	assert(Units.ById[ten[1].kind].Rarity == Units.MythicRarity, "the Mythic pity summon was missing (best: " .. ten[1].kind .. ")")
	-- copies: stars up to the top, then Crests
	local crests, paid = profile.Crests, 0
	local last
	for _ = 1, Units.MaxStars + 1 do
		last = UnitService.Give(player, "KeenRanger")
		paid += last.crests or 0
	end
	assert(last.stars == Units.MaxStars and last.crests == Units.SpareCrests[3], "a spare copy at full stars paid nothing")
	assert(paid > 0 and profile.Crests == crests + paid, "the spare copies' Crests were not added")
	local copies = 0
	for _, copy in profile.Units do
		copies += copy.kind == "KeenRanger" and 1 or 0
	end
	assert(copies == 1, "copies of one unit were kept apart: " .. copies)
	-- the build card: the first unit of a defender goes on it; the panel's choice sticks; a fixed-price buy works
	assert(UnitService.SetSquad(player, "Ranger", last.id), "could not put the Keen Ranger on its card")
	local kind, stars = UnitService.SquadUnit(player, "Ranger")
	assert(kind == "KeenRanger" and stars == Units.MaxStars, "the Ranger card builds " .. tostring(kind))
	assert(player:GetAttribute("Squad_Ranger") == "KeenRanger", "the build bar was not told")
	assert(not UnitService.SetSquad(player, "Ballista", last.id), "a Ranger unit went on the Ballista card")
	profile.Crests = Units.CrestPrice[6]
	assert(UnitService.Buy(player, "WinterHeart", "Crests") and profile.Crests == 0, "a Crest buy failed")
	log("summons: pity", results[1].kind, "ten best", ten[1].kind, "card", kind, stars)
	-- leave the save as it was
	for k, v in saved do
		if k ~= "restricted" then
			profile[k] = v
		end
	end
	player:SetAttribute("PaidRandomRestricted", saved.restricted)
	DataService.Publish(player)
	UnitService.Publish(player)
end)

-- (on the placed defenders, once, right after placeTowers in the first run below)
local targetsChecked = false
local function checkTargets()
	targetsChecked = true
	local checked = 0
	for _, m in workspace.Towers:GetChildren() do
		checked += 1
		local kind = m:GetAttribute("TowerType")
		local mode = m:GetAttribute("Target")
		if Config.TargetModes.None[kind] then
			assert(mode == nil, kind .. " has a Target but hits everything in range")
		elseif kind == "Ballista" then
			assert(mode == "Strongest" or player:GetAttribute("Target_Ballista"), "a new Ballista isn't on Strongest")
		end
		if mode then
			assert(not TowerService.SetTarget(player, m, "Sideways"), "a made-up target was taken")
			assert(TowerService.SetTarget(player, m, "Flying") and m:GetAttribute("Target") == "Flying", "SetTarget didn't stick")
			assert(TowerService.SetTarget(player, m, mode), "SetTarget back failed")
		end
	end
	assert(checked >= 5, "only " .. checked .. " defenders to check")
	log("defender targets:", checked, "defenders checked")
end

-- Trying a build never costs (research report): gear sets put a saved set back on in one go, auto-salvage turns a
-- worse plain drop into scrap. (Refunds are checked in the rescue run below, before its first wave.)
step("gear sets and auto-salvage", function()
	local profile = DataService.Get(player)
	local weaponBefore = profile.Gear.Weapon
	-- save set 1, wear another weapon, put set 1 back on
	local other = ItemService.Roll(5, 1, 1, "Weapon")
	table.insert(profile.Items, other)
	assert(ItemService.GearSet(player, "save", 1), "saving set 1 failed")
	profile.Gear.Weapon = other.id
	ItemService.ApplyBonuses(player)
	local ok, text = ItemService.GearSet(player, "use", 1)
	log("gear sets:", ok, text, "weapon back", profile.Gear.Weapon == weaponBefore)
	assert(ok and profile.Gear.Weapon == weaponBefore, "the saved set didn't come back")
	table.remove(profile.Items, table.find(profile.Items, other))
	-- auto-salvage Common: a Common weapon weaker than the one worn becomes scrap on arrival
	local strong = ItemService.Roll(30, 1, 3, "Weapon")
	table.insert(profile.Items, strong)
	local wornBefore = profile.Gear.Weapon
	profile.Gear.Weapon = strong.id
	profile.AutoSalvage = 1
	local scrapBefore, count = profile.Scrap, #profile.Items
	local weak = ItemService.Roll(1, 0.01, 1, "Weapon")
	weak.rarity, weak.stats = 1, { Power = 0.1 }

	local kept = ItemService.AddForTest(player, weak)
	log("auto-salvage: kept", kept, "scrap", scrapBefore, "->", profile.Scrap, "items", count, "->", #profile.Items)
	profile.AutoSalvage = 0
	profile.Gear.Weapon = wornBefore
	table.remove(profile.Items, table.find(profile.Items, strong))
	ItemService.ApplyBonuses(player)
	assert(not kept and profile.Scrap > scrapBefore, "a weaker Common wasn't auto-salvaged")
end)

-- The loot hunt (shared/Loot, core loop blind test 2026-12-10): the +level moves with the slot, the bad-luck shield,
-- the named Legendary hunt with its book and next goal, awakening by merging copies, the worn effects, the reroll forge.
step("loot hunt", function()
	local Loot = require(game:GetService("ReplicatedStorage").Shared.Loot)
	local Items = require(game:GetService("ReplicatedStorage").Shared.Items)
	local profile = DataService.Get(player)
	local savedGear, savedGold, savedScrap = table.clone(profile.Gear), profile.Gold, profile.Scrap
	local added = {}
	local function give(item)
		table.insert(profile.Items, item)
		table.insert(added, item)
		return item
	end
	-- 1. the +level moves with the slot: a +5 helmet swapped for a +0 one gives the new one the +5
	local old = give(ItemService.Roll(10, 1, 2, "Helmet"))
	local new = give(ItemService.Roll(12, 1, 2, "Helmet"))
	old.plus, new.plus = 5, 0
	profile.Gear.Helmet = old.id
	local ok, moved = ItemService.Equip(player, new.id)
	log("loot hunt: +level carry", ok, moved, "new", new.plus, "old", old.plus)
	assert(ok and new.plus == 5 and old.plus == 0 and moved == 5, "the +level didn't move to the new item")

	-- 2. the bad-luck shield: after Loot.BadLuckRuns dry runs the chest beats what is worn in the weakest slot
	for _, slot in Items.Slots do
		local item = give(ItemService.Roll(30, 1, 3, slot))
		profile.Gear[slot] = item.id
	end
	profile.DryRuns = Loot.BadLuckRuns
	local chest = ItemService.ChestItem(player, 25, 1)
	local worn = nil
	for _, item in profile.Items do
		if item.id == profile.Gear[chest.slot] then
			worn = item
		end
	end
	log("loot hunt: shield chest", chest.slot, math.floor(Items.BaseMight(chest)), "vs worn", math.floor(Items.BaseMight(worn)),
		"dry runs now", profile.DryRuns)
	assert(Items.BaseMight(chest) >= Items.BaseMight(worn) * Loot.BadLuckMargin * 0.999, "the shield chest is no upgrade")
	assert(profile.DryRuns == 0, "the shield didn't reset the dry runs")

	-- 3. the hunt: Normal on the Cursed Forest brings the Bramblehide Boots by win Loot.NamedSureBy at the latest
	profile.NamedFound, profile.Hunt = {}, {}
	local count = #profile.Items
	for _ = 1, Loot.NamedSureBy do
		ItemService.RunEnded(player, true, "CursedForest", "Normal", true, 25)
		if profile.NamedFound.Bramblehide then
			break
		end
	end
	local boots = nil
	for _, item in profile.Items do
		if item.named == "Bramblehide" then
			boots = item
			table.insert(added, item)
		end
	end
	local book = game:GetService("HttpService"):JSONDecode(player:GetAttribute("LegendsBook") or "{}")
	local goal = player:GetAttribute("NextGoal") or ""
	log("loot hunt: named found", profile.NamedFound.Bramblehide, boots and boots.name, "book", book.found and book.found.Bramblehide,
		"items", count, "->", #profile.Items, "next goal:", goal)
	assert(boots and boots.rarity == 5 and boots.slot == "Boots", "the Bramblehide Boots didn't drop by win " .. Loot.NamedSureBy)
	assert(book.found and book.found.Bramblehide, "the Legends book doesn't show the boots")
	assert(goal ~= "", "no next goal after the run")

	-- 4. awakening: a copy at a higher level merges into the boots (one step, higher numbers), no second pair
	local before, ilvl = #profile.Items, boots.ilvl
	assert(ItemService.AddForTest(player, ItemService.RollNamed("Bramblehide", ilvl + 20)), "the copy wasn't taken")
	log("loot hunt: merge", "items", before, "->", #profile.Items, "awaken", boots.awaken, "item level", ilvl, "->", boots.ilvl)
	assert(#profile.Items == before and boots.awaken == 1 and boots.ilvl == ilvl + 20, "the copy didn't merge and awaken")

	-- 5. the effect is worn: "Perks" names the boots
	assert(ItemService.Equip(player, boots.id), "couldn't wear the boots")
	log("loot hunt: perks", player:GetAttribute("Perks"))
	assert(string.find(player:GetAttribute("Perks") or "", "Bramblehide:1", 1, true), "the boots' effect isn't on the hero")

	-- 6. the reroll forge: pay, 3 rolls, keep the second; the old numbers are one of the choices
	profile.Gold, profile.Scrap = 100000, 1000
	local gold = profile.Gold
	local okRoll, options = ItemService.Reroll(player, boots.id)
	assert(okRoll and type(options) == "table" and #options == Loot.RerollOptions, "the forge gave no rolls")
	local again, same = ItemService.Reroll(player, boots.id)
	assert(again and same == options and profile.Gold == gold - Loot.RerollCost({ rarity = 5, rerolls = 0 }),
		"a second tap charged again")
	local picked = ItemService.PickReroll(player, boots.id, 2)
	log("loot hunt: reroll paid", gold - profile.Gold, "picked", picked, "stats now", boots.stats.Crit, boots.stats.Power)
	assert(picked and boots.stats == options[2], "the picked roll didn't stick")
	assert(not ItemService.PickReroll(player, boots.id, 1), "a roll was picked twice")

	-- back as it was
	for _, item in added do
		local i = table.find(profile.Items, item)
		if i then
			table.remove(profile.Items, i)
		end
	end
	profile.Gear, profile.Gold, profile.Scrap, profile.DryRuns = savedGear, savedGold, savedScrap, 0
	ItemService.ApplyBonuses(player)
end)

-- The training knight in the Outpost (EnemyService.SpawnDummy): stands, never falls, doesn't hold up a wave; armor
-- takes a bite out of every hit unless a King's Cleaver cracked it.
-- The Outpost blacksmith (HubLayout.Smith, Lemp 2026-12-17 "make the smith"): his model stands at the anvil, about
-- Smith.Height tall, facing the plaza.
step("the blacksmith stands at the forge", function()
	local HubLayout = require(game:GetService("ReplicatedStorage").Shared.HubLayout)
	local smith = nil
	for _ = 1, 90 do
		local hub = workspace:FindFirstChild("Outpost")
		smith = hub and hub:FindFirstChild(HubLayout.Smith.Model, true)
		if smith then
			break
		end
		task.wait(0.5)
	end
	assert(smith, "no blacksmith in the Outpost")
	local box, size = smith:GetBoundingBox()
	local want = Config.OutpostCenter + HubLayout.Smith.At
	local off = Vector3.new(box.Position.X - want.X, 0, box.Position.Z - want.Z).Magnitude
	log("blacksmith: height", math.floor(size.Y * 10) / 10, "off his spot by", math.floor(off * 10) / 10)
	assert(math.abs(size.Y - HubLayout.Smith.Height) < 0.3 and off < 2, "the blacksmith is the wrong size or in the wrong place")
end)

step("training knight and the cleaver's crack", function()
	local EnemyService = require(Server.EnemyService)
	for _ = 1, 60 do
		if State.Get("State") == "Lobby" then
			break
		end
		task.wait(0.5)
	end
	-- (it waits for its painted model before it stands there, GameService.PlaceTrainingKnight: up to 35 s)
	local knight = nil
	for _ = 1, 80 do
		for _, e in EnemyService.GetActive() do
			if e.stats.Dummy then
				knight = e
			end
		end
		if knight then
			break
		end
		task.wait(0.5)
	end
	assert(knight, "no training knight in the Outpost")
	assert(knight.model:GetAttribute("Mesh") == true, "the training knight stands as the block stand-in, not its model")
	assert(EnemyService.Count() == 0, "the training knight counts as an enemy of the run")
	local before = knight.health
	EnemyService.Damage(knight, 10, player, false, false)
	local plain = before - knight.health
	knight.crackedUntil = Clock.now + 3
	before = knight.health
	EnemyService.Damage(knight, 10, player, false, false)
	local cracked = before - knight.health
	EnemyService.Damage(knight, 99999, player, false, false)
	log("training knight: 10 damage does", plain, "armored,", cracked, "cracked; alive after a huge hit", not knight.dead,
		"at", knight.position - Config.OutpostCenter)
	assert(plain < 10 and cracked == 10, "armor and the crack don't work as written")
	assert(not knight.dead, "the training knight fell")
end)

-- A boss's own reward (Config.BossRewards): the first win gives the King's Cleaver for sure; after that the meter
-- fills (Normal = 2 of 8) and a full meter gives it again.
step("boss reward and meter", function()
	local profile = DataService.Get(player)
	profile.BossFirst, profile.BossMeter = {}, {}
	-- (no Cleaver in the backpack yet: a copy would merge into it, shared/Loot)
	for i = #profile.Items, 1, -1 do
		if profile.Items[i].boss == "GoblinKing" then
			if profile.Gear.Weapon == profile.Items[i].id then
				profile.Gear.Weapon = nil
			end
			table.remove(profile.Items, i)
		end
	end
	local count = #profile.Items
	ItemService.BossReward(player, "GoblinKing", "Normal")
	local first = profile.Items[#profile.Items]
	assert(#profile.Items == count + 1 and first.base == "KingsCleaver", "the first win didn't give the King's Cleaver")
	ItemService.BossReward(player, "GoblinKing", "Normal")
	local meter = player:GetAttribute("BossMeter_GoblinKing")
	profile.BossMeter.GoblinKing = 7
	local before, awakenBefore = #profile.Items, first.awaken or 0
	ItemService.BossReward(player, "GoblinKing", "Normal")
	log("boss reward: first", first.name, first.rarity, "stats", first.stats.Power, first.stats.Command, first.stats.Crit,
		"meter after one more", meter, "full meter: awakened", awakenBefore, "->", first.awaken, "items", before, "->", #profile.Items,
		"meter now", player:GetAttribute("BossMeter_GoblinKing"))
	assert(meter == 2 or (first.awaken or 0) > 0, "the meter didn't fill")
	-- the full meter's copy merges into the Cleaver you have: one awakening step, no second Cleaver
	assert(#profile.Items == before and (first.awaken or 0) == awakenBefore + 1, "a full meter didn't awaken the Cleaver")
end)

-- One boss, two jobs (BossService): the Goblin King winds up a charge at the nearest defender; three hero hits break
-- it (he staggers and is weak for a moment); left alone, the charge jams that defender.
step("boss charge: tell, break, jam", function()
	-- (no wave during this check: at 3x speed the first break ends 12 s in, and when the King's walk took a little
	-- longer wave 1 started under him: "the King never wound up a charge" / "no second charge" in 3 of 7 runs, 2026-12-18)
	local firstBreak = Config.FirstBreakTime
	Config.FirstBreakTime = 100000
	local ok, err = pcall(function()
		local EnemyService = require(Server.EnemyService)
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
		State.Set("Gold", 2000)
		-- a Ranger beside the path 60 studs in, the King walking up to it
		local a, b = Config.Path[2], Config.Path[3]
		local dir = (b - a).Unit
		local spot = a:Lerp(b, 0.4) + Vector3.new(-dir.Z, 0, dir.X) * 12
		local placed = TowerService.Place(player, "Ranger", spot)
		if not placed then
			placed = TowerService.Place(player, "Ranger", require(game:GetService("ReplicatedStorage").Shared.MapOutline).Start.Forest.FirstSpot)
		end
		assert(placed, "no Ranger for the King to charge")
		Clock.scale = 3
		local king = EnemyService.Spawn("GoblinKing", 1, 0)
		local function waitCharge()
			for _ = 1, 150 do
				if king.charging or king.dead then
					break
				end
				task.wait(0.1)
			end
			return king.charging
		end
		local charging = waitCharge()
		assert(charging, "the King never wound up a charge")
		local marker = charging.target:FindFirstChild("ChargeTarget")
		local beads = 0
		for _, d in (workspace:FindFirstChild("Effects") or workspace):GetChildren() do
			if d.Name == "ChargeLine" then
				beads += 1
			end
		end
		for _ = 1, 3 do
			EnemyService.Damage(king, 5, player, true, false)
		end
		log("boss charge: tell marker", marker ~= nil, "line beads", beads, "broken", king.charging == nil,
			"weak", king.weakUntil ~= nil and king.weakUntil > Clock.now)
		assert(marker and beads > 0, "the charge had no tell")
		assert(king.charging == nil and king.weakUntil and king.weakUntil > Clock.now, "three hero hits didn't break the charge")
		-- the next one: nobody answers
		charging = waitCharge()
		-- (failed 2 of 4 runs on 2026-12-18 with no reason in the log: say what the King was doing)
		local towersLeft, jammedTowers = 0, 0
		for _, m in workspace.Towers:GetChildren() do
			towersLeft += 1
			jammedTowers += m:GetAttribute("Jammed") and 1 or 0
		end
		assert(charging, string.format("no second charge (king dead %s, health %d of %d, %d studs along, next charge in %.1f s, slamming %s, busy %s, defenders %d, jammed %d)",
			tostring(king.dead), king.health or -1, king.maxHealth or -1, king.distance or -1, (king.nextCharge or 0) - Clock.now,
			tostring(king.slamming), tostring(king.busy), towersLeft, jammedTowers))
		local towerModel = charging.target
		for _ = 1, 100 do
			if not king.charging then
				break
			end
			task.wait(0.1)
		end
		task.wait(0.6)
		local jammed = towerModel:FindFirstChild("ChargeTarget") == nil
		log("boss charge: unanswered charge landed; marker gone", jammed, "king alive", not king.dead)
		Clock.scale = 1
		GameService.EndGame(false)
		GameService.ToOutpost()
		task.wait(2)
	end)
	Config.FirstBreakTime = firstBreak
	if not ok then
		-- (leave the run, so the next step starts from the Outpost)
		Clock.scale = 1
		GameService.EndGame(false)
		GameService.ToOutpost()
		task.wait(2)
	end
	assert(ok, err)
end)

-- The Molten Golem's and the Shadow Queen's own rewards: the first win gives their weapon (2026-11-30)
step("golem and queen rewards", function()
	local profile = DataService.Get(player)
	profile.BossFirst, profile.BossMeter = profile.BossFirst or {}, profile.BossMeter or {}
	for bossName, base in { MoltenGolem = "CinderMaul", ShadowQueen = "NightglassBlades", StormRoc = "Stormcaller",
		BoneKing = "GravelightBlade" } do
		profile.BossFirst[bossName] = nil
		profile.BossMeter[bossName] = nil
		for i = #profile.Items, 1, -1 do
			if profile.Items[i].boss == bossName and profile.Gear.Weapon ~= profile.Items[i].id then
				table.remove(profile.Items, i) -- (a copy would merge into one you have, shared/Loot)
			end
		end
		local count = #profile.Items
		ItemService.BossReward(player, bossName, "Normal")
		local item = profile.Items[#profile.Items]
		log("boss reward:", bossName, item.name, item.base, "stats", item.stats.Power, item.stats.Command,
			item.stats.Engineering, item.stats.Crit, "meter max", player:GetAttribute("BossMeterMax_" .. bossName))
		assert(#profile.Items == count + 1 and item.base == base, "the first win against " .. bossName .. " didn't give " .. base)
	end
end)

-- chase loot on every map (blind check 2026-12-18: Maps 4 and 5 had none): each map's final boss carries its own
-- weapon, and each map has a named Legendary on Normal, Hard and Insane in the Legends book
step("chase loot on every map", function()
	local Shared = game:GetService("ReplicatedStorage").Shared
	local Loot = require(Shared.Loot)
	local Items = require(Shared.Items)
	for _, mapId in Config.MapOrder do
		for _, difficultyId in Loot.HuntDifficulties do
			assert(Loot.NamedFor(mapId, difficultyId), mapId .. " " .. difficultyId .. " has no named Legendary")
		end
		local bossName = nil
		for _, wave in Config.Maps[mapId].Waves do
			for _, group in ipairs(wave) do
				if Config.Enemies[group.Enemy] and Config.Enemies[group.Enemy].Boss then
					bossName = group.Enemy
				end
			end
		end
		assert(bossName, mapId .. " has no boss")
		local reward = Config.BossRewards[bossName]
		assert(reward and Items.WeaponTypes[reward.Item] and Items.WeaponLooks[reward.Item], bossName .. " carries no weapon")
		assert(Loot.BossMaps[bossName] == mapId and table.find(Loot.BossOrder, bossName), bossName .. " is not in the book")
	end
	for _, id in Loot.NamedOrder do
		local n = Loot.Named[id]
		assert(Items.WeaponTypes[n.Base] or table.find(Items.ArmorNames[n.Slot] or {}, n.Base), id .. ": unknown base " .. n.Base)
	end
	log("chase loot:", #Loot.NamedOrder, "named Legendaries,", #Loot.BossOrder, "boss weapons")
end)

-- a run on a map with one Ranger beside the path (for the boss job tests)
local function bossRun(mapId)
	local EnemyService = require(Server.EnemyService)
	for _ = 1, 60 do
		if State.Get("State") == "Lobby" then
			break
		end
		task.wait(0.5)
	end
	State.Set("Map", mapId)
	State.Set("Mode", "Campaign")
	State.Set("Difficulty", "Normal")
	GameService.StartRun()
	task.wait(2)
	State.Set("Gold", 4000)
	local placed = nil
	for i = 2, #Config.Path - 1 do
		local a, b = Config.Path[i], Config.Path[i + 1]
		local dir = (b - a).Unit
		local side = Vector3.new(-dir.Z, 0, dir.X)
		for _, k in { 11, -11, 14, -14, 17, -17 } do
			placed = TowerService.Place(player, "Ranger", a:Lerp(b, 0.4) + side * k)
			if placed then
				break
			end
		end
		if placed then
			break
		end
	end
	assert(placed, "no Ranger on " .. mapId)
	return EnemyService
end

local function endBossRun()
	Clock.scale = 1
	GameService.EndGame(false)
	GameService.ToOutpost()
	task.wait(2)
end

local function waitFor(seconds, check)
	for _ = 1, seconds * 10 do
		if check() then
			return true
		end
		task.wait(0.1)
	end
	return false
end

-- The Molten Golem (BossService): he heats up, then his core is open (no armor, more damage); below half health he
-- throws magma at defenders, with a ring of beads where each rock lands until it lands.
step("golem vent and magma throw", function()
	local EnemyService = bossRun("MagmaFortress")
	Clock.scale = 3
	local golem = EnemyService.Spawn("MoltenGolem", 1, 0)
	golem.stats = table.clone(golem.stats)
	golem.stats.Throw = table.clone(golem.stats.Throw)
	golem.stats.Throw.Range = 1000 -- (the one Ranger is in reach wherever he walks)
	local ok, err = pcall(function()
		assert(waitFor(20, function()
			return golem.vent ~= nil
		end), "the Golem never heated up")
		local heating = golem.vent.phase == "heat" and golem.model:GetAttribute("Tell") == "vent"
		assert(waitFor(5, function()
			return golem.vent and golem.vent.phase == "open"
		end), "the core never opened")
		local before = golem.health
		EnemyService.Damage(golem, 10, nil, false, false)
		local open = before - golem.health
		local marker = golem.model:FindFirstChild("CoreOpen") ~= nil
		assert(waitFor(8, function()
			return golem.vent == nil
		end), "the core never closed")
		before = golem.health
		EnemyService.Damage(golem, 20, nil, false, false)
		local closed = before - golem.health
		log("golem vent: heat tell", heating, "10 damage open does", open, "marker", marker, "20 damage closed does", closed)
		assert(open == 15 and closed < 20, "the open core doesn't drop the armor and take 1.5x")
		-- phase two
		golem.health = golem.maxHealth * 0.4
		golem.nextThrow = Clock.now
		assert(waitFor(10, function()
			return golem.throw ~= nil
		end), "the Golem never threw magma")
		local beads = 0
		for _, d in (workspace:FindFirstChild("Effects") or workspace):GetChildren() do
			if d.Name == "ChargeLine" then
				beads += 1
			end
		end
		local target = golem.throw.targets[1]
		assert(beads > 0 and target:FindFirstChild("ChargeTarget"), "the magma throw had no ring or marker")
		task.wait(2.5)
		local ringsLeft = 0
		for _, d in (workspace:FindFirstChild("Effects") or workspace):GetChildren() do
			if d.Name == "ChargeLine" then
				ringsLeft += 1
			end
		end
		log("golem throw: ring beads", beads, "left after landing", ringsLeft, "target jammed", target:GetAttribute("Jammed"))
		assert(golem.throw == nil and ringsLeft == 0, "the rock didn't land or its ring stayed")
	end)
	endBossRun()
	assert(ok, err)
end)

-- The Shadow Queen (BossService): she chains the nearest defender (jammed) through a Shadow Anchor; defenders can't hit
-- the anchor, four hero hits break it, the defender is free and she staggers.
step("queen chain: anchor, break, free", function()
	local EnemyService = bossRun("CrystalCaves")
	Clock.scale = 3
	local queen = EnemyService.Spawn("ShadowQueen", 1, 0)
	queen.stats = table.clone(queen.stats)
	queen.stats.Bind = table.clone(queen.stats.Bind)
	queen.stats.Bind.Range = 1000 -- (the one Ranger is in reach wherever she walks)
	local ok, err = pcall(function()
		assert(waitFor(30, function()
			return queen.binding ~= nil or queen.dead
		end), "the Queen never chained a defender")
		local link = queen.binding.links[1]
		local ward, target = link.ward, link.target
		assert(target:GetAttribute("Jammed") == true, "the chained defender isn't jammed")
		assert(EnemyService.Count() > 0 and not table.find(EnemyService.TowerTargets(ward.position, 2), ward),
			"defenders can aim at the anchor")
		EnemyService.Damage(ward, 500, nil, false, false)
		assert(not ward.dead and ward.health == 4, "a defender's hit hurt the anchor")
		for _ = 1, 4 do
			EnemyService.Damage(ward, 1000, player, true, false)
		end
		task.wait(0.3)
		log("queen chain: anchor dead", ward.dead, "chain gone", queen.binding == nil, "defender free",
			target:GetAttribute("Jammed") == nil, "queen weak", queen.weakUntil ~= nil and queen.weakUntil > Clock.now)
		assert(ward.dead and queen.binding == nil and target:GetAttribute("Jammed") == nil, "four hits didn't free the defender")
		assert(queen.weakUntil and queen.weakUntil > Clock.now, "the Queen didn't stagger")
	end)
	endBossRun()
	assert(ok, err)
end)

-- Maps 4 and 5 (2026-12-15): flyers ride over the road and the Flame Cannon can't reach them; Veiled monsters are
-- skipped by defenders until a Hex Lantern's light shows them (and hexes them), only on the map that needs it;
-- the Storm Roc's lightning job runs from the start
step("flyers, veiled monsters and the Hex Lantern", function()
	local EnemyService = bossRun("StormspireCliffs")
	local ok, err = pcall(function()
		local roc = EnemyService.Spawn("ThunderRoc", 1, 30)
		task.wait(0.3)
		local feet = roc.model:GetPivot().Position.Y - roc.position.Y
		local forRanger = table.find(EnemyService.TowerTargets(roc.position, 3, "Ranger"), roc) ~= nil
		local forFlame = table.find(EnemyService.TowerTargets(roc.position, 3, "FlameCannon"), roc) ~= nil
		log("flyer: lift", roc.lift, "over the road", string.format("%.1f", feet), "ranger aims", forRanger, "flame aims", forFlame)
		assert(roc.lift > 0 and feet > roc.lift, "the Thunder Roc doesn't fly")
		assert(forRanger and not forFlame, "flyer targeting is wrong")
		local storm = EnemyService.Spawn("StormRoc", 1, 0)
		storm.stats = table.clone(storm.stats)
		storm.stats.Throw = table.clone(storm.stats.Throw)
		storm.stats.Throw.Range = 1000
		storm.stats.Throw.First = 0.5
		Clock.scale = 3
		assert(waitFor(15, function()
			return storm.throw ~= nil
		end), "the Storm Roc never called lightning")
		log("storm roc: lightning on", #storm.throw.targets, "defender(s)")
	end)
	endBossRun()
	assert(ok, err)
	EnemyService = bossRun("SunkenCrypt")
	ok, err = pcall(function()
		local a, b = Config.Path[1], Config.Path[2]
		local dir = (b - a).Unit
		local side = Vector3.new(-dir.Z, 0, dir.X)
		local lantern
		for _, k in { 11, -11, 14, -14 } do
			for _, f in { 30, 40, 50 } do
				if not lantern and TowerService.Place(player, "HexLantern", a + dir * f + side * k) then
					lantern = a + dir * f
				end
			end
		end
		assert(lantern, "no Hex Lantern beside the crypt's first stretch")
		local far = EnemyService.Spawn("VeiledSkeleton", 1, 140)
		local lit = EnemyService.Spawn("VeiledSkeleton", 1, (lantern - a).Magnitude)
		lit.stats = table.clone(lit.stats)
		lit.stats.Speed = 0
		task.wait(0.3)
		local seesFar = table.find(EnemyService.TowerTargets(far.position, 3, "Ranger"), far) ~= nil
		local seesLit = table.find(EnemyService.TowerTargets(lit.position, 3, "Ranger"), lit) ~= nil
		log("veil: far shown", far.shown, "aimed", seesFar, "lit shown", lit.shown, "aimed", seesLit, "hex", lit.hex,
			"far veiled attribute", far.model:GetAttribute("Veiled"))
		assert(not far.shown and not seesFar, "a veiled monster outside the light is aimed at")
		assert(lit.shown and seesLit and lit.hex and lit.hex > 1, "the lantern's light doesn't show or hex")
		EnemyService.Damage(far, 1, player, false, false)
		task.wait(0.2)
		assert(far.shown, "a hero's hit doesn't show a veiled monster")
	end)
	endBossRun()
	assert(ok, err)
end)

-- a second road (2026-12-18, blind check point 6): Stormspire Cliffs' North Pass comes from its own camp and joins
-- the cliff road. Its pieces and camp are built, an enemy on it walks on onto the cliff road at the join, a
-- barricade on the pass stops only the pass, one on the shared stretch stops both roads, defenders aim at whoever is
-- closest to the portal on either road, and a wave sends its Road = 2 groups down the pass at the same time
step("second road: the north pass", function()
	local EnemyService = bossRun("StormspireCliffs")
	local Ground = require(game:GetService("ReplicatedStorage").Shared.Ground)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		root.CFrame = CFrame.new(Config.SpawnPoint + Vector3.new(0, 8, 0)) -- (away from the goblins below: no hero hits)
	end
	local ok, err = pcall(function()
		assert(EnemyService.RoadCount() == 2 and #Config.Paths == 2 and #Config.Roads == 2, "the cliffs don't have two roads")
		local pieces = workspace.Map:FindFirstChild("Path")
		assert(pieces and pieces:FindFirstChild("Road2Segment1"), "the north pass has no road pieces")
		local glows = 0
		for _, c in workspace.Map:GetChildren() do
			if c.Name == "GateGlow" then
				glows += 1
			end
		end
		assert(glows >= 2, "one camp only (" .. glows .. " gate lights)")
		-- the pass is laid as road: the same height as a flat stretch of the cliff road
		local pass = (Ground.At(18, -40))
		local cliff = (Ground.At(-70, -62))
		log("road height: pass", string.format("%.2f", pass), "cliff road", string.format("%.2f", cliff))
		assert(math.abs(pass - cliff) < 0.6, "the north pass is not laid like the cliff road")
		local join = Config.PathSpot(Vector3.new(18, 0, 4))
		local joinAt = join.At[2]
		assert(join.At[1] and joinAt, "the join is not on both roads")
		-- a tough goblin on the pass walks on onto the cliff road
		local walker = EnemyService.Spawn("Goblin", 60, joinAt - 6, 2)
		Clock.scale = 3
		assert(waitFor(8, function()
			return walker.distance > joinAt + 6
		end), "the walker on the pass did not get past the join")
		local onCliff = Config.RoutePoint(1, join.At[1] + (walker.distance - joinAt))
		local off = (Vector3.new(walker.position.X, 0, walker.position.Z) - onCliff).Magnitude
		log("walker past the join by", math.floor(walker.distance - joinAt), "studs,", string.format("%.2f", off), "from the cliff road")
		assert(off < 1, "the walker left the road at the join")
		EnemyService.Clear()
		Clock.scale = 1
		task.wait(0.3)
		-- defenders aim at whoever is closest to the portal: the pass goblin (226 studs to go) before the cliff goblin
		-- further along its own, longer road (250 to go)
		local a = EnemyService.Spawn("Goblin", 60, joinAt + 10, 2)
		local b = EnemyService.Spawn("Goblin", 60, join.At[1] - 14, 1)
		for _, e in { a, b } do
			e.stats = table.clone(e.stats)
			e.stats.Speed = 0
		end
		task.wait(0.3)
		local order = EnemyService.InRange(Vector3.new(18, 0, 4), 60)
		log("aim order:", order[1] == a and "pass goblin first" or "cliff goblin first", "left", EnemyService.Left(a), EnemyService.Left(b))
		assert(order[1] == a, "defenders don't aim at the goblin closest to the portal across roads")
		EnemyService.Clear()
		task.wait(0.3)
		-- a barricade on the pass stops a goblin on the pass
		local began = os.clock()
		local okPass, whyPass = TowerService.Place(player, "Barricade", Vector3.new(18, 0, -40))
		local first = os.clock() - began
		assert(okPass, "no barricade on the pass: " .. tostring(whyPass))
		-- (16 studs before it, like the two at the shared wall. 5-times hits: with 60-times hits one goblin broke its wall
		-- in about a second, so all three were only held at the same moment when nothing hitched, 2026-12-25)
		local passAt = Config.PathSpot(Vector3.new(18, 0, -40)).At[2]
		local onPass = EnemyService.Spawn("Goblin", 5, passAt - 16, 2)
		-- and one on the shared stretch stops both roads
		local shared = Config.PathSpot(Vector3.new(30, 0, 30))
		began = os.clock()
		local okShared, whyShared = TowerService.Place(player, "Barricade", Vector3.new(30, 0, 30))
		log("barricades placed in", string.format("%.2f and %.2f s", first, os.clock() - began))
		assert(okShared, "no barricade on the shared stretch: " .. tostring(whyShared))
		local fromCliff = EnemyService.Spawn("Goblin", 5, shared.At[1] - 16, 1)
		local fromPass = EnemyService.Spawn("Goblin", 5, shared.At[2] - 22, 2)
		Clock.scale = 2
		local held = waitFor(10, function()
			return onPass.wall ~= nil and fromCliff.wall ~= nil and fromPass.wall ~= nil
		end)
		log("barricades: pass goblin held", onPass.wall ~= nil, "at", math.floor(onPass.distance), "; shared wall holds cliff",
			fromCliff.wall ~= nil, "and pass", fromPass.wall ~= nil, "same wall", fromCliff.wall == fromPass.wall)
		assert(held, "a barricade did not stop its road")
		assert(fromCliff.wall == fromPass.wall, "the shared barricade is two walls")
		assert(onPass.distance < passAt and fromPass.distance < shared.At[2], "a goblin walked through a barricade")
		EnemyService.Clear()
		Clock.scale = 1
	end)
	endBossRun()
	assert(ok, err)
	-- a wave with a Road = 2 group: both roads at once
	-- (set before the run starts: a run copies its waves when it begins, with the difficulty's twists, since v101)
	local stormWaves = Config.Maps.StormspireCliffs.Waves
	local saved = stormWaves[1]
	stormWaves[1] = { Title = "Test: both roads", { Enemy = "Goblin", Count = 3, Gap = 0.4 },
		{ Enemy = "Goblin", Count = 3, Gap = 0.4, Road = 2 } }
	EnemyService = bossRun("StormspireCliffs")
	ok, err = pcall(function()
		Clock.scale = 8
		assert(waitFor(15, function()
			return State.Get("State") == "Wave"
		end), "wave 1 never started")
		Clock.scale = 1
		local roads = {}
		assert(waitFor(6, function()
			roads = {}
			for _, e in EnemyService.GetActive() do
				roads[e.route] = (roads[e.route] or 0) + 1
			end
			return (roads[1] or 0) >= 1 and (roads[2] or 0) >= 1
		end), "the wave did not use both roads")
		log("wave on two roads: cliff road", roads[1], "north pass", roads[2])
	end)
	stormWaves[1] = saved
	endBossRun()
	assert(ok, err)
end)

-- Loadouts, level 3 branches on every defender, the income defender, three ways to see veiled monsters and the first
-- four new defenders (Lemp 2026-12-18: "the loadout idea is great, lets make this and add a lot of towers ... invisible
-- detection, income towers"). The new defenders play with stand-in shapes until their art is made (Config StandIn).
do
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local EnemyService = require(Server.EnemyService)
	local UnitService = require(Server.UnitService)

	-- the middle of the map's longest straight stretch, as a distance along the road
	local function straight()
		local pts = Config.Path
		local best, bestLength = 1, 0
		for i = 1, #pts - 1 do
			local length = (pts[i + 1] - pts[i]).Magnitude
			if length > bestLength then
				best, bestLength = i, length
			end
		end
		return EnemyService.CornerDistance(best) + bestLength / 2, bestLength
	end
	-- builds a defender beside the road near `distance` along it (bushes, water and walls stand in the way on every
	-- map, so it tries a few steps along the road and both sides): its model, the road point beside it and that
	-- point's distance along the road. near/within: only spots within that many studs of a position.
	local function build(towerType, distance, near, within, place)
		local why
		for _, along in { 0, 4, -4, 8, -8, 12, -12, 16, -16, 20, -20 } do
			local at = EnemyService.PathPoint(distance + along)
			local ahead = EnemyService.PathPoint(distance + along + 2)
			local dir = Vector3.new(ahead.X - at.X, 0, ahead.Z - at.Z).Unit
			local side = Vector3.new(-dir.Z, 0, dir.X)
			for _, k in { 11, -11, 14, -14, 17, -17 } do
				local spot = at + side * k
				if not near or Vector3.new(spot.X - near.X, 0, spot.Z - near.Z).Magnitude <= within then
					local before = {}
					for _, m in workspace.Towers:GetChildren() do
						before[m] = true
					end
					local ok, reason = (place or TowerService.Place)(player, towerType, spot)
					if ok then
						for _, m in workspace.Towers:GetChildren() do
							if not before[m] then
								return m, at, distance + along
							end
						end
					end
					why = reason
				end
			end
		end
		error("no " .. towerType .. " beside the road at " .. math.floor(distance) .. ": " .. tostring(why))
	end
	-- the test player owns every defender for the length of a check (the new ones unlock by wins it doesn't have)
	local function withEveryDefender(fn)
		local owned = DataService.Get(player).Owned.Towers
		local had = {}
		for towerType, info in Config.Towers do
			if info.UnlockMap then
				table.insert(had, { towerType, owned[towerType] })
				owned[towerType] = true
			end
		end
		local ok, err = pcall(fn)
		for _, entry in had do
			owned[entry[1]] = entry[2]
		end
		return ok, err
	end
	local function sellAll()
		for _, m in workspace.Towers:GetChildren() do
			TowerService.Sell(player, m)
		end
		task.wait(0.1)
	end
	-- a monster that stands still on the road at `distance`, with `health` times its health
	local function still(name, distance, health)
		local e = EnemyService.Spawn(name, health or 1, distance)
		e.stats = table.clone(e.stats)
		e.stats.Speed = 0
		return e
	end
	local function toLevel3(model, branchId)
		State.Set("Gold", 100000)
		assert(TowerService.Upgrade(player, model), "level 2 refused")
		local bare, why = TowerService.Upgrade(player, model)
		assert(bare == false and tostring(why):find("branch"), "level 3 without a branch: " .. tostring(why))
		local ok, reason = TowerService.Upgrade(player, model, branchId)
		assert(ok, "branch " .. branchId .. " refused: " .. tostring(reason))
		assert(model:GetAttribute("Branch") == branchId, "the defender doesn't carry its branch " .. branchId)
	end
	local function lobby()
		for _ = 1, 60 do
			if State.Get("State") == "Lobby" and not State.Get("LoadingRun") then
				return
			end
			task.wait(0.5)
		end
	end

	step("defender list: two branches each, numbers in range", function()
		local count = 0
		for _, towerType in Config.TowerOrder do
			local info = Config.Towers[towerType]
			count += 1
			assert(info.Branches and #info.Branches == 2, towerType .. " doesn't end in a choice of two")
			assert(Config.BuildPoints[towerType], towerType .. " has no Build Points")
			assert(Config.TowerIcons[towerType], towerType .. " has no icon")
			assert(table.find(Config.Loadout.Default, towerType), towerType .. " is missing in the default loadout order")
			for _, branch in info.Branches do
				assert(branch.Id and branch.Color, towerType .. " has a branch without id or colour")
				assert(#branch.Name <= 16, towerType .. ": branch name too long for a phone button: " .. branch.Name)
				assert(branch.Short and #branch.Short <= 26, towerType .. ": the short line of " .. branch.Name .. " is too long")
				assert(#branch.Text <= 70, towerType .. ": the text of " .. branch.Name .. " is too long")
				-- the branch changes a number or adds an effect
				local plain, with = Config.TowerStats(towerType, #info.Levels, nil), Config.TowerStats(towerType, #info.Levels, branch.Id)
				local differs = false
				for key, value in with do
					if plain[key] ~= value then
						differs = true
					end
				end
				assert(differs, towerType .. ": " .. branch.Name .. " changes nothing")
			end
		end
		-- the Mana Well's promise (Config): built before wave 1 it has paid for itself after wave 4; two wells from the
		-- start give 15 to 25% more mana over a campaign; the greediest line (two Deep Wells by wave 4, which leaves no
		-- mana for defenders until then) nets under 30% of a run's mana, so a team without wells is never out of the race
		local well = Config.Towers.ManaWell
		assert(well.Cost / well.Levels[1].Income <= 4, "a Mana Well needs more than 4 waves to pay for itself")
		assert(Config.TowerLimit.ManaWell == 2, "the Mana Well limit changed")
		for mapId, map in Config.Maps do
			local total = Config.StartGold
			for wave = 1, #map.Waves - 1 do
				total += Config.WaveBonusGold + wave * 10
				for _, group in ipairs(map.Waves[wave]) do
					total += group.Count * (Config.Enemies[group.Enemy].Gold or 0)
				end
			end
			local two = 2 * well.Levels[1].Income * (#map.Waves - 1)
			local deep = Config.TowerStats("ManaWell", 3, "DeepWell").Income
			local greedy = 2 * (well.Levels[1].Income + well.Levels[2].Income * 2 + deep * (#map.Waves - 4))
				- 2 * (well.Cost + well.Levels[2].Cost + well.Levels[3].Cost)
			log(string.format("mana %s: run %d, two wells +%d%%, greedy net +%d%%", mapId, total, two / total * 100, greedy / total * 100))
			assert(two / total >= 0.15 and two / total <= 0.25, mapId .. ": two Mana Wells give " .. math.floor(two / total * 100) .. "% more mana")
			assert(greedy / total <= 0.3, mapId .. ": two Deep Wells net " .. math.floor(greedy / total * 100) .. "% of the run's mana")
		end
		assert(count >= 12, "only " .. count .. " defenders")
		log("defenders:", count, "all with two branches")
	end)

	step("stand-in defenders stay out of the live game", function()
		local on = ReplicatedStorage:GetAttribute("StandIns")
		assert(on == true, "the test build doesn't show the stand-in defenders")
		ReplicatedStorage:SetAttribute("StandIns", nil)
		local ok, err = pcall(function()
			local all = {}
			for mapId in Config.Maps do
				all[mapId] = { Hard = true, Insane = true }
			end
			local hidden, standIn = 0, nil
			for towerType, info in Config.Towers do
				if info.StandIn then
					hidden += 1
					standIn = towerType
					assert(not Config.TowerShown(towerType), towerType .. " is shown without its art")
					assert(not Config.TowerUnlocked(towerType, all, {}), towerType .. " can be unlocked without its art")
					assert(not Config.TowerOnMap(towerType, "CursedForest"), towerType .. " can be built without its art")
				end
			end
			for _, towerType in Config.LoadoutFor(nil, all, {}) do
				assert(not Config.Towers[towerType].StandIn, towerType .. " is in a live loadout without its art")
			end
			assert(#Config.LoadoutFor(nil, {}, {}) >= 4, "a new player's live loadout is too small")
			-- (2026-12-19: every defender has its art, so there may be no stand-in to try)
			if standIn then
				local placed = TowerService.Place(player, standIn, Vector3.new(0, 0, 0))
				assert(not placed, "a stand-in defender was built in the live game")
			end
			log("stand-ins hidden live:", hidden, "live loadout of a new player:", table.concat(Config.LoadoutFor(nil, {}, {}), ","))
		end)
		ReplicatedStorage:SetAttribute("StandIns", on)
		assert(ok, err)
	end)

	step("towers that unlock on Hard", function()
		assert(not Config.TowerUnlocked("WarDrum", { CursedForest = { Easy = true, Normal = true } }, {}), "War Drum open before Hard")
		assert(Config.TowerUnlocked("WarDrum", { CursedForest = { Hard = true } }, {}), "War Drum locked after a Hard win")
		assert(Config.TowerUnlocked("WarDrum", { CursedForest = { Insane = true } }, {}), "War Drum locked after an Insane win")
		assert(not Config.TowerUnlocked("WarDrum", { MagmaFortress = { Hard = true } }, {}), "War Drum open after the wrong map")
		assert(Config.TowerUnlockText("WarDrum") == "Win Cursed Forest on Hard", "unlock text: " .. Config.TowerUnlockText("WarDrum"))
		assert(Config.TowerUnlocked("ManaWell", {}, {}), "the Mana Well is locked for a new player")
		assert(Config.TowerUnlocked("HexLantern", {}, {}) or Config.Towers.HexLantern.UnlockMap ~= nil, "Hex Lantern has no way in")
		assert(Config.TowerOnMap("HexLantern", "CursedForest"), "the Hex Lantern is still a Sunken Crypt only defender")
		assert(Config.MapHasVeil("SunkenCrypt") and not Config.MapHasVeil("CursedForest"), "veiled monsters on the wrong maps")
		assert(Config.LoadoutSees({ "Ranger", "FlameCannon" }) == "Branch" and Config.LoadoutSees({ "HexLantern" }) == "Lantern"
			and Config.LoadoutSees({ "FlameCannon", "Ballista" }) == nil, "what a loadout sees is wrong")
	end)

	step("loadout: five defenders a run", function()
		local p = DataService.Get(player)
		local saved = p.Loadout
		local inRun = false
		local ok, err = pcall(function()
			lobby()
			local fresh = Config.LoadoutFor(nil, {}, {})
			log("loadout of a new player:", table.concat(fresh, ","))
			assert(#fresh == Config.Loadout.Size, "a new player's loadout has " .. #fresh .. " defenders")
			assert(fresh[1] == "Ranger" and table.find(fresh, "ManaWell"), "a new player's loadout misses the Ranger or the Mana Well")
			local cleaned = Config.LoadoutFor({ "Ranger", "Nope", "Ranger", "Ballista", 7 }, {}, {})
			assert(#cleaned == 1 and cleaned[1] == "Ranger", "a saved loadout keeps junk: " .. table.concat(cleaned, ","))
			p.Loadout = nil
			DataService.Publish(player)
			local mine = Config.LoadoutOf(player)
			assert(#mine == Config.Loadout.Size and player:GetAttribute("LoadoutPicked") == false, "the default loadout isn't published")
			local out = mine[#mine]
			local spare
			for _, towerType in Config.TowerOrder do
				if not table.find(mine, towerType) and Config.TowerUnlocked(towerType, p.Cleared, p.Owned.Towers) then
					spare = towerType
					break
				end
			end
			assert(spare, "no sixth defender unlocked for this check")
			local okFull, whyFull = UnitService.SetLoadout(player, spare, true)
			assert(okFull == false and tostring(whyFull):find("Loadout full"), "a sixth defender went into the loadout: " .. tostring(whyFull))
			assert(UnitService.SetLoadout(player, out, false), "couldn't take a defender out")
			assert(not Config.InLoadout(player, out) and #Config.LoadoutOf(player) == Config.Loadout.Size - 1, "the defender is still in")
			assert(UnitService.SetLoadout(player, spare, true), "couldn't put a defender in")
			assert(Config.InLoadout(player, spare) and player:GetAttribute("LoadoutPicked") == true, "the pick isn't published")
			assert(type(p.Loadout) == "table" and #p.Loadout == Config.Loadout.Size, "the pick isn't saved on the profile")
			-- a locked defender
			local cleared, owned = p.Cleared, p.Owned.Towers
			p.Cleared, p.Owned.Towers = {}, {}
			p.Loadout = { "Ranger" }
			local okLocked, whyLocked = UnitService.SetLoadout(player, "Ballista", true)
			p.Cleared, p.Owned.Towers = cleared, owned
			assert(okLocked == false and tostring(whyLocked):find("Win Cursed Forest"), "a locked defender went in: " .. tostring(whyLocked))
			-- never empty
			local okEmpty, whyEmpty = UnitService.SetLoadout(player, "Ranger", false)
			assert(okEmpty == false and tostring(whyEmpty):find("at least one"), "the loadout can be emptied")
			-- in a run: only the loadout's defenders from the build bar; no swap while one stands or after wave 1 began
			p.Loadout = { "Ranger", "ManaWell" }
			DataService.Publish(player)
			bossRun("CursedForest")
			inRun = true
			State.Set("Gold", 100000)
			local middle = straight()
			local okOut, whyOut = TowerService.PlaceFromBar(player, "FlameCannon", EnemyService.PathPoint(middle) + Vector3.new(0, 0, 12))
			assert(okOut == false and tostring(whyOut):find("not in your loadout"), "the bar built a defender from outside the loadout: " .. tostring(whyOut))
			build("Ranger", middle, nil, nil, TowerService.PlaceFromBar) -- (errors when the bar refuses a loadout defender)
			assert(UnitService.SetLoadout(player, "FlameCannon", true), "no swap in the first break")
			local okStand, whyStand = UnitService.SetLoadout(player, "Ranger", false)
			assert(okStand == false and tostring(whyStand):find("Sell your"), "a defender left the loadout while it stands: " .. tostring(whyStand))
			State.Set("Wave", 1)
			local okLate, whyLate = UnitService.SetLoadout(player, "FrostCrystal", true)
			State.Set("Wave", 0)
			assert(okLate == false and tostring(whyLate):find("run has started"), "the loadout changed after wave 1 began: " .. tostring(whyLate))
			log("loadout: full, locked, empty, standing and late changes refused; the bar builds only the loadout")
		end)
		if inRun then
			endBossRun()
		end
		p.Loadout = saved
		DataService.Publish(player)
		assert(ok, err)
	end)

	step("mana well, war drum and seeing veiled monsters", function()
		bossRun("CursedForest")
		local ok, err = withEveryDefender(function()
			sellAll()
			State.Set("Gold", 100000)
			local middle = straight()
			-- the Mana Well
			local well = build("ManaWell", middle - 20)
			local before = State.Get("Gold")
			assert(TowerService.PayWells() == 25 and State.Get("Gold") == before + 25, "a Mana Well doesn't pay 25")
			local second = build("ManaWell", middle - 44)
			local okThird, whyThird = pcall(build, "ManaWell", middle + 20)
			assert(okThird == false and tostring(whyThird):find("Only 2"), "a third Mana Well: " .. tostring(whyThird))
			toLevel3(well, "DeepWell")
			assert(TowerService.PayWells() == 90 + 25, "a Deep Well and a new well don't pay 115")
			toLevel3(second, "LuckyWell")
			assert(TowerService.PayWells() == 90 + 55, "a Deep Well and a Lucky Well don't pay 145")
			local luckyAt = second:GetPivot().Position
			assert(TowerService.KillMana(luckyAt + Vector3.new(10, 0, 0)) == 1, "a kill near a Lucky Well pays nothing more")
			assert(TowerService.KillMana(luckyAt + Vector3.new(60, 0, 0)) == 0, "a far kill pays Lucky Well mana")
			sellAll()
			assert(TowerService.PayWells() == 0, "sold wells still pay")
			-- the War Drum: the Ranger beside it shoots faster; drums don't boost themselves
			local ranger, road, at = build("Ranger", middle)
			assert(ranger:GetAttribute("AuraSpeed") == nil and ranger:GetAttribute("SeesVeil") == nil, "a lone Ranger has a drum")
			local drum = build("WarDrum", at, ranger:GetPivot().Position, 13)
			assert(ranger:GetAttribute("AuraSpeed") == 0.15, "the War Drum doesn't reach the Ranger: " .. tostring(ranger:GetAttribute("AuraSpeed")))
			assert(drum:GetAttribute("AuraSpeed") == nil, "the War Drum drums for itself")
			-- nobody sees a veiled monster yet
			Clock.scale = 3
			local veiled = still("VeiledSkeleton", at, 400)
			local full = veiled.health
			task.wait(2)
			assert(veiled.health == full and not table.find(EnemyService.TowerTargets(road, 6, "Ranger"), veiled), "a plain Ranger shot a veiled monster")
			-- the Scout Drum: the defenders in its reach see veiled monsters and reach further
			local range = ranger:GetAttribute("Range")
			toLevel3(drum, "ScoutDrum")
			assert(ranger:GetAttribute("AuraSpeed") == 0.25 and ranger:GetAttribute("SeesVeil") == true, "the Scout Drum doesn't reach the Ranger")
			assert(math.abs(ranger:GetAttribute("Range") - range * 1.15) < 0.01, "the Scout Drum adds no range")
			assert(table.find(EnemyService.TowerTargets(road, 6, "Ranger", true), veiled), "a seeing defender can't aim at a veiled monster")
			assert(waitFor(8, function()
				return veiled.health < full
			end), "a Ranger near a Scout Drum doesn't shoot a veiled monster")
			TowerService.Sell(player, drum)
			task.wait(0.2)
			assert(ranger:GetAttribute("AuraSpeed") == nil and ranger:GetAttribute("SeesVeil") == nil, "a sold drum still drums")
			task.wait(1.5) -- (arrows loosed before the sale still land)
			full = veiled.health
			task.wait(2)
			assert(veiled.health == full, "the Ranger still sees the veiled monster without the drum")
			-- the Hawkeye Ranger sees them by himself
			toLevel3(ranger, "Hawkeye")
			assert(ranger:GetAttribute("SeesVeil") == true, "a Hawkeye doesn't see veiled monsters")
			assert(waitFor(8, function()
				return veiled.health < full
			end), "a Hawkeye Ranger doesn't shoot a veiled monster")
			log("wells pay, the drum reaches, Scout Drum and Hawkeye see the veiled")
		end)
		endBossRun()
		assert(ok, err)
	end)

	step("branches: wildfire, shatter, thunderclap", function()
		bossRun("CursedForest")
		local ok, err = withEveryDefender(function()
			sellAll()
			local middle = straight()
			Clock.scale = 3
			-- Shatter: a hit monster takes 25% more from the defenders for a moment
			local brute = still("Brute", middle + 30, 100)
			local before = brute.health
			EnemyService.Damage(brute, 100, nil, false, false)
			local plain = before - brute.health
			EnemyService.Brittle(brute, 0.25, 2.5)
			before = brute.health
			EnemyService.Damage(brute, 100, nil, false, false)
			assert(math.abs((before - brute.health) - plain * 1.25) < 0.5, "a brittle monster doesn't take 25% more")
			brute.health = 0.01
			EnemyService.Damage(brute, 10, nil, false, false)
			-- Wildfire: the ground burns on after the shot; a monster that walks in later catches fire
			local cannon, _, at = build("FlameCannon", middle)
			toLevel3(cannon, "Wildfire")
			local first = still("Brute", at, 400)
			assert(waitFor(10, function()
				return first.burnUntil > 0
			end), "the Flame Cannon never hit")
			TowerService.Sell(player, cannon)
			local late = still("Brute", at, 400)
			assert(waitFor(3, function()
				return late.burnUntil > 0
			end), "the Wildfire's ground doesn't burn a monster that comes later")
			-- Thunderclap: every 4th strike stuns
			sellAll()
			local obelisk, _, stormAt = build("StormObelisk", middle)
			toLevel3(obelisk, "Thunderclap")
			local target = still("Brute", stormAt + 3, 2000)
			assert(waitFor(20, function()
				return target.frozenUntil > Clock.now
			end), "the Thunderclap never stunned")
			log("shatter +25%, wildfire burns on, thunderclap stuns")
		end)
		endBossRun()
		assert(ok, err)
	end)

	step("boulder catapult, venom bloom and thorn sower", function()
		local blindRing = Config.Towers.BoulderCatapult.Levels[1].MinRange
		bossRun("CursedForest")
		local ok, err = withEveryDefender(function()
			sellAll()
			State.Set("Gold", 100000)
			local middle = straight()
			Clock.scale = 3
			-- the Boulder Catapult: nothing close, nothing that flies, armor doesn't help, the boulder hits an area
			-- (its blind ring is 14 studs and the free ground beside this road can be 17 away: a wider ring for this check)
			Config.Towers.BoulderCatapult.Levels[1].MinRange = 20
			local catapult, _, roadAt = build("BoulderCatapult", middle - 20)
			local at = catapult:GetPivot().Position
			local close = still("Brute", roadAt, 400)
			local far = still("ObsidianKnight", roadAt + 32, 400)
			local beside = still("Brute", roadAt + 36, 400)
			local closeFull, farFull, besideFull = close.health, far.health, beside.health
			task.wait(0.3) -- (a spawned monster stands where it belongs after its first step)
			assert((Vector3.new(close.position.X - at.X, 0, close.position.Z - at.Z)).Magnitude < Config.Towers.BoulderCatapult.Levels[1].MinRange,
				"the close monster isn't inside the catapult's blind ring")
			assert(waitFor(12, function()
				return far.health < farFull
			end), "the Boulder Catapult never hit a monster in its reach")
			task.wait(0.3)
			local boulder = Config.Towers.BoulderCatapult.Levels[1]
			log("boulder: far lost", farFull - far.health, "beside lost", besideFull - beside.health, "close lost", closeFull - close.health)
			assert(farFull - far.health >= boulder.Damage, "armor took a bite out of a boulder: " .. (farFull - far.health))
			assert(beside.health < besideFull, "the boulder doesn't hit the monster 4 studs beside its target")
			assert(close.health == closeFull, "the catapult hit a monster inside its blind ring")
			local roc = EnemyService.Spawn("ThunderRoc", 50, roadAt + 32)
			task.wait(0.2)
			assert(not table.find(EnemyService.TowerTargets(roc.position, 4, "BoulderCatapult"), roc), "the catapult aims at a flyer")
			assert(table.find(EnemyService.TowerTargets(roc.position, 4, "Ranger"), roc), "a Ranger can't aim at the flyer")
			sellAll()
			-- poison: stacks up to the cap, eats health over time, rot takes the armor away, a Spore Cloud passes it on
			local knight = still("ObsidianKnight", middle + 40, 400)
			for _ = 1, 5 do
				EnemyService.Poison(knight, 6, 5, 3, nil)
			end
			assert(knight.poisonStacks == 3, "poison stacks past its cap: " .. tostring(knight.poisonStacks))
			local start, startedAt = knight.health, Clock.now
			task.wait(1)
			local eaten, seconds = start - knight.health, Clock.now - startedAt
			log(string.format("poison: %.1f health in %.1f s (18 a second expected)", eaten, seconds))
			assert(math.abs(eaten - 18 * seconds) < 18 * seconds * 0.35 + 3, "three stacks of 6 don't eat 18 a second")
			local armored = knight.health
			EnemyService.Damage(knight, 20, nil, false, false)
			local bitten = armored - knight.health
			EnemyService.Poison(knight, 6, 5, 3, nil, true)
			armored = knight.health
			EnemyService.Damage(knight, 20, nil, false, false)
			assert(bitten < 19 and armored - knight.health >= 19.5, "rot doesn't take the armor away: " .. bitten .. " then " .. (armored - knight.health))
			local carrier = still("Goblin", middle + 60, 1)
			local neighbour = still("Brute", middle + 63, 400)
			EnemyService.Poison(carrier, 6, 5, 3, nil, false, { Radius = 9, Stacks = 2 })
			EnemyService.Damage(carrier, 100000, nil, false, false)
			task.wait(0.2)
			assert(carrier.dead and (neighbour.poisonStacks or 0) >= 1, "a Spore Cloud death doesn't poison the neighbour")
			-- the Venom Bloom itself
			local bloom, _, bloomAt = build("VenomBloom", middle - 20)
			local victim = still("Brute", bloomAt, 400)
			assert(waitFor(10, function()
				return (victim.poisonStacks or 0) >= 2
			end), "the Venom Bloom doesn't stack poison")
			assert(victim.poisonStacks <= Config.Towers.VenomBloom.Levels[1].MaxStacks, "the Venom Bloom stacks past its cap")
			toLevel3(bloom, "Rot")
			sellAll()
			-- the Thorn Sower: needs road in reach, lays piles up to its cap, a monster that walks over one is hurt
			local seen = false
			local roadPoint, ahead = EnemyService.PathPoint(middle), EnemyService.PathPoint(middle + 2)
			local side = Vector3.new(-(ahead.Z - roadPoint.Z), 0, ahead.X - roadPoint.X).Unit
			for _, k in { 24, -24, 30, -30, 36, -36, 44, -44 } do
				local spot = roadPoint + side * k
				if #TowerService.RoadSpots(spot, Config.Towers.ThornSower.Levels[1].Range) == 0 then
					local placed, why = TowerService.Place(player, "ThornSower", spot)
					assert(not placed, "a Thorn Sower was built with no road in reach")
					seen = seen or why == "Too far from the road"
				end
			end
			log("thorn sower far from the road refused with its own reason:", seen)
			local sower, _, sowerAt = build("ThornSower", middle)
			local effects = workspace:FindFirstChild("Effects") or workspace
			local function piles()
				local n = 0
				for _, d in effects:GetChildren() do
					if d.Name == "ThornPile" then
						n += 1
					end
				end
				return n
			end
			local cap = Config.Towers.ThornSower.Levels[1].MaxPiles
			assert(waitFor(40, function()
				return piles() >= cap
			end), "the Thorn Sower laid only " .. piles() .. " piles")
			task.wait(3)
			assert(piles() == cap, "the Thorn Sower laid " .. piles() .. " piles, its cap is " .. cap)
			local walker = EnemyService.Spawn("Brute", 400, sowerAt - 26)
			local walkerFull = walker.health
			assert(waitFor(30, function()
				return walker.health < walkerFull
			end), "a monster walked over the thorn piles unhurt")
			TowerService.Sell(player, sower)
			task.wait(0.3)
			assert(piles() == 0, "a sold Thorn Sower leaves its piles")
			log("catapult, poison and thorn piles work; walker lost", walkerFull - walker.health)
		end)
		Config.Towers.BoulderCatapult.Levels[1].MinRange = blindRing
		endBossRun()
		assert(ok, err)
	end)

	-- The second batch: the Sun Prism's ramp, the Gale Totem's gust, the Hornet Hive's flyers-first swarm and the
	-- Guard Post's guards on the road
	step("sun prism, gale totem, hornet hive and guard post", function()
		-- (no wave during this check: its monsters are the ones it spawns, a passing goblin would take a beam or a guard)
		local firstBreak = Config.FirstBreakTime
		Config.FirstBreakTime = 100000
		bossRun("CursedForest")
		local ok, err = withEveryDefender(function()
			sellAll()
			State.Set("Gold", 100000)
			local middle = straight()
			Clock.scale = 3
			local effects = workspace:FindFirstChild("Effects") or workspace
			local function kill(e)
				EnemyService.Damage(e, 10000000, nil, false, false)
			end
			-- (each of the four is its own part: one that fails says so, the others still run; after each part every
			-- defender is sold and every monster removed)
			local problems = {}
			local damageFn = EnemyService.Damage -- (the prism part listens in on it; a part that breaks puts it back here)
			local function part(name, fn)
				local fine, why = pcall(fn)
				EnemyService.Damage = damageFn
				if not fine then
					table.insert(problems, name .. ": " .. tostring(why))
					log("second batch,", name, "FAILED here:", tostring(why))
				end
				sellAll()
				EnemyService.Clear()
				task.wait(0.3)
			end
			-- the Sun Prism: the ramp grows on one monster up to its top, the damage follows it, a new monster starts at 1
			part("sun prism", function()
				local prism, _, prismAt = build("SunPrism", middle - 20)
				local sun = Config.Towers.SunPrism.Levels[1]
				-- (the prism's own hits on its monster, as it asks for them: the owner's hero and the week's event raise
				-- every defender's damage, so the check is the ramp itself: the hit at the top against the first hit.
				-- The first run of this check read the monster's health and saw 116 a second where 36 were expected.)
				local realDamage, amounts, byOthers = EnemyService.Damage, {}, {}
				local tank
				EnemyService.Damage = function(enemy, amount, who, show, crit, from, tower)
					if tank and enemy == tank then
						if tower and tower.type == "SunPrism" then
							table.insert(amounts, amount)
						else
							local source = tower and tower.type or (who and "hero") or "other"
							byOthers[source] = (byOthers[source] or 0) + amount
						end
					end
					return realDamage(enemy, amount, who, show, crit, from, tower)
				end
				tank = still("Brute", prismAt, 4000)
				local reached = waitFor(12, function()
					return (prism:GetAttribute("Ramp") or 0) >= sun.RampMax
				end)
				local beam = prism:FindFirstChild("SunBeam", true)
				local beamOn = beam and beam.Enabled and beam.Attachment1 and beam.Attachment1:IsDescendantOf(tank.model)
				local hitsBefore, startedAt = #amounts, Clock.now
				task.wait(1)
				EnemyService.Damage = realDamage
				local span, hits = Clock.now - startedAt, #amounts - hitsBefore
				local others = {}
				for source, amount in byOthers do
					table.insert(others, source .. " " .. math.floor(amount))
				end
				local first, last = amounts[1] or 0, amounts[#amounts] or 0
				log(string.format("sun prism: first hit %.1f, hit at the top %.1f (x%.2f, RampMax %.1f), %d hits in %.2f s (%.1f a second, %.1f expected), owner's Command +%d%%; others: %s",
					first, last, first > 0 and last / first or 0, sun.RampMax, hits, span, hits / span, 1 / sun.Cooldown,
					player:GetAttribute("BonusCommand") or 0, #others > 0 and table.concat(others, ", ") or "none"))
				assert(reached, "the Sun Prism's ramp stopped at " .. tostring(prism:GetAttribute("Ramp")) .. " of " .. sun.RampMax)
				assert(beamOn, "no beam from the prism to its monster")
				assert(first > 0 and math.abs(last / first - sun.RampMax) <= sun.RampMax * 0.1,
					"the hit at the top of the ramp is x" .. (first > 0 and last / first or 0) .. " of the first, not x" .. sun.RampMax)
				-- (the owner's Engineering and a pet's Spark shorten the cooldown: 6.7 a second was seen for 4)
				assert(hits / span >= 0.7 / sun.Cooldown and hits / span <= 3 / sun.Cooldown,
					"the beam hits " .. hits / span .. " times a second, not about " .. 1 / sun.Cooldown)
				local second = still("Brute", prismAt + 3, 4000)
				kill(tank)
				assert(waitFor(3, function()
					local ramp = prism:GetAttribute("Ramp")
					return ramp ~= nil and ramp <= sun.RampMax - 0.6 and second.health < second.maxHealth
				end), "the beam kept its ramp on a new monster: " .. tostring(prism:GetAttribute("Ramp")))
				kill(second)
				assert(waitFor(3, function()
					return not beam.Enabled and prism:GetAttribute("Ramp") == nil
				end), "the beam stays on with no monster in reach")
				toLevel3(prism, "SplitPrism")
				local three = { still("Brute", prismAt - 3, 4000), still("Brute", prismAt, 4000), still("Brute", prismAt + 3, 4000) }
				assert(waitFor(6, function()
					return three[1].health < three[1].maxHealth and three[2].health < three[2].maxHealth and three[3].health < three[3].maxHealth
				end), "a Split Prism doesn't burn three monsters at once")
				for _, e in three do
					kill(e)
				end
				sellAll()
			end)
			-- the Gale Totem: a gust pushes a monster back along the road and pulls a flyer down, where a ground-only
			-- defender can aim at it; when the hold ends it flies again
			part("gale totem", function()
				-- (the flyer is looked at before the totem stands: a totem blows the moment something is in reach, and the
				-- first run of this check found the Roc already pulled down 0.3 s after it appeared)
				local roc = still("ThunderRoc", middle - 16, 50)
				task.wait(0.3)
				assert(roc.lift > 5 and EnemyService.Flies(roc), "the Thunder Roc doesn't fly: lift " .. roc.lift)
				local totem, _, totemAt = build("GaleTotem", middle - 20)
				local gale = Config.Towers.GaleTotem.Levels[1]
				roc.distance = totemAt + 4
				local pushed = still("Brute", totemAt, 400)
				local startedFrom = pushed.distance
				assert(waitFor(10, function()
					return pushed.distance <= startedFrom - gale.Push * 0.7 and not EnemyService.Flies(roc)
				end), string.format("no gust: the monster moved %.1f studs back (%d expected), the flyer flies %s", startedFrom - pushed.distance,
					gale.Push, tostring(EnemyService.Flies(roc))))
				assert(pushed.health == pushed.maxHealth, "a plain gust hurts")
				assert(table.find(EnemyService.TowerTargets(roc.position, 6, "BoulderCatapult"), roc), "a grounded flyer is still out of a ground defender's reach")
				assert(waitFor(4, function()
					return roc.lift < 2
				end), "the grounded flyer still hangs " .. roc.lift .. " studs up")
				toLevel3(totem, "Downdraft")
				local slammed = still("ThunderRoc", totemAt - 4, 50)
				local slammedFull = slammed.health
				assert(waitFor(12, function()
					return slammed.health <= slammedFull - Config.TowerStats("GaleTotem", 3, "Downdraft").FlyerDamage * 0.9
				end), "a Downdraft doesn't hurt the flyer it slams down: " .. (slammedFull - slammed.health))
				TowerService.Sell(player, totem)
				roc.groundedUntil, slammed.groundedUntil = Clock.now + 1, Clock.now + 1
				assert(waitFor(6, function()
					return EnemyService.Flies(roc) and roc.lift > 5
				end), "the flyer never rose again: lift " .. roc.lift)
				log("gale totem: pushed back", startedFrom - pushed.distance, "flyer down and up again, downdraft took", slammedFull - slammed.health)
				kill(pushed)
				kill(slammed)
				kill(roc)
			end)
			-- the Hornet Hive: one hornet each on the flyer and the walker, and the flyer is stung harder
			part("hornet hive", function()
				local _, _, hiveAt = build("HornetHive", middle - 20)
				local roc = still("ThunderRoc", hiveAt + 3, 50)
				local walker = still("Brute", hiveAt, 400)
				task.wait(0.3)
				local rocFull, walkerFull = roc.health, walker.health
				assert(waitFor(8, function()
					return rocFull - roc.health >= 20 and walker.health < walkerFull
				end), "the hornets don't sting the flyer and the walker: " .. (rocFull - roc.health) .. " and " .. (walkerFull - walker.health))
				log("hornet hive: flyer lost", rocFull - roc.health, "walker lost", walkerFull - walker.health)
				assert(rocFull - roc.health >= (walkerFull - walker.health) * 1.5, "flyers aren't stung harder than walkers")
				kill(roc)
				kill(walker)
				sellAll()
			end)
			-- the Guard Post: its guards stand on the road; a walking monster is held once and hurt, then walks on; a
			-- flyer is never held; a sold post frees its monster and takes its guards along
			part("guard post", function()
				local post, _, postAt = build("GuardPost", middle)
				local guard = Config.Towers.GuardPost.Levels[1]
				local function guards()
					local n = 0
					for _, d in effects:GetChildren() do
						if d.Name == "Guard" then
							n += 1
						end
					end
					return n
				end
				assert(waitFor(3, function()
					return guards() == guard.Guards
				end), "a Guard Post has " .. guards() .. " guards on the road, not " .. guard.Guards)
				local function held(e)
					return e.heldUntil ~= nil and Clock.now < e.heldUntil
				end
				local marcher = EnemyService.Spawn("Brute", 400, postAt - 14)
				local flyer = EnemyService.Spawn("ThunderRoc", 50, postAt - 14)
				local marcherFull = marcher.health
				assert(waitFor(20, function()
					return held(marcher)
				end), "no guard held the monster that walked up (" .. math.floor(marcher.distance - postAt) .. " studs past the post)")
				local heldAt = marcher.distance
				assert(math.abs(heldAt - postAt) <= Config.Guard.Spacing * guard.Guards + Config.Guard.Reach, "held " .. (heldAt - postAt) .. " studs from the post")
				task.wait(0.5)
				assert(math.abs(marcher.distance - heldAt) < 0.3, "a held monster still walks")
				assert(marcher.health < marcherFull, "the guard doesn't hurt the monster he holds")
				assert(waitFor(10, function()
					return not held(marcher)
				end), "the guard never lets go")
				assert(waitFor(20, function()
					return marcher.distance > heldAt + Config.Guard.Spacing * guard.Guards + 4
				end), "the freed monster was held again by the same post")
				assert(flyer.heldUntil == nil, "a guard held a flyer")
				local second = EnemyService.Spawn("Brute", 400, postAt - 14)
				assert(waitFor(25, function()
					return held(second)
				end), "no guard held the second monster")
				TowerService.Sell(player, post)
				task.wait(0.3)
				assert(not held(second) and guards() == 0, "a sold Guard Post leaves a held monster or its guards behind")
				log("guard post: held at", heldAt - postAt, "studs from the post, monster lost", marcherFull - marcher.health)
			end)
			assert(#problems == 0, table.concat(problems, " | "))
		end)
		Config.FirstBreakTime = firstBreak
		endBossRun()
		assert(ok, err)
	end)
end

-- harder difficulties play differently (2026-12-18 blind check, shared/Twists): an Elite is tougher with its gold bar
-- showing, Mythic Regrowth heals a monster nobody hits, and a leak costs what Config.LeakDamage says (Insane goblin 2)
step("elites, regrowth and fair leaks", function()
	local EnemyService = bossRun("CursedForest")
	local ok, err = pcall(function()
		local regrowth = Config.FindById(Config.MythicAffixes, "Regrowth")
		local elite = EnemyService.Spawn("Goblin", 1, 20, { Elite = true, Affixes = { regrowth } })
		elite.stats.Speed = 0 -- (its own copy: the goblin table stays as it is)
		task.wait(0.3)
		local bar = elite.model:FindFirstChild("HealthBar")
		log("elite: health", elite.maxHealth, "armor", elite.stats.Armor, "bar shown", bar and bar.Enabled, "goblin speed",
			Config.Enemies.Goblin.Speed)
		assert(elite.stats.Elite and elite.maxHealth == math.floor(Config.Enemies.Goblin.Health * Config.Elite.Health),
			"the elite isn't tougher")
		assert(bar and bar.Enabled, "an elite's gold bar is hidden")
		assert(Config.Enemies.Goblin.Speed > 0 and not Config.Enemies.Goblin.Elite, "the elite changed every goblin")
		EnemyService.Damage(elite, 40, player, false, false)
		local hurt = elite.health
		Clock.scale = 3
		assert(waitFor(6, function()
			return elite.health > hurt + 1
		end), "Regrowth didn't heal a monster nobody hits")
		Clock.scale = 1
		log("regrowth:", string.format("%.0f -> %.0f", hurt, elite.health))
		State.Set("Difficulty", "Insane")
		local before = State.Get("PortalHealth")
		EnemyService.Spawn("Goblin", 1, EnemyService.PathLength() - 0.5)
		assert(waitFor(4, function()
			return State.Get("PortalHealth") < before
		end), "the leaking goblin never reached the portal")
		log("insane goblin leak:", before - State.Get("PortalHealth"))
		assert(before - State.Get("PortalHealth") == Config.LeakDamage(Config.Enemies.Goblin, 1, "Insane"), "leak damage is off")
	end)
	State.Set("Difficulty", "Normal")
	endBossRun()
	assert(ok, err)
end)

for _, run in RUNS do
	local mapId, mode, seconds = run[1], run[2], run[3]
	step("run " .. mapId .. " " .. mode, function()
		-- the game only starts a run from the lobby (it may still be setting up the Outpost)
		for _ = 1, 60 do
			if State.Get("State") == "Lobby" then
				break
			end
			task.wait(0.5)
		end
		State.Set("Map", mapId)
		State.Set("Mode", mode)
		State.Set("Difficulty", "Easy")
		GameService.StartRun()
		task.wait(1)
		step("map layout " .. mapId, function()
			-- the designed layout is on the ground (its first raised floor stands at its height) and nothing in it
			-- stands alone (this used to look for a "trail marker" of plain blocks, which is gone)
			local MapLayouts = require(Server.MapLayouts)
			local Ground = require(game:GetService("ReplicatedStorage").Shared.Ground)
			local layout = MapLayouts.For(Config.Maps[mapId].Theme)
			local floor = layout.Plateaus[1]
			local y = (Ground.At((floor.X0 + floor.X1) / 2, (floor.Z0 + floor.Z1) / 2))
			assert(math.abs(y - floor.H) < 0.5, "missing " .. floor.Name)
			assert(#MapLayouts.Loose(layout) == 0, "a map piece stands alone")
		end)
		State.Set("Gold", 100000)
		placeTowers()
		if not targetsChecked then
			step("defender targets", checkTargets)
		end
		if not barricadeTested then
			barricadeTested = true
			step("oak barricade " .. mapId, testBarricade)
		end
		if not fetchTested then
			fetchTested = true
			-- pets fetch loot (PetMoves): gems and a gear drop 14 studs from the hero, out of the hero's own reach
			local LootService = require(Server.LootService)
			local ItemService = require(Server.ItemService)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local Ground = require(game:GetService("ReplicatedStorage").Shared.Ground)
			local function onGround(v)
				return Vector3.new(v.X, (Ground.At(v.X, v.Z)), v.Z)
			end
			local spot = onGround(root.Position + Vector3.new(14, 0, 0))
			-- (the place's owner has the Auto Collect pass in Studio: off for this check, or the pass takes the loot first)
			local hadAuto = player:GetAttribute("PassAutoCollect")
			player:SetAttribute("PassAutoCollect", false)
			local before = #DataService.Get(player).Items
			local gemsBefore = DataService.Get(player).Gems
			LootService.DropGems(spot, 3)
			ItemService.OnEnemyKilled({ name = "Test", stats = { DropChance = 50 }, position = spot + Vector3.new(0, 0, 3) },
				State.Get("Difficulty"), 1)
			local pet = require(Server.PetService).FollowerOf(player)
			-- trips of the whole team (any of the three pets may be the one that goes)
			local function teamTrips()
				local trips = 0
				for _, f in require(Server.PetService).FollowersOf(player) do
					trips += f.model:GetAttribute("PetFetched") or 0
				end
				return trips
			end
			local waited = 0
			while waited < 12 and (#DataService.Get(player).Items == before or DataService.Get(player).Gems == gemsBefore) do
				task.wait(0.25)
				waited += 0.25
			end
			task.wait(0.3)
			player:SetAttribute("PassAutoCollect", hadAuto)
			log("pet fetch: items", #DataService.Get(player).Items - before, "gems", DataService.Get(player).Gems - gemsBefore,
				"after", waited, "s, trips", teamTrips(), "lead's phase", pet and pet:GetAttribute("FetchPhase"))
			assert(#DataService.Get(player).Items > before, "the pet did not fetch the gear drop")
			assert(DataService.Get(player).Gems > gemsBefore, "the pet did not fetch the gems")
			assert(teamTrips() > 0, "the loot came in, but not by a pet")
			-- with the Auto Collect pass the pets still do the fetching: twice as fast, from the whole map
			player:SetAttribute("PassAutoCollect", true)
			local far = onGround(root.Position + Vector3.new(60, 0, 0))
			local itemsBefore = #DataService.Get(player).Items
			ItemService.OnEnemyKilled({ name = "Test", stats = { DropChance = 50 }, position = far }, State.Get("Difficulty"), 1)
			task.wait(0.3)
			assert(#DataService.Get(player).Items == itemsBefore, "with a pet, the pass must not put loot in the backpack at once")
			local waitedPass = 0.3
			while waitedPass < 12 and #DataService.Get(player).Items == itemsBefore do
				task.wait(0.25)
				waitedPass += 0.25
			end
			log("pet fetch with the pass, 60 studs away: items", #DataService.Get(player).Items - itemsBefore, "after", waitedPass, "s")
			assert(#DataService.Get(player).Items > itemsBefore, "the pet did not fetch the far drop with the pass")
			player:SetAttribute("PassAutoCollect", hadAuto)
		end
		Clock.scale = 8
		local started = os.clock()
		local lastWave = 0
		while os.clock() - started < seconds do
			local s = State.Get("State")
			if s == "Won" or s == "Lost" then
				break
			end
			-- keep the hero next to the fight, so the pet has enemies to pounce on and loot to fetch
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local target = require(Server.EnemyService).GetActive()[1]
			if root and target and not target.dead then
				root.CFrame = CFrame.new(target.position + Vector3.new(6, 4, 6))
			end
			if State.Get("Wave") ~= lastWave then
				lastWave = State.Get("Wave")
				log(mapId, "wave", lastWave, "portal", State.Get("PortalHealth"), "kills", State.Get("Kills"))
			end
			task.wait(0.5)
		end
		log(mapId, "result", State.Get("State"), "wave", State.Get("Wave"), "kills", State.Get("Kills"),
			"portal", State.Get("PortalHealth"), "gold", player:GetAttribute("Gold"), "items", #DataService.Get(player).Items)
		-- pets do something in a fight (PetMoves): the equipped Baby Dragon should have pounced during the waves
		local pet = require(Server.PetService).FollowerOf(player)
		log(mapId, "pet moves", pet and pet:GetAttribute("PetAct") or "no pet", pet and pet:GetAttribute("PetActMove") or "",
			"fetch trips", pet and pet:GetAttribute("PetFetched") or 0)
		Clock.scale = 1
		if State.Get("State") == "Won" or State.Get("State") == "Lost" then
			GameService.ToOutpost()
		else
			GameService.EndGame(false)
			GameService.ToOutpost()
		end
		task.wait(2)
	end)
end

-- tower mastery (Config.TowerMastery): the runs above counted the kills the test player's towers landed, per type
step("tower mastery kills", function()
	local Mastery = require(game:GetService("ReplicatedStorage").Shared.Mastery)
	local kills = DataService.Get(player).TowerKills
	local total, line = 0, {}
	for _, towerType in Config.TowerOrder do
		local n = kills[towerType] or 0
		total += n
		assert(player:GetAttribute("TowerKills" .. towerType) == n, "the screen's count is off for " .. towerType)
		local tier, nextTier = Mastery.Tier(towerType, n)
		table.insert(line, towerType .. " " .. n .. " (tier " .. tier .. ", next " .. tostring(nextTier) .. ")")
	end
	log("tower mastery:", table.concat(line, ", "))
	assert(total > 0, "no tower kill was counted in five runs")
	assert(kills.FlameCannon and kills.FlameCannon > 0, "the Flame Cannon (and its burn) counted no kill")
end)

step("mythic tiers and might", function()
	local t5 = Config.DifficultyFor("Mythic", 5)
	assert(t5.Health > Config.DifficultyFor("Insane").Health, "mythic 5 is not tougher than insane")
	log("mythic 5", t5.Name, "health x", string.format("%.2f", t5.Health), "gems x", t5.Gems)
	log("might", player:GetAttribute("Might"), "rank", player:GetAttribute("MightRank"))
	-- a Mythic-rank hero is really bigger (measured on its torso, then back to its own rank).
	-- (The whole-body height was flaky: the runs before leave the hero next to monsters, and a hero that is down or
	-- respawning in that second has another body. So: wait for a living hero, measure that same body's torso.)
	local character, torso = nil, nil
	for _ = 1, 40 do
		character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		torso = character and character:FindFirstChild("UpperTorso")
		if humanoid and humanoid.Health > 0 and torso then
			break
		end
		task.wait(0.25)
	end
	assert(torso, "no living hero to measure")
	local rankBefore = player:GetAttribute("MightRank")
	player:SetAttribute("MightRank", 1)
	task.wait(1)
	local torsoBefore = torso.Size.Y
	player:SetAttribute("MightRank", 6)
	local torsoAfter = torsoBefore
	for _ = 1, 20 do
		task.wait(0.25)
		torsoAfter = torso.Size.Y
		if torsoAfter > torsoBefore * 1.08 then
			break
		end
	end
	log("hero torso", string.format("%.3f -> %.3f", torsoBefore, torsoAfter), "rank 1 -> 6, back to", rankBefore,
		"same body", torso.Parent == character and player.Character == character)
	player:SetAttribute("MightRank", rankBefore)
	task.wait(0.5)
	assert(torsoAfter > torsoBefore * 1.08, "the hero did not grow at Mythic rank")
end)

step("rebirth and ascension", function()
	local HeroService = require(Server.HeroService)
	local p = DataService.Get(player)
	local hero = p.Heroes[p.SelectedHero or "Swordmaster"]
	hero.Level = Config.HeroMaxLevel
	HeroService.AddXp(player, Config.AscensionXp * 2 + 5)
	log("ascension points", player:GetAttribute("AscensionPoints"), "rebirths", player:GetAttribute("Rebirths"))
end)

-- hero moves (src/shared/HeroMoves.luau), checked as numbers (6A: joints under 110 degrees, limbs turn the short way,
-- sword contact within 0.07 s of the press because the server hits at once). Shoulders may reach 180 (arm overhead).
step("hero moves: joint limits, short way, contact time", function()
	local HeroMoves = require(game:GetService("ReplicatedStorage").Shared.HeroMoves)
	local JOINTS = { "Root", "Waist", "Neck", "RShoulder", "RElbow", "RWrist", "LShoulder", "LElbow", "LWrist", "RHip", "RKnee",
		"LHip", "LKnee" }
	local problems = {}
	for name, clip in HeroMoves.Clips do
		local last = {}
		-- (a keyframed clip, Tracks: each joint's keys checked in their own order, in the same key format)
		local list = clip.Keys or {}
		if clip.Tracks then
			list = {}
			for j, keys in clip.Tracks do
				if table.find(JOINTS, j) then
					for _, k in keys do
						table.insert(list, { t = k[1], [j] = { k[2], k[3], k[4] } })
					end
				end
			end
			assert(type(clip.ContactAt) == "number", name .. ": a keyframed clip names its hit time (ContactAt)")
			-- a keyed step (LStep / RStep: forward, right, up studs): a short step that never goes under the ground and
			-- comes back home by the end of the move (the ready stance stands on the plant)
			for _, field in { "LStep", "RStep" } do
				local keys = clip.Tracks[field]
				if keys then
					for i, k in keys do
						if math.abs(k[2] or 0) > 1.5 or math.abs(k[3] or 0) > 0.8 or (k[4] or 0) < 0 or (k[4] or 0) > 0.5 then
							table.insert(problems, string.format("%s %s key %d steps too far (%s, %s, %s)", name, field, i,
								tostring(k[2]), tostring(k[3]), tostring(k[4])))
						end
					end
					local e = keys[#keys]
					if math.abs(e[2] or 0) + math.abs(e[3] or 0) + math.abs(e[4] or 0) > 1e-3 or e[1] > (clip.Length or 0) - 0.05 then
						table.insert(problems, string.format("%s %s does not come home before the move ends", name, field))
					end
				end
			end
		end
		for i, key in list do
			if not key.hold then
				for _, j in JOINTS do
					if clip.Tracks and not key[j] then
						continue -- (each track key holds one joint)
					end
					local v = key[j] or { 0, 0, 0 }
					local p = last[j] or { 0, 0, 0 }
					for axis = 1, 3 do
						local spin = j == "Root" and axis == 2 and name == "spin"
						if not spin then
							local limit = j:find("Shoulder") and 180 or 110
							if math.abs(v[axis] or 0) > limit then
								table.insert(problems, string.format("%s key %d %s axis %d is %d (over %d)", name, i, j, axis, v[axis], limit))
							end
							-- (a shoulder may swing forward from behind the back to overhead, -35 to 170 in the leap: the
							-- keys blend as numbers, so the arm passes in front, never flips over the back)
							local most = (j:find("Shoulder") and axis == 1) and 215 or 180
							if math.abs((v[axis] or 0) - (p[axis] or 0)) > most then
								table.insert(problems, string.format("%s key %d %s axis %d turns the long way", name, i, j, axis))
							end
						end
					end
					last[j] = v
				end
			end
		end
	end
	for hero, moves in HeroMoves.Moves do
		-- (melee only: a spell or an arrow leaves the hand later and flies)
		if (hero == "Swordmaster" or hero == "Engineer") and type(moves.AttackReadyAt) == "table" then
			for _, name in moves.AttackReadyAt do
				local keys = HeroMoves.Clips[name].Keys or {}
				local at = HeroMoves.Clips[name].ContactAt
				if at and at > (HeroMoves.Clips[name].ContactBy or 0.07) + 1e-6 then
					table.insert(problems, string.format("%s contact at %.2f s (over %.2f)", name, at,
						HeroMoves.Clips[name].ContactBy or 0.07))
				end
				-- (a clip may set ContactBy: the Swordmaster's finisher chop lands at 0.10 s so its overhead wind-up
				-- shows, Lemp 2026-12-13; every other hit stays within 0.07)
				local limit = HeroMoves.Clips[name].ContactBy or 0.07
				for i, key in keys do
					if key.hold and keys[i - 1] and keys[i - 1].t > limit + 1e-6 then
						table.insert(problems, string.format("%s contact at %.2f s (over %.2f)", name, keys[i - 1].t, limit))
					end
					if key.hold then
						break
					end
				end
			end
		end
	end
	assert(#problems == 0, table.concat(problems, "; "))
end)

-- Raid of the Week (shared/Raid, RaidService): every raid's boss is marked in its waves; the raid needs a Hard win;
-- picking it sets its map and difficulty; the boss stops at its 70% mark and raises a shield; Seals (2 for a solo
-- hero) only take hero hits; broken together the shield falls and the boss staggers; the win gives the week's
-- first-clear chest, the track's first reward and a line on the board.
step("raid of the week", function()
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Raid = require(ReplicatedStorage.Shared.Raid)
	local RaidService = require(Server.RaidService)
	local EnemyService = require(Server.EnemyService)
	for _, info in Raid.Rotation do
		local marked = 0
		for _, wave in Raid.Waves(Config.Maps[info.Map].Waves, info.Boss, info.RaidBoss) do
			for _, group in ipairs(wave) do
				if group.Raid then
					marked += 1
					assert(group.Enemy == info.RaidBoss and Config.Enemies[group.Enemy].RaidBoss, info.Id .. ": not its own raid boss")
				end
			end
		end
		assert(marked == 1, info.Id .. ": its boss is marked " .. marked .. " times")
	end
	local profile = DataService.Get(player)
	local oldCleared = profile.Cleared
	profile.Cleared = { CursedForest = { Normal = true } }
	assert(not RaidService.Unlocked(player), "the raid is open without a Hard win")
	profile.Cleared = { CursedForest = { Normal = true, Hard = true } }
	assert(RaidService.Unlocked(player), "a Hard win doesn't open the raid")
	for _ = 1, 60 do
		if State.Get("State") == "Lobby" then
			break
		end
		task.wait(0.5)
	end
	local info = Raid.ThisWeek()
	State.Set("Map", "CursedForest")
	State.Set("Mode", "Raid")
	GameService.StartRun()
	task.wait(2)
	local ok, err = pcall(function()
		assert(State.Get("Map") == info.Map and State.Get("Difficulty") == Raid.Difficulty,
			"the raid didn't set its map and difficulty: " .. tostring(State.Get("Map")) .. " " .. tostring(State.Get("Difficulty")))
		assert(State.Get("MaxWave") == #RaidService.Waves(), "MaxWave " .. tostring(State.Get("MaxWave")))
		assert(State.Get("Gold") == Raid.StartGold, "start gold " .. tostring(State.Get("Gold")))
		Clock.scale = 3
		local boss = EnemyService.Spawn(info.RaidBoss, 1, 0)
		local plain = boss.maxHealth
		RaidService.BossSpawned(boss)
		assert(boss.maxHealth == math.floor(plain * Raid.BossHealth), "the raid boss isn't tougher")
		for _ = 1, 40 do
			EnemyService.Damage(boss, boss.maxHealth * 0.05, player, false, false)
		end
		assert(math.abs(boss.health - boss.maxHealth * Raid.Seals.At[1]) < 1, "the boss went past its Seal mark: "
			.. boss.health / boss.maxHealth)
		assert(waitFor(5, function()
			return boss.raid.set ~= nil
		end), "no Seals came up")
		local set = boss.raid.set
		assert(boss.shielded and #set.seals == Raid.Seals.Min, "shielded " .. tostring(boss.shielded) .. ", seals " .. #set.seals)
		local before = boss.health
		EnemyService.Damage(boss, 5000, player, false, false)
		assert(boss.health == before, "the shield let a hit through")
		local seal = set.seals[1].ward
		assert(not table.find(EnemyService.TowerTargets(seal.position, 3), seal), "defenders can aim at a Seal")
		EnemyService.Damage(seal, 500, nil, false, false)
		assert(not seal.dead and seal.health == Raid.Seals.Hits, "a defender's hit hurt a Seal")
		for _, s in set.seals do
			for _ = 1, Raid.Seals.Hits do
				EnemyService.Damage(s.ward, 100, player, false, false)
			end
		end
		assert(waitFor(3, function()
			return boss.raid.set == nil
		end), "breaking every Seal didn't end the shield")
		log("raid seals: shield down", not boss.shielded, "weak", boss.weakUntil ~= nil and boss.weakUntil > Clock.now,
			"next mark", boss.shieldFloor and boss.shieldFloor / boss.maxHealth)
		assert(not boss.shielded and boss.weakUntil and boss.weakUntil > Clock.now, "the boss didn't stagger")
		assert(boss.shieldFloor and math.abs(boss.shieldFloor / boss.maxHealth - Raid.Seals.At[2]) < 0.01, "no second mark")
		-- the win
		local r = RaidService._raidOf(profile)
		r.Cleared, r.Best, r.Weeks = false, nil, 0
		local gemsBefore = profile.Gems
		RaidService.RunEnded(true)
		assert(r.Cleared and r.Weeks == 1 and r.Best, "the win wasn't counted")
		assert(profile.Owned.Titles.RaidRookie, "week 1 of the track gave no title")
		assert(profile.Gems == gemsBefore + Raid.Chest.First.Gems, "first-clear gems " .. (profile.Gems - gemsBefore))
		RaidService.RunEnded(true) -- (no run going: nothing happens)
		assert(r.Weeks == 1, "a second end counted again")
		local screen = RaidService.GetRaid(player)
		log("raid board:", #screen.Top, "lines, first", screen.Top[1] and Raid.Time(screen.Top[1].Time), "rank", screen.Rank)
		assert(#screen.Top >= 1 and screen.Cleared, "the board or the screen missed the win")
		local Remotes = require(ReplicatedStorage.Shared.Remotes)
		Remotes.OpenPanel:FireClient(player, "Raid")
		task.wait(1)
	end)
	Clock.scale = 1
	GameService.EndGame(false)
	State.Set("Mode", "Campaign")
	GameService.ToOutpost()
	profile.Cleared = oldCleared
	task.wait(2)
	assert(ok, err)
end)
step("quests", function()
	local q = DataService.Get(player).Quests
	for _, quest in q.List do
		log("quest", quest.Id, quest.Progress, quest.Claimed)
	end
end)
-- the pets screen (team, Pet Index) and the shop are built on the player's device: open them once, so an error
-- in them shows in the log; a Might style is put on and taken off
step("screens and a Might style", function()
	local Remotes = require(game:GetService("ReplicatedStorage").Shared.Remotes)
	Remotes.OpenPanel:FireClient(player, "Pets")
	task.wait(2)
	local profile = DataService.Get(player)
	assert(profile.Owned.Skins and profile.Owned.Skins.AuraForest, "the free Might style should be owned")
	player:SetAttribute("MightRank", 6)
	profile.Equipped.Skins.Aura = "AuraForest"
	player:SetAttribute("EquippedAura", "AuraForest")
	task.wait(1.5)
	player:SetAttribute("EquippedAura", "")
	profile.Equipped.Skins.Aura = nil
	require(Server.ItemService).ApplyBonuses(player)
	log("might style worn and taken off, rank back to", player:GetAttribute("MightRank"))
end)
-- guilds (GuildService, in memory in Studio): make one, earn points from play, open step 1 once, claim a guild
-- quest, open the Guild screen on the device, leave (the guild is gone with its last member)
step("guilds", function()
	local GuildService = require(Server.GuildService)
	local QuestService = require(Server.QuestService)
	local Remotes = require(game:GetService("ReplicatedStorage").Shared.Remotes)
	local A = GuildService.Actions
	assert(GuildService.UsesMemory, "Studio must keep guilds in memory")
	local profile = DataService.Get(player)
	if GuildService.GuildOf(player) then
		assert(A.Leave(player))
		task.wait(Config.Guild.ActionCooldown + 0.1)
	end
	profile.Wins = math.max(profile.Wins or 0, Config.Guild.CreateWins)
	profile.Gold += Config.Guild.CreateGold
	local goldBefore = profile.Gold
	local ok, code = A.Create(player, 1, 2, 3, 4, 5)
	assert(ok, "make: " .. tostring(code))
	assert(profile.Gold == goldBefore - Config.Guild.CreateGold, "making a guild costs its gold once")
	local ok2, why2 = A.Create(player, 1, 2, 3, 4, 5)
	assert(not ok2, "a second guild while in one must fail")
	log("guild made", code, why2)
	QuestService.Add(player, "Waves", 10)
	task.wait(0.2)
	local _, v = A.Get(player)
	assert(v.InGuild and v.Guild.Points == 10 * Config.Guild.Points.Waves, "10 waves = " .. tostring(v.Guild and v.Guild.Points))
	GuildService.Flush(code)
	assert(GuildService.Record(code).Points == 10 * Config.Guild.Points.Waves, "points written on flush")
	GuildService.AddPoints(player, Config.Guild.Steps[1].At)
	local gemsBefore = profile.Gems
	local okStep, stepOrWhy = A.ClaimStep(player, "Now", 1)
	assert(okStep, "step 1: " .. tostring(stepOrWhy))
	assert(profile.Gems == gemsBefore + Config.Guild.Steps[1].Gems, "step 1 gems once")
	assert(not A.ClaimStep(player, "Now", 1), "step 1 opens only once")
	assert(not A.ClaimStep(player, "Now", 2), "step 2 is locked")
	local q = profile.Guild.Quests.List[1]
	local info = Config.FindById(Config.Guild.Quests, q.Id)
	q.Progress = info.Goal
	local okQ, gold, pts = A.ClaimQuest(player, 1)
	assert(okQ and gold == info.Gold and pts == info.Points, "guild quest claim")
	Remotes.OpenPanel:FireClient(player, "Guild")
	task.wait(2)
	task.wait(Config.Guild.ActionCooldown + 0.1)
	assert(A.Leave(player), "leave")
	assert(GuildService.GuildOf(player) == nil and GuildService.Record(code) == nil, "the last member leaving ends the guild")
	local _, after = A.Get(player)
	assert(not after.InGuild, "out of the guild")
	log("guild flow ok: points, step 1, quest, leave")
end)
log("DONE")
pcall(function()
	game:GetService("StudioTestService"):EndTest("done")
end)
