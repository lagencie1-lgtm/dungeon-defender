-- Runs a game: breaks, waves, gold, the portal's health, winning and losing,
-- difficulty, game speed and the gems you earn.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Memes = require(ReplicatedStorage.Shared.Memes)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local State = require(script.Parent.State)
local Plaza = require(script.Parent.Plaza)
local Clock = require(script.Parent.Clock)
local EnemyService = require(script.Parent.EnemyService)
local TowerService = require(script.Parent.TowerService)
local HeroService = require(script.Parent.HeroService)
local DataService = require(script.Parent.DataService)
local LootService = require(script.Parent.LootService)
local ItemService = require(script.Parent.ItemService)
local Effects = require(script.Parent.Effects)
local MapBuilder = require(script.Parent.MapBuilder)
local ArtService = require(script.Parent.ArtService)
local QuestService = require(script.Parent.QuestService)
local PetService = require(script.Parent.PetService)
local SeasonService = require(script.Parent.SeasonService)
local AtlasService = require(script.Parent.AtlasService)
local RescueService = require(script.Parent.RescueService)
local BoonService = require(script.Parent.BoonService)
local Telemetry = require(script.Parent.Telemetry)
local BossService = require(script.Parent.BossService)
local RaidService = require(script.Parent.RaidService)
local Raid = require(ReplicatedStorage.Shared.Raid)
local Twists = require(ReplicatedStorage.Shared.Twists)
local Store = require(ReplicatedStorage.Shared.Store)
local Items = require(ReplicatedStorage.Shared.Items)
local Units = require(ReplicatedStorage.Shared.Units)
local UnitService = require(script.Parent.UnitService)
local HubLayout = require(ReplicatedStorage.Shared.HubLayout)
local Art = require(ReplicatedStorage.Shared.Art)
local Ground = require(ReplicatedStorage.Shared.Ground)
local DataStoreService = game:GetService("DataStoreService")

-- the global Endless leaderboard (only works in the real game or with API access on)
local endlessBoard = nil
pcall(function()
	endlessBoard = DataStoreService:GetOrderedDataStore("EndlessBestWave_v1")
end)
local globalTop = {} -- lines for the trophy wall
local Sound = require(script.Parent.Sound)

local GameService = {}

local runId = 0 -- goes up on every new game, so an old game's loop knows to stop
local runStartedAt, lastRunEndedAt = nil, nil -- (os.clock, for Telemetry)
local skipBreak = false
local callNow = false -- Start wave pressed while the last monsters of a wave are still out (Config.EarlyCall)

local function notify(text, color)
	Remotes.Notify:FireAllClients(text, color or Color3.new(1, 1, 1))
end

local function isOver()
	local s = State.Get("State")
	return s == "Won" or s == "Lost"
end

local function difficulty()
	return Config.DifficultyFor(State.Get("Difficulty"), State.Get("Tier"))
end

-- a Goblin Captain fell (Config.Captain): its mana, and a Boon pick for every hero who hit it
local function captainDown(enemy, player)
	State.AddGold(Config.Captain.Mana)
	local heroes = {}
	for p in enemy.captain do
		if p.Parent then
			table.insert(heroes, p)
			BoonService.Grant(p)
		end
	end
	if #heroes == 0 then
		notify("Your defenders beat the Captain. Hit it with your hero next time to earn a boon", Color3.fromRGB(225, 205, 175))
		return
	end
	-- (each hero hears it once, on their own screen; the pick card itself shows in the next break)
	for _, p in heroes do
		Remotes.Notify:FireClient(p, (player == p and "You beat the Captain!" or "The Captain is down!")
			.. " Pick a boon in the break", Config.Captain.Color)
	end
end

