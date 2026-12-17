-- Raid of the Week (2026-12-16, RaidService + Raid.client): one hard raid a week for 1 to 4 players.
-- The core loop test scored social pull 3/10: the raid gives friends a reason to play together and to come back
-- every Monday.
--
-- What the player sees:
--   * A "Raid of the Week" card among the modes on the map table. Picking it sets the map and difficulty (the
--     raid's own) and opens the Raid screen: this week's raid, your clears, the weekly reward track, the board.
--   * The run: 8 waves, the map's later waves with bigger crowds, then the raid boss (the map's boss, much tougher).
--   * The co-op job: at 70% and 35% health the boss raises a shield and Seals appear along the road, one per hero
--     (2 to 4). Defenders can't hit Seals. Heroes break them, and they must all break within a few seconds of each
--     other, so a team splits up and breaks them together (a solo hero runs between two, with more time). Broken
--     together: the shield falls and the boss staggers, open for a big hit. Too slow: the broken Seals come back.
--     Held too long: the shield falls anyway, the boss heals a little and walked on meanwhile.
--   * The win: the Raid Chest. The first raid win of the week gives a Legendary or better item, later wins Epic or
--     better. Friends make it bigger: with 2+ heroes in the team everyone gets one more item, better with 3-4.
--   * The board: the week's fastest clears, by team. Time is game time (Clock), so the 3x speed pass never helps.
--   * Weeks with a raid win add up on a reward track (titles, gems, two raid capes). Nothing here is sold.
local Raid = {}

-- the week (Monday 00:00 UTC), the same week as the weekly event, the guild week and the Rift map
function Raid.Week(now)
	return ((now or os.time()) - 4 * 86400) // (7 * 86400)
end

-- one raid per week, in this order. Boss = the map's own boss (its place in the last wave), RaidBoss = the raid's
-- own boss that takes that place (Config.Enemies, "brand-new raid bosses", Lemp 2026-12-16). Color = the Seals and
-- the raid's text.
Raid.Rotation = {
	{ Id = "KingsCourt", Name = "The Warlord's Camp", Map = "CursedForest", Boss = "GoblinKing", RaidBoss = "GoblinWarlord",
		Color = Color3.fromRGB(255, 205, 90) },
	{ Id = "GolemForge", Name = "The Colossus Forge", Map = "MagmaFortress", Boss = "MoltenGolem", RaidBoss = "ForgeColossus",
		Color = Color3.fromRGB(255, 140, 60) },
	{ Id = "QueensHall", Name = "The Prism Hall", Map = "CrystalCaves", Boss = "ShadowQueen", RaidBoss = "PrismMatriarch",
		Color = Color3.fromRGB(190, 120, 255) },
	{ Id = "RocsEyrie", Name = "The Tempest Eyrie", Map = "StormspireCliffs", Boss = "StormRoc", RaidBoss = "TempestWyrm",
		Color = Color3.fromRGB(150, 200, 255) },
	{ Id = "BoneVault", Name = "The Tyrant's Vault", Map = "SunkenCrypt", Boss = "BoneKing", RaidBoss = "BoneTyrant",
		Color = Color3.fromRGB(150, 230, 210) },
}

