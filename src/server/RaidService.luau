-- Raid of the Week (rules and numbers: shared/Raid). This module runs the raid boss's Seals, hands out the Raid
-- Chest and the weekly track, keeps the week's board of fastest clears and answers the Raid screen (GetRaid).
-- GameService starts and ends the run (Mode "Raid") and marks the raid boss when it spawns.
--
-- Saved per player: profile.Raid = { Week, Cleared (won this week), Best (this week's best seconds), Weeks (weeks
-- with a raid win, the track), Wins (all raid wins) }. The board: OrderedDataStore RaidTime_W<week>, key = the
-- team's user ids sorted and joined with "_", value = game seconds (lower is better). In Studio without API access
-- the board lives in memory, so the screen and the autotest still work.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local Config = require(ReplicatedStorage.Shared.Config)
local Raid = require(ReplicatedStorage.Shared.Raid)
local Ground = require(ReplicatedStorage.Shared.Ground)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Store = require(ReplicatedStorage.Shared.Store)
local EnemyService = require(script.Parent.EnemyService)
local BossService = require(script.Parent.BossService)
local ItemService = require(script.Parent.ItemService)
local DataService = require(script.Parent.DataService)
local Effects = require(script.Parent.Effects)
local Sound = require(script.Parent.Sound)
local Clock = require(script.Parent.Clock)
local State = require(script.Parent.State)
local Telemetry = require(script.Parent.Telemetry)

local RaidService = {}

local GOOD = Color3.fromRGB(140, 255, 160)
local SEALS = Raid.Seals
local run = nil -- this raid run: { startedAt (Clock), boss, info, broken = sets broken together, held = sets held }

local function notifyAll(text, color)
	Remotes.Notify:FireAllClients(text, color or Color3.new(1, 1, 1))
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

-- an optional module (guilds and the ranked ladder are separate builds): nil when it isn't in the game
local function optional(name)
	local m = script.Parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, result = pcall(require, m)
	return ok and result or nil
end

function RaidService.IsRaid()
	local mode = Config.FindById(Config.Modes, State.Get("Mode") or "Campaign")
	return mode ~= nil and mode.Raid == true
end

-------------------------------------------------------------------------------
-- the player's raid record
-------------------------------------------------------------------------------
local function raidOf(profile)
	local r = profile.Raid
	if type(r) ~= "table" then
		r = { Weeks = 0, Wins = 0 }
		profile.Raid = r
	end
	r.Weeks = tonumber(r.Weeks) or 0
	r.Wins = tonumber(r.Wins) or 0
	local week = Raid.Week()
	if r.Week ~= week then
		-- a new week: this week's clear and best time start over (the track and the wins stay)
		r.Week = week
		r.Cleared = false
		r.Best = nil
	end
	return r
end

-- may this player pick the raid? (a win on Hard on any map)
function RaidService.Unlocked(player)
	local profile = DataService.Get(player)
	return profile ~= nil and Raid.Unlocked(profile.Cleared)
end

-- can the server start a raid now: someone here has it open
function RaidService.AnyUnlocked()
	for _, player in Players:GetPlayers() do
		if RaidService.Unlocked(player) then
			return true
		end
	end
	return false
end

-------------------------------------------------------------------------------
-- the board
-------------------------------------------------------------------------------
local boards = {} -- [week] = OrderedDataStore or false
local memoryBoard = {} -- [week] = { [key] = seconds } (Studio without API access)
local topCache = { Week = -1, At = 0, Lines = {} }
local names = {} -- [userId] = display name

local function boardFor(week)
	if boards[week] == nil then
		local ok, store = pcall(function()
			return DataStoreService:GetOrderedDataStore("RaidTime_W" .. week)
		end)
		boards[week] = ok and store or false
	end
	return boards[week] or nil
end

local function teamKey(list)
	local ids = {}
	for _, player in list do
		table.insert(ids, player.UserId)
	end
	table.sort(ids)
	local parts = {}
	for _, id in ids do
		table.insert(parts, tostring(id))
	end
	return table.concat(parts, "_")
