-- The loot hunt (core loop blind test, 2026-12-10, Lemp picked option A): what makes the NEXT run worth playing.
--   Named Legendaries   one per map and difficulty (Normal, Hard, Insane), each with its own effect in a fight
--   Legends book        every named Legendary and boss weapon, where it drops and how close you are
--   Awakening           a copy of a named Legendary or a boss weapon merges into yours: 3 steps, each stronger
--   Reroll forge        pay gold and scrap, see 3 new rolls of an item, keep one of them or the old one (no paid luck)
--   Bad-luck shield     after BadLuckRuns won runs in a row with no upgrade, the Boss Chest is an upgrade
--   Next goal           one line after every run that says what to chase next
-- The numbers are checked by scripts/core_loop_sim.py (at least 1 meaningful drop per run, runs 1 to 60): change
-- them there too.
local Config = require(script.Parent.Config)
local Items = require(script.Parent.Items)

local Loot = {}

-- bad-luck shield: this many won runs in a row without an upgrade, and the next Boss Chest is one
Loot.BadLuckRuns = 2
-- the shield's chest is at least this much better than what you wear in that slot (a real upgrade, not +0.01%)
Loot.BadLuckMargin = 1.03
-- how often the Boss Chest picks your weakest slot (for this item level) instead of a random one
Loot.SmartChest = 0.5

-- named Legendaries: the chance per won run on its map and difficulty, and the win that brings it for sure
Loot.NamedChance = 0.5
Loot.NamedSureBy = 3
-- a named item rolls its numbers this much higher than a plain Legendary (its effect is the real prize)
Loot.NamedStatMult = 1.1
Loot.HuntDifficulties = { "Normal", "Hard", "Insane" }