local function onKilled(enemy, player)
	RescueService.Killed(enemy, player)
	local stats = enemy.stats
	local event = Config.WeeklyEvent()
	-- (a Lucky Well in reach pays a little more: Config.Towers.ManaWell)
	State.AddGold(math.floor(stats.Gold * (event.Mana or 1) + 0.5) + ((stats.Gold or 0) > 0 and TowerService.KillMana(enemy.position) or 0))
	if enemy.captain then
		captainDown(enemy, player)
	end
	-- the Bounty boon: mana for every monster the hero finishes
	if player and not stats.Dummy then
		local bounty = (player:GetAttribute("Boon_Bounty") or 0) * Config.FindById(Config.Boons, "Bounty").Per
		if bounty > 0 then
			State.AddGold(bounty)
		end
	end
	State.Set("Kills", (State.Get("Kills") or 0) + 1)
	-- 6A: the payout shows once, in the mana counter; only big ones float up in the world
	if stats.Gold >= 10 then
		Effects.Text(enemy.position + Vector3.new(0, stats.Size + 2, 0), "+" .. stats.Gold, Color3.fromRGB(170, 150, 255))
	end
	if player then
		HeroService.AddXp(player, stats.Xp)
	else
		-- defenders' kills give every hero a little xp too
		for _, p in Players:GetPlayers() do
			HeroService.AddXp(p, math.max(1, math.floor(stats.Xp / 2)))
		end
	end
	if stats.Gems and math.random() < (stats.GemChance or 0) then
		LootService.DropGems(enemy.position, math.max(1, math.floor(stats.Gems * difficulty().Gems + 0.5)))
	end
	ItemService.OnEnemyKilled(enemy, State.Get("Difficulty"), State.Get("Wave") or 1)
	QuestService.AddAll("Kills", 1)
	PetService.AddXpAll(1)
	if stats.Boss then
		QuestService.AddAll("Boss", 1)
	elseif stats.Loot then
		QuestService.AddAll("LootGoblin", 1)
	end
	if stats.Boss then
		-- the run is only won when the whole last wave is gone: say so, or the boss chest reads as the win
		-- (the boss is often not the last one out: the Golem's knights come after him)
		local more = EnemyService.Count(true) > 0
		notify("The " .. stats.DisplayName .. " has been absolutely bonked!" .. (more and " Beat the rest of the wave to win" or ""),
			Color3.fromRGB(255, 220, 90))
		ItemService.VictoryChest(State.Get("Difficulty"))
		if Config.BossRewards[enemy.name] then
			for _, p in Players:GetPlayers() do
				ItemService.BossReward(p, enemy.name, State.Get("Difficulty"))
			end
		end
	elseif stats.Loot then
		notify("Loot Goblin caught! Grab the gems!", Color3.fromRGB(120, 230, 255))
	end
end

local function onLeaked(enemy)
	if isOver() then
		return
	end
	RescueService.Leaked(enemy)
	if enemy.stats.Loot then
		notify("The Loot Goblin escaped with the gems...", Color3.fromRGB(255, 200, 80))
		return
	end
	-- what it costs follows the difficulty and how much health it still has (Config.LeakDamage: Easy halves it,
	-- a nearly dead monster costs less, a boss costs its health share, at least Config.Leak.BossMin).
	-- A Captain that gets through hits harder (at least Config.Captain.Leak).
	local damage = Config.LeakDamage(enemy.stats, enemy.health / math.max(1, enemy.maxHealth), difficulty().Id)
	if enemy.captain then
		damage = math.max(damage, Config.Captain.Leak)
		notify("The Captain reached the portal", Color3.fromRGB(255, 150, 120))
	end
	local health = math.max(0, State.Get("PortalHealth") - math.ceil(damage))
	State.Set("PortalHealth", health)
	local portal = workspace.Map:FindFirstChild("Portal")
	if portal then
		Effects.Burst(portal.Position, 10, Color3.fromRGB(255, 60, 60), 0.4)
		Sound.Play("PortalHit", portal.Position)
		-- (a big leak says what it cost, small and over the portal: the bar alone hides a 30-point boss leak)
		if damage >= 5 then
			Effects.Text(portal.Position + Vector3.new(0, 6, 0), "-" .. damage, Color3.fromRGB(255, 110, 110), 1)
		end
	end
	if health <= 0 then
		GameService.EndGame(false)
	end
end

-- a won run on a map: opens the next difficulty there, raises the Mythic tier (Campaign only) and unlocks the
-- towers that wait for this map (Config.TowerUnlocked). Saved right away.
function GameService.RecordMapWin(player, mapId, diff, campaign)
	local profile = DataService.Get(player)
	if not profile then
		return
	end
	local mapInfo = Config.Maps[mapId] or Config.Maps.CursedForest
	if type(profile.Cleared) ~= "table" then
		profile.Cleared = {}
	end
	if type(profile.Cleared[mapId]) ~= "table" then
		profile.Cleared[mapId] = {}
	end
	local cleared = profile.Cleared[mapId]
	if campaign and diff.Tier and diff.Tier > (profile.MythicBest or 0) then
		profile.MythicBest = diff.Tier
		player:SetAttribute("MythicBest", profile.MythicBest)
		Remotes.Notify:FireClient(player, "Mythic " .. (diff.Tier + 1) .. " unlocked!", diff.Color)
	end
	-- a win unlocks the towers that wait for it: for this map on any difficulty, or on this difficulty or a harder
	-- one (UnlockDifficulty). Said once: only towers that were locked before this win.
	do
		local after = table.clone(profile.Cleared)
		after[mapId] = table.clone(cleared)
		after[mapId][diff.Id] = true
		for _, towerType in Config.TowerOrder do
			local tower = Config.Towers[towerType]
			if tower.UnlockMap == mapId and not Config.TowerUnlocked(towerType, profile.Cleared, profile.Owned.Towers)
				and Config.TowerUnlocked(towerType, after, profile.Owned.Towers) then
				-- (after the difficulty line has faded: a phone shows one message at a time)
				task.delay(3.6, function()
					if player.Parent then
						Remotes.Notify:FireClient(player, tower.DisplayName .. " unlocked! Put it in your loadout (Summon, My defenders)", Color3.fromRGB(255, 215, 120))
					end
				end)
			end
		end
	end
	if not cleared[diff.Id] then
		cleared[diff.Id] = true
		for _, d in Config.Difficulties do
			if d.Unlock == diff.Id then
				Remotes.Notify:FireClient(player, d.Name .. " unlocked on " .. mapInfo.Name .. "!", d.Color)
			end
		end
	end
	DataService.Publish(player)
	task.spawn(DataService.Save, player)
end

-- hand out gems for the game that just ended and save stats
function GameService.EndGame(won)
	if isOver() then
		return
	end
	State.Set("State", won and "Won" or "Lost")
	lastRunEndedAt = os.clock()
	State.Set("Speed", 1)
	Clock.scale = 1
	HeroService.ApplySpeed()
	EnemyService.Clear()
	RescueService.Clear()
	BossService.Clear()
	BoonService.ResetAll() -- (a run's boons end with it)
	-- the Raid of the Week: its chest, weekly track and board (RaidService); on its own, a fault never costs the rest
	if (State.Get("Mode") or "") == "Raid" then
		local okRaid, errRaid = pcall(RaidService.RunEnded, won)
		if not okRaid then
			warn("Raid end: " .. tostring(errRaid))
		end
	end
	local wave = State.Get("Wave") or 0
	local cleared = won and wave or math.max(0, wave - 1)
	local diff = difficulty()
	local mapInfo = Config.Maps[State.Get("Map") or ""] or Config.Maps.CursedForest
	local mode = State.Get("Mode") or "Campaign"
	local modeInfo = Config.FindById(Config.Modes, mode)
	-- the map win is counted first, on its own, before any reward: a fault further down (a chest, a quest, a
	-- leaderboard) must never cost a player their unlock (Lemp 2026-12-01: two Magma Fortress wins and the Storm
	-- Obelisk stayed locked). A challenge is the map's own waves too, so its win counts as a win of the map.
	if won and (mode == "Campaign" or (modeInfo and modeInfo.Challenge)) then
		local mapId = Config.Maps[State.Get("Map") or ""] and State.Get("Map") or "CursedForest"
		for _, player in Players:GetPlayers() do
			local ok, err = pcall(GameService.RecordMapWin, player, mapId, diff, mode == "Campaign")
			if not ok then
				warn("Map win not recorded for " .. player.Name .. ": " .. tostring(err))
			end
			-- theme tokens for the themed tower skins: map wins only, more on harder difficulties (Store.ThemeTokens)
			local tokens = Store.ThemeTokens.PerWin[diff.Id] or (diff.Tier and Store.ThemeTokens.PerWin.Mythic) or 1
			DataService.AddThemeTokens(player, tokens)
			player:SetAttribute("LastTokens", tokens)
			-- free summons for the Summon screen (shared/Units ScrollsPerWin; never sold)
			local scrolls = Units.ScrollsPerWin[diff.Id] or (diff.Tier and Units.ScrollsPerWin.Mythic) or 1
			UnitService.AddScrolls(player, scrolls)
			player:SetAttribute("LastScrolls", scrolls)
		end
	end
	local reward = math.floor((cleared * Config.GemsPerWave + (won and Config.GemsForWin or 0)) * diff.Gems * mapInfo.Gems
		* (Config.WeeklyEvent().Gems or 1) + 0.5)
	for _, player in Players:GetPlayers() do
		DataService.AddGems(player, reward)
		-- gold (kept between games) for the upgrades at the blacksmith
		local goldFind = (player:GetAttribute("BonusGoldFind") or 0) / 100
		local gold = math.floor((cleared * Config.GoldPerWave + (State.Get("Kills") or 0) * Config.GoldPerKill)
			* (diff.Gold or 1) * mapInfo.Gems * (1 + goldFind) * (1 + (player:GetAttribute("Rebirths") or 0) * Config.RebirthBonus / 100)
			* (((player:GetAttribute("BoostGoldUntil") or 0) > os.time()) and 2 or 1))
		-- the first win of the day: more gold and a bonus chest (Config.ComeBack)
		local profile = DataService.Get(player)
		if won and profile and profile.FirstWinDay ~= Config.Today() then
			profile.FirstWinDay = Config.Today()
			gold = math.floor(gold * Config.ComeBack.FirstWinGold)
			player:SetAttribute("FirstWinReady", false)
			Remotes.Notify:FireClient(player, "First win of the day: double gold and a bonus chest!", Color3.fromRGB(255, 220, 90))
			task.delay(2.5, ItemService.BonusChest, player, State.Get("Difficulty"))
		end
		DataService.AddGold(player, gold)
		player:SetAttribute("LastGold", gold)
		DataService.RecordGame(player, cleared, won, State.Get("Kills") or 0)
		-- reward per minute of this run (research report: a win, an honest loss and leaving early compared)
		local minutes = math.max((os.clock() - (runStartedAt or os.clock())) / 60, 0.25)
		Telemetry.Value(player, "GoldPerMinute", math.floor(gold / minutes + 0.5), State.Get("Map"), State.Get("Mode"),
			won and "won" or ("lost at wave " .. wave))
		Telemetry.Value(player, "GemsPerMinute", math.floor(reward / minutes * 10 + 0.5) / 10, State.Get("Map"), State.Get("Mode"),
			won and "won" or ("lost at wave " .. wave))
		player:SetAttribute("LastReward", reward)
	end
	for _, player in Players:GetPlayers() do
		local profile = DataService.Get(player)
		SeasonService.LogRunEnded(player, State.Get("Map") or "", mode, cleared, won)
		if won then
			SeasonService.AddXp(player, Store.Season.XpPerWin)
			SeasonService.Funnel(player, 6)
			QuestService.Add(player, "Win", 1)
			if diff.Id == "Hard" or diff.Id == "Insane" or diff.Id == "Mythic" then
				QuestService.Add(player, "WinHard", 1)
			end
		end
		-- the Mastery Atlas and the month's ranked points (shared/Atlas); on its own, so a fault never costs the rest
		local okAtlas, errAtlas = pcall(AtlasService.RunEnded, player, {
			Map = Config.Maps[State.Get("Map") or ""] and State.Get("Map") or "CursedForest",
			Difficulty = diff.Id, Tier = diff.Tier, Mode = mode, Won = won, Cleared = cleared,
			Challenge = modeInfo ~= nil and modeInfo.Challenge == true,
			PortalFull = (State.Get("PortalHealth") or 0) >= (State.Get("MaxPortalHealth") or math.huge),
		})
		if not okAtlas then
			warn("Atlas for " .. player.Name .. ": " .. tostring(errAtlas))
		end
		if profile and mode == "Endless" then
			if cleared > (profile.BestEndless or 0) then
				profile.BestEndless = cleared
				Remotes.Notify:FireClient(player, "New Endless record: wave " .. cleared .. "!", Color3.fromRGB(255, 220, 90))
			end
			player:SetAttribute("BestEndless", profile.BestEndless)
			task.spawn(function()
				pcall(function()
					endlessBoard:UpdateAsync(tostring(player.UserId), function(old)
						return math.max(old or 0, cleared)
					end)
				end)
			end)
		end
		-- Boss Rush win: a big chest every time
		if profile and won and modeInfo and modeInfo.BossRush then
			ItemService.GiveReward(player, 4, 26 + mapInfo.ItemLevel)
		end
		-- first clear of a challenge on this map: gems and an Epic or better item
		if profile and won and modeInfo and modeInfo.Challenge then
			profile.ChallengesDone = profile.ChallengesDone or {}
			local key = (State.Get("Map") or "") .. "_" .. mode
			if not profile.ChallengesDone[key] then
				profile.ChallengesDone[key] = true
				DataService.AddGems(player, Config.ChallengeReward.Gems)
				ItemService.GiveReward(player, Config.ChallengeReward.MinRarity, 24 + mapInfo.ItemLevel)
				Remotes.Notify:FireClient(player, "Challenge beaten for the first time! +" .. Config.ChallengeReward.Gems .. " gems",
					Color3.fromRGB(255, 220, 90))
			end
		end
	end
	-- the loot hunt (shared/Loot): the named Legendary of this map and difficulty, the bad-luck count and the next goal.
	-- A moment later, after the day's bonus chest, so everything this run gave is counted.
	do
		local mapId = Config.Maps[State.Get("Map") or ""] and State.Get("Map") or "CursedForest"
		local level = ItemService.ChestLevel(diff.Id)
		for _, player in Players:GetPlayers() do
			player:SetAttribute("NextGoal", "")
			task.delay(3, function()
				local ok, err = pcall(ItemService.RunEnded, player, won, mapId, diff.Id, mode == "Campaign", level)
				if not ok then
					warn("Run end loot for " .. player.Name .. ": " .. tostring(err))
				end
			end)
		end
	end
	GameService.UpdateTrophies()
	State.Set("EndMeme", Memes.Pick(won and Memes.Win or Memes.Lose))
	if won then
		notify("Victory! The " .. mapInfo.Name .. " is safe! +" .. reward .. " gems", Color3.fromRGB(255, 220, 90))
	else
		notify("The portal has fallen... +" .. reward .. " gems for trying", Color3.fromRGB(255, 90, 90))
	end
end

-- the Goblin Captain's body: the heaviest normal monster in this run's waves (no boss, flyer, ghost or splitter)
local function captainKind(waves)
	local best, bestHealth = nil, 0
	for _, wave in waves do
		for _, group in ipairs(wave) do
			local s = Config.Enemies[group.Enemy]
			if s and not (s.Boss or s.Loot or s.Rescue or s.Ward or s.Dummy or s.Flying or s.Veil or s.SplitInto or s.Blink)
				and s.Health > bestHealth then
				best, bestHealth = group.Enemy, s.Health
			end
		end
	end
	return best
end

-- which runs have Captains: not Hands Off (the hero can't attack), not Boss Rush or the raid (their own waves)
local function captainsOn(modeNow)
	return not (modeNow and (modeNow.BossRush or modeNow.Raid or modeNow.Id == "Pacifist"))
end

-- one Captain leads this wave: marked with a gold diamond, tough for defenders, fair game for heroes
-- (public for the autotest)
function GameService.MakeCaptain(kind, healthMultiplier)
	local stats = Config.Enemies[kind]
	local captain = EnemyService.Spawn(kind, healthMultiplier * Config.Captain.Health / stats.Health)
	captain.healthMultiplier = healthMultiplier -- (its wall hits and splits stay a normal monster's of this wave)
	captain.speedMult = Config.WeeklyEvent().Speed or 1
	captain.captain = {} -- the heroes who hit it (EnemyService.Damage)
	captain.model:SetAttribute("Captain", true)
	RescueService.Mark(captain, Config.Captain.Color, "CaptainMark", 22)
	Effects.Burst(captain.position + Vector3.new(0, 1.5, 0), 3, Config.Captain.Color, 0.3)
	return captain
end

local captainSaid = false
local function spawnCaptain(myRun, kind, healthMultiplier, wave)
	Clock.Wait(Config.Captain.Delay)
	if myRun ~= runId or isOver() or State.Get("State") ~= "Wave" then
		return
	end
	GameService.MakeCaptain(kind, healthMultiplier)
	if not captainSaid then
		captainSaid = true
		notify("A Goblin Captain leads this wave. Defenders barely scratch it: your hero beats it for a boon!",
			Config.Captain.Color)
	else
		notify("Wave " .. wave .. " Captain incoming", Config.Captain.Color)
	end
end

local function runGame(myRun)
	local waves = Config.Waves
	local modeNow = Config.FindById(Config.Modes, State.Get("Mode") or "Campaign")
	if modeNow and modeNow.Waves then
		waves = modeNow.Waves -- Boss Rush has its own waves
	elseif modeNow and modeNow.Raid then
		waves = RaidService.Waves() -- this week's raid (shared/Raid)
	else
		-- the map's waves with the difficulty's twists: elites, ambushes, visitors, Mythic affixes (shared/Twists)
		waves = Twists.Waves(waves, difficulty().Id, State.Get("Tier"), State.Get("Map"))
	end
	local affixes = (modeNow and (modeNow.Waves or modeNow.Raid)) and {} or Twists.Affixes(difficulty().Id, State.Get("Tier"))
	local mods = #affixes > 0 and { Affixes = affixes } or nil
	local eliteMods = { Elite = true, Affixes = affixes }
	local endless = State.Get("Mode") == "Endless"
	State.Set("MaxWave", endless and 0 or #waves)
	local captainBody = captainsOn(modeNow) and captainKind(waves) or nil
	captainSaid = false
	local wave = 0
	while true do
		wave += 1
		if wave > #waves and not endless then
			break
		end
		-- break before the wave: build and upgrade defenders
		State.Set("State", "Break")
		local calledDuringWave = callNow
		callNow = false
		skipBreak = calledDuringWave
		local breakTime = wave == 1 and Config.FirstBreakTime or Config.BreakTime
		local endsAt = Clock.now + breakTime
		while Clock.now < endsAt and not skipBreak do
			State.Set("NextWaveIn", math.ceil(endsAt - Clock.now))
			task.wait(0.2)
			if myRun ~= runId then
				return
			end
		end
		-- called early: mana for the time skipped (Config.EarlyCall), flown to the mana counter by ManaFly
		local early = skipBreak and Config.EarlyCallBonus(wave, endsAt - Clock.now, calledDuringWave) or 0
		if early > 0 then
			State.AddGold(early)
			notify("Called early! +" .. early .. " mana", Color3.fromRGB(170, 150, 255))
		end

		-- the wave itself
		local waveInfo = waves[wave]
		if not waveInfo then
			-- Endless: the map's waves again, with more enemies every round
			local base = waves[(wave - 1) % #waves + 1]
			local round = (wave - 1) // #waves
			waveInfo = { Title = "Endless wave " .. wave .. ": " .. (base.Title or "") }
			for _, group in ipairs(base) do
				local more = table.clone(group) -- (keeps the twists: Elite, ambush corner, visitors)
				more.Gap = group.Gap / (1 + round * 0.3)
				more.Count = Config.Enemies[group.Enemy].Boss and group.Count or math.ceil(group.Count * (1 + round * 0.5))
				table.insert(waveInfo, more)
			end
		end
		State.Set("Wave", wave)
		State.Set("WaveTitle", waveInfo.Title or "")
		State.Set("State", "Wave")
		local extraPlayers = math.max(0, #Players:GetPlayers() - 1)
		local mapInfo = Config.Maps[State.Get("Map") or ""] or Config.Maps.CursedForest
		-- (a raid wave keeps the strength of the map wave it was made from: Level; and the raid's own extra health)
		local healthMultiplier = (1 + ((waveInfo.Level or wave) - 1) * Config.WaveHealthGrowth) * difficulty().Health
			* (1 + extraPlayers * Config.HealthPerExtraPlayer) * mapInfo.Health * (Config.WeeklyEvent().Health or 1)
			* ((modeNow and modeNow.Raid) and Raid.Health or 1)
		-- the wave's Captain (not with a boss: the boss is the hero's job then)
		local hasBoss = false
		for _, group in ipairs(waveInfo) do
			hasBoss = hasBoss or Config.Enemies[group.Enemy].Boss == true
		end
		if captainBody and wave >= Config.Captain.FromWave and not hasBoss then
			task.spawn(spawnCaptain, myRun, captainBody, healthMultiplier, wave)
		end
		-- the groups of each road come one after another; the roads run at the same time (a map with a second road,
		-- Config.Maps Branches: a group with Road = 2 comes down it while road 1's groups come down road 1)
		local lanes = {}
		for _, group in ipairs(waveInfo) do
			local road = math.clamp(group.Road or 1, 1, EnemyService.RoadCount())
			lanes[road] = lanes[road] or {}
			table.insert(lanes[road], group)
		end
		local names = mapInfo.RoadNames
		if lanes[2] and names and names[2] then
			notify(lanes[1] and ("They come down " .. names[1] .. " and " .. names[2] .. "!")
				or ("They come down " .. names[2] .. "!"), Color3.fromRGB(255, 200, 90))
		end
		local lanesLeft = 0
		for road, groups in lanes do
			lanesLeft += 1
			task.spawn(function()
				for _, group in groups do
					local enemyStats = Config.Enemies[group.Enemy]
					if enemyStats.Boss then
						State.Set("BossAlert", (State.Get("BossAlert") or 0) + 1)
						Sound.Play("BossRoar") -- (heard by everybody, with the warning)
						notify("The " .. enemyStats.DisplayName .. " is coming! Protect the portal!", Color3.fromRGB(220, 120, 255))
						-- what it carries, and how close each player is to it (Config.BossRewards)
						local reward = Config.BossRewards[group.Enemy]
						if reward then
							local weapon = Items.WeaponTypes[reward.Item]
							for _, p in Players:GetPlayers() do
								local first = not p:GetAttribute("BossFirst_" .. group.Enemy)
								local they, them = reward.They or "He", reward.Them or "him"
								Remotes.Notify:FireClient(p, first and (they .. " carries the " .. weapon.Name .. ". Beat " .. them .. " to take it")
									or string.format("%s carries the %s · your meter %d/%d", they, weapon.Name,
										p:GetAttribute("BossMeter_" .. group.Enemy) or 0, reward.Meter), Color3.fromRGB(255, 200, 90))
							end
						end
					elseif enemyStats.Loot then
						notify("A Loot Goblin appeared! Catch it for gems!", Color3.fromRGB(255, 210, 60))
					elseif group.Ambush then
						notify("Ambush! " .. enemyStats.DisplayName .. "s jump out halfway down the road", Color3.fromRGB(255, 150, 90))
					elseif group.Guest and not group.Affix then
						notify(enemyStats.DisplayName .. "s from another land join the wave!", Color3.fromRGB(255, 190, 120))
					end
					if group.Delay then
						Clock.Wait(group.Delay)
					end
					for n = 1, group.Count do
						if myRun ~= runId or isOver() then
							return
						end
						local elite = group.EliteEvery and n % group.EliteEvery == 0
						local spawned = EnemyService.Spawn(group.Enemy, healthMultiplier,
							group.StartCorner and EnemyService.CornerDistance(group.StartCorner, road) or nil, elite and eliteMods or mods, road)
						spawned.speedMult = Config.WeeklyEvent().Speed or 1
						if group.Raid then
							RaidService.BossSpawned(spawned)
						end
						RescueService.Spawned(spawned)
						Clock.Wait(group.Gap)
					end
				end
				lanesLeft -= 1
			end)
		end
		while lanesLeft > 0 do
			task.wait(0.2)
			if myRun ~= runId or isOver() then
				return
			end
		end
		-- wait until every goblin of this wave is gone, or Start wave calls the next one on top (not after the last)
		State.Set("CanCallEarly", endless or wave < #waves)
		while EnemyService.Count() > 0 and not callNow do
			task.wait(0.2)
			if myRun ~= runId or isOver() then
				State.Set("CanCallEarly", false)
				return
			end
		end
		State.Set("CanCallEarly", false)

		local bonus = Config.WaveBonusGold + wave * 10
		State.AddGold(bonus)
		-- the Mana Wells pay now (each shows its own small "+25"; the banner names the sum once)
		local _, wellsBy = TowerService.PayWells()
		QuestService.AddAll("Waves", 1)
		SeasonService.AddXpAll(Store.Season.XpPerWave)
		if wave == 1 then
			SeasonService.FunnelAll(4)
		elseif wave == 5 then
			SeasonService.FunnelAll(5)
		end
		if not callNow then -- (called early: the "Called early" line comes instead, one banner at a time)
			-- (each player reads their own wells in the line: a well pays its owner)
			for _, p in Players:GetPlayers() do
				local mine = wellsBy[p] or 0
				Remotes.Notify:FireClient(p, "Wave " .. wave .. " cleared! +" .. (bonus + mine) .. " mana"
					.. (mine > 0 and (" (" .. mine .. " from your wells)") or ""), Color3.fromRGB(120, 255, 120))
			end
		end
	end
	GameService.EndGame(true)
end

-- clears everything from the last run
local function cleanUp()
	runId += 1
	callNow = false
	State.Set("CanCallEarly", false)
	EnemyService.Clear()
	RescueService.Clear()
	BossService.Clear()
	TowerService.Clear()
	LootService.Clear()
	ItemService.LeaveBehindAll() -- loot you didn't pick up stays on the battlefield
	BoonService.ResetAll() -- a new run: every hero starts plain again
	Clock.scale = 1
	State.Set("Speed", 1)
	HeroService.ApplySpeed()
end

-- the trophy wall in the hub: the best players on this server
function GameService.UpdateTrophies()
	local list = {}
	for _, player in Players:GetPlayers() do
		table.insert(list, { name = player.DisplayName, best = player:GetAttribute("BestWave") or 0, wins = player:GetAttribute("Wins") or 0 })
	end
	table.sort(list, function(a, b)
		if a.wins ~= b.wins then
			return a.wins > b.wins
		end
		return a.best > b.best
	end)
	local lines = {}
	for i = 1, math.min(4, #list) do
		local e = list[i]
		table.insert(lines, i .. ". " .. e.name .. "  ·  " .. e.wins .. " wins  ·  best wave " .. e.best)
	end
	-- this month's ranked top 3 (AtlasService); with it the Endless list shows its top 3 too, so the wall's text
	-- keeps its size
	local seasonLines = AtlasService.TrophyLines()
	if #seasonLines > 0 then
		table.insert(lines, "")
		for _, line in seasonLines do
			table.insert(lines, line)
		end
	end
	if #globalTop > 0 then
		table.insert(lines, "")
		table.insert(lines, "ENDLESS · BEST IN THE WORLD")
		for i, line in globalTop do
			if #seasonLines == 0 or i <= 3 then
				table.insert(lines, line)
			end
		end
	end
	MapBuilder.UpdateTrophies(lines)
end

-- reads the top 5 of the Endless leaderboard (in the background)
local function refreshGlobalTop()
	if not endlessBoard then
		return
	end
	pcall(function()
		local page = endlessBoard:GetSortedAsync(false, 5):GetCurrentPage()
		local lines = {}
		for i, entry in page do
			local name = entry.key
			pcall(function()
				name = Players:GetNameFromUserIdAsync(tonumber(entry.key))
			end)
			table.insert(lines, i .. ". " .. name .. "  ·  wave " .. entry.value)
		end
		globalTop = lines
	end)
end

-- back to the hub: pick a map, a hero, upgrade gear, then start a run
function GameService.ToOutpost()
	cleanUp()
	State.Set("State", "Lobby")
	State.Set("Wave", 0)
	State.Set("WaveTitle", "")
	State.Set("EndMeme", "")
	MapBuilder.UseSpawn("Outpost")
	for _, player in Players:GetPlayers() do
		MapBuilder.Teleport(player, "Outpost")
	end
	GameService.UpdateTrophies()
	GameService.PlaceTrainingKnight()
end

-- the training knight by the forge (HubLayout.Dummy): try new gear on it in the Outpost
local trainingKnightCall = 0
function GameService.PlaceTrainingKnight()
	-- (not in the Trading Plaza: its spot there is a trade counter, and nobody fights in the Plaza)
	if not HubLayout.Dummy or ReplicatedStorage:GetAttribute("IsPlaza") == true then
		return
	end
	-- (the first Outpost of a server is built while the 3D models still load in the background: a knight spawned
	-- then kept the block stand-in for the whole visit, a beige box with red eyes beside the forge on the live
	-- phone, 2026-12-15. So it waits for its painted model first, up to 30 s, and only the newest wait spawns.)
	trainingKnightCall += 1
	local myCall = trainingKnightCall
	task.spawn(function()
		local stats = Config.Enemies.TrainingKnight
		local model = stats.Model or ("enemy_" .. string.lower(stats.Look or "Goblin"))
		-- (a rigged version only where one was uploaded; the Tripo practice dummy, hub_training_dummy, has none)
		if not ((Art.Models[model .. "_rigged"] or "") ~= "" and ArtService.WaitModel(model .. "_rigged", 30)) then
			ArtService.WaitModel(model, 30)
		end
		if myCall ~= trainingKnightCall or State.Get("State") ~= "Lobby" then
			return -- a run started (or the Outpost was rebuilt) while it waited
		end
		local at = Config.OutpostCenter + HubLayout.Dummy
		at = Vector3.new(at.X, (Ground.At(at.X, at.Z)), at.Z)
		-- it faces the plaza, where the heroes come from
		EnemyService.SpawnDummy(at, (Config.OutpostCenter - at) * Vector3.new(1, 0, 1))
	end)
end

-- a new run on the chosen map
function GameService.StartRun()
	if State.Get("State") ~= "Lobby" or State.Get("LoadingRun") or Plaza.IsPlaza() then
		return
	end
	-- the Raid of the Week: its own map and difficulty, and someone here who has it open (shared/Raid)
	if State.Get("Mode") == "Raid" then
		if RaidService.AnyUnlocked() then
			State.Set("Map", Raid.ThisWeek().Map)
			State.Set("Difficulty", Raid.Difficulty)
			State.Set("Tier", nil)
		else
			State.Set("Mode", "Campaign")
			notify(Raid.UnlockText .. ". Starting a normal run", Color3.fromRGB(255, 160, 120))
		end
	end
	State.Set("LoadingRun", true)
	-- time from the end of the last run to this one (research report: "time to next run")
	if lastRunEndedAt then
		for _, player in Players:GetPlayers() do
			Telemetry.Value(player, "TimeToNextRun", math.floor(os.clock() - lastRunEndedAt))
		end
		lastRunEndedAt = nil
	end
	runStartedAt = os.clock()
	cleanUp()
	local mapId = State.Get("Map") or "CursedForest"
	local ok, err = pcall(MapBuilder.BuildBattlefield, mapId)
	if not ok then
		MapBuilder.UseSpawn("Outpost")
		State.Set("LoadingRun", false)
		warn("Map failed to prepare: " .. tostring(err))
		notify("The battlefield couldn't load. Try again.", Color3.fromRGB(255, 120, 120))
		return
	end
	EnemyService.SetPath()
	EnemyService.SampleGround() -- the map's terrain is built and in physics (BuildBattlefield waits for it)
	local modeInfo = Config.FindById(Config.Modes, State.Get("Mode") or "Campaign")
	local portalHealth = modeInfo and modeInfo.PortalHealth or Config.WeeklyEvent().PortalHealth or Config.PortalHealth
	State.Set("PortalHealth", portalHealth)
	State.Set("MaxPortalHealth", portalHealth)
	-- (co-op: every player gets their own start mana and Build Points share, State.ResetRun)
	State.ResetRun((modeInfo and modeInfo.Raid) and Raid.StartGold or Config.StartGold)
	if modeInfo and modeInfo.Raid then
		RaidService.RunStarted()
	end
	State.Set("Wave", 0)
	State.Set("WaveTitle", "")
	State.Set("MaxWave", State.Get("Mode") == "Endless" and 0 or (modeInfo and modeInfo.Waves and #modeInfo.Waves)
		or (modeInfo and modeInfo.Raid and #RaidService.Waves()) or #Config.Waves)
	State.Set("Kills", 0)
	State.Set("NextWaveIn", 0)
	State.Set("EndMeme", "")
	State.Set("State", "Break")
	State.Set("LoadingRun", false)
	MapBuilder.UseSpawn("Battle")
	for _, player in Players:GetPlayers() do
		HeroService.Reset(player)
		player:SetAttribute("LastReward", 0)
		player:SetAttribute("LastTokens", 0)
		MapBuilder.Teleport(player, "Battle")
		SeasonService.Funnel(player, 2)
	end
	notify("To the " .. Config.Maps[mapId].Name .. "! " .. (modeInfo and modeInfo.Text or "Build your defenders."),
		Color3.fromRGB(200, 200, 255))
	local event = Config.WeeklyEvent()
	notify("This week: " .. event.Name .. " (" .. event.Text .. ")", Color3.fromRGB(255, 200, 120))
	-- the loadout (Config.Loadout), one line a player, after the two above have faded: on a map with veiled monsters
	-- what their five can do about them; otherwise, once per save, that a run takes five defenders and where to swap
	local veil = Config.MapHasVeil(mapId) and State.Get("Mode") ~= "RangersOnly"
	local startedRun = runId
	task.delay(7, function()
		if startedRun ~= runId or (State.Get("Wave") or 0) > 0 then
			return
		end
		for _, player in Players:GetPlayers() do
			local profile = DataService.Get(player)
			local list = Config.LoadoutOf(player)
			local sees = Config.LoadoutSees(list)
			if veil and sees ~= "Lantern" then
				Remotes.Notify:FireClient(player, sees == "Branch"
					and "Veiled monsters walk here. A Hawkeye Ranger or a Scout Drum (level 3) sees them"
					or "Veiled monsters walk here and your defenders can't see them. Bring a Hex Lantern or a Ranger",
					Color3.fromRGB(190, 160, 255))
			-- (not in a new player's tutorial run: there it stood over the first build's preview, blind re-check 2026-12-22)
			elseif profile and not profile.LoadoutTold and player:GetAttribute("TutorialDone") ~= false then
				local unlocked = 0
				for _, towerType in Config.TowerOrder do
					if Config.TowerUnlocked(towerType, profile.Cleared, profile.Owned.Towers) then
						unlocked += 1
					end
				end
				if unlocked > Config.Loadout.Size then
					profile.LoadoutTold = true
					Remotes.Notify:FireClient(player, "A run takes " .. Config.Loadout.Size
						.. " defenders. Swap them before wave 1: Summon, My defenders", Color3.fromRGB(255, 215, 120))
				end
			end
		end
	end)
	task.spawn(runGame, runId)
end

-- has this player won the given difficulty on this map?
function GameService.HasCleared(player, mapId, difficultyId)
	local profile = DataService.Get(player)
	local cleared = profile and profile.Cleared and profile.Cleared[mapId or "CursedForest"]
	return cleared ~= nil and cleared[difficultyId] == true
end

local function onPrompt(player, action)
	local mapId = action:match("^Map:(%w+)$")
	if Plaza.IsPlaza() and (mapId or action == "Start") then
		-- (no runs in the Trading Plaza: the map pads take you back to the game)
		if player then
			local ok, why = Plaza.ToGame(player)
			if not ok then
				Remotes.Notify:FireClient(player, why, Color3.fromRGB(255, 140, 140))
			end
		end
		return
	end
	if mapId then
		-- a map pad in the Watch Keep: standing on it picks the map (the pad counts down, then "Start");
		-- pressing its prompt (gamepad X, a tap) starts right away
		if State.Get("Mode") == "Raid" and mapId ~= Raid.ThisWeek().Map and State.Get("State") == "Lobby" then
			-- (a map pad other than the raid's: a normal run on that map)
			State.Set("Mode", "Campaign")
		end
		if Config.Maps[mapId] and State.Get("State") == "Lobby" and not State.Get("LoadingRun") and State.Get("Map") ~= mapId then
			State.Set("Map", mapId)
			local diff = Config.FindById(Config.Difficulties, State.Get("Difficulty"))
			if diff and diff.Unlock and player and not GameService.HasCleared(player, mapId, diff.Unlock) then
				State.Set("Difficulty", Config.DefaultDifficulty)
			end
		end
		if player then
			GameService.StartRun()
		end
	elseif action == "Start" then
		GameService.StartRun()
	elseif action == "PlazaHome" then
		local ok, why = Plaza.ToGame(player)
		if not ok and player then
			Remotes.Notify:FireClient(player, why, Color3.fromRGB(255, 140, 140))
		end
	else
		Remotes.OpenPanel:FireClient(player, action)
	end
end

function GameService.Start()
	EnemyService.OnKilled = onKilled
	EnemyService.OnLeaked = onLeaked
	EnemyService.OnBossSlam = function(position, radius)
		HeroService.DamageArea(position, radius, 35)
		TowerService.Stun(position, radius, 2.5)
	end

	Remotes.StartWave.OnServerEvent:Connect(function()
		if State.Get("State") == "Break" then
			skipBreak = true
		elseif State.Get("State") == "Wave" and State.Get("CanCallEarly") then
			callNow = true -- the next wave comes on top of this one (Config.EarlyCall)
		end
	end)
	Remotes.SetSpeed.OnServerEvent:Connect(function(_player, speed)
		local allowed = table.find(Config.Speeds, speed) or (speed == 3 and _player:GetAttribute("PassSpeed3x"))
		if allowed and (State.Get("State") == "Break" or State.Get("State") == "Wave") then
			Clock.scale = speed
			State.Set("Speed", speed)
			HeroService.ApplySpeed() -- (the hero speeds up with the fight: Config.HeroSpeedUp)
		end
	end)
	-- difficulty and map can only be changed before the first wave
	Remotes.PickDifficulty.OnServerEvent:Connect(function(player, id)
		if State.Get("LoadingRun") then
			return
		end
		if State.Get("Mode") == "Raid" then
			Remotes.Notify:FireClient(player, "The raid has its own difficulty. Pick another mode to change it", Color3.fromRGB(255, 160, 120))
			return
		end
		local diff = Config.FindById(Config.Difficulties, id)
		if diff and diff.Unlock and not GameService.HasCleared(player, State.Get("Map"), diff.Unlock) then
			Remotes.Notify:FireClient(player, "Beat this map on " .. diff.Unlock .. " to unlock " .. diff.Name, Color3.fromRGB(255, 140, 140))
			return
		end
		if diff and diff.Tiers and (State.Get("Wave") or 0) == 0 then
			-- Mythic: the first tap picks the highest open tier; every tap after goes one up, round to Tier 1
			local profile = DataService.Get(player)
			local top = ((profile and profile.MythicBest) or 0) + 1
			local tier = State.Get("Tier") or 0
			if State.Get("Difficulty") ~= id then
				tier = top
			else
				tier = tier >= top and 1 or tier + 1
			end
			State.Set("Tier", tier)
			State.Set("Difficulty", id)
			notify(player.DisplayName .. " picked Mythic " .. tier, diff.Color)
		elseif diff and (State.Get("Wave") or 0) == 0 and State.Get("Difficulty") ~= id then
			State.Set("Difficulty", id)
			notify(player.DisplayName .. " picked " .. diff.Name .. ": " .. diff.Subtitle, diff.Color)
		end
	end)
	Remotes.PickMap.OnServerEvent:Connect(function(player, mapId)
		local mapInfo = Config.Maps[mapId]
		if mapInfo and State.Get("Mode") == "Raid" and State.Get("Map") ~= mapId then
			Remotes.Notify:FireClient(player, "This week's raid is on " .. (Config.Maps[Raid.ThisWeek().Map] or mapInfo).Name
				.. ". Pick another mode to choose a map", Color3.fromRGB(255, 160, 120))
			return
		end
		if mapInfo and State.Get("State") == "Lobby" and not State.Get("LoadingRun") and State.Get("Map") ~= mapId then
			State.Set("Map", mapId)
			notify(player.DisplayName .. " picked the " .. mapInfo.Name, mapInfo.Color)
			local diff = Config.FindById(Config.Difficulties, State.Get("Difficulty"))
			if diff and diff.Unlock and not GameService.HasCleared(player, mapId, diff.Unlock) then
				State.Set("Difficulty", Config.DefaultDifficulty)
			end
		end
	end)
	Remotes.PickMode.OnServerEvent:Connect(function(player, modeId)
		local modeInfo = Config.FindById(Config.Modes, modeId)
		if modeInfo and modeInfo.Raid then
			-- the raid: open only after a Hard win; picking it sets its map and difficulty and opens its screen
			if not RaidService.Unlocked(player) then
				Remotes.Notify:FireClient(player, Raid.UnlockText, Color3.fromRGB(255, 160, 120))
				Remotes.OpenPanel:FireClient(player, "Raid")
				return
			end
			if State.Get("State") == "Lobby" and not State.Get("LoadingRun") and State.Get("Mode") ~= modeId then
				local info = Raid.ThisWeek()
				State.Set("Mode", modeId)
				State.Set("Map", info.Map)
				State.Set("Difficulty", Raid.Difficulty)
				State.Set("Tier", nil)
				notify(player.DisplayName .. " picked the raid: " .. info.Name, info.Color)
			end
			Remotes.OpenPanel:FireClient(player, "Raid")
			return
		end
		if modeInfo and State.Get("State") == "Lobby" and not State.Get("LoadingRun") and State.Get("Mode") ~= modeId then
			State.Set("Mode", modeId)
			notify(player.DisplayName .. " picked " .. modeInfo.Name, Color3.fromRGB(200, 200, 255))
		end
	end)
	Remotes.PlayAgain.OnServerEvent:Connect(function()
		if isOver() then
			GameService.ToOutpost()
		end
	end)
	Remotes.StartRun.OnServerEvent:Connect(function(player)
		if Plaza.IsPlaza() then
			Plaza.ToGame(player)
			return
		end
		GameService.StartRun()
	end)

	State.Set("Difficulty", Config.DefaultDifficulty)
	State.Set("Map", "CursedForest")
	State.Set("Mode", "Campaign")
	task.spawn(function()
		while true do
			refreshGlobalTop()
			GameService.UpdateTrophies()
			task.wait(120)
		end
	end)
	MapBuilder.BuildOutpost(onPrompt)
	-- The first join only needs the hub. Build the chosen battlefield when a run starts.
	for _, name in { "Effects", "Enemies", "Towers" } do
		if not workspace:FindFirstChild(name) then
			local folder = Instance.new("Folder")
			folder.Name = name
			folder.Parent = workspace
		end
	end
	-- new players start in the hub, or join the run that's going on
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Wait()
		task.wait(1)
		local s = State.Get("State")
		MapBuilder.Teleport(player, (s == "Lobby") and "Outpost" or "Battle")
		GameService.UpdateTrophies()
	end)
	GameService.ToOutpost()
end

return GameService
