-- All the numbers for the game in one place, so they are easy to change.
local Config = {}

-- The Cursed Forest path. Goblins walk from the first point to the last one.
-- (2026-11-22, phone first: the old loop ran 30+ studs from the hero, so on a phone the wave was never on screen;
-- this one wraps a 36-stud yard round the hero's spawn, so the lanes on three sides are always close)
local ForestPath = {
	Vector3.new(-95, 0, -44), -- start (goblin camp)
	Vector3.new(-24, 0, -44),
	Vector3.new(-24, 0, 10),
	Vector3.new(12, 0, 10),
	Vector3.new(12, 0, -34),
	Vector3.new(52, 0, -34),
	Vector3.new(52, 0, 42),
	Vector3.new(95, 0, 42), -- the magic portal you defend
}
Config.PathWidth = 10

-- the first-wave rescue (RescueService, RescueCue.client): when the Sneak has walked EscapeAt of the path it counts
-- as slipping past and every hero is shown where they can still catch it (heroes run 20; HeroSpeed allows for
-- turns and stairs, Margin is seconds to spare)
Config.Rescue = { EscapeAt = 0.55, HeroSpeed = 16, Margin = 0.8 }
Config.MapSize = Vector2.new(240, 180) -- ground size (X, Z)
Config.OutpostCenter = Vector3.new(0, 0, 1600) -- the hub, far from the battlefield (its own terrain and hills)
-- which hub: "Keep" (the Watch Keep, 2026-11-22, layout in HubLayout.luau) or "Meadow" (the old open meadow)
Config.HubVersion = "Keep"
-- The Trading Plaza (Lemp 2026-12-10, card: "Plaza place plus trade anywhere"): its own place in this game, same
-- code, up to 24 players, no runs (server/Plaza.luau). Made 2026-12-10 in Studio (Asset Manager). 0 = hides the Plaza button.
-- MainPlaceId = the game's start place (0 = look it up at run time).
Config.PlazaPlaceId = 96475754054201
Config.MainPlaceId = 125515071632433
-- the Plaza's look: "Keep" = the Outpost's Keep (until the bazaar models are uploaded), "Bazaar" = its own lantern
-- bazaar with 12 trade stalls (shared/PlazaLayout.luau, Lemp's card 2026-12-10)
Config.PlazaVersion = "Bazaar"

-- the camera at a run's start (src/client/RunCamera.client.luau): degrees down, studs from the hero, and how far above
-- the hero it aims (raised, the hero sits lower on the screen and more of what is ahead shows). Was 42, 20.5, 0;
-- 2026-11-24 the camera trial (reviews/camera/starting_views.png): 32 degrees aimed 3 studs up, in the test build.
Config.RunCamera = { Pitch = 32, Distance = 20.5, AimHeight = 3,
	-- (Lemp 2026-11-26, option C2) while a wall the hero can see is under attack, the camera looks down this many
	-- degrees more, so the pile shows above the wall (a flatter camera hid more of it: reviews/anim/barricade_options),
	-- springing in and out over about TiltTime seconds; WallRange: studs from the hero to the wall
	WallTilt = 8, TiltTime = 0.4, WallRange = 70 }

Config.StartGold = 200
Config.PortalHealth = 100
Config.BreakTime = 20 -- seconds between waves (press "Start wave" to skip)
Config.FirstBreakTime = 35
Config.WaveHealthGrowth = 0.12 -- enemies get 12% more health each wave
Config.WaveBonusGold = 40 -- gold for clearing a wave
Config.Speeds = { 1, 2 } -- the speed button switches between these
-- (blind check 2026-12-18, both judges) the speed button speeds up the whole fight, the hero too: hero cooldowns run
-- on game time (2x speed = cooldowns half as long in real seconds), and the hero walks faster. Walk = how much of
-- the extra speed the walk gets: 0.5 = 1.5x walk at 2x speed, 2x walk at 3x (a full 2x/3x walk overshoots on a
-- phone thumbstick; with the hero's longer reach the hero still keeps pace: autotest "hero keeps up at 2x")
Config.HeroSpeedUp = { Walk = 0.5 }
function Config.HeroWalkScale(speed)
	return 1 + math.max(0, (speed or 1) - 1) * Config.HeroSpeedUp.Walk
end

-- (blind check 2026-12-18, point 7: "the hero's normal waves are flat") a Goblin Captain leads every normal wave
-- from wave FromWave on (no boss in the wave, Campaign and Endless only). Defenders only do TowerShare of their
-- damage to it, a hero (or the hero's own turret, or pet) does full damage: hunting it is the hero's job. Every
-- hero who hit it gets one Boon pick (Config.Boons) when it falls. It is the map's heaviest normal monster with
-- Health x the wave's health growth; it comes Delay seconds into the wave. Leaking it costs Leak portal health.
Config.Captain = { FromWave = 2, Health = 220, TowerShare = 0.3, Delay = 5, Mana = 30, Leak = 6,
	Color = Color3.fromRGB(255, 215, 90) }

-- Boons: the hero grows during a run. One pick of two for each Captain the hero helped beat, shown in the next
-- break (and kept until picked). Gone when the run ends. Max stacks each; Per = what one stack adds.
Config.Boons = {
	{ Id = "Edge", Name = "Sharp Edge", Per = 0.2, Max = 3, Text = "+20% hero damage" },
	{ Id = "Quick", Name = "Quick Hands", Per = 0.12, Max = 3, Text = "Hero cooldowns 12% shorter" },
	{ Id = "Rally", Name = "Rally", Per = 0.15, Max = 3, Radius = 20, Text = "Defenders near you shoot 15% faster" },
	{ Id = "Hunter", Name = "Captain Hunter", Per = 0.4, Max = 3, Text = "+40% damage to Captains and bosses" },
	{ Id = "Bounty", Name = "Bounty", Per = 3, Max = 3, Text = "+3 mana for each monster your hero finishes" },
}

-------------------------------------------------------------------------------
-- Difficulty: picked before wave 1. Harder = tougher goblins, more gems.
-------------------------------------------------------------------------------
Config.Difficulties = {
	{ Id = "Easy", Name = "Easy", Subtitle = "Just vibing. Weak loot", Health = 0.55, Gems = 0.5, Gold = 0.5,
		Color = Color3.fromRGB(90, 200, 110) },
	{ Id = "Normal", Name = "Normal", Subtitle = "The real game", Health = 1, Gems = 1, Gold = 1,
		Color = Color3.fromRGB(240, 190, 70) },
	{ Id = "Hard", Name = "Hard", Subtitle = "Elite monsters and ambushes", Health = 1.45, Gems = 1.8, Gold = 1.5, Unlock = "Normal",
		Color = Color3.fromRGB(230, 80, 80) },
	{ Id = "Insane", Name = "Insane", Subtitle = "More elites, monsters from other lands", Health = 2.3, Gems = 3, Gold = 2.2, Unlock = "Hard",
		Color = Color3.fromRGB(180, 60, 220) },
	{ Id = "Mythic", Name = "Mythic", Subtitle = "Endless tiers. Tap again for the next", Health = 2.6, Gems = 3, Gold = 2.2,
		Unlock = "Insane", Tiers = true, Color = Color3.fromRGB(255, 70, 120) },
}
Config.DefaultDifficulty = "Normal"

-- Mythic Tiers: the endless ladder above Insane (Lemp 2026-11-23: "an ultimate grind"). Tier 1 opens after Insane;
-- winning a Campaign run on a tier opens the next one, for the whole account. Per tier: monsters' health x HealthGrowth
-- (it compounds, so somewhere the wall comes), item level +ItemLevel, rarity luck +Luck, gems and gold a bit more.
Config.Mythic = { HealthGrowth = 1.2, ItemLevel = 8, Luck = 0.5, Gems = 0.25, Gold = 0.15 }

-- Harder difficulties play differently, not only with more health (2026-12-18 blind check, Claude and Codex agreed:
-- "difficulty = HP only, same waves Easy to Mythic 10"). Each one adds its own twists to the map's waves
-- (shared/Twists builds them, GameService spawns them; Campaign and Endless only, the raid and challenges keep theirs):
--   Elite   from wave From, every Every-th monster of the wave's toughest group is an Elite (Config.Elite)
--   Ambush  in these waves the last group jumps out at the middle of the road (a banner says so first)
--   Guests  in these waves monsters from another land join at the end (Config.MapGuests): a new puzzle per map
--   Affixes Mythic only: two rules from Config.MythicAffixes, a different pair on every tier (Twists.Affixes)
-- Hard and Insane lost some plain health for this (1.6 -> 1.45, 2.6 -> 2.3): harder through puzzles, not sponges.
Config.DifficultyTwists = {
	Hard = { Elite = { From = 3, Every = 6 }, Ambush = { 4, 7 } },
	Insane = { Elite = { From = 2, Every = 4 }, Ambush = { 3, 6, 8 }, Guests = { 4, 6, 8, 9 } },
	Mythic = { Elite = { From = 2, Every = 3 }, Ambush = { 3, 6, 8 }, Guests = { 3, 5, 7, 9 }, Affixes = 2 },
}
-- an Elite: tougher, a bit bigger, armored, with a gold health bar shown from the start (readable on a phone before
-- it is hurt) and a better payout. Bosses, Loot Goblins and the rescue Sneak never turn Elite.
Config.Elite = { Health = 2.5, Armor = 3, Size = 1.2, Gold = 3, DropChance = 3, GemChance = 0.5,
	BarColor = Color3.fromRGB(255, 175, 40) }
-- who visits each map on Insane and Mythic (taken in turn), and how many: Count + wave // 2.
-- Each one asks a new question: Shades blink past a choke, Thunder Rocs fly over walls and out of the Flame Cannon's
-- reach, Magma Slimes split, Obsidian Knights shrug off fast small hits. No Veiled guests: the Hex Lantern is
-- Sunken Crypt's only.
Config.MapGuests = {
	CursedForest = { "Shade", "ThunderRoc" },
	MagmaFortress = { "ThunderRoc", "Shade" },
	CrystalCaves = { "ThunderRoc", "MagmaSlime" },
	StormspireCliffs = { "ObsidianKnight", "Shade" },
	SunkenCrypt = { "ThunderRoc", "MagmaSlime" },
}
Config.GuestGroup = { Count = 3, Gap = 0.9, Delay = 2 }
-- Mythic affixes: every tier uses a different pair (10 pairs, then they come round again), shown on the difficulty
-- card before the run ("Tier 4 · Swift + Brood"), so each tier is a new puzzle and the next one is a visible goal.
Config.MythicAffixes = {
	{ Id = "Swift", Name = "Swift", Text = "Monsters run 15% faster", Speed = 1.15 },
	{ Id = "Ironhide", Name = "Ironhide", Text = "Every monster has +3 armor", Armor = 3 },
	{ Id = "Regrowth", Name = "Regrowth", Text = "Monsters heal when nobody hits them for 3 s",
		Regen = { After = 3, PerSecond = 0.03 } },
	{ Id = "Brood", Name = "Brood", Text = "Big monsters burst into 2 Gloomlings",
		Split = { MinHealth = 100, Into = "Gloomling", Count = 2 } },
	{ Id = "Stormfront", Name = "Stormfront", Text = "Thunder Rocs join every wave from wave 3", Flyers = { From = 3, Count = 2 } },
}

-- Leaks (2026-12-18 blind check: "a goblin costs 1 of 100, a boss all 100: all or nothing"). What a monster that
-- reaches the portal costs: its Damage x the difficulty's Scale, and Hurt of that depends on the health it still has
-- (a nearly dead goblin costs less than a fresh one). A boss's cost follows its health all the way (BossHurt = 1),
-- but never less than BossMin: a boss at 30% health costs about 30 on Normal, not the whole portal.
-- Normal's full-health numbers are unchanged; harder difficulties make every leak count more.
Config.Leak = {
	Hurt = 0.5, BossHurt = 1, BossMin = 15,
	Scale = { Easy = 0.5, Normal = 1, Hard = 1.5, Insane = 2, Mythic = 2 },
}
function Config.LeakDamage(stats, healthShare, difficultyId)
	local rules = Config.Leak
	local hurt = stats.Boss and rules.BossHurt or rules.Hurt
	local share = math.clamp(healthShare or 1, 0, 1)
	local damage = (stats.Damage or 0) * (rules.Scale[difficultyId or "Normal"] or 1) * ((1 - hurt) + hurt * share)
	if damage <= 0 then
		return 0
	end
	if stats.Boss then
		damage = math.max(damage, rules.BossMin)
	end
	return math.max(1, math.ceil(damage - 1e-6))
end

-- Calling a wave early (2026-12-18 blind check: no economy choice). Pressing Start wave during a break pays
-- PerSecond mana for every second skipped (Kingdom Rush style). Once every monster of a wave is out (not the last
-- wave), Start wave also calls the next wave on top of the one still running: that counts as skipping the whole
-- break plus Overlap seconds. More mana now, more monsters at once: a real risk. No bonus before wave FromWave (the
-- first build phase is for learning).
Config.EarlyCall = { PerSecond = 1.5, Overlap = 10, FromWave = 2 } -- (1.5, not 2: the Mana Well income defender adds ~19% mana)
function Config.EarlyCallBonus(nextWave, secondsLeft, duringWave)
	local rules = Config.EarlyCall
	if (nextWave or 0) < rules.FromWave then
		return 0
	end
	local seconds = duringWave and (Config.BreakTime + rules.Overlap) or math.max(0, secondsLeft or 0)
	return math.floor(seconds * rules.PerSecond)
end

-- Might ranks: how grand a hero looks, from the Might of the gear it wears (Items.Might). Colours follow the rarities.
-- 6A: every step is small and quiet on its own; together they read "this one is strong" from across the map.
--   Glow   a soft light around the hero       Motes  a few slow sparks rising from the gear
--   Ring   a thin ring of light at the feet   Halo   a thin ring of light over the head
--   Scale  the hero grows a little (1.0 = normal size)
Config.MightRanks = {
	{ Name = "Common", At = 0 },
	{ Name = "Uncommon", At = 60, Glow = true },
	{ Name = "Rare", At = 160, Glow = true, Motes = true },
	{ Name = "Epic", At = 400, Glow = true, Motes = true, Ring = true, Scale = 1.04 },
	{ Name = "Legendary", At = 900, Glow = true, Motes = true, Ring = true, Scale = 1.08 },
	{ Name = "Mythic", At = 1800, Glow = true, Motes = true, Ring = true, Halo = true, Scale = 1.12 },
	{ Name = "Ascendant", At = 4000, Glow = true, Motes = true, Ring = true, Halo = true, Scale = 1.16, Color = Color3.fromRGB(255, 240, 170) },
}
function Config.MightRankOf(might)
	local rank = 1
	for i, r in Config.MightRanks do
		if (might or 0) >= r.At then
			rank = i
		end
	end
	return rank
end

-- a difficulty with its Mythic tier worked in (the plain entry for the others)
function Config.DifficultyFor(id, tier)
	local d = Config.FindById(Config.Difficulties, id) or Config.FindById(Config.Difficulties, Config.DefaultDifficulty)
	if not d.Tiers then
		return d
	end
	tier = math.max(1, math.floor(tier or 1))
	local m = Config.Mythic
	local t = table.clone(d)
	t.Tier = tier
	t.Name = d.Name .. " " .. tier
	t.Health = d.Health * m.HealthGrowth ^ tier
	t.Gems = d.Gems + m.Gems * tier
	t.Gold = d.Gold + m.Gold * tier
	return t
end


-------------------------------------------------------------------------------
-- Modes: the normal 10 waves, Endless, or a challenge with a twist (Short: the map table's card, two lines on a phone)
-------------------------------------------------------------------------------
Config.Modes = {
	{ Id = "Campaign", Name = "Campaign", Text = "10 waves and a boss" },
	{ Id = "Endless", Name = "Endless", Text = "Waves never stop. How far can you get? Best wave goes on the leaderboard",
		Short = "Waves never stop. Beat your best" },
	{ Id = "RangersOnly", Name = "Challenge: Rangers Only", Text = "You can only build Rangers", Challenge = true },
	{ Id = "Pacifist", Name = "Challenge: Hands Off", Text = "Your hero can't attack. Defenders only", Challenge = true,
		Short = "Your hero can't attack" },
	{ Id = "GlassPortal", Name = "Challenge: Glass Portal", Text = "The portal has only 10 health", Challenge = true, PortalHealth = 10 },
	{ Id = "BossRush", Name = "Boss Rush", Text = "Bosses back to back. Win for a big chest (Epic or better)", BossRush = true,
		Short = "Bosses back to back, big chest",
		Waves = {
			{ Title = "The King returns", { Enemy = "GoblinKing", Count = 1, Gap = 1 }, { Enemy = "Brute", Count = 4, Gap = 1.5 } },
			{ Title = "Rock and roll", { Enemy = "MoltenGolem", Count = 1, Gap = 1 }, { Enemy = "ObsidianKnight", Count = 4, Gap = 1.5 } },
			{ Title = "Double trouble", { Enemy = "GoblinKing", Count = 2, Gap = 6 } },
			{ Title = "Hot rocks", { Enemy = "MoltenGolem", Count = 2, Gap = 6 }, { Enemy = "EmberImp", Count = 15, Gap = 0.4 } },
			{ Title = "FINAL: everybody, all at once", { Enemy = "GoblinKing", Count = 2, Gap = 3 }, { Enemy = "MoltenGolem", Count = 2, Gap = 3 } },
		} },	-- the weekly raid for 1-4 players (shared/Raid, RaidService): its map, waves and difficulty come from the week
	{ Id = "Raid", Name = "Raid of the Week", Text = "A hard raid for 1-4 heroes. Break the boss's Seals together", Raid = true,
		Short = "1-4 heroes, a weekly boss, a big chest" },
}
-- hero and pet knockback (Lemp 2026-12-01: "just standing at the entrance and hitting sword ... they can not get past
-- at all"). Heroes help, the defenders are the main defense: a hero spamming hits slows a monster, never stops it.
-- Each push makes the next one ResistPerPush weaker (3 quick pushes: immune), it wears off at RecoverPerSecond; bosses
-- are never pushed (their own staggers are scripted). Checked by test/server (KnockbackHold): a goblin under a
-- Longsword hit every 0.5 s still gains at least 60% of its normal walk.
Config.Knockback = {
	Hit = 1.0, -- a plain weapon hit (was 2.5)
	CrowdHit = 1.6, -- a crowd weapon (5+ targets) hit (was 4)
	ResistPerPush = 0.4,
	RecoverPerSecond = 0.3,
	MaxStuds = 6, -- pushes never stack beyond this
	WalkBelow = 0.4, -- the monster walks again while less than this much push is still settling
	HitStopGap = 0.4, -- seconds after a hit-stop ends before another can start
	MinWalkShare = 0.6, -- the test's bar (see above)
}
Config.ChallengeReward = { Gems = 60, MinRarity = 4 } -- first clear of each challenge on each map: gems + an Epic or better item
Config.EndlessBossEvery = 10

-------------------------------------------------------------------------------
-- Daily quests: 3 new ones every day (UTC midnight)
-------------------------------------------------------------------------------
Config.Quests = {
	{ Id = "Kills", Text = "Defeat %d enemies", Goal = 250, Gold = 200, Gems = 10 },
	{ Id = "Waves", Text = "Clear %d waves", Goal = 15, Gold = 200, Gems = 10 },
	{ Id = "Win", Text = "Win %d run", Goal = 1, Gold = 300, Gems = 15 },
	{ Id = "WinHard", Text = "Win %d run on Hard or Insane", Goal = 1, Gold = 500, Gems = 25 },
	{ Id = "Build", Text = "Build %d defenders", Goal = 20, Gold = 150, Gems = 8 },
	{ Id = "Loot", Text = "Pick up %d items", Goal = 4, Gold = 200, Gems = 10 },
	{ Id = "Upgrade", Text = "Upgrade gear %d times", Goal = 3, Gold = 150, Gems = 10 },
	{ Id = "Boss", Text = "Defeat %d boss", Goal = 1, Gold = 300, Gems = 15 },
	{ Id = "Abilities", Text = "Use hero abilities %d times", Goal = 60, Gold = 150, Gems = 8 },
	{ Id = "LootGoblin", Text = "Catch %d Loot Goblins", Goal = 2, Gold = 250, Gems = 12 },
}
Config.QuestsPerDay = 3

-- codes players can type in the shop (Codes tab). Each works once per player.
-- Put a new one in every update note!
Config.Codes = {
	RELEASE = { Gems = 50, Text = "+50 gems" },
	GOBLINMODE = { Gold = 500, Text = "+500 gold" },
	BAGUETTE = { Gems = 25, Gold = 250, Text = "+25 gems and 250 gold" },
}

-------------------------------------------------------------------------------
-- Pets: hatch from eggs bought with gold (gold can't be bought, only earned).
-- Bonus is a percent that grows 10% per pet level. Evolving doubles it.
-------------------------------------------------------------------------------
-- Rarity 1-6 = Common, Uncommon, Rare, Epic, Legendary, Mythic (Items.Rarities). The Legendary and Mythic pets
-- are the ones to chase: dragons, a unicorn and a phoenix, with tiny chances (Lemp 2026-11-19: "make them ultra
-- rares so people want to farm them"). Picture = art/icons/pet_*.png.
Config.Pets = {
	Slimey = { Name = "Slimey", Rarity = 1, Stat = "GoldFind", Bonus = 5, Color = Color3.fromRGB(110, 220, 110), Shape = "Blob" },
	Leafling = { Name = "Leafling", Rarity = 1, Stat = "Power", Bonus = 3, MoveSlow = true, Color = Color3.fromRGB(90, 170, 70), Shape = "Sprout" },
	Stonepup = { Name = "Stonepup", Rarity = 2, Stat = "Command", Bonus = 4, Color = Color3.fromRGB(140, 130, 120), Shape = "Pup" },
	MossKitten = { Name = "Moss Kitten", Rarity = 2, Stat = "Crit", Bonus = 2, Color = Color3.fromRGB(150, 200, 120), Shape = "Pup" },
	Glowbug = { Name = "Glowbug", Rarity = 3, Stat = "Crit", Bonus = 3, Color = Color3.fromRGB(255, 240, 120), Shape = "Bug" },
	EmberFox = { Name = "Ember Fox", Rarity = 3, Stat = "Engineering", Bonus = 5, Color = Color3.fromRGB(255, 120, 40), Shape = "Pup" },
	CrystalOwl = { Name = "Crystal Owl", Rarity = 3, Stat = "Command", Bonus = 6, Color = Color3.fromRGB(150, 210, 255), Shape = "Bug" },
	MiniGolem = { Name = "Mini Golem", Rarity = 4, Stat = "Command", Bonus = 8, Color = Color3.fromRGB(100, 70, 60), Shape = "Golem" },
	BabyDragon = { Name = "Baby Dragon", Rarity = 5, Stat = "Power", Bonus = 9, MoveBurn = true, Color = Color3.fromRGB(170, 60, 220), Shape = "Dragon" },
	StarUnicorn = { Name = "Star Unicorn", Rarity = 5, Stat = "GoldFind", Bonus = 16, Color = Color3.fromRGB(255, 235, 250), Shape = "Pup" },
	Phoenix = { Name = "Sunfire Phoenix", Rarity = 6, Stat = "Power", Bonus = 14, MoveBurn = true, Color = Color3.fromRGB(255, 150, 40), Shape = "Dragon" },
	VoidDrake = { Name = "Void Drake", Rarity = 6, Stat = "Command", Bonus = 14, Color = Color3.fromRGB(70, 40, 130), Shape = "Dragon" },
}
-- the chances are shown in the game before buying (with a picture of every pet)
-- Gem hatching (Lemp 2026-12-10: paid summons are allowed, "make it better than those games"). GemPrice = the same
-- egg for gems (gems are sold for Robux, so this is a Roblox "paid random item": the exact odds stay on screen before
-- every hatch, and players whose country restricts paid random items (PolicyService) get only the gold price).
-- Pity: PityAt hatches of one egg without a Legendary or better make the next one a sure Legendary or better (the odds
-- on screen switch to that roll). Gold and gem hatches both count, so free players get the same guarantee.
-- No luck potions, no timers, no egg that goes away.
Config.EggPityRarity = 5
Config.Eggs = {
	{ Id = "ForestEgg", Name = "Forest Egg", Price = 600, GemPrice = 30, PityAt = 150, Color = Color3.fromRGB(120, 200, 100),
		Chances = { { "Slimey", 38 }, { "Leafling", 33 }, { "Stonepup", 14 }, { "MossKitten", 8 }, { "Glowbug", 5 },
			{ "MiniGolem", 1.7 }, { "BabyDragon", 0.25 }, { "StarUnicorn", 0.05 } } },
	{ Id = "MagmaEgg", Name = "Magma Egg", Price = 1500, GemPrice = 60, PityAt = 100, Color = Color3.fromRGB(255, 110, 40),
		Chances = { { "Stonepup", 40 }, { "EmberFox", 34 }, { "Glowbug", 15 }, { "MiniGolem", 8.8 }, { "BabyDragon", 2 },
			{ "Phoenix", 0.2 } } },
	{ Id = "CrystalEgg", Name = "Crystal Egg", Price = 4000, GemPrice = 100, PityAt = 60, Color = Color3.fromRGB(150, 210, 255),
		Chances = { { "MossKitten", 40 }, { "CrystalOwl", 36 }, { "MiniGolem", 18 }, { "BabyDragon", 4.6 },
			{ "StarUnicorn", 1 }, { "VoidDrake", 0.4 } } },
}
-- the odds of one hatch: { { kind, percent } } adding up to 100. pity = true: only the Legendary-or-better entries,
-- scaled to 100 (what the pity hatch rolls). The server rolls and the screen shows from this same list.
function Config.EggOdds(egg, pity)
	local list, total = {}, 0
	for _, c in egg.Chances do
		if not pity or Config.Pets[c[1]].Rarity >= Config.EggPityRarity then
			total += c[2]
		end
	end
	for _, c in egg.Chances do
		local sure = not pity or Config.Pets[c[1]].Rarity >= Config.EggPityRarity
		table.insert(list, { c[1], sure and c[2] / total * 100 or 0 })
	end
	return list
end

Config.PetMaxLevel = 10
Config.PetXpPerLevel = 60 -- pet xp per level (pets get 1 xp per enemy defeated)
Config.PetEvolveGold = 2500
Config.PetBagSize = 30

-- Golden and Rainbow pets (Lemp 2026-11-24: "do 1 and 3"): five copies of the same pet always fuse into one of the
-- next tier, never fail, and keep the best level of the five (evolved if any of them was). Five Goldens make a
-- Rainbow. Bonus multiplies the pet's bonus (and the gold it digs up while you are away), Move its fight move,
-- Fetch how fast it trots for loot. Wash = how strongly the colour shows over the painted pet (a Highlight fill:
-- 1 = invisible); Rainbow slowly turns through RainbowHues on each player's own device (PetShine.client.luau).
Config.PetFuseCount = 5
Config.PetTiers = {
	[0] = { Name = "", Bonus = 1, Move = 1, Fetch = 1 },
	{ Name = "Golden", Bonus = 2, Move = 1.25, Fetch = 1.15, Color = Color3.fromRGB(255, 196, 60), Wash = 0.68 },
	{ Name = "Rainbow", Bonus = 4, Move = 1.5, Fetch = 1.3, Color = Color3.fromRGB(255, 140, 220), Wash = 0.72 },
}
Config.RainbowHues = { Color3.fromRGB(255, 110, 110), Color3.fromRGB(255, 200, 80), Color3.fromRGB(120, 230, 120),
	Color3.fromRGB(90, 190, 255), Color3.fromRGB(200, 130, 255) }
Config.RainbowSeconds = 8 -- one slow turn through the hues (6A: an effect you can name is too strong)

-- Pet Dust: a spare pet recycles into Dust (by rarity, x5 for a Golden, x25 for a Rainbow, so a fused pet is worth
-- exactly its five or twenty-five copies). Dust buys a pet of your choice in the Pet Index. It is earned only, never
-- sold for Robux or gems (no paid luck). Prices are about 2.5x what the pet costs on average from its best egg
-- (scratch math 2026-11-24: one Dust is worth about 250-450 gold of eggs), so hatching stays the faster way and Dust
-- is the safety net that ends bad luck. PetDustFoundOnly = true would sell only kinds already in your Index.
Config.PetDust = { 1, 2, 5, 15, 50, 150 }
Config.PetDustPrice = {
	Slimey = 15, Leafling = 15, Stonepup = 30, MossKitten = 60, Glowbug = 80, EmberFox = 40, CrystalOwl = 90,
	MiniGolem = 150, BabyDragon = 600, StarUnicorn = 3500, Phoenix = 6000, VoidDrake = 8000,
}
Config.PetDustFoundOnly = false

-- the tier of a pet (0 normal, 1 Golden, 2 Rainbow) and its numbers
function Config.PetTierOf(pet)
	local tier = type(pet) == "table" and tonumber(pet.tier) or 0
	return Config.PetTiers[tier] or Config.PetTiers[0], Config.PetTiers[tier] and tier or 0
end
-- the name with its tier in front: "Golden Slimey"
function Config.PetNameOf(pet)
	local tier = Config.PetTierOf(pet)
	local info = Config.Pets[pet.kind]
	return (pet.starlit and "Starlit " or "") .. (tier.Name ~= "" and (tier.Name .. " ") or "")
		.. (info and info.Name or tostring(pet.kind))
end
-- the pet's bonus in percent: +10% per level, x2 evolved, x the tier's Bonus
function Config.PetBonusValue(pet)
	local info = Config.Pets[pet.kind]
	if not info then
		return 0
	end
	return info.Bonus * (1 + 0.1 * ((pet.level or 1) - 1)) * (pet.evolved and 2 or 1) * Config.PetTierOf(pet).Bonus
end
-- the Dust a pet recycles into
function Config.PetDustOf(pet)
	local info = Config.Pets[pet.kind]
	local _, tier = Config.PetTierOf(pet)
	return (Config.PetDust[info and info.Rarity or 1] or 1) * Config.PetFuseCount ^ tier
		* (pet.starlit and Config.StarlitDustTimes or 1)
end

-- Starlit (the Collection Book's ultra-rare form, Lemp 2026-12-10 "ultra rares"): any hatch has this exact chance
-- to come out Starlit, on top of the egg's odds (shown on every egg). A Starlit pet looks different (a faint
-- star shimmer, PetShine) but is NOT stronger: power stays earned, so a paid hatch never buys strength.
-- Starlit pets are never used up by fusing (Fuse all skips them) and recycle for StarlitDustTimes the Dust.
Config.StarlitChance = 1 / 400
Config.StarlitDustTimes = 40

-- Pet team: up to three pets walk with the hero. Slot 2 and 3 open with the level of your best hero.
-- The first pet is the LEAD: full bonus, and it does its move in a fight. Helpers give half their bonus.
-- Every pet of the team fetches loot (Config.PetCarry) and learns from kills.
Config.PetTeamLevels = { 1, 10, 25 }
Config.PetHelperBonus = 0.5

-- Pet Index: the first time you hatch each kind of pet pays a reward, by its rarity. Milestones pay extra.
Config.PetIndexGold = { 100, 200, 500, 1500, 5000, 15000 }
Config.PetIndexGems = { 5, 10, 20, 40, 100, 250 }
Config.PetIndexMilestones = { { At = 4, Gold = 500 }, { At = 8, Gold = 2500 }, { At = 12, Gold = 12000, Gems = 300 } }

-- What the equipped pet does in a fight, picked by its bonus stat (server: PetMoves.luau, looks: PetFollow.client.luau).
-- 6A: rare and small, no button needed. Every = seconds between moves (game time). Numbers grow 10% per pet level
-- and x1.5 when evolved; evolved pets also move a third more often. Damage scales like the hero's own hits.
Config.PetMoves = {
	Power = { Name = "Pounce", Text = "Pounces on nearby enemies", Every = 5, Range = 22, Damage = 10 },
	Command = { Name = "Rally", Text = "Boosts a nearby defender's damage", Every = 8, Range = 30, Boost = 0.15, Time = 4 },
	Engineering = { Name = "Spark", Text = "Makes a nearby defender shoot faster", Every = 8, Range = 30, Speed = 0.2, Time = 4 },
	Crit = { Name = "Mark", Text = "Marks an enemy for a sure crit", Every = 6, Range = 26 },
	GoldFind = { Name = "Dig", Text = "Digs up mana for the team", Every = 20, Mana = 4 },
}
Config.PetEvolvedEvery = 0.75 -- evolved pets wait only 75% as long between moves

-- Every pet also fetches loot from the ground: it trots over, grabs it and brings it to its hero.
-- By pet rarity (1 Common ... 6 Mythic). A pet in Config.Pets can override any of these with its own `Carry = { ... }`.
--   Gems          picks up gems
--   MaxItemRarity the best gear rarity it may pick up (6 = everything); better gear you fetch yourself
--   Range         how far from the hero it looks (studs)
--   Speed         how fast it trots there and back (studs per second)
--   Carry         drops per trip (lying close together)
--   Rest          seconds between trips
-- Evolved pets: 25% faster, one more per trip, rest 25% shorter.
-- The Auto Collect pass (Lemp 2026-11-23: "pets fetch twice as fast, from the whole map"): Config.PetCarryPass.
-- It sells time, not loot: the same drops, only sooner. (An owner without any pet gets the loot at once, as before.)
Config.PetCarryPass = { Speed = 2, Rest = 0.5, Range = 2000 }
Config.PetCarry = {
	{ Gems = true, MaxItemRarity = 2, Range = 18, Speed = 8, Carry = 1, Rest = 3 },
	{ Gems = true, MaxItemRarity = 3, Range = 22, Speed = 9, Carry = 1, Rest = 2.6 },
	{ Gems = true, MaxItemRarity = 4, Range = 26, Speed = 11, Carry = 2, Rest = 2.2 },
	{ Gems = true, MaxItemRarity = 5, Range = 30, Speed = 13, Carry = 2, Rest = 1.8 },
	{ Gems = true, MaxItemRarity = 6, Range = 36, Speed = 15, Carry = 3, Rest = 1.4 },
	{ Gems = true, MaxItemRarity = 6, Range = 44, Speed = 18, Carry = 4, Rest = 1 },
}
function Config.PetCarryOf(kind, evolved, pass, tier)
	local info = Config.Pets[kind]
	if not info then
		return nil
	end
	local carry = table.clone(Config.PetCarry[info.Rarity] or Config.PetCarry[1])
	for k, v in info.Carry or {} do
		carry[k] = v
	end
	if evolved then
		carry.Speed *= 1.25
		carry.Carry += 1
		carry.Rest *= 0.75
	end
	-- Golden and Rainbow pets trot faster and rest less (tier = 0, 1 or 2)
	local fetch = (Config.PetTiers[tier or 0] or Config.PetTiers[0]).Fetch
	carry.Speed *= fetch
	carry.Rest /= fetch
	if pass then
		carry.Speed *= Config.PetCarryPass.Speed
		carry.Rest *= Config.PetCarryPass.Rest
		carry.Range = Config.PetCarryPass.Range
		carry.Pass = true
	end
	return carry
end

-------------------------------------------------------------------------------
-- Rebirth and Ascension (for heroes at the level cap)
-------------------------------------------------------------------------------
Config.RebirthBonus = 10 -- +10% xp and gold per rebirth, forever
Config.AscensionXp = 2500 -- xp for one Ascension Point after the level cap
Config.AscensionPerks = {
	{ Id = "Power", Name = "Hero damage", Per = 1 },
	{ Id = "Command", Name = "Defender damage", Per = 1 },
	{ Id = "GoldFind", Name = "Gold find", Per = 2 },
	{ Id = "Crit", Name = "Crit chance", Per = 0.5 },
}

-------------------------------------------------------------------------------
-- Enemies (the Goblin tribe)
-- Gems = how many gems it drops (gems are saved and buy things in the shop)
-- GemChance = chance it drops them at all
-------------------------------------------------------------------------------
Config.Enemies = {
	Goblin = {
		DisplayName = "Goblin",
		Health = 30, Speed = 9, Damage = 1, Gold = 4, Xp = 2, Gems = 1, GemChance = 0.03,
		Color = Color3.fromRGB(90, 160, 60), Size = 3,
	},
	-- the first-wave rescue (RescueService): slips out past the first Ranger's reach, too tough for one Ranger,
	-- slow enough for a hero to catch. Caught: a handful of gems. Missed: a small, recoverable hit on the portal.
	Sneak = {
		DisplayName = "Goblin Sneak", Rescue = true, DropChance = 0.25,
		Health = 60, Speed = 12, Damage = 8, Gold = 15, Xp = 12, Gems = 5, GemChance = 1,
		Color = Color3.fromRGB(230, 150, 60), Size = 2.5,
	},
	Runner = {
		DisplayName = "Goblin Speedrunner",
		Health = 18, Speed = 16, Damage = 1, Gold = 3, Xp = 2, Gems = 1, GemChance = 0.03,
		Color = Color3.fromRGB(190, 200, 70), Size = 2.4,
	},
	Brute = {
		DisplayName = "Absolute Unit",
		Health = 160, Speed = 6, Damage = 5, Gold = 15, Xp = 8, Gems = 2, GemChance = 0.35,
		Color = Color3.fromRGB(50, 100, 40), Size = 4.5,
	},
	LootGoblin = {
		DisplayName = "Loot Goblin",
		Health = 70, Speed = 13, Damage = 0, Gold = 60, Xp = 10, Gems = 12, GemChance = 1,
		Color = Color3.fromRGB(255, 200, 50), Size = 2.6, Loot = true,
	},
	-- Magma Fortress
	EmberImp = {
		DisplayName = "Ember Imp", Look = "Imp", FireImmune = true, DropChance = 0.018,
		Health = 22, Speed = 15, Damage = 1, Gold = 4, Xp = 2, Gems = 1, GemChance = 0.03,
		Color = Color3.fromRGB(255, 120, 40), Size = 2.4,
	},
	ObsidianKnight = {
		DisplayName = "Obsidian Knight", Look = "Knight", Armor = 6, DropChance = 0.08,
		Health = 120, Speed = 6.5, Damage = 4, Gold = 14, Xp = 7, Gems = 2, GemChance = 0.3,
		Color = Color3.fromRGB(70, 62, 85), Size = 4,
	},
	MagmaSlime = {
		DisplayName = "Magma Slime", Look = "Slime", FireImmune = true, SplitInto = "SlimeBit", SplitCount = 2, DropChance = 0.03,
		Health = 70, Speed = 8, Damage = 2, Gold = 8, Xp = 4, Gems = 1, GemChance = 0.08,
		Color = Color3.fromRGB(255, 90, 30), Size = 3.5,
	},
	SlimeBit = {
		DisplayName = "Slime Bit", Look = "Slime", FireImmune = true, DropChance = 0,
		Health = 20, Speed = 11, Damage = 1, Gold = 2, Xp = 1,
		Color = Color3.fromRGB(255, 140, 60), Size = 1.8,
	},
	MoltenGolem = {
		DisplayName = "Molten Golem", Look = "Golem", Model = "boss_molten_golem", Armor = 10, FireImmune = true, DropChance = 0,
		-- two jobs (BossService), the telegraphed opening: every Every seconds (First after he appears) he stops and
		-- heats up for Heat seconds, then his core is open for Open seconds: no armor, Weak x damage from everyone,
		-- and he walks at Walk x speed. Heroes rush in while the defenders hold the lane.
		Vent = { First = 9, Every = 16, Heat = 2, Open = 4.5, Weak = 1.5, Walk = 0.5 },
		-- phase two (below Below of his health): every Every seconds he throws Rocks magma rocks at the nearest
		-- defenders within Range. A ring shows where each lands; a hero standing in it when it lands blocks it (takes
		-- BlockDamage). Unblocked, the rock jams that defender for Stun seconds. Two rocks need two places at once:
		-- a solo hero blocks the one that matters most, a team splits up.
		Throw = { Below = 0.5, First = 2, Every = 12, Rocks = 2, Range = 50, Windup = 0.8, Fly = 1.8, Radius = 5,
			Stun = 5, BlockDamage = 15 },
		Phase2 = "The Golem cracks open and starts throwing magma! Stand in the circle to block a rock",
		Health = 3000, Speed = 3.5, Damage = 100, Gold = 300, Xp = 140, Gems = 50, GemChance = 1,
		Color = Color3.fromRGB(90, 50, 40), Size = 8, Boss = true,
	},
	-- Crystal Caves: shadow creatures
	Gloomling = {
		DisplayName = "Gloomling", Look = "Shade", DropChance = 0.01,
		Health = 12, Speed = 13, Damage = 1, Gold = 2, Xp = 1, Gems = 1, GemChance = 0.02,
		Color = Color3.fromRGB(70, 50, 110), Size = 1.8,
	},
	Shade = {
		DisplayName = "Shade", Look = "Shade", Blink = { Every = 4, Distance = 14 }, DropChance = 0.03,
		Health = 45, Speed = 8, Damage = 2, Gold = 6, Xp = 3, Gems = 1, GemChance = 0.06,
		Color = Color3.fromRGB(40, 30, 70), Size = 3,
	},
	CrystalBrute = {
		DisplayName = "Crystal Brute", Look = "Golem", Armor = 5, DropChance = 0.08,
		Health = 150, Speed = 6, Damage = 4, Gold = 14, Xp = 7, Gems = 2, GemChance = 0.3,
		Color = Color3.fromRGB(120, 200, 230), Size = 4.2,
	},
	ShadowQueen = {
		DisplayName = "Shadow Queen", Look = "Shade", Model = "boss_shadow_queen", Boss = true, DropChance = 0,
		Blink = { Every = 6, Distance = 18 }, Summon = { Every = 7, Enemy = "Gloomling", Count = 4 },
		-- two jobs (BossService), the defender jam you clear somewhere else: every Every seconds (First after she
		-- appears) she binds the nearest defender within Range with a shadow chain. The chain is held by a Shadow
		-- Anchor standing between her and the defender; it breaks after Hits hero hits (any hero, any attack; the
		-- defenders can't hit it). Then the defender is free and she staggers back Knock studs and takes Weak x
		-- damage for WeakTime seconds. Unanswered, the defender stays jammed for Hold seconds.
		-- Phase two (below Below of her health): she binds Phase2Binds defenders at once, every Phase2Every seconds.
		Bind = { First = 8, Every = 17, Range = 50, Hold = 10, Hits = 4, Knock = 5, Weak = 1.5, WeakTime = 3.5,
			Below = 0.5, Phase2Binds = 2, Phase2Every = 14 },
		Phase2 = "The Shadow Queen binds two defenders at once now! Break both anchors",
		Health = 2800, Speed = 4.5, Damage = 100, Gold = 300, Xp = 150, Gems = 55, GemChance = 1,
		Color = Color3.fromRGB(120, 40, 160), Size = 6.5,
	},
	-- the Shadow Queen's anchor (BossService): stands where she puts it, holds her chain on a defender, breaks after
	-- her Bind.Hits hero hits (its health counts hits). Defenders can't hit it; it doesn't count as an enemy of the wave.
	ShadowAnchor = {
		DisplayName = "Shadow Anchor", Look = "Shade", Ward = true, DropChance = 0,
		Health = 4, Speed = 0, Damage = 0, Gold = 0, Xp = 0,
		Color = Color3.fromRGB(150, 70, 210), Size = 2.6,
	},
	-- the raid boss's Seals (RaidService, shared/Raid Seals): like the anchor, only hero hits count, defenders can't
	-- aim at them. Their own stone (OwnModel, art/tripo/items.py raid_seal) shows once uploaded; until then the anchor's look.
	RaidSeal = {
		DisplayName = "Raid Seal", Look = "Shade", OwnModel = "raid_seal", Ward = true, DropChance = 0,
		Health = 6, Speed = 0, Damage = 0, Gold = 0, Xp = 0,
		Color = Color3.fromRGB(255, 205, 90), Size = 2.8,
	},
	-- Stormspire Cliffs (map 4): cliff goblins, ogres that shrug off arrows, Thunder Rocs that fly over walls.
	-- Flying = rides Config.Flying.Height over the road: walls on the path don't stop it and the Flame Cannon can't
	-- reach it (Config.Flying.GroundOnly); everything else, heroes too, hits it as usual.
	CliffGoblin = {
		DisplayName = "Cliff Goblin", Look = "Goblin", DropChance = 0.018,
		Health = 30, Speed = 11, Damage = 1, Gold = 3, Xp = 2, Gems = 1, GemChance = 0.03,
		Color = Color3.fromRGB(120, 150, 200), Size = 2.6,
	},
	CliffOgre = {
		DisplayName = "Cliff Ogre", Model = "cliff_ogre", Armor = 4, DropChance = 0.09,
		Health = 220, Speed = 5.5, Damage = 5, Gold = 16, Xp = 9, Gems = 2, GemChance = 0.35,
		Color = Color3.fromRGB(150, 140, 120), Size = 4.6,
	},
	ThunderRoc = {
		DisplayName = "Thunder Roc", Model = "thunder_roc", Flying = true, DropChance = 0.04,
		Health = 70, Speed = 12, Damage = 2, Gold = 8, Xp = 4, Gems = 1, GemChance = 0.1,
		Color = Color3.fromRGB(110, 140, 220), Size = 3.2,
	},
	-- the map's boss: a Roc twice the size. Two jobs (BossService): lightning bolts at the nearest defenders, a ring
	-- shows where each lands and a hero standing in it blocks it (Throw, from the start), and young Rocs that join
	-- the flight (Summon). It flies, so walls on the path never hold it.
	StormRoc = {
		DisplayName = "Storm Roc", Model = "thunder_roc", Flying = true, Boss = true, DropChance = 0,
		Throw = { Below = 1.01, First = 5, Every = 11, Rocks = 2, Range = 50, Windup = 1.2, Fly = 0.5, Radius = 5,
			Stun = 5, BlockDamage = 15, Say = "The Storm Roc calls lightning on your %s! Stand in the circle to block it",
			Short = "Lightning incoming: stand in the circle!", Color = Color3.fromRGB(150, 200, 255) },
		Summon = { Every = 14, Enemy = "ThunderRoc", Count = 2 },
		Health = 3200, Speed = 4.5, Damage = 100, Gold = 320, Xp = 160, Gems = 60, GemChance = 1,
		Color = Color3.fromRGB(90, 110, 200), Size = 7,
	},
	-- Sunken Crypt (map 5): skeletons, and Veiled ones defenders can't see until a Hex Lantern lights them up
	-- (Veil: see-through and skipped by every defender outside a lantern's light; heroes always see the shimmer and
	-- can hit them; a hit shows them for Config.Veil.HitShow seconds)
	CryptSkeleton = {
		DisplayName = "Crypt Skeleton", Model = "crypt_skeleton", DropChance = 0.02,
		Health = 40, Speed = 10, Damage = 1, Gold = 4, Xp = 2, Gems = 1, GemChance = 0.04,
		Color = Color3.fromRGB(210, 205, 185), Size = 2.8,
	},
	VeiledSkeleton = {
		DisplayName = "Veiled Skeleton", Model = "crypt_skeleton", Veil = true, DropChance = 0.04,
		Health = 55, Speed = 10, Damage = 2, Gold = 7, Xp = 3, Gems = 1, GemChance = 0.08,
		Color = Color3.fromRGB(150, 230, 220), Size = 2.8,
	},
	-- the crypt's boss: a skeleton king. Two jobs: his charge at a defender that heroes break (Charge, the Goblin
	-- King's rules), and Veiled Skeletons he raises round him (Summon), so a lantern near his road matters
	BoneKing = {
		DisplayName = "Bone King", Model = "crypt_skeleton", Boss = true, DropChance = 0,
		Charge = { First = 7, Every = 15, Windup = 6, Range = 45, BreakHits = 3, Knock = 6, Weak = 1.5, WeakTime = 3.5, Stun = 6 },
		Summon = { Every = 11, Enemy = "VeiledSkeleton", Count = 3 },
		Phase2 = "The Bone King is angry! More of his veiled guard rise",
		Health = 2600, Speed = 4, Damage = 100, Gold = 340, Xp = 170, Gems = 65, GemChance = 1,
		Color = Color3.fromRGB(230, 220, 190), Size = 7,
	},
	-- the Outpost's training knight (EnemyService.SpawnDummy): armored like an Obsidian Knight, stands still, never
	-- falls. Hit it to see what a weapon does (the King's Cleaver cracks its armor) before the next run.
	TrainingKnight = {
		-- (2026-12-16, Lemp: "a weird looking thing next to the smithy": it wore the Obsidian Knight tinted tan. Now its
		-- own Tripo prop, a straw practice dummy in a helmet and breastplate; Size 2.6 draws it about 6.7 studs tall,
		-- a head over a player, instead of 9.5)
		DisplayName = "Training Knight", Look = "Knight", Model = "hub_training_dummy", Dummy = true, Armor = 6,
		DropChance = 0, Health = 400, Speed = 0, Damage = 0, Gold = 0, Xp = 0,
		Color = Color3.fromRGB(190, 160, 110), Size = 2.6,
	},
	GoblinKing = {
		DisplayName = "Goblin King", Model = "boss_goblin_king", -- its own image-to-3D model (art/ref3d)
		-- two jobs (BossService): every Every seconds (First after he appears) he winds up a charge at the nearest
		-- defender within Range. BreakHits hero hits during the Windup break it: he staggers back Knock studs and takes
		-- Weak x damage for WeakTime seconds. Unanswered, the charge jams that defender for Stun seconds.
		Charge = { First = 7, Every = 14, Windup = 6, Range = 45, BreakHits = 3, Knock = 6, Weak = 1.5, WeakTime = 3.5, Stun = 6 },
		Phase2 = "The Goblin King is enraged! Watch for his slams",
		Health = 2600, Speed = 4, Damage = 100, Gold = 250, Xp = 100, Gems = 40, GemChance = 1,
		Color = Color3.fromRGB(120, 60, 140), Size = 7, Boss = true,
	},
}

-- The Raid of the Week's own bosses (shared/Raid Rotation; Lemp 2026-12-16 picked "brand-new raid bosses"). Each
-- has its own model (OwnModel, made in Tripo: art/tripo/items.py "raid_*") and its own mix of two-job attacks. Until
-- its model is uploaded it wears its map boss's model (Model), so the raid always plays. RaidService gives it the
-- Seals and Raid.BossHealth on top.
do
	local function raidBoss(base, changes)
		local t = table.clone(Config.Enemies[base])
		for k, v in changes do
			t[k] = v
		end
		t.RaidBoss = true
		t.DropChance = 0
		return t
	end
	-- Cursed Forest: a warlord who charges defenders and calls in Absolute Units
	Config.Enemies.GoblinWarlord = raidBoss("GoblinKing", { DisplayName = "Grubnak the Warlord", OwnModel = "raid_goblin_warlord",
		Summon = { Every = 13, Enemy = "Brute", Count = 2 }, Size = 8,
		Phase2 = "Grubnak is furious! More charges, more brutes" })
	-- Magma Fortress: the vent opening, three magma rocks at once, and knights from the forge
	Config.Enemies.ForgeColossus = raidBoss("MoltenGolem", { DisplayName = "The Forge Colossus", OwnModel = "raid_forge_colossus",
		Throw = { Below = 0.5, First = 2, Every = 12, Rocks = 3, Range = 55, Windup = 0.9, Fly = 1.8, Radius = 5, Stun = 5,
			BlockDamage = 15, Say = "The Colossus hurls molten iron at your %s! Stand in the circles to block it",
			Short = "Molten iron: stand in the circles!" },
		Summon = { Every = 16, Enemy = "ObsidianKnight", Count = 2 }, Size = 9,
		Phase2 = "The Forge Colossus cracks open: three rocks at a time now!" })
	-- Crystal Caves: chains held by anchors, crystal shards to block, and it blinks ahead
	Config.Enemies.PrismMatriarch = raidBoss("ShadowQueen", { DisplayName = "The Prism Matriarch", OwnModel = "raid_prism_matriarch",
		Throw = { Below = 0.5, First = 3, Every = 13, Rocks = 2, Range = 50, Windup = 1, Fly = 1.2, Radius = 5, Stun = 4,
			BlockDamage = 12, Say = "The Matriarch fires crystal shards at your %s! Stand in the circle to block them",
			Short = "Crystal shards: stand in the circle!", Color = Color3.fromRGB(150, 220, 255) },
		Summon = { Every = 9, Enemy = "Gloomling", Count = 5 }, Size = 9, -- (x1.2: the blind check, 2026-12-18)
		Phase2 = "The Prism Matriarch splits the light: chains and shards together!" })
	-- Stormspire Cliffs: a flyer that charges from the air, three lightning bolts, young Rocs
	Config.Enemies.TempestWyrm = raidBoss("StormRoc", { DisplayName = "The Tempest Wyrm", OwnModel = "raid_tempest_wyrm",
		Throw = { Below = 1.01, First = 5, Every = 11, Rocks = 3, Range = 55, Windup = 1.2, Fly = 0.5, Radius = 5, Stun = 5,
			BlockDamage = 15, Say = "The Tempest Wyrm calls lightning on your %s! Stand in the circles to block it",
			Short = "Lightning: stand in the circles!", Color = Color3.fromRGB(150, 200, 255) },
		Charge = { First = 9, Every = 16, Windup = 6, Range = 45, BreakHits = 3, Knock = 6, Weak = 1.5, WeakTime = 3.5, Stun = 6 },
		Size = 10.4, Phase2 = "The Tempest Wyrm dives lower! Break its charges" }) -- (x1.3: thin from the side)
	-- Sunken Crypt: charges, chains held by anchors, and Veiled Skeletons (bring a Hex Lantern)
	Config.Enemies.BoneTyrant = raidBoss("BoneKing", { DisplayName = "The Bone Tyrant", OwnModel = "raid_bone_tyrant",
		Bind = { First = 10, Every = 18, Range = 50, Hold = 10, Hits = 4, Knock = 5, Weak = 1.5, WeakTime = 3.5,
			Below = 0.5, Phase2Binds = 2, Phase2Every = 15 },
		Size = 9.2, Phase2 = "The Bone Tyrant binds two defenders at once! Break both anchors" }) -- (x1.15: small beside the others)
end

-------------------------------------------------------------------------------
-- Waves: each wave is a list of groups that come one after another.
-- Count = how many, Gap = seconds between each one.
-------------------------------------------------------------------------------
-- Delay = seconds before the group starts; StartCorner = the group appears at that corner of the path, not the start.
local ForestWaves = {
	-- the first-wave rescue: slow goblins the first Ranger can watch and shoot, then a Sneak that comes out of the
	-- woods past the keep hill (corner 5) and runs for the portal, then a few more slow ones
	{ Title = "The tutorial nobody asked for",
		{ Enemy = "Goblin", Count = 5, Gap = 1.6 }, { Enemy = "Sneak", Count = 1, Gap = 1, Delay = 6, StartCorner = 5 },
		{ Enemy = "Goblin", Count = 3, Gap = 1.6 } },
	{ Title = "They brought friends",
		{ Enemy = "Goblin", Count = 14, Gap = 0.9 } },
	{ Title = "Any% portal speedrun",
		{ Enemy = "Goblin", Count = 10, Gap = 0.9 }, { Enemy = "Runner", Count = 6, Gap = 0.6 }, { Enemy = "LootGoblin", Count = 1, Gap = 1 } },
	{ Title = "Chonky boys incoming",
		{ Enemy = "Goblin", Count = 15, Gap = 0.8 }, { Enemy = "Brute", Count = 2, Gap = 3 } },
	{ Title = "Gotta go fast",
		{ Enemy = "Runner", Count = 14, Gap = 0.45 }, { Enemy = "Goblin", Count = 10, Gap = 0.8 } },
	{ Title = "Goblin mode: activated",
		{ Enemy = "Goblin", Count = 20, Gap = 0.6 }, { Enemy = "LootGoblin", Count = 1, Gap = 1 }, { Enemy = "Brute", Count = 4, Gap = 2.5 } },
	{ Title = "The group chat got leaked",
		{ Enemy = "Runner", Count = 16, Gap = 0.4 }, { Enemy = "Goblin", Count = 16, Gap = 0.5 }, { Enemy = "Brute", Count = 3, Gap = 2 } },
	{ Title = "Gym day for goblins",
		{ Enemy = "Brute", Count = 8, Gap = 2 }, { Enemy = "Goblin", Count = 20, Gap = 0.5 } },
	{ Title = "The goblins have unionized",
		{ Enemy = "Goblin", Count = 25, Gap = 0.4 }, { Enemy = "Runner", Count = 15, Gap = 0.35 }, { Enemy = "LootGoblin", Count = 2, Gap = 1 }, { Enemy = "Brute", Count = 6, Gap = 1.5 } },
	{ Title = "FINAL BOSS: the Goblin King",
		{ Enemy = "Goblin", Count = 10, Gap = 0.5 }, { Enemy = "GoblinKing", Count = 1, Gap = 2 }, { Enemy = "Brute", Count = 5, Gap = 1.5 } },
}

local MagmaWaves = {
	{ Title = "Spicy start",
		{ Enemy = "EmberImp", Count = 10, Gap = 1 } },
	{ Title = "Slime time",
		{ Enemy = "EmberImp", Count = 12, Gap = 0.8 }, { Enemy = "MagmaSlime", Count = 3, Gap = 2 } },
	{ Title = "Knights in shiny armor (not shiny)",
		{ Enemy = "ObsidianKnight", Count = 3, Gap = 3 }, { Enemy = "EmberImp", Count = 12, Gap = 0.7 } },
	{ Title = "The floor is lava. For real",
		{ Enemy = "MagmaSlime", Count = 8, Gap = 1.5 }, { Enemy = "LootGoblin", Count = 1, Gap = 1 } },
	{ Title = "Somebody turn on the AC",
		{ Enemy = "EmberImp", Count = 20, Gap = 0.4 }, { Enemy = "ObsidianKnight", Count = 4, Gap = 2.5 } },
	{ Title = "Heavy metal",
		{ Enemy = "MagmaSlime", Count = 10, Gap = 1.2 }, { Enemy = "ObsidianKnight", Count = 5, Gap = 2 } },
	{ Title = "Lava lamp party",
		{ Enemy = "EmberImp", Count = 25, Gap = 0.35 }, { Enemy = "MagmaSlime", Count = 6, Gap = 1.2 }, { Enemy = "LootGoblin", Count = 1, Gap = 1 } },
	{ Title = "Tin can army",
		{ Enemy = "ObsidianKnight", Count = 10, Gap = 1.6 }, { Enemy = "EmberImp", Count = 15, Gap = 0.5 } },
	{ Title = "Hot take incoming",
		{ Enemy = "MagmaSlime", Count = 14, Gap = 0.9 }, { Enemy = "ObsidianKnight", Count = 8, Gap = 1.4 }, { Enemy = "EmberImp", Count = 20, Gap = 0.35 } },
	{ Title = "FINAL BOSS: the Molten Golem",
		{ Enemy = "EmberImp", Count = 12, Gap = 0.5 }, { Enemy = "MoltenGolem", Count = 1, Gap = 2 }, { Enemy = "ObsidianKnight", Count = 6, Gap = 1.5 } },
}

local CaveWaves = {
	{ Title = "Something is in the dark", { Enemy = "Gloomling", Count = 20, Gap = 0.5 } },
	{ Title = "Now you see me", { Enemy = "Shade", Count = 8, Gap = 1.2 }, { Enemy = "Gloomling", Count = 15, Gap = 0.4 } },
	{ Title = "Crystal clear threat", { Enemy = "CrystalBrute", Count = 3, Gap = 3 }, { Enemy = "Gloomling", Count = 25, Gap = 0.35 } },
	{ Title = "Who turned off the lights", { Enemy = "Shade", Count = 14, Gap = 0.9 }, { Enemy = "LootGoblin", Count = 1, Gap = 1 } },
	{ Title = "Swarm season", { Enemy = "Gloomling", Count = 50, Gap = 0.2 } },
	{ Title = "Rock solid", { Enemy = "CrystalBrute", Count = 7, Gap = 2 }, { Enemy = "Shade", Count = 10, Gap = 0.8 } },
	{ Title = "Teleport spam", { Enemy = "Shade", Count = 22, Gap = 0.6 }, { Enemy = "Gloomling", Count = 25, Gap = 0.25 } },
	{ Title = "Crystal crowd", { Enemy = "CrystalBrute", Count = 10, Gap = 1.4 }, { Enemy = "LootGoblin", Count = 1, Gap = 1 } },
	{ Title = "Everything, everywhere", { Enemy = "Gloomling", Count = 60, Gap = 0.15 }, { Enemy = "Shade", Count = 16, Gap = 0.6 },
		{ Enemy = "CrystalBrute", Count = 6, Gap = 1.2 } },
	{ Title = "FINAL BOSS: the Shadow Queen", { Enemy = "Shade", Count = 10, Gap = 0.6 }, { Enemy = "ShadowQueen", Count = 1, Gap = 2 },
		{ Enemy = "CrystalBrute", Count = 5, Gap = 1.5 } },
}

-- (Road = 2: the group comes down the north pass, the map's second road, at the same time as the groups on the cliff
-- road; the first two waves teach the cliff road alone, wave 3 opens the pass)
local StormWaves = {
	{ Title = "Windy with a chance of goblins", { Enemy = "CliffGoblin", Count = 12, Gap = 0.9 } },
	{ Title = "Birds aren't real (these are)", { Enemy = "CliffGoblin", Count = 10, Gap = 0.8 }, { Enemy = "ThunderRoc", Count = 4, Gap = 1.6 } },
	{ Title = "Ogre-whelming", { Enemy = "CliffOgre", Count = 3, Gap = 3 }, { Enemy = "CliffGoblin", Count = 14, Gap = 0.6, Road = 2 } },
	{ Title = "Look up", { Enemy = "ThunderRoc", Count = 10, Gap = 1, Road = 2 }, { Enemy = "LootGoblin", Count = 1, Gap = 1 } },
	{ Title = "Rush hour on the north pass", { Enemy = "Runner", Count = 16, Gap = 0.4, Road = 2 }, { Enemy = "CliffGoblin", Count = 14, Gap = 0.5 } },
	{ Title = "Heavy weather", { Enemy = "CliffOgre", Count = 6, Gap = 2, Road = 2 }, { Enemy = "ThunderRoc", Count = 8, Gap = 0.9 } },
	{ Title = "Flock party", { Enemy = "ThunderRoc", Count = 16, Gap = 0.6 }, { Enemy = "CliffGoblin", Count = 20, Gap = 0.4, Road = 2 },
		{ Enemy = "LootGoblin", Count = 1, Gap = 1 } },
	{ Title = "Ogre and out", { Enemy = "CliffOgre", Count = 10, Gap = 1.5 }, { Enemy = "Runner", Count = 14, Gap = 0.4, Road = 2 } },
	{ Title = "The whole storm", { Enemy = "CliffGoblin", Count = 25, Gap = 0.35 }, { Enemy = "ThunderRoc", Count = 14, Gap = 0.6, Road = 2 },
		{ Enemy = "CliffOgre", Count = 6, Gap = 1.4, Road = 2 } },
	{ Title = "FINAL BOSS: the Storm Roc", { Enemy = "CliffGoblin", Count = 10, Gap = 0.5, Road = 2 }, { Enemy = "StormRoc", Count = 1, Gap = 2 },
		{ Enemy = "CliffOgre", Count = 5, Gap = 1.5 } },
}

local CryptWaves = {
	{ Title = "Bone appetit", { Enemy = "CryptSkeleton", Count = 14, Gap = 0.9 } },
	{ Title = "Did that one just vanish", { Enemy = "CryptSkeleton", Count = 10, Gap = 0.8 }, { Enemy = "VeiledSkeleton", Count = 5, Gap = 1.4 } },
	{ Title = "Skele-ton of them", { Enemy = "CryptSkeleton", Count = 24, Gap = 0.45 } },
	{ Title = "Now you see them", { Enemy = "VeiledSkeleton", Count = 12, Gap = 0.9 }, { Enemy = "LootGoblin", Count = 1, Gap = 1 } },
	{ Title = "Shadows in the crypt", { Enemy = "Shade", Count = 12, Gap = 0.9 }, { Enemy = "CryptSkeleton", Count = 16, Gap = 0.5 } },
	{ Title = "Rattle and roll", { Enemy = "CliffOgre", Count = 4, Gap = 2.5 }, { Enemy = "VeiledSkeleton", Count = 14, Gap = 0.7 } },
	{ Title = "Lights out", { Enemy = "VeiledSkeleton", Count = 22, Gap = 0.5 }, { Enemy = "Gloomling", Count = 25, Gap = 0.25 },
		{ Enemy = "LootGoblin", Count = 1, Gap = 1 } },
	{ Title = "No bones about it", { Enemy = "CryptSkeleton", Count = 30, Gap = 0.3 }, { Enemy = "CliffOgre", Count = 6, Gap = 1.6 } },
	{ Title = "The crypt empties", { Enemy = "VeiledSkeleton", Count = 20, Gap = 0.5 }, { Enemy = "CryptSkeleton", Count = 26, Gap = 0.3 },
		{ Enemy = "Shade", Count = 12, Gap = 0.6 } },
	{ Title = "FINAL BOSS: the Bone King", { Enemy = "CryptSkeleton", Count = 12, Gap = 0.5 }, { Enemy = "BoneKing", Count = 1, Gap = 2 },
		{ Enemy = "VeiledSkeleton", Count = 8, Gap = 1 } },
}

-------------------------------------------------------------------------------
-- Maps. Each has its own path, waves, look and spawn point.
-- Health / Gems / ItemLevel make harder maps more rewarding.
-------------------------------------------------------------------------------
Config.Maps = {
	CursedForest = {
		Name = "Cursed Forest", Description = "Goblins. Lots of goblins. The starter map",
		Theme = "Forest", Path = ForestPath, Waves = ForestWaves, SpawnPoint = Vector3.new(-6, 0, -12),
		Health = 1, Gems = 1, ItemLevel = 0, Color = Color3.fromRGB(90, 160, 60),
	},
	MagmaFortress = {
		Name = "Magma Fortress", Description = "Fire-proof imps, armored knights, slimes that split. Bring a Ballista",
		Theme = "Magma",
		Path = {
			Vector3.new(-100, 0, 60), Vector3.new(-60, 0, 60), Vector3.new(-60, 0, -50), Vector3.new(-10, 0, -50),
			Vector3.new(-10, 0, 40), Vector3.new(40, 0, 40), Vector3.new(40, 0, -60), Vector3.new(80, 0, -60),
			Vector3.new(80, 0, 20), Vector3.new(100, 0, 20),
		},
		Waves = MagmaWaves, SpawnPoint = Vector3.new(15, 0, -5),
		Health = 1.25, Gems = 1.4, ItemLevel = 6, Color = Color3.fromRGB(255, 110, 40),
	},
}
Config.Maps.CrystalCaves = {
	Name = "Crystal Caves", Description = "Tight tunnels, swarms and shadows that teleport. Area damage wins here",
	Theme = "Crystal",
	Path = {
		Vector3.new(-105, 0, -70), Vector3.new(-105, 0, 60), Vector3.new(-65, 0, 60), Vector3.new(-65, 0, -60),
		Vector3.new(-25, 0, -60), Vector3.new(-25, 0, 60), Vector3.new(15, 0, 60), Vector3.new(15, 0, -60),
		Vector3.new(55, 0, -60), Vector3.new(55, 0, 40), Vector3.new(100, 0, 40),
	},
	Waves = CaveWaves, SpawnPoint = Vector3.new(80, 0, -20),
	Health = 1.35, Gems = 1.6, ItemLevel = 10, Color = Color3.fromRGB(130, 210, 255),
}
-- Map 4 and 5 (2026-12-15): their own layouts and rules on the painted ground and building kit of an earlier map
-- (Look: "Forest", "Magma" or "Crystal"; Theme names the layout, outline and light). Their own kits wait for Codex.
-- Stormspire Cliffs: a cliff road that zig-zags past three walled terraces; Thunder Rocs fly over walls
Config.Maps.StormspireCliffs = {
	Name = "Stormspire Cliffs", Description = "Ogres shrug off arrows. Thunder Rocs fly over walls, out of fire's reach",
	Theme = "Storm", Look = "Forest",
	Path = {
		Vector3.new(-100, 0, -62), Vector3.new(-40, 0, -62), Vector3.new(-40, 0, -20), Vector3.new(-84, 0, -20),
		Vector3.new(-84, 0, 40), Vector3.new(-20, 0, 40), Vector3.new(-20, 0, 4), Vector3.new(30, 0, 4),
		Vector3.new(30, 0, 56), Vector3.new(80, 0, 56), Vector3.new(80, 0, -40), Vector3.new(106, 0, -40),
	},
	-- the second road (2026-12-18, blind check point 6 "one road, one entrance on every map"): the North Pass comes
	-- down from a goblin camp under the north cliff, behind the Spire Terrace (the spire hides it from the portal:
	-- the first try had its camp 30 studs from the portal, so the pass seemed to start there), runs west and then
	-- south beside the stream, and joins the cliff road 12 studs before its bend at (30, 4). The terrace watches both.
	-- Points run from its camp end to the join, which must lie on the cliff road (Config.SetMap checks it)
	Branches = {
		{ Name = "North Pass", Points = { Vector3.new(40, 0, -74), Vector3.new(18, 0, -74), Vector3.new(18, 0, 4) } },
	},
	RoadNames = { "the cliff road", "the north pass" },
	Waves = StormWaves, SpawnPoint = Vector3.new(-52, 0, 0),
	Health = 1.5, Gems = 1.8, ItemLevel = 14, Color = Color3.fromRGB(140, 175, 235),
}
-- Sunken Crypt: the road spirals in to the portal in the middle; Veiled Skeletons need a Hex Lantern's light
Config.Maps.SunkenCrypt = {
	Name = "Sunken Crypt", Description = "Spiral road to the portal. Build a Hex Lantern to see veiled skeletons",
	Theme = "Crypt", Look = "Crystal",
	Path = {
		Vector3.new(-108, 0, -70), Vector3.new(88, 0, -70), Vector3.new(88, 0, 60), Vector3.new(-76, 0, 60),
		Vector3.new(-76, 0, -30), Vector3.new(48, 0, -30), Vector3.new(48, 0, 20), Vector3.new(-16, 0, 20),
	},
	Waves = CryptWaves, SpawnPoint = Vector3.new(-8, 0, -45),
	Health = 1.6, Gems = 2, ItemLevel = 18, Color = Color3.fromRGB(110, 220, 200),
}
Config.MapOrder = { "CursedForest", "MagmaFortress", "CrystalCaves", "StormspireCliffs", "SunkenCrypt" }

-- the painted ground, kit and sky family a map is built from ("Forest", "Magma", "Crystal")
function Config.LookOf(map)
	return map and (map.Look or map.Theme) or "Forest"
end

-- flyers (Config.Enemies Flying): how high they ride over the road, and the defenders that can't reach them
Config.Flying = { Height = 7, GroundOnly = { FlameCannon = true, Barricade = true, BoulderCatapult = true, ThornSower = true, GuardPost = true } }
-- Veiled monsters (Config.Enemies Veil): defenders skip them outside a Hex Lantern's light; how see-through they
-- are hidden and shown, and how long a hero's hit shows one to everyone
Config.Veil = { Hidden = 0.82, HitShow = 1.5 }

-- A map's roads (2026-12-18). Road 1 is map.Path. Each of map.Branches is a second road from its own camp: its
-- Points run from the camp end to a point ON road 1, where it joins. Returns
--   routes  every road as the whole walk from its camp to the portal (a branch, then road 1 from the join on), so
--           enemies, the build rules and the barricades see each road as one line
--   roads   only the part of each road that is its own (road 1 whole, a branch up to the join): what is built and
--           dressed, so the shared stretch is laid once
function Config.RoutesOf(map)
	local routes, roads = { map.Path }, { map.Path }
	for _, branch in map.Branches or {} do
		local join = branch.Points[#branch.Points]
		local route = table.clone(branch.Points)
		local found = false
		for i = 1, #map.Path - 1 do
			local a, b = map.Path[i], map.Path[i + 1]
			local t = (join - a):Dot(b - a) / (b - a):Dot(b - a)
			if t > 0 and t < 1 and (a + (b - a) * t - join).Magnitude < 0.01 then
				for k = i + 1, #map.Path do
					table.insert(route, map.Path[k])
				end
				found = true
				break
			end
		end
		assert(found, (branch.Name or "a branch") .. " does not end on the map's first road")
		table.insert(routes, route)
		table.insert(roads, branch.Points)
	end
	return routes, roads
end

-- switch every map-related setting to another map (server and screens both call this)
function Config.SetMap(mapId)
	local map = Config.Maps[mapId] or Config.Maps.CursedForest
	Config.CurrentMap = Config.Maps[mapId] and mapId or "CursedForest"
	Config.Path = map.Path
	Config.Paths, Config.Roads = Config.RoutesOf(map)
	Config.Waves = map.Waves
	Config.SpawnPoint = map.SpawnPoint
	return map
end

-------------------------------------------------------------------------------
-- Defenders. Levels[1] is what you get when you place it.
-- Cost on level 2 and 3 is the upgrade price.
-- UnlockMap = win this map once (any difficulty) before you can build it. Earned by play, never bought: gems are sold
-- for Robux, so a gem price here was a paid power gate (6A money rule; skins and towers doc, 2026-11-24). Each one
-- unlocks on the map before the one that needs it: the Ballista (armor) before Magma Fortress, the Storm Obelisk
-- (swarms) before Crystal Caves. Players who bought one with gems keep it (Owned.Towers) and got the gems back.
-------------------------------------------------------------------------------
Config.Towers = {
	Ranger = {
		DisplayName = "Ranger",
		Description = "Cheap, long range, hits one goblin",
		Cost = 60,
		Color = Color3.fromRGB(60, 140, 70),
		Levels = {
			{ Damage = 8, Range = 28, Cooldown = 0.8 },
			{ Cost = 70, Damage = 14, Range = 32, Cooldown = 0.7 },
			{ Cost = 130, Damage = 24, Range = 36, Cooldown = 0.55 },
		},
		-- (2026-12-18, both blind checks: "towers are too shallow". Every defender now picks one of two branches at
		-- level 3, like the Oak Barricade. A branch changes what the defender does, not only how hard it hits.)
		Branches = {
			{ Id = "Hawkeye", Short = "far, sees veiled", Name = "Hawkeye", Text = "Shoots much further and sees veiled monsters",
				Color = Color3.fromRGB(120, 190, 200), Range = 46, Damage = 28, SeesVeil = true },
			{ Id = "Volley", Short = "each arrow hits 3", Name = "Volley", Text = "Each arrow also hits 2 goblins next to it",
				Color = Color3.fromRGB(200, 170, 90), Trait = { Kind = "Splash", Radius = 7, Share = 0.7, Max = 2 } },
		},
	},
	FlameCannon = {
		DisplayName = "Flame Cannon",
		Description = "Blasts groups, sets them on fire",
		Cost = 120,
		Color = Color3.fromRGB(200, 80, 30),
		Levels = {
			{ Damage = 10, Range = 20, Cooldown = 1.6, Radius = 7, BurnDps = 4, BurnTime = 3 },
			{ Cost = 110, Damage = 16, Range = 22, Cooldown = 1.4, Radius = 8, BurnDps = 7, BurnTime = 3 },
			{ Cost = 190, Damage = 26, Range = 24, Cooldown = 1.2, Radius = 10, BurnDps = 12, BurnTime = 4 },
		},
		-- GroundFire: the blast leaves the road burning for Time seconds; whatever walks in catches fire (Dps)
		Branches = {
			{ Id = "Wildfire", Short = "road keeps burning", Name = "Wildfire", Text = "Leaves the road burning for 5 seconds",
				Color = Color3.fromRGB(255, 150, 50), GroundFire = { Time = 5, Dps = 10, Radius = 7 } },
			{ Id = "BigBlast", Short = "wider, heavier", Name = "Big Blast", Text = "A much wider, heavier blast",
				Color = Color3.fromRGB(170, 70, 40), Radius = 13, Damage = 36, Cooldown = 1.4 },
		},
	},
	FrostCrystal = {
		DisplayName = "Frost Crystal",
		Description = "Slows every goblin near it",
		Cost = 90,
		Color = Color3.fromRGB(110, 190, 255),
		Levels = {
			{ Damage = 2, Range = 16, Cooldown = 1.0, Slow = 0.6, SlowTime = 1.5 },
			{ Cost = 80, Damage = 4, Range = 18, Cooldown = 0.9, Slow = 0.5, SlowTime = 1.8 },
			{ Cost = 150, Damage = 7, Range = 21, Cooldown = 0.8, Slow = 0.35, SlowTime = 2.2, FreezeChance = 0.12 },
		},
		-- Brittle: a chilled monster takes Bonus more damage from every defender for Time seconds
		Branches = {
			{ Id = "DeepFreeze", Short = "slows and freezes more", Name = "Deep Freeze", Text = "A much stronger slow that freezes more often",
				Color = Color3.fromRGB(70, 130, 230), Slow = 0.22, FreezeChance = 0.25 },
			{ Id = "Shatter", Short = "chilled take +25%", Name = "Shatter", Text = "Chilled monsters take 25% more damage from defenders",
				Color = Color3.fromRGB(200, 235, 255), Brittle = { Bonus = 0.25, Time = 2.5 } },
		},
	},
	StormObelisk = {
		DisplayName = "Storm Obelisk",
		Description = "Lightning jumps between goblins",
		Cost = 160,
		UnlockMap = "MagmaFortress",
		Color = Color3.fromRGB(150, 120, 255),
		Levels = {
			{ Damage = 12, Range = 22, Cooldown = 1.3, Chains = 3 },
			{ Cost = 140, Damage = 18, Range = 24, Cooldown = 1.15, Chains = 4 },
			{ Cost = 240, Damage = 28, Range = 26, Cooldown = 1.0, Chains = 6 },
		},
		-- StunEvery: every StunEvery-th strike stops each monster it hits for StunTime seconds (never a boss)
		Branches = {
			{ Id = "ChainStorm", Short = "9 jumps", Name = "Chain Storm", Text = "Lightning jumps 9 times",
				Color = Color3.fromRGB(120, 150, 255), Chains = 9, Damage = 26 },
			{ Id = "Thunderclap", Short = "4th strike stuns", Name = "Thunderclap", Text = "Every 4th strike stuns what it hits",
				Color = Color3.fromRGB(230, 210, 120), StunEvery = 4, StunTime = 1.2 },
		},
	},
	-- the detector (maps with Veiled monsters only, Config.Towers.HexLantern.Maps): no shot of its own. Its light
	-- (Reveal, studs) shows Veiled monsters to every defender, and Hexes every monster in it: they take Hex x damage
	HexLantern = {
		DisplayName = "Hex Lantern",
		Description = "Shows veiled monsters. Monsters in its light take more damage",
		Cost = 70,
		-- (2026-12-18: on every map now. With a loadout the bar never has more than Config.Loadout.Size cards, and
		-- its Hex makes it a support defender where nothing is veiled)
		Color = Color3.fromRGB(120, 240, 210),
		Levels = {
			{ Reveal = 22, Hex = 1.1 },
			{ Cost = 80, Reveal = 27, Hex = 1.15 },
			{ Cost = 140, Reveal = 32, Hex = 1.25 },
		},
		Branches = {
			{ Id = "Beacon", Short = "much wider light", Name = "Beacon", Text = "A much wider light",
				Color = Color3.fromRGB(170, 250, 230), Reveal = 44 },
			{ Id = "Curse", Short = "+40% damage in light", Name = "Curse", Text = "Monsters in its light take 40% more damage",
				Color = Color3.fromRGB(170, 110, 220), Reveal = 30, Hex = 1.4 },
		},
	},
	Ballista = {
		DisplayName = "Ballista",
		Description = "Huge damage, slow. Boss killer",
		Cost = 200,
		UnlockMap = "CursedForest",
		Color = Color3.fromRGB(150, 110, 70),
		Levels = {
			{ Damage = 70, Range = 40, Cooldown = 3.0, BossBonus = 1.5 },
			{ Cost = 170, Damage = 120, Range = 44, Cooldown = 2.7, BossBonus = 1.75 },
			{ Cost = 300, Damage = 210, Range = 48, Cooldown = 2.4, BossBonus = 2 },
		},
		-- ArmorPierce: its hits ignore armor
		Branches = {
			{ Id = "GiantSlayer", Short = "more boss damage", Name = "Giant Slayer", Text = "Even more damage to bosses",
				Color = Color3.fromRGB(200, 80, 60), BossBonus = 2.6 },
			{ Id = "Piercer", Short = "goes through, no armor", Name = "Piercer", Text = "The bolt goes through 2 more goblins and ignores armor",
				Color = Color3.fromRGB(160, 170, 190), ArmorPierce = true, Trait = { Kind = "Splash", Radius = 8, Share = 0.6, Max = 2 } },
		},
	},
}

-------------------------------------------------------------------------------
-- The new defenders (2026-12-18, Lemp: "add a lot of towers ... income towers ... ideas from Bloons TD and other
-- games"; plan: the doc "Tower roster and loadout plan"). Each has its own job, not only its own numbers.
-- UnlockDifficulty = the map must be won on this difficulty or a harder one (Config.TowerUnlocked).
-------------------------------------------------------------------------------
-- The Mana Well (the Farm of Tower Defense Simulator, the Banana Farm of Bloons): no attack. It pays Income mana
-- after every cleared wave (GameService, TowerService.PayWells). Built before wave 1 it costs half the starting mana
-- and has paid for itself after wave 4. Config.TowerLimit: at most 2 per player.
-- Lucky Well: KillMana extra mana for every kill within Range of it.
Config.Towers.ManaWell = {
	DisplayName = "Mana Well",
	Description = "No attack. Pays mana after every wave",
	Cost = 100,
	Color = Color3.fromRGB(120, 160, 255),
	Levels = {
		{ Income = 25, Range = 0 },
		{ Cost = 90, Income = 50, Range = 0 },
		{ Cost = 180, Income = 70, Range = 0 },
	},
	Branches = {
		{ Id = "DeepWell", Short = "biggest payout", Name = "Deep Well", Text = "The biggest payout after every wave",
			Color = Color3.fromRGB(80, 110, 230), Income = 90 },
		{ Id = "LuckyWell", Short = "+1 mana per kill near", Name = "Lucky Well", Text = "A smaller payout, but every kill near it pays 1 mana more",
			Color = Color3.fromRGB(240, 200, 90), Income = 55, KillMana = 1, Range = 22 },
	},
}
-- The War Drum (Commander in Tower Defense Simulator, the Monkey Village in Bloons): no attack. Defenders within Aura
-- studs shoot Speed faster. Drums don't stack: the best one in reach counts (TowerService.refreshAuras).
-- War Horn: also AuraDamage more damage. Scout Drum: also AuraRange more range, and the defenders in its reach see
-- veiled monsters (AuraSees).
Config.Towers.WarDrum = {
	DisplayName = "War Drum",
	Description = "Defenders near it shoot faster",
	Cost = 140,
	UnlockMap = "CursedForest", UnlockDifficulty = "Hard",
	Color = Color3.fromRGB(200, 90, 70),
	Levels = {
		{ Aura = 16, Speed = 0.15 },
		{ Cost = 120, Aura = 18, Speed = 0.2 },
		{ Cost = 200, Aura = 20, Speed = 0.25 },
	},
	Branches = {
		{ Id = "WarHorn", Short = "+20% damage too", Name = "War Horn", Text = "Defenders near it also deal 20% more damage",
			Color = Color3.fromRGB(220, 170, 80), AuraDamage = 0.2 },
		{ Id = "ScoutDrum", Short = "range, sees veiled", Name = "Scout Drum", Text = "Defenders near it reach further and see veiled monsters",
			Color = Color3.fromRGB(110, 200, 180), Aura = 24, AuraRange = 0.15, AuraSees = true },
	},
}
-- The Boulder Catapult (the Mortar of Bloons, the Artillery of Kingdom Rush): throws a boulder at where its target
-- will be when it lands (Flight seconds), hurting everything within Radius. Ignores armor. It can't hit what stands
-- closer than MinRange, and it can't hit flyers (Config.Flying.GroundOnly).
-- Rockslide: Boulders smaller rocks scattered Scatter studs around the spot. Mountain Breaker: Stun seconds (no boss).
Config.Towers.BoulderCatapult = {
	DisplayName = "Boulder Catapult",
	Description = "Very long range, big splash, crushes armor. Can't hit close or flying",
	Cost = 180,
	UnlockMap = "CrystalCaves",
	Color = Color3.fromRGB(150, 140, 125),
	Levels = {
		{ Damage = 45, Range = 52, MinRange = 14, Cooldown = 4.0, Radius = 8, Flight = 1.1, ArmorPierce = true },
		{ Cost = 150, Damage = 75, Range = 56, MinRange = 14, Cooldown = 3.6, Radius = 9, Flight = 1.1, ArmorPierce = true },
		{ Cost = 260, Damage = 120, Range = 60, MinRange = 14, Cooldown = 3.2, Radius = 10, Flight = 1.1, ArmorPierce = true },
	},
	Branches = {
		{ Id = "Rockslide", Short = "three boulders", Name = "Rockslide", Text = "Throws three smaller boulders at once",
			Color = Color3.fromRGB(175, 150, 110), Boulders = 3, Scatter = 7, Damage = 55, Radius = 7 },
		{ Id = "MountainBreaker", Short = "one boulder, stuns", Name = "Mountain Breaker", Text = "One huge boulder that stuns what it hits",
			Color = Color3.fromRGB(110, 105, 120), Damage = 140, Stun = 1.0 },
	},
}
-- The Venom Bloom (Glue and Alchemist in Bloons): a poison plant. Each hit adds a stack of poison (Poison damage a
-- second per stack, up to MaxStacks, for PoisonTime seconds since the last hit). Poison ignores armor; bosses take
-- Config.PoisonBossShare of it. It aims at the strongest monster by default.
-- Rot: a poisoned monster has no armor. Spore Cloud: a poisoned monster that dies gives Spread.Stacks stacks to
-- everything within Spread.Radius.
Config.Towers.VenomBloom = {
	DisplayName = "Venom Bloom",
	Description = "Poison that stacks and ignores armor. Eats the toughest monsters",
	Cost = 110,
	UnlockMap = "StormspireCliffs",
	Color = Color3.fromRGB(140, 210, 70),
	Levels = {
		{ Damage = 3, Range = 20, Cooldown = 1.2, Poison = 6, PoisonTime = 5, MaxStacks = 3 },
		{ Cost = 100, Damage = 4, Range = 22, Cooldown = 1.1, Poison = 9, PoisonTime = 5, MaxStacks = 4 },
		{ Cost = 180, Damage = 5, Range = 24, Cooldown = 1.0, Poison = 12, PoisonTime = 5, MaxStacks = 5 },
	},
	Branches = {
		{ Id = "Rot", Short = "poison strips armor", Name = "Rot", Text = "Poisoned monsters lose their armor",
			Color = Color3.fromRGB(150, 120, 60), Rot = true },
		{ Id = "SporeCloud", Short = "poison spreads", Name = "Spore Cloud", Text = "A poisoned monster that dies poisons its neighbours",
			Color = Color3.fromRGB(190, 230, 110), Spread = { Radius = 9, Stacks = 2 } },
	},
}
Config.PoisonBossShare = 0.5
-- The Thorn Sower (the Spike Factory of Bloons): throws thorn piles onto the road within Range, also between waves,
-- up to MaxPiles at once. A pile hurts each monster that walks over it once (Damage) and is used up after Hits
-- monsters. Flyers pass over. It needs road in reach to be built.
-- Bramble Carpet: many small piles that also slow (PileSlow x speed for PileSlowTime). Iron Caltrops: few piles that
-- hit hard and ignore armor.
Config.Towers.ThornSower = {
	DisplayName = "Thorn Sower",
	Description = "Throws thorn piles on the road. They stay and catch what slips past",
	Cost = 130,
	UnlockMap = "MagmaFortress", UnlockDifficulty = "Hard",
	Color = Color3.fromRGB(110, 140, 80),
	Levels = {
		{ Damage = 12, Range = 18, Cooldown = 2.6, Hits = 3, MaxPiles = 6 },
		{ Cost = 110, Damage = 18, Range = 20, Cooldown = 2.4, Hits = 4, MaxPiles = 8 },
		{ Cost = 190, Damage = 26, Range = 22, Cooldown = 2.2, Hits = 5, MaxPiles = 10 },
	},
	Branches = {
		{ Id = "BrambleCarpet", Short = "many piles, slow", Name = "Bramble Carpet", Text = "Many more piles that also slow",
			Color = Color3.fromRGB(90, 170, 90), Cooldown = 1.4, MaxPiles = 16, PileSlow = 0.7, PileSlowTime = 1 },
		{ Id = "IronCaltrops", Short = "few piles, hit hard", Name = "Iron Caltrops", Text = "Fewer piles that hit hard and ignore armor",
			Color = Color3.fromRGB(150, 155, 165), Damage = 70, Hits = 4, MaxPiles = 6, ArmorPierce = true },
	},
}
Config.ThornPile = { Reach = 2.6, FromPortal = 8, FromStart = 10 } -- studs: how close a monster must come; road kept free at both ends
-------------------------------------------------------------------------------
-- The second batch of new defenders (2026-12-18, the same plan): a ramping beam, a wind totem, a swarm, guards.
-------------------------------------------------------------------------------
-- The Sun Prism (the ramp towers of other games): a beam that never lets go. It ticks every Cooldown seconds for
-- Damage x its ramp; the ramp starts at 1 and grows by Ramp a second, up to RampMax, for as long as the beam stays on
-- the same monster. A new target starts at 1 again: weak against a crowd, the best there is against one tough monster.
-- Sun Lance: a much higher ramp. Split Prism: Beams beams, each with its own ramp.
Config.Towers.SunPrism = {
	DisplayName = "Sun Prism",
	Description = "A beam that gets stronger the longer it burns one monster",
	Cost = 220,
	UnlockMap = "SunkenCrypt",
	Color = Color3.fromRGB(255, 210, 90),
	Levels = {
		{ Damage = 3, Range = 22, Cooldown = 0.25, Ramp = 0.8, RampMax = 3 },
		{ Cost = 180, Damage = 5, Range = 24, Cooldown = 0.25, Ramp = 0.8, RampMax = 3.5 },
		{ Cost = 300, Damage = 7, Range = 26, Cooldown = 0.25, Ramp = 0.8, RampMax = 4 },
	},
	Branches = {
		{ Id = "SunLance", Short = "ramps much higher", Name = "Sun Lance", Text = "One beam that keeps growing far longer",
			Color = Color3.fromRGB(255, 240, 170), RampMax = 6.5 },
		{ Id = "SplitPrism", Short = "three beams", Name = "Split Prism", Text = "Three beams on three monsters, each a little weaker",
			Color = Color3.fromRGB(150, 220, 255), Beams = 3, RampMax = 2.5 },
	},
}
-- The Gale Totem (the Druid and wind towers of Bloons): no damage. Every Cooldown seconds a gust pushes each monster
-- within Range back Push studs along the road (never a boss; EnemyService.Knockback's rule holds, so gust on gust
-- pushes less and less) and pulls every flyer in it down to the ground for GroundTime seconds: grounded flyers can
-- be hit by ground-only defenders (Config.Flying.GroundOnly) and walk over thorn piles.
-- Cyclone: a harder push more often, and the pushed are slowed. Downdraft: flyers stay down long and take
-- FlyerDamage as they hit the ground.
Config.Towers.GaleTotem = {
	DisplayName = "Gale Totem",
	Description = "Blows monsters back along the road and pulls flyers to the ground",
	Cost = 150,
	UnlockMap = "StormspireCliffs", UnlockDifficulty = "Hard",
	Color = Color3.fromRGB(150, 220, 210),
	Levels = {
		{ Range = 18, Cooldown = 6.0, Push = 4, GroundTime = 3 },
		{ Cost = 120, Range = 20, Cooldown = 5.5, Push = 5, GroundTime = 4 },
		{ Cost = 200, Range = 22, Cooldown = 5.0, Push = 6, GroundTime = 5 },
	},
	Branches = {
		{ Id = "Cyclone", Short = "harder push, slows", Name = "Cyclone", Text = "A harder push more often, and the pushed are slowed",
			Color = Color3.fromRGB(120, 170, 230), Push = 9, Cooldown = 4.0, Slow = 0.6, SlowTime = 1.5 },
		{ Id = "Downdraft", Short = "slams flyers down", Name = "Downdraft", Text = "Flyers are slammed down, take a hit and stay down long",
			Color = Color3.fromRGB(190, 235, 160), GroundTime = 10, FlyerDamage = 60 },
	},
}
Config.Grounded = { Height = 0.6 } -- studs over the road a flyer hangs while a Gale Totem holds it down
-- The Hornet Hive (the homing towers of other games): Hornets hornets, each stings its own monster every Cooldown
-- seconds for Damage. They pick flyers first and hit them FlyerBonus times as hard; with fewer monsters than hornets
-- they share.
-- Great Swarm: many more hornets. Giant Hornets: few big ones whose sting slows and wrecks flyers.
Config.Towers.HornetHive = {
	DisplayName = "Hornet Hive",
	Description = "A swarm that chases flyers first. Each hornet stings its own monster",
	Cost = 120,
	UnlockMap = "CrystalCaves", UnlockDifficulty = "Hard",
	Color = Color3.fromRGB(240, 190, 60),
	Levels = {
		{ Damage = 4, Range = 24, Cooldown = 0.5, Hornets = 2, FlyerBonus = 2 },
		{ Cost = 100, Damage = 6, Range = 26, Cooldown = 0.5, Hornets = 3, FlyerBonus = 2 },
		{ Cost = 180, Damage = 8, Range = 28, Cooldown = 0.5, Hornets = 4, FlyerBonus = 2 },
	},
	Branches = {
		{ Id = "GreatSwarm", Short = "seven hornets", Name = "Great Swarm", Text = "Seven hornets, one monster each",
			Color = Color3.fromRGB(250, 220, 110), Hornets = 7, Damage = 7 },
		{ Id = "GiantHornets", Short = "big stings, slow", Name = "Giant Hornets", Text = "Three giant hornets. Their sting slows and wrecks flyers",
			Color = Color3.fromRGB(200, 110, 50), Hornets = 3, Damage = 17, FlyerBonus = 3, StingSlow = 0.7, StingSlowTime = 1 },
	},
}
-- The Guard Post (the Barracks of Kingdom Rush): Guards guards stand on the road within Range of it (it needs road
-- in reach to be built). A guard who is free grabs one walking monster that comes within Config.Guard.Reach: the
-- monster stands still for Hold seconds and takes Damage a second, then the guard rests for Rest seconds. A monster is
-- held once per post; bosses and flyers walk through.
-- Shield Wall: more guards who hold much longer. Spear Guard: the hold hurts a lot and ignores armor.
Config.Towers.GuardPost = {
	DisplayName = "Guard Post",
	Description = "Guards stand on the road. Each one stops a monster and fights it",
	Cost = 150,
	UnlockMap = "SunkenCrypt", UnlockDifficulty = "Hard",
	Color = Color3.fromRGB(110, 140, 200),
	Levels = {
		{ Range = 14, Guards = 2, Hold = 3.0, Rest = 3.5, Damage = 6 },
		{ Cost = 130, Range = 15, Guards = 3, Hold = 3.5, Rest = 3.2, Damage = 10 },
		{ Cost = 220, Range = 16, Guards = 3, Hold = 4.0, Rest = 3.0, Damage = 16 },
	},
	Branches = {
		{ Id = "ShieldWall", Short = "four guards, long hold", Name = "Shield Wall", Text = "Four guards who hold their monster much longer",
			Color = Color3.fromRGB(140, 170, 230), Guards = 4, Hold = 6.5 },
		{ Id = "SpearGuard", Short = "the hold hurts", Name = "Spear Guard", Text = "The held monster takes heavy damage that ignores armor",
			Color = Color3.fromRGB(210, 120, 90), Damage = 48, ArmorPierce = true },
	},
}
Config.Guard = { Reach = 3.0, Spacing = 3.4, Tick = 0.5, Height = 4.2 } -- studs to grab; studs between guards along the road; seconds between hurts; the painted guard's height with his spear
-- how many of one defender a single player may have standing (the Mana Well: income must stay a choice, not a wall of wells)
Config.TowerLimit = { ManaWell = 2 }
-- Which goblin a defender shoots (2026-11-30, Lemp's roadmap: a Target button on the defender panel).
-- The button cycles through Order; Text is the one line under it that says what the choice does.
-- First = furthest along the path, Strongest = the most health left, Flying = flyers first (maps 4 and 5 bring them;
-- with none in range it shoots the first one). Frost Crystal hits everything in range, so it has no button.
Config.TargetModes = {
	Order = { "First", "Strongest", "Flying" },
	Text = {
		First = "Shoots the goblin closest to the portal",
		Strongest = "Shoots the goblin with the most health",
		Flying = "Shoots flyers first, then the first goblin",
	},
	Default = { Ballista = "Strongest", VenomBloom = "Strongest", BoulderCatapult = "Strongest", SunPrism = "Strongest" }, -- (the Ballista always aimed at the toughest goblin; everyone else First)
	-- (the Barricade blocks, the Lantern shows, the Well pays, the Drum drums, the Sower throws at the road; they never aim)
	None = { FrostCrystal = true, Barricade = true, HexLantern = true, ManaWell = true, WarDrum = true, ThornSower = true,
		GaleTotem = true, HornetHive = true, GuardPost = true },   -- (the Totem blows at all, the hornets pick flyers by themselves, the guards grab what comes)
}

-- How a defender's shot moves (Lemp 2026-11-27: the shooting animations need polish; src/client/TowerLife.client.luau).
-- Three beats, all on the client with springs: a wind-up (seconds), the release in one frame, a recoil that settles
-- by spring. Projectiles fly at Speed (studs a second) on a slight arc (Arc of the distance); the server lands the
-- damage when the projectile arrives (wind-up + distance / Speed), so damage per second is unchanged.
Config.TowerShots = {
	-- (step 2: Codex saw no wind-up or recoil at phone size (2/10): a longer, deeper pull and a harder kick)
	Ballista = { WindUp = 0.2, Speed = 65,   -- (Speed 65: the bolt in flight for at least 4 frames at 20 fps)
				 Arc = 0.05, Pull = 0.7, Kick = 1.1, TurnSpeed = 70, TurnDamp = 14, MinFlight = 0.22,
				 Rock = 2.5 },   -- (round 6: the whole tower leans in on the wind-up and rocks back Rock degrees on release)
	-- the Flame Cannon: a short squash back (Pull) on the wind-up, a strong recoil along the raised barrel (Axis3D), a
	-- fireball on a higher arc
	-- the Storm Obelisk: the orb charges (a swelling glow and crackles) before the lightning strikes
	StormObelisk = { WindUp = 0.2 },
	-- the Ranger: the arrow leaves when the archer lets go (ArcherLife releases 0.15 s after his shot)
	-- (2026-11-30, round 6: every judge said the same in five rounds: "make the arrow visible across several frames".
	-- At 80 studs/s a 17-stud shot was in the air 0.22 s, 6 frames on a 30 fps phone. Now slower on a higher arc (the
	-- arrow climbs and drops, so it shows its side instead of flying straight away from the camera) and it follows
	-- the goblin it was loosed at: 0.36 s, 11 frames. Damage still lands on arrival, so damage per second is unchanged.)
	Ranger = { WindUp = 0.2, Speed = 48, Arc = 0.15, MinFlight = 0.32 },   -- (round 4: on screen at least 0.22 s, however short the shot)   -- (round 3: the draw held about 0.1 s before the release)
	-- the Frost Crystal: its crystals rise (Pull, studs) and glow on the wind-up, then drop back as the wave spreads
	-- (2026-11-30, round 6: the judge gave its wind-up 1/10 and asked for "a directional ice-blue leading edge
	-- travelling from the crown to the target". Now the crown sinks while it gathers cold (Pull < 0: down) and pops up
	-- on release; up to Shards ice shards fly from the crown to the first goblins in reach, landing with the wave's
	-- edge; the server chills each goblin when the edge reaches it, FrostArrive)
	-- (6c: Pull -0.6 moved the crown 1-2 px on the phone film; now 1.6 studs down, 1.8 kick up)
	FrostCrystal = { WindUp = 0.18, Pull = -1.6, Kick = 1.8, Part = "Skin_roof", Up = true, TurnSpeed = 60, TurnDamp = 13,
		WaveLife = 0.45, Shards = 3, ShardMinFlight = 0.2 },   -- (round 6b: shards were on screen 2 frames: at least 0.2 s now)
	FlameCannon = { WindUp = 0.18, Speed = 55, Arc = 0.1, Pull = 0.25, Kick = 1.0, TurnSpeed = 60, TurnDamp = 13, Axis3D = true,
		Rock = 2 },
}
-- when the Frost Crystal's wave edge reaches a goblin `dist` studs from the tower (the wave's radius grows with an
-- ease-out, 1 - (1 - a)^3, over WaveLife seconds; TowerLife draws it, TowerService chills on it)
function Config.FrostArrive(dist, radius)
	local life = Config.TowerShots.FrostCrystal.WaveLife
	local e = math.clamp(dist / math.max(radius, 1), 0, 1)
	return math.max(life * (1 - (1 - e) ^ (1 / 3)), Config.TowerShots.FrostCrystal.ShardMinFlight or 0.05)
end
-- The Oak Barricade (2026-11-24, Lemp's pick from the skins and towers plan): the first defender that stands ON the
-- path. Enemies stop at it and hit it; heroes standing near repair it; at level 3 you pick one of two branches you can
-- tell apart by shape (Thornwall: stakes pointing out, hurts what hits it; Rootwall: roots on the path, slows the lane).
-- Levels hold what every branch shares; Branches add to level 3 (Config.TowerStats merges them).
Config.Towers.Barricade = {
	DisplayName = "Oak Barricade",
	Description = "A wall on the path. Enemies stop to smash it. When it breaks, rebuild it for a little mana",
	Cost = 70,
	Color = Color3.fromRGB(150, 105, 60),
	OnPath = true, -- built across the path, not beside it
	Levels = {
		-- (every enemy in the pile hits it, Lemp 2026-11-26, so health is about 1.4x what a 3-attacker front row needed)
		{ Health = 450, Range = 0 },
		{ Cost = 80, Health = 780, Range = 0 },
		{ Cost = 140, Health = 950, Range = 0 },
	},
	Branches = {
		{ Id = "Thornwall", Short = "hurts attackers", Name = "Thornwall", Text = "Hurts every enemy that hits it",
			Color = Color3.fromRGB(196, 110, 70), Thorns = 9 },
		{ Id = "Rootwall", Short = "slows the lane", Name = "Rootwall", Text = "Enemies near it walk at half speed",
			Color = Color3.fromRGB(120, 170, 80), Health = 1060, Range = 12, Slow = 0.5 },
	},
}
Config.Barricade = {
	-- (Lemp 2026-12-01, v78: "one barricade holded everything all game long ... the wave was over so the barricade was
	-- at full health again ... only let barricade repair when its actually broken". A hero standing near it used to heal
	-- it 7% a second; now it never heals while it stands, and every hit grows with the wave like the enemy's health)
	HitScale = 1.5, -- enemies hit it with this share of the damage they deal to heroes (Config.ContactDamage) ...
	-- ... times the wave's health growth (Config.WallHit). Checked by the autotest (Config.Barricade.BreakBy): a front
	-- row of goblins on Normal breaks a fresh level 1 wall at wave 1, and a fresh level 3 wall at the last wave, in
	-- under this many seconds
	BreakBy = 15,
	BossSlam = 0.25, -- a boss slam takes this share of its full health
	-- the pile (Lemp 2026-11-26: "they should all attack the wall ... pile up before the barricade and smash onto it"):
	-- every enemy queued at it smashes it; they pack tight, rows overlapping, and run on as one blob when it breaks
	Abreast = 4, -- enemies side by side in one row of the pile
	SideGap = 2.0, -- studs between two enemies in a row (every second row is shifted by half of it)
	RowDepth = 1.5, -- studs between rows (less than a goblin's body: the rows overlap into a pile)
	Jitter = 0.5, -- up to this many studs of random side offset per enemy, so the pile is not a grid
	PileShare = 0.6, -- an enemy behind the front row hits with this share (it reaches over the ones in front)
	-- broken, not gone (Lemp 2026-11-26): at 0 health it falls into a stump the enemies walk over; the player pays a
	-- little mana to rebuild it, which takes RebuildTime seconds of game time (so 15 s at 2x speed, 10 s at 3x)
	RebuildCost = 20, -- mana
	RebuildTime = 30, -- seconds of game time
	StumpShare = 0.3, -- share of its height that still shows above the ground while broken
	BlobEase = 1.5, -- after the wall breaks, the pile drifts back to the middle of the path this slowly (1 - exp(-k*dt))
	Spacing = 12, -- studs along the path between two barricades
	FromStart = 14, -- studs from where enemies come in
	FromPortal = 18, -- studs from the portal
	FromBend = 4, -- studs from a bend in the path
}

-- what one enemy takes off a barricade per second of game time while it smashes it (healthMultiplier = the wave's
-- health growth it was spawned with: the wall feels each wave grow just like the towers do)
function Config.WallHit(enemyName, healthMultiplier)
	return (Config.ContactDamage[enemyName] or 5) * Config.Barricade.HitScale * (healthMultiplier or 1)
end

-- the numbers of a defender at a level, with the level 3 branch merged in (nil branch = the shared numbers)
function Config.TowerStats(towerType, level, branchId)
	local info = Config.Towers[towerType]
	local stats = info and info.Levels[level]
	if not stats or not branchId or not info.Branches or level < #info.Levels then
		return stats
	end
	for _, branch in info.Branches do
		if branch.Id == branchId then
			local merged = table.clone(stats)
			for k, v in branch do
				if k ~= "Id" and k ~= "Name" and k ~= "Text" and k ~= "Color" and k ~= "Short" then
					merged[k] = v
				end
			end
			return merged
		end
	end
	return stats
end

-- a branch to take when nobody chooses (the test runs and films upgrade defenders by themselves): the first one
function Config.DefaultBranch(towerType)
	local info = Config.Towers[towerType]
	return info and info.Branches and info.Branches[1].Id or nil
end

function Config.TowerBranch(towerType, branchId)
	local info = Config.Towers[towerType]
	for _, branch in (info and info.Branches) or {} do
		if branch.Id == branchId then
			return branch
		end
	end
	return nil
end

-- Build Points: every defender uses some, each map has a limit for the whole team
Config.BuildLimit = 30
Config.BuildPoints = { Ranger = 2, FlameCannon = 3, FrostCrystal = 3, StormObelisk = 4, Ballista = 5, Barricade = 2, HexLantern = 2,
	ManaWell = 2, WarDrum = 3, BoulderCatapult = 4, VenomBloom = 3, ThornSower = 3,
	SunPrism = 5, GaleTotem = 3, HornetHive = 3, GuardPost = 3 }
-- more players = tougher goblins (+35% health for each extra player)
Config.HealthPerExtraPlayer = 0.35

-- which painted icon belongs to which defender / hero (src/shared/Art.luau)
Config.TowerIcons = { Ranger = "tower_ranger", FlameCannon = "tower_flame", FrostCrystal = "tower_frost",
	StormObelisk = "tower_storm", Ballista = "tower_ballista", Barricade = "tower_barricade", HexLantern = "HexLantern",
	-- (painted 2026-12-18; client/Icons draws a simple shape under the same name until the painting has loaded)
	ManaWell = "tower_manawell", WarDrum = "tower_wardrum", BoulderCatapult = "tower_catapult", VenomBloom = "tower_venom",
	ThornSower = "tower_thorn", SunPrism = "tower_prism", GaleTotem = "tower_gale", HornetHive = "tower_hive",
	GuardPost = "tower_guard" }
Config.HeroIcons = { Swordmaster = "hero_swordmaster", BeastHunter = "hero_hunter", RuneMage = "hero_mage",
	Engineer = "hero_engineer" }

Config.TowerOrder = { "Ranger", "FlameCannon", "FrostCrystal", "StormObelisk", "Ballista", "Barricade", "HexLantern",
	"ManaWell", "WarDrum", "BoulderCatapult", "VenomBloom", "ThornSower", "SunPrism", "GaleTotem", "HornetHive", "GuardPost" }
-- may this defender be built on this map at all? (a defender with a Maps list only there; none has one today)
function Config.TowerOnMap(towerType, mapId)
	local info = Config.Towers[towerType]
	return info ~= nil and Config.TowerShown(towerType) and (not info.Maps or info.Maps[mapId] == true)
end

-------------------------------------------------------------------------------
-- The loadout (2026-12-18, Lemp: "the loadout idea is great"): every player brings Size defenders into a run, picked
-- in the Summon screen's "My defenders" tab and saved (profile.Loadout). The build bar shows only those cards, so a
-- phone's cards are bigger than with all seven. In a party each player brings their own.
-- Default: the order a loadout is filled in when nothing (or too little) is picked: a new player's first run has
-- Ranger, Flame Cannon, Frost Crystal, Oak Barricade and Mana Well without choosing anything.
-- It can be changed in the Outpost and until the first wave of a run starts.
-------------------------------------------------------------------------------
Config.Loadout = {
	Size = 5,
	Default = { "Ranger", "FlameCannon", "FrostCrystal", "Barricade", "ManaWell", "Ballista", "StormObelisk", "HexLantern",
		"WarDrum", "BoulderCatapult", "VenomBloom", "ThornSower", "SunPrism", "GaleTotem", "HornetHive", "GuardPost" },
}
-- the loadout a player really has: their saved picks that are (still) unlocked, in their order; with no pick, the
-- first Size unlocked defenders of Default. saved = a list of tower ids or nil. Server and screens both ask this.
function Config.LoadoutFor(saved, cleared, ownedTowers)
	local list, seen = {}, {}
	local function add(towerType)
		if #list < Config.Loadout.Size and type(towerType) == "string" and Config.Towers[towerType] and not seen[towerType]
			and Config.TowerUnlocked(towerType, cleared, ownedTowers) then
			seen[towerType] = true
			table.insert(list, towerType)
		end
	end
	for _, towerType in (type(saved) == "table" and saved or {}) do
		add(towerType)
	end
	if #list > 0 then
		return list -- (a player who picked gets exactly their picks: a slot they emptied stays empty until they fill it)
	end
	for _, towerType in Config.Loadout.Default do
		add(towerType)
	end
	return list
end
-- a player's loadout as the server published it (the "Loadout" attribute: ids joined by commas), in card order
function Config.LoadoutOf(player)
	local list = {}
	for towerType in string.gmatch(player and player:GetAttribute("Loadout") or "", "[^,]+") do
		if Config.Towers[towerType] then
			table.insert(list, towerType)
		end
	end
	if #list == 0 then
		return Config.LoadoutFor(nil, nil, nil)
	end
	return list
end
function Config.InLoadout(player, towerType)
	return table.find(Config.LoadoutOf(player), towerType) ~= nil
end
-- does a veiled monster walk this map (in a wave, or raised by its boss)? Then a loadout wants a defender that sees
-- them: GameService says so once in the first break of the run.
function Config.MapHasVeil(mapId)
	local map = Config.Maps[mapId]
	for _, wave in map and map.Waves or {} do
		for _, group in ipairs(wave) do
			local enemy = Config.Enemies[group.Enemy]
			local raised = enemy and enemy.Summon and Config.Enemies[enemy.Summon.Enemy]
			if enemy and (enemy.Veil or (raised and raised.Veil)) then
				return true
			end
		end
	end
	return false
end
-- what a loadout can do about veiled monsters: "Lantern" (a Hex Lantern lights them for everyone), "Branch" (a Ranger
-- can become a Hawkeye, a War Drum a Scout Drum, both at level 3) or nil (nothing sees them: only a hero's hit)
function Config.LoadoutSees(list)
	if table.find(list, "HexLantern") then
		return "Lantern"
	end
	return (table.find(list, "Ranger") or table.find(list, "WarDrum")) and "Branch" or nil
end

-- StandIn = true (Config.Towers): the defender plays, but its painted icon and models are not made yet. It is in the
-- game only where ReplicatedStorage has the attribute StandIns = true (the test builds set it; the live game does
-- not), so a merge can never put a part-built defender in front of players. Take StandIn off a defender when its art
-- is uploaded. A hidden defender is not in the shop list, not in a loadout and has no skins.
function Config.TowerShown(towerType)
	local info = Config.Towers[towerType]
	return info ~= nil and (not info.StandIn or game:GetService("ReplicatedStorage"):GetAttribute("StandIns") == true)
end

-- can this player build the tower? cleared = profile.Cleared ([mapId][difficultyId] = true), ownedTowers =
-- profile.Owned.Towers (towers bought with gems before 2026-11-30 stay unlocked). Server and client both ask this.
function Config.TowerUnlocked(towerType, cleared, ownedTowers)
	local info = Config.Towers[towerType]
	if not info or not Config.TowerShown(towerType) then
		return false
	end
	if not info.UnlockMap or (ownedTowers and ownedTowers[towerType] == true) then
		return true
	end
	local won = cleared and cleared[info.UnlockMap]
	if type(won) ~= "table" or next(won) == nil then
		return false
	end
	if not info.UnlockDifficulty then
		return true
	end
	-- won on that difficulty or a harder one
	local need
	for i, d in Config.Difficulties do
		if d.Id == info.UnlockDifficulty then
			need = i
		end
		if need and won[d.Id] then
			return true
		end
	end
	return false
end

-- the short line that says how to unlock a locked tower ("Win Cursed Forest")
function Config.TowerUnlockText(towerType)
	local info = Config.Towers[towerType]
	local map = info and info.UnlockMap and Config.Maps[info.UnlockMap]
	if not map then
		return ""
	end
	local d = info.UnlockDifficulty and Config.FindById(Config.Difficulties, info.UnlockDifficulty)
	return "Win " .. map.Name .. (d and (" on " .. d.Name) or "")
end

-- Tower mastery (Lemp's skins doc, "Play: tower mastery"): kills made by your towers of one type unlock that type's
-- Veteran look, then its Champion look. Earned by playing only, never sold, no random roll; the tower panel shows the
-- next goal as "kills / needed". A kill counts for the tower that lands the killing hit (a Flame Cannon's burn too);
-- a hero's killing blow counts for the hero, not a tower. In a party each player's own towers count for them.
-- Estimate, to be measured in play: about 50-80 kills per tower type in a Normal Cursed Forest run (233 goblins, towers take most), so Veteran comes
-- after about 6-10 runs with that tower and Champion after about 30-50.
-- The look: Model is a painted mark planted on the tower's plinth (the full Ranger art workflow); a tower level may
-- also have its own whole look "<level look>_<suffix>" (tower_ranger_l2_veteran). A tier whose art is not in the
-- game yet is counted but not shown: the panel only promises looks a player can really see.
Config.TowerMastery = {
	Tiers = {
		{ Id = "Veteran", Name = "Veteran", Kills = 500, Model = "mastery_veteran", Suffix = "veteran",
			Color = Color3.fromRGB(205, 190, 160) },
		{ Id = "Champion", Name = "Champion", Kills = 2500, Model = "mastery_champion", Suffix = "champion",
			Color = Color3.fromRGB(255, 210, 90) },
	},
	-- studs (2026-11-30, measured: art/blender/mastery_clip.py): 3.4 is 30 % of a level 1 Ranger; at 4.2 most looks'
	-- roofs, balconies and crystals reach over the spot, so it had to stand 4-6 studs out on the ground
	MarkHeight = 3.4,
	-- where it stands when a look has no spot of its own (TowerService LEVEL_LOOKS "Mark": each look's spot, measured
	-- clear of it; the corner of the 5 x 5 plinth is inside every look's footing). Y above 0: on the footing, that
	-- high over the tower's foot; 0 or below: on the ground beside it, the spike that deep in the ground
	MarkSpot = Vector3.new(-2.0, 0.55, 2.0),
	-- degrees: the cloth faces the run camera's usual side (the film's camera looks along 0.6, 0, 0.8); the looks' spots
	-- are on the right of the tower as that camera sees it, a little toward the camera, so the pole's foot shows
	MarkYaw = 35,
}
Config.SellRefund = 0.7 -- you get back 70% of what you paid
-- Trying a build must never cost you (research report: "get the early investment back"): before the first wave,
-- and for RefundWindow seconds after placing or upgrading, selling gives back everything that was paid.
Config.RefundWindow = 10
Config.TowerSpacing = 6 -- defenders can't stand closer than this

-------------------------------------------------------------------------------
-- Hero: Swordmaster
-------------------------------------------------------------------------------
Config.Hero = {
	Name = "Swordmaster",
	Attack = { Damage = 12, Range = 10, Cooldown = 0.5 }, -- F
	Whirlwind = { Damage = 30, Radius = 14, Cooldown = 8 }, -- E
	Leap = { Damage = 45, Radius = 10, Distance = 30, Cooldown = 10 }, -- R
	DamagePerLevel = 0.15, -- +15% damage each level
	MaxLevel = 10,
	WalkSpeed = 20,
	GemPickupRange = 10,
}
-- hero levels are kept between games (one level and set of stat points per hero)
Config.HeroMaxLevel = 50
Config.DamagePerHeroLevel = 0.03 -- +3% hero damage for every level
function Config.XpForLevel(level)
	return 40 + level * 25
end

-- 1 stat point per level. What one point gives:
Config.StatPoints = {
	{ Id = "Power", Name = "Power", Per = 2, Text = "% hero damage" },
	{ Id = "Vitality", Name = "Vitality", Per = 10, Text = " hero health" },
	{ Id = "Command", Name = "Command", Per = 2, Text = "% defender damage" },
	{ Id = "Engineering", Name = "Engineering", Per = 1.5, Text = "% defender speed and range" },
}
Config.HeroBaseHealth = 100
Config.StatResetGoldPerLevel = 20
Config.FreeStatResetBelow = 10 -- resetting stat points is free until the hero reaches this level

-- the heroes. Abilities are on F, E and R.
Config.Heroes = {
	Swordmaster = {
		Name = "Swordmaster", Color = Color3.fromRGB(200, 220, 255),
		Role = "Close-range fighter, strong against bosses",
		Abilities = { F = "Sword", E = "Whirl", R = "Leap" },
		Help = "F: sword hit (depends on your weapon)  E: spin and hit everything around you  R: jump forward and slam",
	},
	RuneMage = {
		Name = "Rune Mage", Color = Color3.fromRGB(170, 120, 255),
		Role = "Area damage from range, slows groups",
		Abilities = { F = "Bolt", E = "Nova", R = "Meteor" },
		Help = "F: magic bolt at the closest goblin  E: frost nova that slows everything near you  R: meteor on the biggest group",
		-- Origin: where the bolt leaves, the staff's head in the cast pose (studs forward, right, up from the root)
		Bolt = { Damage = 14, Range = 34, Cooldown = 0.6, Origin = { Forward = 5.8, Right = 1.8, Up = 1.4 } },
		Nova = { Damage = 18, Radius = 18, Slow = 0.4, SlowTime = 3, Cooldown = 9 },
		Meteor = { Damage = 80, Radius = 12, Range = 50, Cooldown = 12 },
	},
	Engineer = {
		Name = "Machine Engineer", Color = Color3.fromRGB(255, 170, 60),
		UnlockWins = 1, UnlockText = "Win one run to unlock",
		Role = "Makes defenders stronger, builds turrets",
		Abilities = { F = "Wrench", E = "Overclock", R = "Turret" },
		Help = "F: wrench smack  E: defenders near you shoot 60% faster for 6s  R: build a mini turret for 20s",
		Wrench = { Damage = 10, Range = 9, Targets = 2, Cooldown = 0.55 },
		Overclock = { Radius = 26, Speed = 1.6, Time = 6, Cooldown = 14 },
		Turret = { Damage = 9, Range = 24, Cooldown = 0.4, Time = 20, AbilityCooldown = 18 },
	},
}
Config.Heroes.BeastHunter = {
	Name = "Beast Hunter", Color = Color3.fromRGB(150, 200, 90),
	Role = "Fast single-target damage, nets and a wolf friend",
	Abilities = { F = "Shot", E = "Net", R = "Wolf" },
	Help = "F: quick bow shot at the most dangerous goblin  E: net that holds a group in place  R: call a wolf that bites for 15s",
	-- Origin: where the arrow leaves, the bow in the drawn pose (studs forward, right, up from the root)
	Shot = { Damage = 11, Range = 38, Cooldown = 0.35, Origin = { Forward = 2.4, Right = -0.7, Up = 0.55 } },
	Net = { Radius = 9, Range = 40, Time = 2.5, Cooldown = 10 },
	Wolf = { Damage = 16, Range = 14, Every = 0.6, Time = 15, Cooldown = 20 },
}
-- free from the start: one of each type (melee, ranged, mage). Others unlock by playing.
Config.HeroOrder = { "Swordmaster", "BeastHunter", "RuneMage", "Engineer" }

-- goblins hurt heroes that stand in their way (damage per second)
Config.ContactDamage = { Goblin = 6, Runner = 4, Brute = 18, LootGoblin = 0, GoblinKing = 45,
	EmberImp = 5, ObsidianKnight = 16, MagmaSlime = 8, SlimeBit = 3, MoltenGolem = 50,
	Gloomling = 3, Shade = 7, CrystalBrute = 15, ShadowQueen = 50 }

-------------------------------------------------------------------------------
-- Things to buy with gems. Gems are saved between games.
-------------------------------------------------------------------------------
Config.Swords = {
	{ Id = "Classic", Name = "Classic Blade", Price = 0, Color = Color3.fromRGB(200, 220, 255) },
	{ Id = "Gold", Name = "Drip Blade", Price = 50, Color = Color3.fromRGB(255, 200, 40) },
	{ Id = "Toxic", Name = "Toxic Blade", Price = 80, Color = Color3.fromRGB(80, 255, 80) },
	{ Id = "Baguette", Name = "Le Baguette", Price = 120, Color = Color3.fromRGB(215, 160, 90), Baguette = true },
	{ Id = "Rainbow", Name = "RGB Gamer Blade", Price = 250, Color = Color3.fromRGB(255, 0, 255), Rainbow = true },
	{ Id = "Starforged", Name = "Starforged (Rebirth)", Price = 0, RebirthOnly = true, Color = Color3.fromRGB(255, 250, 200) },
}
Config.Titles = {
	{ Id = "None", Name = "No title", Price = 0 },
	-- the raid's weekly track (shared/Raid Milestones): earned only
	{ Id = "RaidRookie", Name = "Raid Rookie", Price = 0, SeasonOnly = true, Source = "Win a Raid of the Week" },
	{ Id = "RaidVeteran", Name = "Raid Veteran", Price = 0, SeasonOnly = true, Source = "Win the raid in 8 different weeks" },
	{ Id = "RaidLegend", Name = "Raid Legend", Price = 0, SeasonOnly = true, Source = "Win the raid in 12 different weeks" },
	{ Id = "Noob", Name = "Certified Noob", Price = 10 },
	{ Id = "Grass", Name = "Has Never Touched Grass", Price = 40 },
	{ Id = "Bonker", Name = "Professional Goblin Bonker", Price = 75 },
	{ Id = "Npc", Name = "Main Character Energy", Price = 120 },
	{ Id = "Legend", Name = "Portal Protector Supreme", Price = 300 },
	{ Id = "Uprising", Name = "Goblin Uprising Survivor", Price = 0, SeasonOnly = true },
	-- earned on the Mastery Atlas (shared/Atlas Milestones) and at the end of a ranked month (Atlas.Brackets)
	{ Id = "AtlasPathfinder", Name = "Pathfinder", Price = 0, SeasonOnly = true, Source = "Mastery Atlas: 15 stars" },
	{ Id = "AtlasWayfarer", Name = "Wayfarer of Every Road", Price = 0, SeasonOnly = true, Source = "Mastery Atlas: 45 stars" },
	{ Id = "AtlasMaster", Name = "Atlas Master", Price = 0, SeasonOnly = true, Source = "Mastery Atlas: every star" },
	{ Id = "RankSilver", Name = "Silver Defender", Price = 0, SeasonOnly = true, Source = "Finish a ranked season in Silver" },
	{ Id = "RankGold", Name = "Gold Defender", Price = 0, SeasonOnly = true, Source = "Finish a ranked season in Gold" },
	{ Id = "RankPlatinum", Name = "Platinum Defender", Price = 0, SeasonOnly = true, Source = "Finish a ranked season in Platinum" },
	{ Id = "RankDiamond", Name = "Diamond Defender", Price = 0, SeasonOnly = true, Source = "Finish a ranked season in Diamond" },
	{ Id = "RankChampion", Name = "Season Champion", Price = 0, SeasonOnly = true, Source = "Finish a ranked season in the top 100" },
}

-- The 30-day login calendar (Lemp 2026-12-15: the old 7-day reward gave about 430 gems a week, enough to buy the
-- whole shop in no time). A small gift every day, a bigger chest on every 7th day in a row and a big one on day 30.
-- About 520 gems over 30 days (the old one gave about 1,840): the calendar is a reason to come back, not the main
-- way to earn gems (a Normal win is about 70). After day 30 it starts again at day 1; the Day 30 cape comes once.
-- Day = { Gems, Gold, Skin }. Big = drawn as a chest on the calendar.
Config.DailyCalendar = {}
for day = 1, 30 do
	Config.DailyCalendar[day] = day % 2 == 1 and { Gems = 5 } or { Gems = 5, Gold = 150 }
end
Config.DailyCalendar[7] = { Gems = 25, Gold = 500, Big = true }
Config.DailyCalendar[14] = { Gems = 40, Gold = 800, Big = true }
Config.DailyCalendar[21] = { Gems = 60, Gold = 1200, Big = true }
Config.DailyCalendar[28] = { Gems = 80, Gold = 1500, Big = true }
Config.DailyCalendar[30] = { Gems = 200, Gold = 2500, Skin = "CapeLoyal", Big = true }
Config.DailyCooldownHours = 20 -- how long until you can claim again
Config.DailyStreakHours = 48 -- miss it longer than this and the calendar starts over at day 1 (7 days IN A ROW)
-- finish all of today's daily quests: one more chest on top (shown in the Rewards screen under the quests)
Config.QuestBonus = { Gems = 10, Gold = 400 }

-- which calendar day a streak count is on (1-30, then round again)
function Config.CalendarDay(streak)
	return (math.max(streak, 1) - 1) % #Config.DailyCalendar + 1
end

-- A loot hunt you can follow (research report, priority three): each boss shows the one reward it carries.
-- The first win against it gives that reward for sure. After that every boss kill fills a meter (Fill by
-- difficulty) and a full meter gives it again at your current item level, so a bad roll never wastes a run;
-- DropChance is the small extra surprise per kill. Item = an Items.WeaponTypes id (a unique weapon).
Config.BossRewards = {
	GoblinKing = { Item = "KingsCleaver", Rarity = 5, Stats = { "Power", "Command", "Crit" }, Meter = 8,
		Fill = { Easy = 1, Normal = 2, Hard = 3, Insane = 4, Mythic = 4 }, DropChance = 0.08 },
	MoltenGolem = { Item = "CinderMaul", Rarity = 5, Stats = { "Power", "Engineering", "Crit" }, Meter = 8,
		Fill = { Easy = 1, Normal = 2, Hard = 3, Insane = 4, Mythic = 4 }, DropChance = 0.08 },
	ShadowQueen = { Item = "NightglassBlades", They = "She", Them = "her", Rarity = 5, Stats = { "Command", "Engineering", "Crit" }, Meter = 8,
		Fill = { Easy = 1, Normal = 2, Hard = 3, Insane = 4, Mythic = 4 }, DropChance = 0.08 },
	-- Maps 4 and 5 (blind check 2026-12-18: they had no chase loot)
	StormRoc = { Item = "Stormcaller", They = "It", Them = "it", Rarity = 5, Stats = { "Power", "Crit", "Engineering" }, Meter = 8,
		Fill = { Easy = 1, Normal = 2, Hard = 3, Insane = 4, Mythic = 4 }, DropChance = 0.08 },
	BoneKing = { Item = "GravelightBlade", Rarity = 5, Stats = { "Command", "Power", "Crit" }, Meter = 8,
		Fill = { Easy = 1, Normal = 2, Hard = 3, Insane = 4, Mythic = 4 }, DropChance = 0.08 },
}

-- Reasons to come back (Lemp 2026-11-23: "increase the player return rate"). All of it is earned by playing.
Config.ComeBack = {
	-- the first win of each day (UTC): the run's gold is multiplied and a bonus chest (Rare or better) is added
	FirstWinGold = 2,
	-- while you are away your equipped pet digs up gold: per hour by pet rarity, +10% per pet level, x2 evolved,
	-- x2 Golden, x4 Rainbow (Config.PetTiers).
	-- Counted from MinMinutes away, up to MaxHours, so a night's sleep fills it and a week away gives no more.
	AwayGoldPerHour = { 25, 35, 50, 80, 120, 180 },
	AwayMinMinutes = 30,
	AwayMaxHours = 10,
	-- the Rift map changes every Monday: gear drops this many times as often there
	RiftDrops = 2,
}
function Config.Today()
	return os.date("!%Y-%m-%d")
end
-- this week's Rift map (a different map each week, in Config.MapOrder)
function Config.RiftMap()
	local week = (os.time() - 4 * 86400) // (7 * 86400)
	return Config.MapOrder[week % #Config.MapOrder + 1]
end

-- gold (kept between games, spent on gear upgrades) at the end of a game
Config.GoldPerWave = 25
Config.GoldPerKill = 1

-- gems at the end of a game
Config.GemsPerWave = 3
Config.GemsForWin = 40

-------------------------------------------------------------------------------
-- Sounds. The rbxasset ones come with Roblox. You can swap in sounds from
-- the Creator Store later: "rbxassetid://123456".
-------------------------------------------------------------------------------
-- The game's sounds (2026-12-17, Lemp: "the sounds are still extremely bad in the whole game"). Until then every one
-- was a Roblox engine file (goblins said "oof", coins were the volume-slider tick). Now each is a free CC0 recording,
-- cut and levelled for phone speakers by art/sounds/sfx.py (all files the same loudness: the mix is Volume here),
-- uploaded by scripts/upload_sounds.py, which writes the ids into shared/SoundIds.luau.
--   File = the uploaded file's name (art/sounds/<File>.ogg); Old = the engine file used until it is uploaded
--   (a sound with neither is left out: nothing plays, nothing fails the sound check)
--   Pitch = a random playback speed in this range for every play (the same file never sounds twice the same)
--   Gap = seconds before the same sound may play again anywhere (default 0.07): many towers, one clear sound
-- Where they play: Ui.playSound (buttons, this device), SoundBank.PlayAt (a spot in the world, this device; the
-- server's Sound.Play sends it to every player), Sfx.client (wave start, victory, defeat), TowerLife (shots).
local SoundIds = require(script.Parent.SoundIds)
local SOUNDS = {
	-- buttons and rewards
	Click = { File = "click", Old = "rbxasset://sounds/volume_slider.ogg", Volume = 0.35, Pitch = { 0.97, 1.05 } },
	Coin = { File = "coin", Old = "rbxasset://sounds/volume_slider.ogg", Volume = 0.4, Pitch = { 0.95, 1.08 } },
	Sell = { File = "sell", Volume = 0.5, Pitch = { 0.96, 1.04 } },
	Upgrade = { File = "upgrade", Volume = 0.5, Pitch = { 0.98, 1.02 } },
	-- the fight
	Swing = { File = "swing", Old = "rbxasset://sounds/action_jump.mp3", Volume = 0.45, Pitch = { 0.92, 1.08 } },
	Build = { File = "build", Old = "rbxasset://sounds/action_jump_land.mp3", Volume = 0.6, Pitch = { 0.94, 1.04 } },
	Land = { File = "land", Old = "rbxasset://sounds/action_jump_land.mp3", Volume = 0.6, Pitch = { 0.9, 1.0 } },
	Explosion = { File = "explosion", Old = "rbxasset://sounds/impact_explosion_03.mp3", Volume = 0.42, Pitch = { 0.9, 1.06 }, Gap = 0.15 },
	CannonShot = { File = "cannon_shot", Volume = 0.28, Pitch = { 0.92, 1.06 }, Gap = 0.15 },
	ArrowShot = { File = "arrow_shot", Volume = 0.28, Pitch = { 0.92, 1.1 }, Gap = 0.12 },
	BallistaShot = { File = "ballista_shot", Volume = 0.45, Pitch = { 0.94, 1.04 }, Gap = 0.15 },
	Frost = { File = "frost", Old = "rbxasset://sounds/impact_water.mp3", Volume = 0.32, Pitch = { 0.94, 1.08 }, Gap = 0.2 },
	Zap = { File = "zap", Old = "rbxasset://sounds/impact_explosion_03.mp3", Volume = 0.38, Pitch = { 0.92, 1.08 }, Gap = 0.15 },
	PortalHit = { File = "portal_hit", Old = "rbxasset://sounds/ouch.ogg", Volume = 0.7, Pitch = { 0.97, 1.03 }, Gap = 0.3 },
	GoblinDie = { File = "goblin_die", Old = "rbxasset://sounds/oof.ogg", Volume = 0.3, Pitch = { 0.95, 1.2 }, Gap = 0.1 },
	BossRoar = { File = "boss_roar", Volume = 0.9, Pitch = { 0.95, 1.0 }, Gap = 2 },
	BossDie = { File = "boss_die", Old = "rbxasset://sounds/oof.ogg", Volume = 0.9, Pitch = { 0.95, 1.0 }, Gap = 1 },
	Sneak = { File = "sneak", Old = "rbxasset://sounds/action_footsteps_plastic.mp3", Volume = 0.6, Pitch = { 1.0, 1.15 }, Gap = 0.25 },
	-- the run's big moments (this device only)
	WaveStart = { File = "wave_start", Volume = 0.5 },
	Victory = { File = "victory", Volume = 0.6 },
	Defeat = { File = "defeat", Volume = 0.6 },
	-- pet moves (made from code: art/sounds/pet_sounds.py; played by PetFollow at the pet, quiet, a few times a minute)
	PetPounce = { Id = "rbxassetid://108573592683800", Volume = 0.45, Pitch = { 0.96, 1.04 } },
	PetRally = { Id = "rbxassetid://138761381729872", Volume = 0.3, Pitch = { 0.96, 1.04 } },
	PetMark = { Id = "rbxassetid://99606147842320", Volume = 0.3, Pitch = { 0.96, 1.04 } },
	PetSpark = { Id = "rbxassetid://107579833673360", Volume = 0.3, Pitch = { 0.96, 1.04 } },
	PetDig = { Id = "rbxassetid://73012526581803", Volume = 0.4, Pitch = { 0.96, 1.04 } },
}
Config.Sounds = {}
for name, info in SOUNDS do
	local id = info.Id or (info.File and SoundIds[info.File]) or info.Old
	if id then
		info.Id = id
		Config.Sounds[name] = info
	end
end

-- the nearest spot on the middle line of one road (route = its whole walk, Config.Paths): { Distance = studs walked
-- from its start to the spot, Point (y = 0), Dir = the way enemies walk there, Offset = how far `pos` is from it,
-- Length = the whole route, Bend = studs to the nearest bend }
local function routeSpot(pts, flat)
	local walked, best = 0, nil
	local corners = { 0 }
	for i = 1, #pts - 1 do
		local a, b = Vector3.new(pts[i].X, 0, pts[i].Z), Vector3.new(pts[i + 1].X, 0, pts[i + 1].Z)
		local length = (b - a).Magnitude
		if length > 0 then
			local t = math.clamp((flat - a):Dot(b - a) / (length * length), 0, 1)
			local point = a + (b - a) * t
			local offset = (flat - point).Magnitude
			if not best or offset < best.Offset then
				best = { Distance = walked + length * t, Point = point, Dir = (b - a).Unit, Offset = offset }
			end
		end
		walked += length
		corners[#corners + 1] = walked
	end
	if not best then
		return nil
	end
	best.Length = walked
	best.Bend = math.huge
	for i = 2, #corners - 1 do
		best.Bend = math.min(best.Bend, math.abs(corners[i] - best.Distance))
	end
	return best
end

-- the nearest spot on the middle line of the path, on any road: routeSpot's fields of the nearest road, plus
-- Route = which road (Config.Paths), At = { [route] = Distance } for every road through that spot (a spot on the
-- shared stretch is on both), Start = studs from the nearest camp. Path defenders (the Oak Barricade) snap to it,
-- server and client alike.
function Config.PathSpot(pos)
	local flat = Vector3.new(pos.X, 0, pos.Z)
	local spots, best = {}, nil
	for r, pts in Config.Paths or { Config.Path } do
		local spot = routeSpot(pts, flat)
		spots[r] = spot
		if spot and (not best or spot.Offset < best.Offset - 0.01) then
			best = spot
			best.Route = r
		end
	end
	if not best then
		return nil
	end
	best.At, best.Start = {}, math.huge
	for r, spot in spots do
		if (spot.Point - best.Point).Magnitude < 0.05 then
			best.At[r] = spot.Distance
			best.Start = math.min(best.Start, spot.Distance)
			best.Bend = math.min(best.Bend, spot.Bend)
		end
	end
	return best
end

-- where a spot `distance` studs along road `route` is (y = 0), and the way enemies walk there
function Config.RoutePoint(route, distance)
	local pts = (Config.Paths or { Config.Path })[route or 1] or Config.Path
	for i = 1, #pts - 1 do
		local length = (pts[i + 1] - pts[i]).Magnitude
		if distance <= length or i == #pts - 1 then
			local t = length > 0 and math.clamp(distance / length, 0, 1) or 0
			return pts[i]:Lerp(pts[i + 1], t), (pts[i + 1] - pts[i]).Unit
		end
		distance -= length
	end
	return pts[#pts], Vector3.new(1, 0, 0)
end

-- can a path defender stand at this spot? `others` = { Distance along the path } of the path defenders already built.
-- returns ok, reason, spot (the snapped PathSpot)
function Config.CanPlaceOnPath(pos, others)
	local spot = Config.PathSpot(pos)
	if not spot or spot.Offset > Config.PathWidth / 2 + 2 then
		return false, "Build it on the path", spot
	end
	local rules = Config.Barricade
	if spot.Start < rules.FromStart then
		return false, "Too close to where enemies come in", spot
	end
	if spot.Length - spot.Distance < rules.FromPortal then
		return false, "Too close to the portal", spot
	end
	if spot.Bend < rules.FromBend then
		return false, "Too close to a bend", spot
	end
	-- (each other one: its At, { [route] = distance }; a plain number is a distance on road 1)
	for _, other in others or {} do
		local at = type(other) == "number" and { other } or other
		for r, d in at do
			if spot.At[r] and math.abs(d - spot.At[r]) < rules.Spacing then
				return false, "Too close to another barricade", spot
			end
		end
	end
	return true, nil, spot
end

-- how far a point is from the middle line of the path (of any road)
function Config.DistanceToPath(pos)
	local best = math.huge
	local flat = Vector3.new(pos.X, 0, pos.Z)
	for _, pts in Config.Paths or { Config.Path } do
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local t = math.clamp((flat - a):Dot(b - a) / (b - a):Dot(b - a), 0, 1)
			best = math.min(best, (flat - (a + (b - a) * t)).Magnitude)
		end
	end
	return best
end

-------------------------------------------------------------------------------
-- Weekly event: one twist for every run, changes each week (Monday, UTC)
-------------------------------------------------------------------------------
Config.WeeklyEvents = {
	{ Id = "GoldRush", Name = "Goblin Gold Rush", Text = "+50% mana from every kill", Mana = 1.5 },
	{ Id = "Zoomies", Name = "Zoomies Week", Text = "Enemies are 25% faster, +30% gems", Speed = 1.25, Gems = 1.3 },
	{ Id = "Chonky", Name = "Chonky Week", Text = "Enemies have 40% more health, better loot", Health = 1.4, Luck = 1.6 },
	{ Id = "GlassCannons", Name = "Glass Cannons", Text = "Defenders deal +30% damage, the portal has 50 health",
		TowerDamage = 1.3, PortalHealth = 50 },
}
function Config.WeeklyEvent()
	-- weeks counted from a Monday so the event changes on Monday
	local week = (os.time() - 4 * 86400) // (7 * 86400)
	return Config.WeeklyEvents[week % #Config.WeeklyEvents + 1]
end

Config.SetMap("CursedForest")

function Config.FindById(list, id)
	for _, item in list do
		if item.Id == id then
			return item
		end
	end
	return nil
end

-------------------------------------------------------------------------------
-- Guilds (2026-12-16, GuildService + Guild.client): join or make a guild, 3 weekly guild quests, one shared
-- weekly goal with 5 reward steps, a guild board in the Outpost. Names are picked from word lists (no typing:
-- safe for kids, works on a controller, nothing to filter). Rewards are earned only; nothing here is sold.
-------------------------------------------------------------------------------
Config.Guild = {
	MaxMembers = 20,
	CreateGold = 500, -- making a guild costs earned gold (stops throwaway guilds), joining is free
	CreateWins = 1, -- map wins needed before making a guild (anyone can join one)
	ClaimMin = 50, -- your own guild points this week before you can open the weekly chests (no join-and-grab)
	FriendBonus = 1.5, -- points x1.5 while a guildmate plays in the same server (play together)
	ActionCooldown = 2, -- seconds between join/leave/make presses
	FlushSeconds = 60, -- how often a server writes its guild points and reads its guilds back
	-- guild points from playing (QuestService kinds), for each player in the run
	Points = { Waves = 1, Win = 5, WinHard = 5, Boss = 10 },
	-- the shared weekly goal (guild points). Each step pays every member who has ClaimMin points this week.
	-- A step reached last week can still be opened this week (never lost to a reset).
	Steps = {
		{ At = 400, Gold = 600, Gems = 10 },
		{ At = 1500, Gold = 1200, Gems = 20, Scrolls = 1 },
		{ At = 4000, Gold = 2500, Gems = 30, Scrolls = 2 },
		{ At = 9000, Gold = 4000, Gems = 50, Scrolls = 3 },
		{ At = 16000, Gold = 6000, Gems = 80, Scrolls = 5 },
	},
	-- weekly guild quests: the same 3 for every guild each week (Monday, like the weekly event); a done quest
	-- pays you gold and puts its Points into the guild's goal
	QuestsPerWeek = 3,
	Quests = {
		{ Id = "Waves", Text = "Clear %d waves", Goal = 150, Points = 120, Gold = 600 },
		{ Id = "Kills", Text = "Defeat %d enemies", Goal = 2500, Points = 120, Gold = 600 },
		{ Id = "Win", Text = "Win %d runs", Goal = 8, Points = 150, Gold = 800 },
		{ Id = "WinHard", Text = "Win %d runs on Hard or Insane", Goal = 3, Points = 180, Gold = 900 },
		{ Id = "Boss", Text = "Defeat %d bosses", Goal = 6, Points = 150, Gold = 800 },
		{ Id = "LootGoblin", Text = "Catch %d Loot Goblins", Goal = 8, Points = 120, Gold = 600 },
		{ Id = "Build", Text = "Build %d defenders", Goal = 150, Points = 100, Gold = 500 },
		{ Id = "Upgrade", Text = "Upgrade gear %d times", Goal = 15, Points = 100, Gold = 500 },
	},
	-- the name: first + second + third word ("Brave Wolves of Emberfall"), about 9,000 names
	Words1 = { "Brave", "Mighty", "Swift", "Golden", "Silver", "Iron", "Wild", "Lucky", "Clever", "Bold", "Shiny", "Stormy",
		"Frosty", "Fiery", "Mossy", "Starry", "Royal", "Sneaky", "Jolly", "Thunder", "Crystal", "Amber", "Shadow", "Sunny" },
	Words2 = { "Wolves", "Dragons", "Goblins", "Knights", "Rangers", "Owls", "Foxes", "Bears", "Griffins", "Wizards",
		"Badgers", "Lions", "Ravens", "Turtles", "Hammers", "Shields", "Lanterns", "Arrows", "Golems", "Sparks", "Acorns",
		"Comets", "Tigers", "Otters" },
	Words3 = { "of the Keep", "of Emberfall", "of the Forest", "of the Caves", "of the Cliffs", "of the Crypt", "of the Harbour",
		"of the North", "of the Dawn", "of the Moon", "of the Stars", "of the Hills", "of the River", "of the Storm",
		"of the Oak", "of the Gate" },
	-- the crest: an emblem (Icons drawn shapes) on a coloured shield
	Emblems = { "Heroes", "Pets", "Season", "Gem", "Summon", "Book", "Quests", "HexLantern" },
	Colours = { Color3.fromRGB(196, 64, 52), Color3.fromRGB(52, 110, 196), Color3.fromRGB(60, 150, 70), Color3.fromRGB(200, 150, 40),
		Color3.fromRGB(130, 70, 170), Color3.fromRGB(40, 150, 150), Color3.fromRGB(210, 110, 40), Color3.fromRGB(90, 90, 100) },
	-- the code friends type to join across servers: 6 letters, no 0/O/1/I mix-ups
	CodeLetters = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789",
	CodeLength = 6,
}
-- the guild week: counted from a Monday (00:00 UTC), the same week as Config.WeeklyEvent
function Config.GuildWeek(now)
	return ((now or os.time()) - 4 * 86400) // (7 * 86400)
end
function Config.GuildName(n1, n2, n3)
	local g = Config.Guild
	if not (g.Words1[n1] and g.Words2[n2] and g.Words3[n3]) then
		return nil
	end
	return g.Words1[n1] .. " " .. g.Words2[n2] .. " " .. g.Words3[n3]
end

-- Co-op (docs/coop.md): own mana, own Build Points, own defenders. The team earns TeamExtra more per extra
-- player (the same as the monsters' extra health, HealthPerExtraPlayer), split evenly between the players who are
-- playing. Each player's Build Points = BuildLimit x that share (30 solo, 21 / 17 / 16 each with 2 / 3 / 4 players).
Config.Coop = {
	TeamExtra = 0.35,
	MinStartShare = 0.6, -- start mana never below 60% of solo (120 of 200: everyone can build at once)
	AwayAfter = 120, -- seconds without input or moving: no mana share until they are back
	Give = 50, -- one tap on a teammate gives them this much of your mana
}

return Config