-- The named Legendaries. Effect numbers grow with awakening (Loot.PerkValue). 6A: every effect is small, short
-- and on the enemy, never on the hero; the text says what it does in a 9-year-old's words.
--   Root     every Every s your next hit holds the enemy in place for Time s
--   Leech    your hero's kills heal Heal of your health
--   Burst    an enemy your hero defeats bursts: Share of the killing hit to enemies within Radius
--   Burn     your hits set enemies on fire: Share of the hit each second for Time s
--   Pulse    every Every s your next hit sends a shockwave: Share of the hit to enemies within Radius
--   Blast    your critical hits blast: Share of the hit to enemies within Radius
--   Chill    your hits slow enemies to Slow speed for Time s
--   Echo     every Count-th hit strikes again a moment later for Share of the hit
--   Chain    every Count-th hit jumps to Targets more enemies for Share of the hit
Loot.Named = {
	Bramblehide = { Name = "Bramblehide Boots", Slot = "Boots", Base = "Boots", Map = "CursedForest", Difficulty = "Normal",
		Stats = { "Crit", "Power", "Command" }, Color = Color3.fromRGB(120, 200, 90),
		Perk = { Kind = "Root", Every = 3, Time = 0.8 }, Text = "Every 3 s a hit roots the enemy in brambles" },
	Hollowbark = { Name = "Hollowbark Charm", Slot = "Trinket", Base = "Charm", Map = "CursedForest", Difficulty = "Hard",
		Stats = { "GoldFind", "Power", "Crit" }, Color = Color3.fromRGB(170, 220, 120),
		Perk = { Kind = "Leech", Heal = 0.03 }, Text = "Your hero's kills heal you a little" },
	Wildheart = { Name = "Wildheart Greatsword", Slot = "Weapon", Base = "Greatsword", Map = "CursedForest", Difficulty = "Insane",
		Stats = { "Power", "Command", "Crit" }, Color = Color3.fromRGB(150, 230, 90),
		Perk = { Kind = "Burst", Share = 0.4, Radius = 7 }, Text = "Enemies you defeat burst into spores that hurt the ones around" },
	Cinderstep = { Name = "Cinderstep Greaves", Slot = "Boots", Base = "Greaves", Map = "MagmaFortress", Difficulty = "Normal",
		Stats = { "Crit", "Power", "Engineering" }, Color = Color3.fromRGB(255, 140, 60),
		Perk = { Kind = "Burn", Share = 0.15, Time = 3 }, Text = "Your hits set enemies on fire" },
	Forgeheart = { Name = "Forgeheart Mail", Slot = "Armor", Base = "Mail", Map = "MagmaFortress", Difficulty = "Hard",
		Stats = { "Engineering", "Command", "Power" }, Color = Color3.fromRGB(255, 120, 50),
		Perk = { Kind = "Pulse", Every = 6, Share = 0.6, Radius = 8 }, Text = "Every 6 s a hit sends out a molten shockwave" },
	Magmaw = { Name = "Magmaw Longsword", Slot = "Weapon", Base = "Longsword", Map = "MagmaFortress", Difficulty = "Insane",
		Stats = { "Power", "Crit", "Engineering" }, Color = Color3.fromRGB(255, 100, 40),
		Perk = { Kind = "Blast", Share = 0.5, Radius = 6 }, Text = "Critical hits blast the enemies around" },
	Glimmerhood = { Name = "Glimmerhood", Slot = "Helmet", Base = "Hood", Map = "CrystalCaves", Difficulty = "Normal",
		Stats = { "Command", "Engineering", "Crit" }, Color = Color3.fromRGB(150, 220, 255),
		Perk = { Kind = "Chill", Slow = 0.7, Time = 1.5 }, Text = "Your hits chill enemies so they walk slower" },
	Echoplate = { Name = "Echoplate", Slot = "Armor", Base = "Chestplate", Map = "CrystalCaves", Difficulty = "Hard",
		Stats = { "Engineering", "Power", "Crit" }, Color = Color3.fromRGB(180, 200, 255),
		Perk = { Kind = "Echo", Count = 5, Share = 0.6 }, Text = "Every 5th hit strikes a second time" },
	Starshard = { Name = "Starshard Blades", Slot = "Weapon", Base = "TwinBlades", Map = "CrystalCaves", Difficulty = "Insane",
		Stats = { "Power", "Command", "Crit" }, Color = Color3.fromRGB(200, 170, 255),
		Perk = { Kind = "Chain", Count = 4, Targets = 2, Share = 0.5 }, Text = "Every 4th hit jumps to 2 more enemies" },
	-- Maps 4 and 5 (blind check 2026-12-18: they had no chase loot)
	Gustguard = { Name = "Gustguard Helm", Slot = "Helmet", Base = "Helm", Map = "StormspireCliffs", Difficulty = "Normal",
		Stats = { "Command", "Crit", "Power" }, Color = Color3.fromRGB(150, 200, 240),
		Perk = { Kind = "Pulse", Every = 5, Share = 0.5, Radius = 7 }, Text = "Every 5 s a hit sends out a gust that hurts the enemies around" },
	Thunderbound = { Name = "Thunderbound Ring", Slot = "Trinket", Base = "Ring", Map = "StormspireCliffs", Difficulty = "Hard",
		Stats = { "GoldFind", "Crit", "Power" }, Color = Color3.fromRGB(120, 170, 255),
		Perk = { Kind = "Chain", Count = 5, Targets = 2, Share = 0.4 }, Text = "Every 5th hit jumps as lightning to 2 more enemies" },
	Skyrender = { Name = "Skyrender Greatsword", Slot = "Weapon", Base = "Greatsword", Map = "StormspireCliffs", Difficulty = "Insane",
		Stats = { "Power", "Crit", "Engineering" }, Color = Color3.fromRGB(110, 150, 255),
		Perk = { Kind = "Blast", Share = 0.5, Radius = 7 }, Text = "Critical hits call thunder down on the enemies around" },
	Gravedust = { Name = "Gravedust Sandals", Slot = "Boots", Base = "Sandals", Map = "SunkenCrypt", Difficulty = "Normal",
		Stats = { "Crit", "Command", "Power" }, Color = Color3.fromRGB(200, 210, 170),
		Perk = { Kind = "Root", Every = 3.5, Time = 0.8 }, Text = "Every 3.5 s a hit makes bony hands grab the enemy" },
	Lichward = { Name = "Lichward Crown", Slot = "Helmet", Base = "Crown", Map = "SunkenCrypt", Difficulty = "Hard",
		Stats = { "Command", "Engineering", "Power" }, Color = Color3.fromRGB(130, 230, 210),
		Perk = { Kind = "Echo", Count = 5, Share = 0.6 }, Text = "Every 5th hit, a ghost blade strikes again" },
	Souldrinker = { Name = "Souldrinker Blades", Slot = "Weapon", Base = "TwinBlades", Map = "SunkenCrypt", Difficulty = "Insane",
		Stats = { "Power", "Command", "Crit" }, Color = Color3.fromRGB(110, 240, 200),
		Perk = { Kind = "Leech", Heal = 0.04 }, Text = "Your hero's kills drink a little health back" },
}
-- the book's order: map by map, easiest first
Loot.NamedOrder = { "Bramblehide", "Hollowbark", "Wildheart", "Cinderstep", "Forgeheart", "Magmaw", "Glimmerhood",
	"Echoplate", "Starshard", "Gustguard", "Thunderbound", "Skyrender", "Gravedust", "Lichward", "Souldrinker" }

-- the named Legendary of a map and difficulty (nil: none, e.g. Easy)
function Loot.NamedFor(mapId, difficultyId)
	for _, id in Loot.NamedOrder do
		local n = Loot.Named[id]
		if n.Map == mapId and n.Difficulty == difficultyId then
			return id
		end
	end
	return nil