end

local function nameOf(userId)
	if names[userId] then
		return names[userId]
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		names[userId] = player.DisplayName
		return names[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	names[userId] = ok and name or "Player"
	return names[userId]
end

local function linesFrom(entries)
	local lines = {}
	for _, entry in entries do
		local team = {}
		for id in string.gmatch(entry.key, "%-?%d+") do
			table.insert(team, nameOf(tonumber(id)))
		end
		table.insert(lines, { Names = team, Time = entry.value, Key = entry.key })
	end
	return lines
end

local function refreshTop(week)
	local entries = nil
	local store = boardFor(week)
	if store then
		pcall(function()
			entries = store:GetSortedAsync(true, Raid.Board):GetCurrentPage()
		end)
	end
	if not entries then
		entries = {}
		for key, seconds in memoryBoard[week] or {} do
			table.insert(entries, { key = key, value = seconds })
		end
		table.sort(entries, function(a, b)
			return a.value < b.value
		end)
		while #entries > Raid.Board do
			table.remove(entries)
		end
	end
	topCache = { Week = week, At = os.clock(), Lines = linesFrom(entries) }
end

local function submit(week, team, seconds)
	local key = teamKey(team)
	memoryBoard[week] = memoryBoard[week] or {}
	local old = memoryBoard[week][key]
	if not old or seconds < old then
		memoryBoard[week][key] = seconds
	end
	local store = boardFor(week)
	if store then
		pcall(function()
			store:UpdateAsync(key, function(before)
				if before and before <= seconds then
					return nil -- (keeps the faster time)
				end
				return seconds
			end)
		end)
	end
	topCache.At = 0 -- read again next time
	return key
end

-------------------------------------------------------------------------------
-- the Seals
-------------------------------------------------------------------------------
local function heroCount()
	local n = 0
	for _, player in Players:GetPlayers() do
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			n += 1
		end
	end
	return n
end

-- where Seal i stands: on the road's side, Spread[i] studs from the boss along the road
local function sealSpot(boss, i)
	local length = EnemyService.PathLength(boss.route)
	local d = math.clamp(boss.distance + SEALS.Spread[i], 8, math.max(8, length - 12))
	local here = EnemyService.PathPoint(d, boss.route)
	local ahead = EnemyService.PathPoint(math.min(length, d + 2), boss.route)
	local behind = EnemyService.PathPoint(math.max(0, d - 2), boss.route)
	local dir = flat(ahead - behind)
	dir = dir.Magnitude > 0.01 and dir.Unit or Vector3.new(1, 0, 0)
	local side = Vector3.new(-dir.Z, 0, dir.X) * ((i % 2 == 1) and 1 or -1) * SEALS.Side
	local spot = flat(here) + side
	return Vector3.new(spot.X, (Ground.At(spot.X, spot.Z)), spot.Z), d
end

-- the label over the boss while it is shielded: "Shielded · Seals 1/3"
local function shieldLabel(boss, color)
	local gui = Instance.new("BillboardGui")
	gui.Name = "RaidShield"
	gui.Size = UDim2.fromOffset(220, 30)
	gui.StudsOffset = Vector3.new(0, boss.stats.Size * 1.1 + 2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 400
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBlack
	text.TextScaled = true
	text.TextColor3 = color
	text.TextStrokeTransparency = 0.2
	text.Text = "Shielded"
	text.Parent = gui
	gui.Adornee = boss.model.PrimaryPart or boss.model:FindFirstChildWhichIsA("BasePart")
	gui.Parent = boss.model
	return gui, text
end

-- the shield: a see-through shell round the boss, in the raid's colour, with the painted honeycomb once uploaded
-- (raid_shield); it is part of the boss's model, so it moves with it
local function shieldShell(boss, color)
	local body = boss.model.PrimaryPart or boss.model:FindFirstChildWhichIsA("BasePart")
	if not body then
		return nil
	end
	local _, size = boss.model:GetBoundingBox()
	local d = math.max(size.X, size.Y, size.Z) * 1.08
	local shell = Instance.new("Part")
	shell.Name = "RaidShieldShell"
	shell.Shape = Enum.PartType.Ball
	shell.Size = Vector3.one * d
	shell.Anchored, shell.CanCollide, shell.CanQuery, shell.CanTouch = true, false, false, false
	shell.CastShadow = false
	shell.Color = color
	shell.Material = Enum.Material.ForceField
	shell.Transparency = 0.2
	shell.CFrame = CFrame.new(boss.model:GetBoundingBox().Position)
	local Art = require(ReplicatedStorage.Shared.Art)
	local picture = Art.Image("raid_shield")
	if picture then
		shell.Material = Enum.Material.SmoothPlastic
		shell.Transparency = 0.92
		for _, face in Enum.NormalId:GetEnumItems() do
			local t = Instance.new("Texture")
			t.Texture = picture
			t.Face = face
			t.StudsPerTileU, t.StudsPerTileV = d / 3, d / 3
			t.Color3 = color
			t.Transparency = 0.68
			t.Parent = shell
		end
	end
	shell.Parent = boss.model
	return shell
end

local function placeSeal(boss, s)
	local ward = EnemyService.SpawnAt("RaidSeal", s.spot, flat(boss.position) - flat(s.spot))
	ward.health, ward.maxHealth = SEALS.Hits, SEALS.Hits
	-- (heroes aim at the monster furthest along: the Seals rank ahead of the shielded boss)
	ward.distance = math.max(s.road, boss.distance + 1)
	ward.route = boss.route
	ward.model:SetAttribute("Health", SEALS.Hits)
	ward.model:SetAttribute("MaxHealth", SEALS.Hits)
	ward.model:SetAttribute("RaidSeal", true)
	s.ward = ward
	s.list = {}
	local color = run and run.info.Color or Color3.new(1, 1, 1)
	BossService.Draw.BeadRing(s.list, s.spot, 4, color)
	BossService.Draw.Diamond(s.list, ward.model, color, "SealMarker")
end

local function brokenCount(set)
	local n = 0
	for _, s in set.seals do
		if s.ward.dead then
			n += 1
		end
	end
	return n
end

local function updateLabel(boss)
	local set = boss.raid.set
	if set and set.text then
		set.text.Text = string.format("Shielded · Seals %d/%d", brokenCount(set), #set.seals)
	end
end

local function clearSet(boss)
	local set = boss.raid and boss.raid.set
	if not set then
		return
	end
	boss.raid.set = nil
	for _, s in set.seals do
		BossService.Draw.Clear(s.list)
		if s.ward and not s.ward.dead then
			s.ward.dead = true -- (an unbroken Seal sinks away)
		end
	end
	if set.gui then
		set.gui:Destroy()
	end
	if set.shell then
		set.shell:Destroy()
	end
	boss.shielded = nil
	boss.busy = false
end

local function startSeals(boss, now)
	local raid = boss.raid
	local count = math.clamp(heroCount(), SEALS.Min, SEALS.Max)
	local set = { seals = {}, startedAt = now, firstAt = nil, solo = heroCount() <= 1 }
	raid.set = set
	boss.shielded = true
	boss.shieldFloor = nil
	boss.busy = true
	for i = 1, count do
		local spot, road = sealSpot(boss, i)
		local s = { spot = spot, road = road }
		placeSeal(boss, s)
		table.insert(set.seals, s)
	end
	set.gui, set.text = shieldLabel(boss, run.info.Color)
	set.shell = shieldShell(boss, run.info.Color)
	updateLabel(boss)
	Effects.Ring(boss.position + Vector3.new(0, 0.3, 0), boss.stats.Size * 1.3, run.info.Color, 0.8)
	Sound.Play("Zap", boss.position)
	local window = set.solo and SEALS.Window.Solo or SEALS.Window.Team
	notifyAll(string.format("The %s raised a shield! Break all %d Seals within %d seconds of each other",
		boss.stats.DisplayName, count, window), run.info.Color)
end

-- the next Seal mark below the boss's health (nil when both are used)
local function nextFloor(boss)
	local raid = boss.raid
	local at = SEALS.At[raid.next]
	return at and boss.maxHealth * at or nil
end

local function endSeals(boss, now, broken)
	clearSet(boss)
	local raid = boss.raid
	raid.next += 1
	boss.shieldFloor = nextFloor(boss)
	if broken then
		run.broken += 1
		boss.weakUntil = Clock.now + SEALS.WeakTime
		boss.weakMult = SEALS.Weak
		boss.knockLeft = (boss.knockLeft or 0) + SEALS.Knock
		boss.hitStopUntil = math.max(boss.hitStopUntil or 0, Clock.now + 0.8)
		boss.nextSlam = math.max(boss.nextSlam or 0, boss.weakUntil + 1) -- (the opening stays safe)
		Effects.Text(boss.position + Vector3.new(0, boss.stats.Size * 1.5, 0), "Staggered", Color3.fromRGB(255, 230, 140), 1.3)
		Effects.Shockwave(boss.position, boss.stats.Size * 1.2, run.info.Color)
		Sound.Play("Explosion", boss.position)
		notifyAll(string.format("Seals broken together! The shield is down: x%d damage for %d seconds", SEALS.Weak,
			SEALS.WeakTime), GOOD)
	else
		run.held += 1
		local heal = math.floor(boss.maxHealth * SEALS.HealIfHeld)
		boss.health = math.min(boss.maxHealth, boss.health + heal)
		boss.model:SetAttribute("Health", boss.health)
		boss.fill.Size = UDim2.fromScale(math.max(boss.health / boss.maxHealth, 0), 1)
		-- (healing back over its own mark must not raise the same shield again: the next mark is the lower one)
		notifyAll("The Seals held: the shield fell by itself and the " .. boss.stats.DisplayName .. " healed",
			Color3.fromRGB(255, 160, 120))
	end
end

-- every frame for every boss (BossService.ExtraJobs): returns how fast it walks
local function sealJob(boss, now)
	local raid = boss.raid
	if not raid or not run then
		return 1
	end
	local set = raid.set
	if not set then
		if boss.shieldFloor and boss.health <= boss.shieldFloor + 0.5 and not boss.dead then
			startSeals(boss, now)
			return SEALS.Walk
		end
		return 1
	end
	boss.busy = true -- (no new charge, vent, throw, chain or slam while shielded)
	local broken = brokenCount(set)
	local window = set.solo and SEALS.Window.Solo or SEALS.Window.Team
	if broken >= #set.seals then
		endSeals(boss, now, true)
		return 1
	end
	if broken > 0 and not set.firstAt then
		set.firstAt = now
		if #set.seals - broken > 0 then
			notifyAll(string.format("Seal broken! %d seconds to break the rest", window), run.info.Color)
		end
	end
	if set.lastBroken ~= broken then
		set.lastBroken = broken
		updateLabel(boss)
	end
	if set.firstAt and now - set.firstAt > window then
		-- too slow: the broken ones come back (one try = one window)
		for _, s in set.seals do
			if s.ward.dead then
				BossService.Draw.Clear(s.list)
				placeSeal(boss, s)
			end
		end
		set.firstAt = nil
		set.lastBroken = nil
		notifyAll("Too slow: the Seals came back. Break them together", Color3.fromRGB(255, 160, 120))
	end
	if now - set.startedAt >= SEALS.Timeout then
		endSeals(boss, now, false)
		return 1
	end
	return SEALS.Walk
end

-------------------------------------------------------------------------------
-- the run (GameService)
-------------------------------------------------------------------------------
-- this week's raid and its waves (built on the map's own waves)
function RaidService.Waves()
	local info = Raid.ThisWeek()
	local map = Config.Maps[info.Map] or Config.Maps.CursedForest
	local waves = Raid.Waves(map.Waves, info.Boss, info.RaidBoss)
	local boss = Config.Enemies[info.RaidBoss]
	if boss then
		waves[#waves].Title = "RAID BOSS: " .. boss.DisplayName
	end
	return waves, info
end

function RaidService.RunStarted()
	local info = Raid.ThisWeek()
	run = { startedAt = Clock.now, info = info, broken = 0, held = 0, boss = nil }
end

-- the raid boss came out (GameService, the wave group with Raid = true)
function RaidService.BossSpawned(boss)
	if not run then
		return
	end
	run.boss = boss
	local hp = math.floor(boss.maxHealth * Raid.BossHealth)
	boss.health, boss.maxHealth = hp, hp
	boss.model:SetAttribute("Health", hp)
	boss.model:SetAttribute("MaxHealth", hp)
	boss.model:SetAttribute("RaidBoss", true)
	-- (image-to-3D loses a painting's glow: furnace, runes, eyes. A soft light in the raid's colour gives some back;
	-- blind check 2026-12-18)
	local body = boss.model.PrimaryPart or boss.model:FindFirstChildWhichIsA("BasePart")
	if body and not body:FindFirstChild("RaidGlow") then
		local light = Instance.new("PointLight")
		light.Name = "RaidGlow"
		light.Color = run.info.Color
		light.Range = boss.stats.Size * 2.2
		light.Brightness = 1.2
		light.Shadows = false
		light.Parent = body
	end
	boss.raid = { next = 1 }
	boss.shieldFloor = nextFloor(boss)
	notifyAll("RAID BOSS: when it raises its shield, split up and break the Seals together", run.info.Color)
end

-- the run ended (GameService.EndGame), before the run's state is reset
function RaidService.RunEnded(won)
	local myRun = run
	run = nil
	if myRun and myRun.boss then
		clearSet(myRun.boss)
	end
	if not won or not myRun then
		return
	end
	local seconds = math.max(1, math.floor(Clock.now - myRun.startedAt + 0.5))
	local team = Players:GetPlayers()
	local week = Raid.Week()
	local key = submit(week, team, seconds)
	local level = ItemService.ChestLevel(Raid.Difficulty) + Raid.Chest.ItemLevel
	local friendRarity = Raid.Chest.Friend[math.min(#team, 4)]
	local Guild, Atlas = optional("GuildService"), optional("AtlasService")
	for _, player in team do
		local ok, err = pcall(function()
			local profile = DataService.Get(player)
			if not profile then
				return
			end
			local r = raidOf(profile)
			local first = not r.Cleared
			r.Cleared = true
			r.Wins += 1
			r.Team = key
			if not r.Best or seconds < r.Best then
				r.Best = seconds
			end
			local chest = first and Raid.Chest.First or Raid.Chest.Repeat
			-- the weekly track: a new week with a win
			local reached = {}
			if first then
				r.Weeks += 1
				for _, m in Raid.Milestones do
					if m.At == r.Weeks then
						table.insert(reached, m)
						if m.Gems then
							profile.Gems += m.Gems
						end
						if m.Title then
							profile.Owned.Titles[m.Title] = true
						end
						if m.Skin then
							profile.Owned.Skins = profile.Owned.Skins or {}
							profile.Owned.Skins[m.Skin] = true
						end
					end
				end
			end
			if chest.Gems > 0 then
				profile.Gems += chest.Gems
			end
			DataService.Publish(player)
			player:SetAttribute("RaidCleared", true)
			player:SetAttribute("RaidWeeks", r.Weeks)
			-- the chest (after the boss chest and the run's own lines: one reveal at a time, Loot.client queues them)
			task.delay(2, function()
				if not player.Parent then
					return
				end
				ItemService.GiveReward(player, chest.MinRarity, level, "RAID CHEST")
				if friendRarity then
					ItemService.GiveReward(player, friendRarity, level, "RAID CHEST · FRIENDS BONUS")
				end
			end)
			-- one line with the result, then one for a track reward
			task.delay(4.5, function()
				if not player.Parent then
					return
				end
				Remotes.Notify:FireClient(player, string.format("Raid cleared in %s!%s", Raid.Time(seconds),
					first and (" First raid win this week: Legendary chest" .. (chest.Gems > 0 and (" +" .. chest.Gems .. " gems") or ""))
						or ""), myRun.info.Color)
				for _, m in reached do
					local what = {}
					if m.Gems then
						table.insert(what, "+" .. m.Gems .. " gems")
					end
					if m.Title then
						local t = Config.FindById(Config.Titles, m.Title)
						table.insert(what, "title " .. (t and t.Name or m.Title))
					end
					if m.Skin then
						local skin = Store.Skins[m.Skin]
						table.insert(what, skin and skin.Name or m.Skin)
					end
					Remotes.Notify:FireClient(player, "Raid week " .. m.At .. ": " .. table.concat(what, ", "), Color3.fromRGB(255, 220, 90))
				end
			end)
			-- guild points and ranked points (when those are in the game)
			if Guild and Guild.AddPoints then
				pcall(Guild.AddPoints, player, Raid.GuildPoints.Win + (first and Raid.GuildPoints.FirstWeekly or 0))
			end
			if Atlas and Atlas.AddPoints then
				pcall(Atlas.AddPoints, player, Raid.RankedPoints.Win + (first and Raid.RankedPoints.FirstWeekly or 0))
			end
			Telemetry.Value(player, "RaidSeconds", seconds, myRun.info.Map, #team .. " heroes",
				myRun.broken .. " broken, " .. myRun.held .. " held")
			task.spawn(DataService.Save, player)
		end)
		if not ok then
			warn("Raid reward for " .. player.Name .. ": " .. tostring(err))
		end
	end
end

-------------------------------------------------------------------------------
-- the Raid screen
-------------------------------------------------------------------------------
local function getRaid(player)
	local info, week = Raid.ThisWeek()
	local profile = DataService.Get(player)
	local r = profile and raidOf(profile) or { Weeks = 0, Wins = 0 }
	if topCache.Week ~= week or os.clock() - topCache.At > 60 then
		refreshTop(week)
	end
	local map = Config.Maps[info.Map]
	local boss = Config.Enemies[info.RaidBoss] or Config.Enemies[info.Boss]
	local nextUp = Raid.NextMilestone(r.Weeks)
	local rank = nil
	for i, line in topCache.Lines do
		if r.Team and line.Key == r.Team then
			rank = i
		end
	end
	local top = {}
	for _, line in topCache.Lines do
		table.insert(top, { Names = line.Names, Time = line.Time })
	end
	return {
		Id = info.Id,
		Name = info.Name,
		MapName = map and map.Name or info.Map,
		BossName = boss and boss.DisplayName or info.Boss,
		Color = info.Color,
		Unlocked = profile ~= nil and Raid.Unlocked(profile.Cleared),
		Cleared = r.Cleared == true,
		Best = r.Best,
		Weeks = r.Weeks,
		Wins = r.Wins,
		Next = nextUp and nextUp.At or nil,
		Rank = rank,
		Top = top,
		Online = boardFor(week) ~= nil,
	}
end

function RaidService.Start()
	table.insert(BossService.ExtraJobs, sealJob)
	table.insert(BossService.OnClear, function()
		if run and run.boss then
			clearSet(run.boss)
		end
	end)
	-- a raid boss that fell while shielded (a burn, or the run ended): its Seals go with it
	RunService.Heartbeat:Connect(function()
		if run and run.boss and run.boss.dead and run.boss.raid and run.boss.raid.set then
			clearSet(run.boss)
		end
	end)
	Remotes.GetRaid.OnServerInvoke = getRaid
	-- the screen's "cleared this week" and the track count, for the Outpost card
	table.insert(DataService.BeforeReady, function(player, profile)
		local r = raidOf(profile)
		player:SetAttribute("RaidCleared", r.Cleared == true)
		player:SetAttribute("RaidWeeks", r.Weeks)
	end)
end

-- (for the autotest)
RaidService.GetRaid = getRaid
RaidService._raidOf = raidOf
RaidService._run = function()
	return run
end

return RaidService
