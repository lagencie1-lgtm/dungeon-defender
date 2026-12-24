-- Collectible defenders ("units"), summoned from banners (Lemp 2026-12-10: paid summons are allowed, "make it better
-- than those games do it"). Every unit is a variant of one of our six defenders with its own numbers and its own
-- trick (Trait). On the battle map nothing new to learn: the build bar still has six cards, and each card builds the
-- unit the player picked for that defender in the Summon screen (Squad). No unit picked = the plain defender.
--
-- The fair rules, each checked by the autotest ("summon odds, pity and stars"):
--  * the exact odds of the NEXT summon, for every unit, are on screen before every summon (Units.Odds is what the
--    server rolls with and what the screen shows)
--  * visible pity, one count for all banners, free summons count too: PityLegend summons without a Legendary or
--    better make the next one a sure Legendary or better; PityMythic summons without a Mythic make it a sure Mythic
--  * duplicates are never wasted: a copy adds a star (+StarBonus each, up to MaxStars), past that it pays Crests
--  * every summon pays 1 Crest, and Crests buy any unit you choose (Units.CrestPrice): the "spark", so the unit you
--    want is always reachable at a known cost
--  * a free summon currency (Scrolls) from every map win, never sold
--  * a fixed gem price for every unit (Units.GemPrice): the route for players whose country restricts paid random
--    items (Roblox PolicyService), open to everyone
--  * no luck potions, no timers, no banner that goes away (every banner is always open)
local Units = {}

-- rarity index = Items.Rarities (3 Rare, 4 Epic, 5 Legendary, 6 Mythic); Chance = percent of a normal summon
Units.Rarities = {
	{ Rarity = 3, Chance = 72 },
	{ Rarity = 4, Chance = 22 },
	{ Rarity = 5, Chance = 5.2 },
	{ Rarity = 6, Chance = 0.8 },
}
Units.LegendRarity = 5
Units.MythicRarity = 6
Units.PityLegend = 80 -- the 80th summon without a Legendary or better is a sure Legendary or better
Units.PityMythic = 250 -- the 250th summon without a Mythic is a sure Mythic
Units.MaxStars = 5
Units.StarBonus = 0.04 -- each star past the first: +4 % damage (health for a wall)
-- a copy of a unit already at MaxStars pays these Crests instead (by rarity)
Units.SpareCrests = { [3] = 3, [4] = 8, [5] = 25, [6] = 60 }
Units.CrestsPerSummon = 1
Units.CrestPrice = { [3] = 25, [4] = 70, [5] = 220, [6] = 600 }
Units.GemPrice = { [3] = 200, [4] = 700, [5] = 3000, [6] = 9000 }
Units.SummonGems = 50 -- one summon (100 gems = 49 Robux, so about 25 Robux)
Units.TenGems = 450 -- ten at once (one free); the ten are rolled one by one, each with the odds on screen
-- free Scrolls: every map win pays these, more on harder difficulties; new and old saves start with WelcomeScrolls
Units.ScrollsPerWin = { Easy = 1, Normal = 1, Hard = 2, Insane = 3, Mythic = 3 }
Units.WelcomeScrolls = 10

-- Mods multiply the defender's numbers at every level (Cooldown < 1 = faster, Slow < 1 = stronger slow).
-- Add adds to them (Chains, BossBonus, FreezeChance, Thorns, ...). Trait = what its hits do too:
--  Burn  { Share, Time }       the hit sets the goblin on fire for Share of the hit's damage per second
--  Chill { Slow, Time }        the hit slows the goblin
--  Splash { Radius, Share, Max } up to Max other goblins near the target take Share of the hit
--  Chain { Jumps, Share, Reach } the hit jumps on to Jumps more goblins for Share each
--  Stun  { Chance, Time }      a chance to stop the goblin (never a boss)
--  Overcharge { Every, Mult }  every Every-th shot hits Mult times as hard
Units.List = {
	-- Ranger
	{ Id = "KeenRanger", Name = "Keen Ranger", Base = "Ranger", Rarity = 3, Text = "Shoots further",
		Mods = { Range = 1.15 } },
	{ Id = "EmberRanger", Name = "Ember Ranger", Base = "Ranger", Rarity = 4, Text = "Arrows set goblins on fire",
		Mods = { Damage = 1.05 }, Trait = { Kind = "Burn", Share = 0.5, Time = 2 } },
	{ Id = "VolleyRanger", Name = "Volley Ranger", Base = "Ranger", Rarity = 5, Text = "Each arrow also hits 2 goblins next to it",
		Mods = { Damage = 1.15 }, Trait = { Kind = "Splash", Radius = 6, Share = 0.6, Max = 2 } },
	{ Id = "StarfallRanger", Name = "Starfall Ranger", Base = "Ranger", Rarity = 6, Text = "Arrows jump on to 2 more goblins",
		Mods = { Damage = 1.25, Cooldown = 0.9 }, Trait = { Kind = "Chain", Jumps = 2, Share = 0.7, Reach = 12 } },
	-- Flame Cannon
	{ Id = "BlazeCannon", Name = "Blaze Cannon", Base = "FlameCannon", Rarity = 3, Text = "Hotter fire",
		Mods = { BurnDps = 1.3 } },
	{ Id = "CinderMortar", Name = "Cinder Mortar", Base = "FlameCannon", Rarity = 4, Text = "Reaches further",
		Mods = { Range = 1.2, Damage = 1.05 } },
	{ Id = "DragonmawCannon", Name = "Dragonmaw Cannon", Base = "FlameCannon", Rarity = 5, Text = "Bigger blasts, fiercer fire",
		Mods = { Damage = 1.2, Radius = 1.3, BurnDps = 1.4 } },
	{ Id = "PhoenixCannon", Name = "Phoenix Cannon", Base = "FlameCannon", Rarity = 6, Text = "Every 4th blast hits 3 times as hard",
		Mods = { Damage = 1.3 }, Trait = { Kind = "Overcharge", Every = 4, Mult = 3 } },
	-- Frost Crystal
	{ Id = "GlacierCrystal", Name = "Glacier Crystal", Base = "FrostCrystal", Rarity = 3, Text = "Slows for longer",
		Mods = { SlowTime = 1.3 } },
	{ Id = "RimeCrystal", Name = "Rime Crystal", Base = "FrostCrystal", Rarity = 4, Text = "Wider and sharper frost",
		Mods = { Range = 1.15, Damage = 1.2 } },
	{ Id = "BlizzardCrystal", Name = "Blizzard Crystal", Base = "FrostCrystal", Rarity = 5, Text = "Stronger slow, can freeze at every level",
		Mods = { Slow = 0.85, Damage = 1.2 }, Add = { FreezeChance = 0.1 } },
	{ Id = "WinterHeart", Name = "Winter Heart", Base = "FrostCrystal", Rarity = 6, Text = "Huge frost that often freezes",
		Mods = { Damage = 1.5, Range = 1.2, Slow = 0.85 }, Add = { FreezeChance = 0.15 } },
	-- Storm Obelisk
	{ Id = "ThunderObelisk", Name = "Thunder Obelisk", Base = "StormObelisk", Rarity = 3, Text = "Lightning jumps once more",
		Add = { Chains = 1 } },
	{ Id = "StaticObelisk", Name = "Static Obelisk", Base = "StormObelisk", Rarity = 4, Text = "Shocked goblins slow down",
		Mods = { Damage = 1.1 }, Trait = { Kind = "Chill", Slow = 0.7, Time = 1 } },
	{ Id = "TempestObelisk", Name = "Tempest Obelisk", Base = "StormObelisk", Rarity = 5, Text = "Lightning jumps 2 more times",
		Mods = { Damage = 1.2 }, Add = { Chains = 2 } },
	{ Id = "SkybreakerObelisk", Name = "Skybreaker Obelisk", Base = "StormObelisk", Rarity = 6, Text = "Long chains that can stun",
		Mods = { Damage = 1.3 }, Add = { Chains = 3 }, Trait = { Kind = "Stun", Chance = 0.1, Time = 0.6 } },
	-- Ballista
	{ Id = "LongbowBallista", Name = "Longbow Ballista", Base = "Ballista", Rarity = 3, Text = "Shoots further",
		Mods = { Range = 1.15 } },
	{ Id = "SiegeBallista", Name = "Siege Ballista", Base = "Ballista", Rarity = 4, Text = "Even better against bosses",
		Mods = { Damage = 1.05 }, Add = { BossBonus = 0.25 } },
	{ Id = "PiercerBallista", Name = "Piercer Ballista", Base = "Ballista", Rarity = 5, Text = "Bolts go through 2 more goblins",
		Mods = { Damage = 1.15 }, Trait = { Kind = "Splash", Radius = 7, Share = 0.7, Max = 2 } },
	{ Id = "TitanBallista", Name = "Titan Ballista", Base = "Ballista", Rarity = 6, Text = "Every 3rd bolt hits twice as hard",
		Mods = { Damage = 1.3, Cooldown = 0.85 }, Add = { BossBonus = 0.5 }, Trait = { Kind = "Overcharge", Every = 3, Mult = 2 } },
	-- Oak Barricade
	{ Id = "StoneBarricade", Name = "Stone Barricade", Base = "Barricade", Rarity = 3, Text = "Tougher wall",
		Mods = { Health = 1.2 } },
	{ Id = "BrambleBarricade", Name = "Bramble Barricade", Base = "Barricade", Rarity = 4, Text = "Thorns hurt whoever hits it",
		Mods = { Health = 1.1 }, Add = { Thorns = 5 } },
	{ Id = "IronoakWall", Name = "Ironoak Wall", Base = "Barricade", Rarity = 5, Text = "Much tougher, with thorns",
		Mods = { Health = 1.45 }, Add = { Thorns = 4 } },
	{ Id = "AncientRootwall", Name = "Ancient Rootwall", Base = "Barricade", Rarity = 6, Text = "Huge, thorny, slows the lane",
		Mods = { Health = 1.6 }, Add = { Thorns = 8 }, Set = { Range = 10, Slow = 0.6 } },
}
Units.ById = {}
for _, unit in Units.List do
	Units.ById[unit.Id] = unit
end

-- Banners: all always open. Featured units share Featured (0.5) of their rarity's chance between them; the rest of
-- that rarity shares the other half. The Hall has no featured units: every unit of a rarity is equally likely.
Units.Banners = {
	{ Id = "Hall", Name = "Hall of Defenders", Text = "Every defender, all equally likely within a rarity",
		Color = Color3.fromRGB(214, 170, 80), Featured = {} },
	{ Id = "Ember", Name = "Fire and Storm", Text = "Fire and lightning defenders come more often",
		Color = Color3.fromRGB(255, 120, 60),
		Featured = { "EmberRanger", "DragonmawCannon", "PhoenixCannon", "StaticObelisk", "TempestObelisk", "SkybreakerObelisk" } },
	{ Id = "Frost", Name = "Ice and Iron", Text = "Frost, ballista and wall defenders come more often",
		Color = Color3.fromRGB(120, 200, 255),
		Featured = { "RimeCrystal", "BlizzardCrystal", "WinterHeart", "SiegeBallista", "PiercerBallista", "TitanBallista",
			"IronoakWall", "AncientRootwall" } },
}
Units.Featured = 0.5

function Units.Banner(id)
	for _, banner in Units.Banners do
		if banner.Id == id then
			return banner
		end
	end
	return nil
end

-- pity = nil, "Legend" (only Legendary or better) or "Mythic" (only Mythic). Which pity the next summon is, from the
-- two shared counts (summons since the last Legendary-or-better / since the last Mythic).
function Units.PityFor(sinceLegend, sinceMythic)
	if (sinceMythic or 0) + 1 >= Units.PityMythic then
		return "Mythic"
	end
	if (sinceLegend or 0) + 1 >= Units.PityLegend then
		return "Legend"
	end
	return nil
end

-- the odds of one summon on a banner: a list of { unitId, percent } adding up to 100, in Units.List order. The server
-- rolls from this list and the screen shows this list: they can never disagree.
function Units.Odds(bannerId, pity)
	local banner = Units.Banner(bannerId) or Units.Banners[1]
	local featured = {}
	for _, id in banner.Featured do
		featured[id] = true
	end
	-- the rarities this summon can give, scaled to 100
	local rarityChance, total = {}, 0
	for _, r in Units.Rarities do
		local allowed = pity == nil or (pity == "Legend" and r.Rarity >= Units.LegendRarity)
			or (pity == "Mythic" and r.Rarity >= Units.MythicRarity)
		if allowed then
			rarityChance[r.Rarity] = r.Chance
			total += r.Chance
		end
	end
	local list = {}
	for rarity, chance in rarityChance do
		local share = chance / total * 100
		local feat, plain = 0, 0
		for _, unit in Units.List do
			if unit.Rarity == rarity then
				if featured[unit.Id] then
					feat += 1
				else
					plain += 1
				end
			end
		end
		for _, unit in Units.List do
			if unit.Rarity == rarity then
				local each
				if feat == 0 or plain == 0 then
					each = share / (feat + plain)
				elseif featured[unit.Id] then
					each = share * Units.Featured / feat
				else
					each = share * (1 - Units.Featured) / plain
				end
				list[unit.Id] = each
			end
		end
	end
	local out = {}
	for _, unit in Units.List do
		table.insert(out, { unit.Id, list[unit.Id] or 0 })
	end
	return out
end

-- percent of one rarity in an odds list (for the short lines on the banner card)
function Units.RarityPercent(odds, rarity)
	local sum = 0
	for _, entry in odds do
		if Units.ById[entry[1]].Rarity == rarity then
			sum += entry[2]
		end
	end
	return sum
end

-- "1.23%" or "0.087%": every number with at least two digits that mean something
function Units.Percent(p)
	if p >= 10 then
		return string.format("%.1f%%", p)
	elseif p >= 0.1 then
		return string.format("%.2f%%", p)
	end
	return string.format("%.3f%%", p)
end

-- a defender's numbers at a level with this unit's changes and stars (stats = Config.TowerStats(...)). nil unit = as is.
-- Shared: the server shoots with it and the defender panel shows it.
function Units.Stats(stats, unitId, stars)
	local unit = unitId and Units.ById[unitId]
	if not stats or not unit then
		return stats
	end
	local out = table.clone(stats)
	-- Set gives a number the defender lacks (a wall's lane slow at every level); never a weaker one than it has
	for k, v in unit.Set or {} do
		if out[k] == nil or out[k] == 0 then
			out[k] = v
		elseif k == "Slow" then
			out[k] = math.min(out[k], v)
		elseif k == "Range" then
			out[k] = math.max(out[k], v)
		end
	end
	for k, m in unit.Mods or {} do
		if type(out[k]) == "number" then
			out[k] = out[k] * m
		end
	end
	for k, a in unit.Add or {} do
		out[k] = (out[k] or 0) + a
	end
	local starMult = 1 + Units.StarBonus * (math.clamp(stars or 1, 1, Units.MaxStars) - 1)
	if out.Damage then
		out.Damage *= starMult
	end
	if out.Health then
		out.Health = math.floor(out.Health * starMult + 0.5)
	end
	-- short numbers for the defender panel: one decimal (Cooldown two, Chains whole)
	for _, k in { "Damage", "Range", "Radius", "BurnDps", "SlowTime" } do
		if type(out[k]) == "number" then
			out[k] = math.floor(out[k] * 10 + 0.5) / 10
		end
	end
	if out.Chains then
		out.Chains = math.floor(out.Chains + 0.5)
	end
	if out.Cooldown then
		out.Cooldown = math.floor(out.Cooldown * 100 + 0.5) / 100
	end
	if out.Slow then
		out.Slow = math.floor(out.Slow * 100 + 0.5) / 100
	end
	return out
end

-- Looks (Lemp 2026-12-10, decision card "Big looks for top units"): a Legendary or Mythic unit has its own model of
-- every level, "<level look>_<unit id in lower case>" (tower_ranger_l2_volleyranger), made with Tripo + Codex like the
-- themed skins: the same height, footing, archer spots and muzzles as the level look. Rare and Epic units keep the
-- defender's look and carry a painted rarity banner on the plinth (the mastery banner's spot). A look that is not
-- uploaded yet is simply not shown: the unit then looks like its defender.
Units.Banners3D = { [3] = "unit_banner_rare", [4] = "unit_banner_epic" }

function Units.LookName(unitId, levelLook)
	local unit = unitId and Units.ById[unitId]
	if not unit or not levelLook or unit.Rarity < Units.LegendRarity then
		return nil
	end
	return levelLook .. "_" .. string.lower(unit.Id)
end

-- a unit's own icon (art/unit_icons.py, Lemp 2026-12-23): Legendary and Mythic show their own model, Rare and Epic
-- their defender with the rarity's banner; until its picture has loaded, the defender's painted icon
function Units.Icon(unitId)
	local unit = unitId and Units.ById[unitId]
	if not unit then
		return nil
	end
	local own = "unit_" .. string.lower(unit.Id)
	return require(script.Parent.Art).Image(own) and own or require(script.Parent.Config).TowerIcons[unit.Base]
end

function Units.BannerModel(unitId)
	local unit = unitId and Units.ById[unitId]
	return unit and Units.Banners3D[unit.Rarity] or nil
end

-- the units of one defender, in rarity order
function Units.For(base)
	local out = {}
	for _, unit in Units.List do
		if unit.Base == base then
			table.insert(out, unit)
		end
	end
	return out
end

return Units