end

-- the hunt key a won run counts for: Mythic tiers share one per map (any of the map's three drops there)
function Loot.HuntKey(mapId, difficultyId)
	if difficultyId == "Mythic" then
		return mapId .. "/Mythic"
	end
	return Loot.NamedFor(mapId, difficultyId) and (mapId .. "/" .. difficultyId) or nil
end

-------------------------------------------------------------------------------
-- awakening: a copy merges into the one you have (named Legendaries and boss weapons)
-------------------------------------------------------------------------------
Loot.AwakenSteps = Items.AwakenSteps
-- an effect's number at an awakening step: stronger amounts, shorter waits
local GROWS = { Time = 0.2, Heal = 0.2, Share = 0.2, Bonus = 0.2, Radius = 0.1, Targets = 0 }
local SHRINKS = { Every = 0.12, Count = 0 }
function Loot.PerkValue(perk, key, awaken)
	local v = perk[key]
	awaken = awaken or 0
	if key == "Slow" then
		return math.max(0.4, v - 0.05 * awaken) -- (slower is stronger)
	elseif GROWS[key] then
		return v * (1 + GROWS[key] * awaken)
	elseif SHRINKS[key] then
		return key == "Count" and math.max(2, v - (awaken >= 3 and 1 or 0)) or v * (1 - SHRINKS[key] * awaken)
	end
	return v
end

-- the boss weapons' own effects (Items.WeaponTypes) at an awakening step
function Loot.BossWeaponValue(weapon, key, awaken)
	awaken = awaken or 0
	if key == "ArmorBreak" then
		return weapon.ArmorBreak + awaken -- 3, 4, 5, 6 s
	elseif key == "QuakeEvery" then
		return weapon.Quake.Every - 0.3 * awaken -- 2.5 down to 1.6 s
	elseif key == "QuakeSlow" then
		return weapon.Quake.Slow - 0.05 * awaken -- 65% down to 50% speed
	elseif key == "MarkBonus" then
		return weapon.Mark.Bonus + 0.05 * awaken -- 25% up to 40%
	elseif key == "SkyboltEvery" then
		return weapon.Skybolt.Every - 0.3 * awaken -- 3 down to 2.1 s
	elseif key == "SkyboltShare" then
		return weapon.Skybolt.Share + 0.1 * awaken -- 60% up to 90% of the hit
	elseif key == "GravelightRadius" then
		return weapon.Gravelight.Radius + 2 * awaken -- 12 up to 18 studs
	elseif key == "GravelightTime" then
		return weapon.Gravelight.Time + 0.5 * awaken -- 3 up to 4.5 s
	end
	return nil
end

-- what one more awakening step does, in words (the book and the item panel)
Loot.AwakenText = "Each copy you find merges into yours: +" .. math.floor(Items.AwakenStat * 100 + 0.5)
	.. "% stats and a stronger effect, up to " .. Items.AwakenSteps .. " times"

-------------------------------------------------------------------------------
-- reroll forge: gold and scrap only (never gems or Robux), pick 1 of 3 new rolls or keep the old one
-------------------------------------------------------------------------------
Loot.RerollOptions = 3
Loot.RerollMinRarity = 3 -- Rare and better (a Common is cheaper to replace than to reroll)
function Loot.RerollCost(item)
	local times = math.min(item.rerolls or 0, 6)
	local gold = math.floor(60 * item.rarity ^ 1.5 * (1 + 0.5 * times) / 10 + 0.5) * 10
	local scrap = item.rarity * 3
	return gold, scrap
end

-------------------------------------------------------------------------------
-- where a named Legendary drops, in words (the book)
-------------------------------------------------------------------------------
function Loot.SourceText(id)
	local n = Loot.Named[id]
	local map = Config.Maps[n.Map]
	return string.format("%s, %s: about 1 in %d wins, sure by win %d", map and map.Name or n.Map, n.Difficulty,
		math.floor(1 / Loot.NamedChance + 0.5), Loot.NamedSureBy)
end

-- each boss's map (its weapon drops there)
Loot.BossMaps = { GoblinKing = "CursedForest", MoltenGolem = "MagmaFortress", ShadowQueen = "CrystalCaves",
	StormRoc = "StormspireCliffs", BoneKing = "SunkenCrypt" }
Loot.BossOrder = { "GoblinKing", "MoltenGolem", "ShadowQueen", "StormRoc", "BoneKing" }
function Loot.BossSource(bossName)
	local map = Config.Maps[Loot.BossMaps[bossName] or ""]
	return (map and map.Name or "Its map") .. ": first boss win, then every full boss meter"
end

return Loot