function Raid.ThisWeek(now)
	local week = Raid.Week(now)
	return Raid.Rotation[week % #Raid.Rotation + 1], week
end

-- who may pick the raid: a win on Hard on any map (Config.Difficulties). Friends who haven't got there can still
-- play it with someone who has (the run is the whole server's).
Raid.UnlockDifficulty = "Hard"
Raid.UnlockText = "Win any map on Hard to open the raid"
function Raid.Unlocked(cleared)
	for _, diffs in type(cleared) == "table" and cleared or {} do
		if type(diffs) == "table" and (diffs.Hard or diffs.Insane) then
			return true
		end
	end
	return false
end

-- the run. Difficulty = the difficulty it counts as everywhere else (loot luck, item level, tokens, scrolls).
-- Waves: the map's waves From..(last - 1) with Count x Crowd and a little less Gap, then the boss wave with Crowd
-- escorts and the boss marked as the raid boss. Health = extra monster health on top of Hard. BossHealth = the raid
-- boss's extra health on top of that (Seals keep it safe for a while, so it is not as much as it looks).
Raid.Difficulty = "Hard"
Raid.From = 3
Raid.Crowd = 1.4
Raid.GapScale = 0.85
Raid.Health = 1.25
Raid.BossHealth = 2.5
Raid.StartGold = 450 -- (the first two waves and their mana are skipped)

-- the Seals (RaidService). At = boss health shares that raise them. Count = heroes in the run, Min..Max.
-- Hits = hero hits to break one. Spread = road distance from the boss for each Seal (studs, + is ahead), Side =
-- how far off the road's middle. Window = seconds for the rest to break after the first one (Solo / Team).
-- Timeout = seconds before the shield falls by itself (the boss heals HealIfHeld of its health then).
-- Walk = the boss's speed while shielded. A broken set: Weak x damage for WeakTime seconds, Knock studs back.
Raid.Seals = {
	At = { 0.7, 0.35 },
	Min = 2, Max = 4,
	Hits = 6,
	Spread = { 28, -28, 52, -52 },
	Side = 7,
	Window = { Solo = 10, Team = 6 },
	Timeout = 30,
	HealIfHeld = 0.08,
	Walk = 0.4,
	Weak = 2, WeakTime = 6, Knock = 8,
}

-- the Raid Chest. First = the first raid win of the week (per player), Repeat = later wins. MinRarity: 4 Epic,
-- 5 Legendary (shared/Items). Friend = the extra item's MinRarity by heroes in the team (none solo).
-- ItemLevel = on top of the Hard chest level of the map.
Raid.Chest = {
	First = { MinRarity = 5, Gems = 60 },
	Repeat = { MinRarity = 4, Gems = 0 },
	Friend = { [2] = 3, [3] = 4, [4] = 4 },
	ItemLevel = 6,
}

-- the weekly track: weeks with at least one raid win (never reset, a missed week is never lost, it just doesn't
-- count). Rewards are handed over on the win that reaches them.
Raid.Milestones = {
	{ At = 1, Title = "RaidRookie" },
	{ At = 2, Gems = 100 },
	{ At = 4, Skin = "CapeRaid" },
	{ At = 6, Gems = 200 },
	{ At = 8, Title = "RaidVeteran" },
	{ At = 12, Skin = "CapeRaidLegend", Title = "RaidLegend" },
}

-- guild points and ranked points for a raid win (if guilds and the ranked ladder are in the game:
-- GuildService.AddPoints / AtlasService.AddPoints). Ranked comes on top of the run's own points.
Raid.GuildPoints = { Win = 30, FirstWeekly = 50 }
Raid.RankedPoints = { Win = 25, FirstWeekly = 25 }

-- the board: the week's fastest clears (game seconds), top Board teams
Raid.Board = 10

function Raid.Waves(mapWaves, bossName, raidBoss)
	local waves = {}
	local last = #mapWaves
	for i = Raid.From, last - 1 do
		local base = mapWaves[i]
		local wave = { Title = "Raid wave " .. (#waves + 1) .. ": " .. (base.Title or ""), Level = i }
		for _, group in ipairs(base) do
			local g = table.clone(group)
			g.Count = math.max(1, math.ceil(group.Count * Raid.Crowd))
			g.Gap = group.Gap * Raid.GapScale
			table.insert(wave, g)
		end
		table.insert(waves, wave)
	end
	local final = mapWaves[last]
	local title = final.Title or ""
	local boss = { Title = string.find(title, "^FINAL BOSS") and (title:gsub("^FINAL BOSS", "RAID BOSS")) or ("RAID BOSS: " .. title),
		Level = last }
	for _, group in ipairs(final) do
		local g = table.clone(group)
		if g.Enemy == bossName then
			g.Enemy = raidBoss or bossName -- (the raid's own boss takes the map boss's place)
			g.Raid = true -- (RaidService makes it the raid boss)
		else
			g.Count = math.max(1, math.ceil(group.Count * Raid.Crowd))
		end
		table.insert(boss, g)
	end
	table.insert(waves, boss)
	return waves
end

-- the next weekly reward on the track (nil when all are reached)
function Raid.NextMilestone(weeks)
	for _, m in Raid.Milestones do
		if (weeks or 0) < m.At then
			return m
		end
	end
	return nil
end

-- seconds as "11:42"
function Raid.Time(seconds)
	seconds = math.max(0, math.floor(seconds or 0))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

return Raid
